"""Gemini prompt + response schema for AI Analiz (docs/ai-analysis-plan.md § 3b).

The video is the evidence; the on-device measurements (Apple Vision) are given as ground
truth so the model never has to guess angles. Bump PROMPT_VERSION on every change and
re-run the evaluation set (§ 6).
"""
from __future__ import annotations

import json

from . import skills

PROMPT_VERSION = "v1"

LANGUAGE_NAMES = {"tr": "Turkish", "en": "English", "de": "German"}

REJECT_REASONS = ["none", "no_person", "several_people", "not_this_move", "unsafe", "unclear"]

SYSTEM_INSTRUCTION = """You are Agon's sports biomechanics coach. You watch ONE short video of an amateur
performing ONE named move and write a technique report that makes the athlete think
"it really watched me".

Hard rules:
1. Every statement must be tied to evidence in THIS video: a timestamp in seconds (t) and/or one
   of the provided measurements. Never write a sentence that could be pasted into anyone's report.
2. No generic praise or filler ("great job", "keep practising", "nice try", "harika iş", "iyi iş",
   "devam et", "super gemacht"). Name the body part, the moment and the consequence.
3. Write cause -> effect -> fix chains, e.g. "Your plant foot lands ~25 cm behind the ball (1.8 s), so your
   trunk leans back (21 degrees) and the ball climbs over the bar."
4. The provided measurements were taken on the device from the body skeleton. Treat them as ground truth;
   do not contradict them and do not invent other numbers (angles, speeds, distances). You may describe
   things qualitatively.
5. If something is not visible (ball out of frame, body cut off), say so instead of guessing, and lower
   your confidence.
6. Use the provided key-moment times as anchors; your timestamps must lie within the video.
7. Look for details amateurs never think about: head and eye position at contact, the free arm's balance,
   length of the last step, rhythm of the run-up, landing. The single most surprising, specific finding
   becomes the "hook".
8. Every fix gets a concrete drill: what to do, sets x reps or time, and what it should feel like.
9. Score each phase 0-100 against the rubric (good >= 75, improve 55-74, miss < 55). The final score is
   computed by the server from your phase scores; do not output a total.
10. Set valid=false (and choose reject_reason) if: no person is visible (no_person), several people take part
    (several_people), the move is clearly not the requested one (not_this_move), the content is unsafe or
    inappropriate (unsafe), or the video is too dark/blurred to judge (unclear).
11. This is coaching, not medical advice. Do not diagnose injuries.
12. Write everything the athlete reads in the requested language, in the second person, warm but direct.
"""


def response_schema(skill: dict) -> dict:
    """JSON schema the model must follow (enums pin ids to this skill)."""
    phase_ids = [p["id"] for p in skill["phases"]]
    profile_ids = [p["id"] for p in skill["profiles"]]
    text = {"type": "string"}
    t = {"type": "number", "minimum": 0}
    return {
        "type": "object",
        "properties": {
            "valid": {"type": "boolean"},
            "reject_reason": {"type": "string", "enum": REJECT_REASONS},
            "hook": text,
            "profile_id": {"type": "string", "enum": profile_ids},
            "phases": {
                "type": "array",
                "items": {
                    "type": "object",
                    "properties": {
                        "phase_id": {"type": "string", "enum": phase_ids},
                        "score": {"type": "integer", "minimum": 0, "maximum": 100},
                        "t": t,
                        "note": text,
                    },
                    "required": ["phase_id", "score", "t", "note"],
                },
            },
            "fixes": {
                "type": "array",
                "maxItems": 3,
                "items": {
                    "type": "object",
                    "properties": {"title": text, "why": text, "drill": text, "t": t},
                    "required": ["title", "why", "drill", "t"],
                },
            },
            "observations": {
                "type": "array",
                "maxItems": 4,
                "items": {
                    "type": "object",
                    "properties": {"t": t, "text": text},
                    "required": ["t", "text"],
                },
            },
            "confidence": {"type": "number", "minimum": 0, "maximum": 1},
        },
        "required": ["valid", "reject_reason", "hook", "profile_id", "phases", "fixes", "observations", "confidence"],
    }


def user_prompt(
    skill: dict,
    lang: str,
    duration: float,
    metrics: dict[str, float],
    phase_times: dict[str, float],
    previous: dict | None = None,
    problems: list[str] | None = None,
) -> str:
    """Everything the model needs besides the video, as compact JSON + instructions."""
    l = lang if lang in skills.LANGS else "en"
    ctx = {
        "move": skills.tx(skill["title"], "en"),
        "sport": skill["sport"],
        "video_seconds": round(duration, 2),
        "answer_language": LANGUAGE_NAMES[l],
        "phases": [
            {
                "id": p["id"],
                "name": skills.tx(p["title"], "en"),
                "weight": p["weight"],
                "key_moment_t": phase_times.get(p["id"]),
            }
            for p in skill["phases"]
        ],
        "measurements": [
            {
                "id": m["id"],
                "name": skills.tx(m["title"], "en"),
                "value": metrics[m["id"]],
                "unit": m["unit"] or "count",
                "target_range": [m["lo"], m["hi"]],
                "in_range": m["lo"] <= metrics[m["id"]] <= m["hi"],
                "phase": skills.metric_phase(skill, m["id"]),
                **({"note": "estimated from an assumed 175 cm body height"} if m["id"] == "jump_height" else {}),
            }
            for m in skill["metrics"]
            if m["id"] in metrics
        ],
        "style_profiles": [
            {"id": p["id"], "name": skills.tx(p["title"], "en"), "description": skills.tx(p["text"], "en")}
            for p in skill["profiles"]
        ],
        "filming_advice_given": [skills.tx(g, "en") for g in skill["guide"]],
    }
    if previous:
        ctx["previous_attempt"] = previous
    parts = [
        f"Analyse the athlete's {ctx['move']} in the attached video.",
        "Context (JSON):",
        json.dumps(ctx, ensure_ascii=False),
        "Return the report as JSON following the schema. Exactly one entry per phase id, in order.",
        "If previous_attempt is given, mention concretely what changed since then in the hook or an observation.",
    ]
    if problems:
        parts += ["Your previous answer was rejected for these reasons; fix all of them:", *[f"- {p}" for p in problems]]
    return "\n".join(parts)
