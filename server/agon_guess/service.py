"""Mystery Athlete game on the server (docs/guess-backend.md), outside world injected.

State per user (one document): the active case (hidden athlete id, chosen sports, expiry,
questions used, solved), recently played athletes and recent ask times (rate limit).
Counters live here — the app's counter is display only.
"""
from __future__ import annotations

import json
import random
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from typing import Callable, Protocol

from . import athletes, guard, names, reporter

CASE_DAYS = 3
RECENT_KEEP = 12
MIN_GAP_S = 2.5  # client cooldown is 3 s
MAX_PER_HOUR = 40
MAX_GUESSES_PER_MIN = 20
GUESS_ATTEMPTS = 3          # wrong names per case, then the case closes (lost)
LOG_KEEP = 30               # question/answer lines kept so the chat survives a reopen
FREE_CLOSE = 2              # "close" answers that don't use an attempt (more = probing)
REJECT_STREAK = 3           # off-topic in a row → model paused for REJECT_PAUSE_S
REJECT_PAUSE_S = 60
MODEL_CALLS_PER_DAY = 60    # cost ceiling per user (≈ 8 ¢/day at worst)


def questions_limit(is_pro: bool) -> int:
    """Mirrors Entitlements.guessQuestionsPerCase (docs/pro-vs-free.md)."""
    return 10 if is_pro else 5


class Store(Protocol):
    def load(self, uid: str) -> dict | None: ...
    def save(self, uid: str, doc: dict) -> None: ...


@dataclass
class GuessError(Exception):
    """Mapped to an HttpsError by main.py. code: invalid | no_case | limit | rate | solved | failed"""

    code: str
    message: str


# generate(system, user_prompt, schema) -> raw JSON text
Generate = Callable[[str, str, dict], str]


def _iso(t: datetime) -> str:
    return t.astimezone(timezone.utc).isoformat()


def _parse(s: str | None) -> datetime | None:
    try:
        return datetime.fromisoformat(s) if s else None
    except ValueError:
        return None


def _clean_sports(v) -> list[str]:
    return sorted({s for s in (v or []) if s in athletes.SPORTS}) or list(athletes.SPORTS)


def _reveal(a: dict, lang: str, photo: bool = True) -> dict:
    """Identity after the case ends. The photo only for a correct guess (guess-backend.md § 4)."""
    return {"name": a["name"], "summary": a["summary"].get(lang) or a["summary"]["en"],
            "imageId": a.get("image") if photo else None}


def _public(case: dict, is_pro: bool, lang: str = "en") -> dict:
    """What the app may know about the case: no athlete id or name — unless it is solved."""
    a = athletes.get(case["athlete"])
    out = {
        "caseNumber": case["number"],
        "sport": a["sport"] if a else "football",
        "expiresAt": case["expires"],
        "questionsUsed": case.get("questions", 0),
        "maxQuestions": questions_limit(is_pro),
        "solved": bool(case.get("solved")),
        "lost": bool(case.get("lost")),
        "attemptsLeft": GUESS_ATTEMPTS - case.get("wrong", 0),
    }
    # The chat so far (answered questions only; refusals are not replayed) and the typed names.
    out["history"] = [{"q": e["q"], "a": e["a"]} for e in case.get("log", [])]
    out["named"] = [{"name": e["name"], "result": e["result"]} for e in case.get("named", [])]
    if (case.get("solved") or case.get("lost")) and a:
        out["athlete"] = _reveal(a, lang, photo=bool(case.get("solved")))
    return out


def open_case(uid: str, payload: dict, *, store: Store, is_pro: bool, now: datetime,
              rng: random.Random | None = None) -> dict:
    """Returns the active case, or opens a new one when there is none, it expired, the sports
    changed before any question was asked, or a new case is forced. Forcing (training mode)
    is Pro only — except on an untouched case — so the 3-day rhythm can't be skipped."""
    doc = store.load(uid) or {}
    sports = _clean_sports(payload.get("sports"))
    case = doc.get("case")
    expired = case is None or (_parse(case.get("expires")) or now) <= now
    untouched = case is not None and not case.get("questions") and not case.get("solved")
    changed_unused = untouched and case.get("sports") != sports
    forced = bool(payload.get("forceNew")) and (is_pro or untouched)
    if forced or expired or changed_unused:
        recent = doc.get("recent", [])
        a = athletes.pick(sports, recent, rng)
        number = int(doc.get("cases", 0)) + 1
        case = {"athlete": a["id"], "sports": sports, "number": number, "opened": _iso(now),
                "expires": _iso(now + timedelta(days=CASE_DAYS)), "questions": 0, "solved": False,
                "guesses": []}
        doc.update(case=case, cases=number, recent=([a["id"]] + recent)[:RECENT_KEEP])
        store.save(uid, doc)
    lang = payload.get("lang") if payload.get("lang") in reporter.LANGS else "en"
    return _public(case, is_pro, lang)


def _rate_limited(times: list[str], now: datetime) -> bool:
    ts = [t for t in (_parse(x) for x in times) if t]
    if ts and (now - max(ts)).total_seconds() < MIN_GAP_S:
        return True
    return sum(1 for t in ts if now - t < timedelta(hours=1)) >= MAX_PER_HOUR


def ask(uid: str, payload: dict, *, store: Store, is_pro: bool, now: datetime, generate: Generate) -> dict:
    lang = payload.get("lang") if payload.get("lang") in reporter.LANGS else "en"
    doc = store.load(uid) or {}
    case = doc.get("case")
    if not case or (_parse(case.get("expires")) or now) <= now:
        raise GuessError("no_case", "no active case")
    if case.get("solved") or case.get("lost"):
        raise GuessError("solved", "case already closed")
    limit = questions_limit(is_pro)
    if case.get("questions", 0) >= limit:
        raise GuessError("limit", "no questions left for this case")
    asks = [t for t in doc.get("asks", []) if (_parse(t) or now) > now - timedelta(hours=1)]
    if _rate_limited(asks, now):
        raise GuessError("rate", "too many questions, slow down")
    doc["asks"] = asks + [_iso(now)]

    def answer(verdict: str, text: str, consumes: bool, dropped: bool, source: str) -> dict:
        if consumes:
            case["questions"] = case.get("questions", 0) + 1
        if verdict != "rejected" and question:
            case["log"] = (case.get("log", []) + [{"q": question, "a": text}])[-LOG_KEEP:]
        doc["case"] = case
        store.save(uid, doc)
        return {"verdict": verdict, "text": text, "consumesQuestion": consumes,
                "questionsUsed": case.get("questions", 0), "maxQuestions": limit,
                "droppedExtra": dropped, "source": source}

    def rejected(canned: str, dropped: bool, source: str = "guard") -> dict:
        case["rejects"] = case.get("rejects", 0) + 1
        case["last_reject"] = _iso(now)
        return answer("rejected", reporter.canned(canned, lang), False, dropped, source)

    question, code, dropped = guard.check(str(payload.get("question") or ""))
    if code is not None:
        if code == "empty":
            raise GuessError("invalid", "empty question")
        canned = code if code in ("profanity", "manipulation", "gibberish") else "too_long"
        return rejected(canned, dropped)

    # The same question again (any spelling/case): the earlier answer, free, no model.
    qkey = guard.fold(question).strip(" ?!.")
    qkey = " ".join(qkey.split())
    cached = case.get("answers", {}).get(qkey)
    if cached:
        r = answer(cached["verdict"], cached["text"], False, dropped, "cache")
        r["repeat"] = True
        return r

    # Several off-topic messages in a row: pause the model for a minute (no tokens).
    last_reject = _parse(case.get("last_reject"))
    if case.get("rejects", 0) >= REJECT_STREAK and last_reject and (now - last_reject).total_seconds() < REJECT_PAUSE_S:
        return rejected("off_topic", dropped, "paused")

    # Daily ceiling on model calls per user.
    day = now.date().isoformat()
    usage = doc.get("model_day") if (doc.get("model_day") or {}).get("day") == day else {"day": day, "calls": 0}
    if usage["calls"] >= MODEL_CALLS_PER_DAY:
        raise GuessError("daily", "reporter resting until tomorrow")

    athlete = athletes.get(case["athlete"])
    if athlete is None:
        raise GuessError("failed", "dossier missing")
    problems: list[str] | None = None
    for _ in range(2):
        usage["calls"] += 1
        doc["model_day"] = usage
        try:
            raw = json.loads(generate(reporter.SYSTEM_INSTRUCTION,
                                      reporter.user_prompt(athlete, question, lang, problems), reporter.SCHEMA))
        except (json.JSONDecodeError, TypeError):
            problems = ["the answer was not valid JSON"]
            continue
        verdict, comment, problems = reporter.check(raw, athlete)
        if not problems:
            if verdict == "rejected":
                case["rejects"] = case.get("rejects", 0) + 1
                case["last_reject"] = _iso(now)
                return answer(verdict, comment or reporter.canned("off_topic", lang), False, dropped, "model")
            text = reporter.reply_text(verdict, comment, lang)
            case["rejects"] = 0
            case.setdefault("answers", {})[qkey] = {"verdict": verdict, "text": text}
            return answer(verdict, text, True, dropped, "model")
    # Still unsafe after a retry: a neutral answer that leaks nothing and costs nothing.
    return answer("partly", reporter.reply_text("partly", reporter.canned("unsure", lang).capitalize(), lang),
                  False, dropped, "fallback")


def submit(uid: str, payload: dict, *, store: Store, now: datetime) -> dict:
    """Free-text guess, checked here without the model. 3 wrong names close the case."""
    lang = payload.get("lang") if payload.get("lang") in reporter.LANGS else "en"
    doc = store.load(uid) or {}
    case = doc.get("case")
    if not case or (_parse(case.get("expires")) or now) <= now:
        raise GuessError("no_case", "no active case")
    if case.get("solved") or case.get("lost"):
        raise GuessError("solved", "case already closed")
    guesses = [t for t in case.get("guesses", []) if (_parse(t) or now) > now - timedelta(minutes=1)]
    if len(guesses) >= MAX_GUESSES_PER_MIN:
        raise GuessError("rate", "too many guesses")
    name = guard.normalize(str(payload.get("name") or ""))
    athlete = athletes.get(case["athlete"])
    if athlete is None:
        raise GuessError("failed", "dossier missing")

    def done(result: str, **extra) -> dict:
        if result != "invalid":
            shown = "wrong" if result == "lost" else result
            case["named"] = (case.get("named", []) + [{"name": name, "result": shown}])[-GUESS_ATTEMPTS - FREE_CLOSE:]
        doc["case"] = case
        store.save(uid, doc)
        return {"result": result, "correct": result == "correct",
                "attemptsLeft": GUESS_ATTEMPTS - case.get("wrong", 0), **extra}

    reason = names.invalid_reason(name)
    if reason:  # not a name: no attempt used
        return done("invalid", reason=reason)
    case["guesses"] = guesses + [_iso(now)]
    v = names.verdict(athlete, name)
    if v == "correct":
        case["solved"] = True
        return done("correct", athlete=_reveal(athlete, lang))
    if v == "close" and case.get("close", 0) < FREE_CLOSE:
        case["close"] = case.get("close", 0) + 1
        return done("close")
    case["wrong"] = case.get("wrong", 0) + 1
    if case["wrong"] >= GUESS_ATTEMPTS:
        case["lost"] = True
        return done("lost", athlete=_reveal(athlete, lang, photo=False))
    return done("close" if v == "close" else "wrong", used=True)


def search(payload: dict) -> dict:
    return {"names": athletes.search(str(payload.get("query") or ""), _clean_sports(payload.get("sports")))}
