"""Free-text guesses (no model, no tokens): is it a plausible name, and how close is it?

correct — the full name or a listed alias (case, accents, spacing ignored)
close   — a typo or swapped letters of the name/alias/surname (shown yellow, "close")
wrong   — anything else
"""
from __future__ import annotations

import re

from . import guard

MAX_LEN = 40
MAX_WORDS = 4


def key(text: str) -> str:
    return re.sub(r"[^a-z]", "", guard.fold(text))


def invalid_reason(text: str) -> str | None:
    """Why this can't be an athlete's name (no attempt is used), or None."""
    t = guard.normalize(text)
    if len(key(t)) < 2:
        return "empty"
    if len(t) > MAX_LEN or len(t.split(" ")) > MAX_WORDS:
        return "not_a_name"
    # Letters (any script), spaces, apostrophes, hyphens and dots only — no digits, "?" etc.
    if re.search(r"[^\w\s'’\-.]|[\d_]", t):
        return "not_a_name"
    if guard.contains_profanity(t):
        return "profanity"
    if guard.is_gibberish(t):
        return "not_a_name"
    return None


def _osa(a: str, b: str) -> int:
    """Edit distance with adjacent transpositions (optimal string alignment)."""
    d = [[0] * (len(b) + 1) for _ in range(len(a) + 1)]
    for i in range(len(a) + 1):
        d[i][0] = i
    for j in range(len(b) + 1):
        d[0][j] = j
    for i in range(1, len(a) + 1):
        for j in range(1, len(b) + 1):
            cost = 0 if a[i - 1] == b[j - 1] else 1
            d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
            if i > 1 and j > 1 and a[i - 1] == b[j - 2] and a[i - 2] == b[j - 1]:
                d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1)
    return d[len(a)][len(b)]


def _targets(athlete: dict) -> list[str]:
    names = [athlete["name"], *athlete.get("aliases", [])]
    out = {key(n) for n in names}
    # Surname alone also counts as a target for "close" (e.g. "Federr").
    out |= {key(n.split()[-1]) for n in names if len(n.split()) > 1}
    return [k for k in out if len(k) >= 4]


def verdict(athlete: dict, guess: str) -> str:
    g = key(guess)
    exact = {key(n) for n in [athlete["name"], *athlete.get("aliases", [])]}
    if g and g in exact:
        return "correct"
    if len(g) < 4:
        return "wrong"
    for t in _targets(athlete):
        allowed = 1 if len(t) <= 5 else 2 if len(t) <= 10 else 3
        if _osa(g, t) <= allowed or (len(g) == len(t) and sorted(g) == sorted(t)):
            return "close"
    return "wrong"
