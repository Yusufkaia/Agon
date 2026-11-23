"""Mystery Athlete dossiers (server/guess_athletes.json). Only the server knows who the
hidden athlete is; the app receives the identity after a correct guess."""
from __future__ import annotations

import json
import random
import re
from functools import lru_cache
from pathlib import Path

from . import guard

DATA = Path(__file__).resolve().parent.parent / "guess_athletes.json"
SPORTS = ("football", "basketball", "tennis", "volleyball", "formula1")


@lru_cache(maxsize=1)
def _data() -> dict:
    return json.loads(DATA.read_text())


def all_athletes() -> list[dict]:
    return _data()["athletes"]


def get(athlete_id: str) -> dict | None:
    return next((a for a in all_athletes() if a["id"] == athlete_id), None)


def pool(sports: list[str]) -> list[dict]:
    wanted = set(sports) & set(SPORTS) or set(SPORTS)
    return [a for a in all_athletes() if a["sport"] in wanted]


def pick(sports: list[str], recent: list[str], rng: random.Random | None = None) -> dict:
    """Random athlete from the chosen sports, avoiding the recently played ones."""
    rng = rng or random.Random()
    candidates = pool(sports)
    if not candidates:
        candidates = all_athletes()
    fresh = [a for a in candidates if a["id"] not in set(recent)]
    return rng.choice(fresh or candidates)


def _key(name: str) -> str:
    return re.sub(r"[^a-z0-9]", "", guard.fold(name))


def matches(athlete: dict, guess: str) -> bool:
    """Full name or a listed alias, ignoring case, accents and spacing."""
    g = _key(guess)
    return bool(g) and g in {_key(n) for n in [athlete["name"], *athlete.get("aliases", [])]}


def name_tokens(athlete: dict) -> set[str]:
    """Folded name parts the reporter must never say (≥ 3 letters)."""
    tokens = set()
    for n in [athlete["name"], *athlete.get("aliases", [])]:
        for t in re.split(r"[^a-z0-9]+", guard.fold(n)):
            if len(t) >= 3:
                tokens.add(t)
    return tokens


def search(query: str, sports: list[str], limit: int = 8) -> list[str]:
    """Autocomplete: dossier names of the chosen sports plus decoys, so the list never
    narrows the answer down."""
    q = _key(query)
    if len(q) < 2:
        return []
    wanted = set(sports) & set(SPORTS) or set(SPORTS)
    names = [a["name"] for a in all_athletes() if a["sport"] in wanted]
    for s in sorted(wanted):
        names += _data().get("decoys", {}).get(s, [])
    seen, out = set(), []
    for n in sorted(names, key=lambda n: (not _key(n).startswith(q), n)):
        if q in _key(n) and n not in seen:
            seen.add(n)
            out.append(n)
    return out[:limit]
