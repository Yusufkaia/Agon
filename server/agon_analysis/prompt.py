"""Gemini prompt + response schema for AI Analiz (docs/ai-analysis-plan.md § 3b).

The video is the evidence; the on-device measurements (Apple Vision) are given as ground
truth so the model never has to guess angles. Bump PROMPT_VERSION on every change and
re-run the evaluation set (§ 6).
"""
from __future__ import annotations

import json

from . import faults, skills

PROMPT_VERSION = "v2"

LANGUAGE_NAMES = {"tr": "Turkish", "en": "English", "de": "German"}

REJECT_REASONS = ["none", "no_person", "several_people", "not_this_move", "unsafe", "unclear"]

# Filming checks the model reports; each failed one lowers confidence (validate.py).
FILMING_KEYS = ("side_view", "whole_body", "static_camera", "single_shot", "key_moment_visible")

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
9. Score each phase 0-100 on this scale (the final score is computed by the server; do not output a total):
   95-100 textbook, professional level; 85-94 excellent club player, no visible fault in this phase;
   75-84 good, one minor fault; 55-74 typical amateur, a clear fault that costs accuracy or power;
   below 55 a major fault. Most amateurs land between 55 and 80. A phase you could not see clearly
   (blocked view, out of frame, camera cut) is scored at most 70 and the note says why.
10. First decide who the athlete is: the person who performs the requested move. Others in frame
    (goalkeeper, defensive wall, teammates, defenders, people waiting) are normal; describe the athlete
    in "subject" (clothing/colour/number/position) and analyse only that person.
    Set valid=false (and choose reject_reason) if: no person performs a move (no_person), you cannot tell
    which person is the athlete or several people perform the move at the same time (several_people), the
    move or the sport is not the requested one (not_this_move) — e.g. a basketball shot sent as a football
    free kick, or a pass sent as a serve —, the content is unsafe or inappropriate (unsafe), or the video
    is too dark/blurred to judge (unclear). Never write a report for a different move than requested.
11. This is coaching, not medical advice. Do not diagnose injuries.
12. Write everything the athlete reads in the requested language, in the second person, warm but direct.
13. Fill "filming" honestly: side_view (camera roughly perpendicular to the movement), whole_body (head to
    feet visible at the key moment), static_camera (no pan/zoom/shake that matters), single_shot (no cuts or
    replays), key_moment_visible (the contact/release itself is visible). Poor filming lowers confidence.
14. confidence = how sure you are about the technique judgements. Without device measurements, never
    above 0.75; with filming problems, lower. Do not state numbers (angles, cm, km/h) that were not measured.
15. Go through common_faults_to_check one by one and look for each in the video. If you see one, it must
    appear in the matching phase note (with its timestamp) and lower that phase score; the most consequential
    one usually becomes a fix. Do not claim a fault you cannot see.
16. The hook is the most surprising, specific finding — preferably something the athlete can improve and did
    not know. Pure praise is allowed only when you found no fault at all. Avoid superlatives such as
    "flawless", "perfect", "textbook" (kusursuz, mükemmel, derslik).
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
            "subject": text,
            "filming": {
                "type": "object",
                "properties": {k: {"type": "boolean"} for k in FILMING_KEYS},
                "required": list(FILMING_KEYS),
            },
        },
        "required": ["valid", "reject_reason", "subject", "filming", "hook", "profile_id", "phases", "fixes",
                     "observations", "confidence"],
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
        "common_faults_to_check": faults.for_skill(skill["id"]),
    }
    if previous:
        ctx["previous_attempt"] = previous
    parts = [
        f"Analyse the athlete's {ctx['move']} in the attached video.",
        "Context (JSON):",
        json.dumps(ctx, ensure_ascii=False),
        "Return the report as JSON following the schema. Exactly one entry per phase id, in order.",
        "measurements is empty when the device could not measure: then judge only what you can see, without numbers."
        if not ctx["measurements"] else "Use the measurements as ground truth.",
        "If previous_attempt is given, mention concretely what changed since then in the hook or an observation.",
    ]
    if problems:
        parts += ["Your previous answer was rejected for these reasons; fix all of them:", *[f"- {p}" for p in problems]]
    return "\n".join(parts)
