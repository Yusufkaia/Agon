"""Checks the model's JSON against the report rules and turns it into the app's report.

The server — not the model — decides the final score: weighted phase scores, with phases
whose measurement is off target capped, exactly as documented in the plan (§ 3b).
"""
from __future__ import annotations

import re

from . import prompt, skills

MIN_NOTE = 35
MIN_HOOK = 30
MIN_DRILL = 20

# Generic filler that must never carry a sentence on its own (TR / EN / DE).
_GENERIC = re.compile(
    r"\b(harika( iş)?|iyi iş|aferin|süper|devam et|great job|good job|nice (try|job)|well done|keep (it up|practi[cs]ing)|"
    r"awesome|toll gemacht|gut gemacht|weiter so|super)\b",
    re.IGNORECASE,
)


def _generic(text: str) -> bool:
    stripped = _GENERIC.sub("", text).strip(" .,!-–")
    return len(stripped) < MIN_NOTE // 2


def deviation(metric: dict, value: float) -> float:
    span = max(abs(metric["hi"] - metric["lo"]), 1e-6)
    if value < metric["lo"]:
        return (metric["lo"] - value) / span
    if value > metric["hi"]:
        return (value - metric["hi"]) / span
    return 0.0


# Confidence the server allows (§ 6): the model alone tends to say 0.95 for anything.
MAX_CONF_UNMEASURED = 0.75
FILMING_PENALTY = 0.1
MIN_CONF = 0.3


def calibrated_confidence(model: float, *, measured: bool, filming_issues: list[str]) -> float:
    c = model if measured else min(model, MAX_CONF_UNMEASURED)
    c -= FILMING_PENALTY * len(filming_issues)
    return max(MIN_CONF, min(1.0, c))


def level_for(score: int) -> str:
    return "advanced" if score >= 75 else "intermediate" if score >= 50 else "beginner"


def verdict_for(score: int) -> str:
    return "good" if score >= 75 else "improve" if score >= 55 else "miss"


class Rejected(Exception):
    def __init__(self, reason: str):
        super().__init__(reason)
        self.reason = reason


def check(
    raw: dict,
    skill: dict,
    duration: float,
    metrics: dict[str, float],
    phase_times: dict[str, float],
) -> tuple[dict, list[str]]:
    """Returns (report, problems). Raises Rejected when the model says the clip is unusable.
    `report` is usable even with minor problems; any problem triggers one retry upstream."""
    if raw.get("valid") is False:
        reason = raw.get("reject_reason") or "unclear"
        raise Rejected("unclear" if reason == "none" else reason)

    problems: list[str] = []
    dur = max(duration, 0.1)

    def fix_t(t, fallback=None) -> float | None:
        try:
            t = float(t)
        except (TypeError, ValueError):
            return fallback
        if 0 <= t <= dur + 0.25:
            return round(min(t, dur), 1)
        problems.append(f"timestamp {t} is outside the video (0–{dur:.1f} s)")
        return fallback

    # Phases: one per skill phase, in skill order.
    by_id = {}
    for p in raw.get("phases") or []:
        if isinstance(p, dict) and p.get("phase_id") in {x["id"] for x in skill["phases"]}:
            by_id.setdefault(p["phase_id"], p)
    phases = []
    for spec in skill["phases"]:
        p = by_id.get(spec["id"])
        if p is None:
            problems.append(f"phase '{spec['id']}' is missing")
            continue
        note = str(p.get("note") or "").strip()
        if len(note) < MIN_NOTE or _generic(note):
            problems.append(f"phase '{spec['id']}' note is too short or generic; tie it to a moment or measurement")
        score = max(0, min(100, int(p.get("score") or 0)))
        t = fix_t(p.get("t"), phase_times.get(spec["id"]))
        phases.append({"phase": spec["id"], "score": score, "t": t if t is not None else 0.0, "note": note})

    # Measurements decide their phase: off-target can't be "good".
    for m in skill["metrics"]:
        if m["id"] not in metrics:
            continue
        pid = skills.metric_phase(skill, m["id"])
        dev = deviation(m, metrics[m["id"]])
        for ph in phases:
            if ph["phase"] == pid and dev > 0:
                ph["score"] = min(ph["score"], 66 - min(20, round(dev * 20)))
    for ph in phases:
        ph["verdict"] = verdict_for(ph["score"])

    weights = {p["id"]: p["weight"] for p in skill["phases"]}
    total_w = sum(weights[p["phase"]] for p in phases) or 1
    score = round(sum(p["score"] * weights[p["phase"]] for p in phases) / total_w)

    fixes = []
    for f in (raw.get("fixes") or [])[:3]:
        if not isinstance(f, dict):
            continue
        why, drill = str(f.get("why") or "").strip(), str(f.get("drill") or "").strip()
        if len(why) < MIN_NOTE or _generic(why) or len(drill) < MIN_DRILL:
            problems.append("a fix lacks a specific 'why' or a concrete drill")
            continue
        fixes.append({"title": str(f.get("title") or "").strip(), "why": why, "drill": drill, "t": fix_t(f.get("t"))})
    if not fixes and any(p["verdict"] != "good" for p in phases):
        problems.append("no usable fix although some phases need work")

    observations = []
    for o in (raw.get("observations") or [])[:4]:
        if not isinstance(o, dict):
            continue
        text = str(o.get("text") or "").strip()
        t = fix_t(o.get("t"))
        if len(text) >= MIN_NOTE and not _generic(text) and t is not None:
            observations.append({"t": t, "text": text})

    hook = str(raw.get("hook") or "").strip()
    if len(hook) < MIN_HOOK or _generic(hook):
        problems.append("hook must be one specific, surprising finding from this video")

    profile_id = raw.get("profile_id")
    if profile_id not in {p["id"] for p in skill["profiles"]}:
        profile_id = skill["profiles"][0]["id"]

    try:
        confidence = max(0.0, min(1.0, float(raw.get("confidence"))))
    except (TypeError, ValueError):
        confidence = 0.5
    filming = raw.get("filming") if isinstance(raw.get("filming"), dict) else {}
    filming_issues = [k for k in prompt.FILMING_KEYS if filming.get(k) is False]
    confidence = calibrated_confidence(confidence, measured=bool(metrics), filming_issues=filming_issues)

    report = {
        "skill": skill["id"],
        "score": score,
        "level": level_for(score),
        "hook": hook,
        "profile": profile_id,
        "phases": phases,
        "fixes": fixes,
        "observations": observations,
        "metrics": metrics,
        "confidence": round(confidence, 2),
        "subject": str(raw.get("subject") or "").strip()[:120],
        "filming_issues": filming_issues,
        "sample": False,
        "measured": bool(metrics),
    }
    return report, problems


def usable_after_retry(report: dict, skill: dict) -> bool:
    """Good enough to show even if the retry still had small problems."""
    return len(report["phases"]) == len(skill["phases"]) and len(report["hook"]) >= MIN_HOOK
