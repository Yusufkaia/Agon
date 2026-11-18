"""Skill catalogue shared with the app (copy of assets/content/analysis_skills.json;
tests/test_skills.py fails if the two drift apart — run `python3 tool/build_analysis_skills.py`
then copy, or `cp assets/content/analysis_skills.json server/`)."""
from __future__ import annotations

import json
from functools import lru_cache
from pathlib import Path

CATALOGUE = Path(__file__).resolve().parent.parent / "analysis_skills.json"
LANGS = ("tr", "en", "de")


@lru_cache(maxsize=1)
def _skills() -> dict[str, dict]:
    return {s["id"]: s for s in json.loads(CATALOGUE.read_text())}


def get(skill_id: str) -> dict | None:
    return _skills().get(skill_id)


def all_ids() -> list[str]:
    return list(_skills())


def tx(field: dict | str, lang: str) -> str:
    if isinstance(field, str):
        return field
    return field.get(lang) or field.get("en") or field.get("tr") or ""


def metric_phase(skill: dict, metric_id: str) -> str | None:
    """Which phase a metric is evidence for (same table as the app's SampleReports)."""
    table = {
        "plant_knee": ["plant"],
        "trunk_lean": ["contact", "release"],
        "approach_steps": ["approach"],
        "elbow": ["release", "contact", "trophy"],
        "knee_bend": ["load", "stance", "prep", "platform"],
        "jump_height": ["jump"],
        "contact_height": ["contact", "toss"],
        "release_time": ["release"],
    }
    ids = {p["id"] for p in skill["phases"]}
    return next((p for p in table.get(metric_id, []) if p in ids), None)
