"""One analysis request end to end, with the outside world injected (tests use fakes).

Order: validate input → quota check (no model call if exhausted) → Gemini (+1 retry on rule
violations) → server-side scoring → quota +1 only on success → the video is always deleted.
"""
from __future__ import annotations

import json
from dataclasses import dataclass
from typing import Callable, Protocol

from . import prompt, quota, skills, validate

MAX_SECONDS = 20.0


class QuotaStore(Protocol):
    def used(self, uid: str) -> int: ...
    def consume(self, uid: str, limit: int) -> bool: ...  # atomic; False if already at limit


@dataclass
class AnalysisError(Exception):
    """Mapped to an HttpsError by main.py. code: invalid | quota | rejected | failed"""

    code: str
    message: str
    reason: str | None = None


# generate(system, user_prompt, schema, video_uri, mime) -> raw JSON text
Generate = Callable[[str, str, dict, str, str], str]


def _num_map(v, keys: set[str]) -> dict[str, float]:
    out = {}
    if isinstance(v, dict):
        for k, x in v.items():
            if k in keys and isinstance(x, (int, float)) and x == x:
                out[k] = float(x)
    return out


def run(
    payload: dict,
    uid: str,
    *,
    bucket: str,
    is_pro: bool,
    generate: Generate,
    quota_store: QuotaStore,
    delete_video: Callable[[str], None],
) -> dict:
    path = str(payload.get("path") or "")
    try:
        if not path.startswith(f"uploads/{uid}/") or ".." in path:
            raise AnalysisError("invalid", "video path does not belong to this user")
        skill = skills.get(str(payload.get("skill") or ""))
        if skill is None:
            raise AnalysisError("invalid", "unknown skill")
        try:
            duration = float(payload.get("duration"))
        except (TypeError, ValueError):
            raise AnalysisError("invalid", "duration missing") from None
        if not 0 < duration <= MAX_SECONDS:
            raise AnalysisError("invalid", "video too long")
        lang = payload.get("lang") if payload.get("lang") in skills.LANGS else "en"
        metrics = _num_map(payload.get("metrics"), {m["id"] for m in skill["metrics"]})
        phase_times = _num_map(payload.get("phaseTimes"), {p["id"] for p in skill["phases"]})
        previous = payload.get("previous") if isinstance(payload.get("previous"), dict) else None
        mime = "video/quicktime" if path.lower().endswith(".mov") else "video/mp4"

        lim = quota.limit(is_pro)
        if quota_store.used(uid) >= lim:
            raise AnalysisError("quota", "monthly analysis quota used")

        schema = prompt.response_schema(skill)
        problems: list[str] | None = None
        report = None
        for attempt in range(2):
            text = generate(
                prompt.SYSTEM_INSTRUCTION,
                prompt.user_prompt(skill, lang, duration, metrics, phase_times, previous, problems),
                schema,
                f"gs://{bucket}/{path}",
                mime,
            )
            try:
                raw = json.loads(text)
            except (json.JSONDecodeError, TypeError):
                problems = ["the answer was not valid JSON for the schema"]
                continue
            try:
                report, problems = validate.check(raw, skill, duration, metrics, phase_times)
            except validate.Rejected as r:
                raise AnalysisError("rejected", "video not usable", r.reason) from None
            if not problems:
                break
        if report is None or (problems and not validate.usable_after_retry(report, skill)):
            raise AnalysisError("failed", "the analysis did not meet the report rules")

        if not quota_store.consume(uid, lim):
            raise AnalysisError("quota", "monthly analysis quota used")
        report["prompt"] = prompt.PROMPT_VERSION
        return report
    finally:
        # Privacy: the uploaded video never outlives the request (plus a 1-day bucket lifecycle rule).
        if path.startswith(f"uploads/{uid}/"):
            try:
                delete_video(path)
            except Exception:  # noqa: BLE001 — the lifecycle rule is the safety net
                pass
