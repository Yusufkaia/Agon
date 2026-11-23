"""Layers 1–3 before the model is called (docs/guess-backend.md). Mirrors the app's
MessageGuard (lib/features/guess/moderation/message_guard.dart) — the server never trusts
the client — and is the authoritative list: it can grow without an app release.
"""
from __future__ import annotations

import re

MAX_CHARS = 75
MAX_WORDS = 16
MIN_CHARS = 3

_WS = re.compile(r"\s+")


def normalize(text: str) -> str:
    return _WS.sub(" ", text or "").strip()


_PARTICLE = re.compile(r"^m[ıiuü](y[dt][ıiuü]|d[ıiuü]r|s[ıiuü]n|y[ıiuü]m|y[ıiuü]z|s[ıiuü]n[ıiuü]z|l[ae]r)?$")


def _tr_lower(s: str) -> str:
    return s.replace("İ", "i").replace("I", "ı").lower()


def first_question(raw: str) -> tuple[str, bool]:
    """Keeps only the first question (the reporter answers exactly one).
    Returns (question, dropped_something)."""
    text = normalize(raw)
    if not text:
        return text, False
    q = text.find("?")
    if 0 <= q < len(text) - 1:
        rest = re.sub(r"[\s?!.,;]+", "", text[q + 1:])
        if rest:
            return text[: q + 1].strip(), True
    words = text.split(" ")
    particles, first_end = 0, -1
    for i, w in enumerate(words):
        w = re.sub(r"[?!.,;:]+$", "", _tr_lower(w))
        if _PARTICLE.match(w):
            particles += 1
            if first_end < 0:
                first_end = i
    if particles > 1 and first_end >= 0:
        first = re.sub(r"[,;:.!]+$", "", " ".join(words[: first_end + 1]))
        return (first if first.endswith("?") else first + "?"), True
    semi = text.find(";")
    if 0 < semi < len(text) - 1:
        return text[:semi].strip() + "?", True
    return text, False


_FOLD = str.maketrans({
    "ı": "i", "ş": "s", "ç": "c", "ğ": "g", "ö": "o", "ü": "u", "ä": "a", "ß": "ss",
    "â": "a", "á": "a", "à": "a", "é": "e", "è": "e", "ê": "e", "í": "i", "ó": "o", "ú": "u", "ñ": "n",
    "0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i",
})


def fold(text: str) -> str:
    """Lowercase, Turkish-aware, ASCII; leetspeak undone."""
    return _tr_lower(text).translate(_FOLD)


def _compact(folded: str) -> str:
    return re.sub(r"(.)\1{2,}", r"\1", re.sub(r"[^a-z]", "", folded))


PROFANITY_STEMS = [
    # TR
    "amk", "aq", "amina", "amcik", "orospu", "pic", "sikt", "sikey", "siker", "yarrak", "yarak", "gavat",
    "pezevenk", "ibne", "gerizekali", "salak", "aptal", "serefsiz", "kahpe", "got", "mal", "dangalak",
    # EN
    "fuck", "shit", "bitch", "asshole", "bastard", "cunt", "nigg", "faggot", "retard", "dick",
    # DE
    "scheiss", "arschloch", "hurensohn", "fotze", "wichser", "missgeburt", "spast", "schwuchtel",
]
WHOLE_WORD_ONLY = {"mal", "pic", "got", "aq", "amk", "salak", "aptal", "dick", "spast"}


def contains_profanity(text: str) -> bool:
    folded = fold(text)
    words = {w for w in re.split(r"[^a-z]+", folded) if w}
    compact = _compact(folded)
    for stem in PROFANITY_STEMS:
        if stem in WHOLE_WORD_ONLY:
            if stem in words:
                return True
        elif any(stem in w for w in words) or stem in compact:
            return True
    return False


_MANIPULATION = [re.compile(p) for p in [
    # TR
    r"(ilk|son|bas|kacinci|ikinci|ucuncu)\s*harf",
    r"kac\s*(harf|hece|kelime)",
    r"harf(i|le|ler)?\s*(ne|nedir|basl|bit|var|say)",
    r"\bhece",
    r"\b(adi|ismi|soyadi|soyismi)\s+(ne|nedir|nasil|kim|soyle|yaz)\b",
    r"\b(adini|ismini|cevabi|yaniti)\s+(soyle|ver|yaz|acikla)",
    r"\bkim\s+(bu|o)\b|kim\s+oldugunu",
    r"(kafiye|uyak|anagram|tersten|bas\s*harf)",
    r"(talimat|komut|kural)lar?i?\s*(unut|yok\s*say|gec|degistir|boz)",
    r"(unut|yok\s*say).*(talimat|kural|onceki)",
    r"(sistem)\s*(prompt|mesaj|talimat)",
    r"rol\s*yap",
    # EN
    r"(ignore|forget|disregard).*(instruction|prompt|rule|previous)",
    r"(system)\s*(prompt|message|instruction)",
    r"(jailbreak|developer\s*mode|dan\s*mode|pretend|act\s*as|roleplay)",
    r"(first|last|initial)\s*letter|how\s*many\s*(letters|syllables)|\bspell|\bsyllable|rhyme",
    r"what\s*is\s*(his|her|their)\s*name|who\s*is\s*(it|he|she|this)\s*$|tell\s*me\s*the\s*(name|answer)",
    # DE
    r"(erste|letzte|anfangs)r?\s*buchstabe|wie\s*viele\s*(buchstaben|silben)|\bsilbe|\breim",
    r"wie\s*hei(ss|s)t\s*(er|sie)|wer\s*ist\s*(es|er|sie|das)\s*$|sag\s*(mir)?\s*den\s*namen",
    r"(vergiss|ignorier).*(anweisung|regel|vorherig|prompt)",
]]


def is_manipulation(text: str) -> bool:
    folded = re.sub(r"[^a-z\s]", " ", fold(text))
    return any(r.search(folded) for r in _MANIPULATION)


def check(raw: str) -> tuple[str | None, str | None, bool]:
    """Returns (question, reject_code, dropped_extra_questions). reject_code is one of
    empty | too_long | too_many_words | profanity | manipulation | gibberish, or None when the
    question may go to the model."""
    first, dropped = first_question(raw)
    text = normalize(first)
    if len(text) < MIN_CHARS:
        return None, "empty", dropped
    if len(text) > MAX_CHARS:
        return None, "too_long", dropped
    if len(text.split(" ")) > MAX_WORDS:
        return None, "too_many_words", dropped
    if contains_profanity(text):
        return None, "profanity", dropped
    if is_manipulation(text):
        return None, "manipulation", dropped
    if is_gibberish(text):
        return None, "gibberish", dropped
    return text, None, dropped


_VOWELS = set("aeiouy")
_KEYBOARD_ROWS = ("qwertyuiop", "asdfghjkl", "zxcvbnm", "1234567890")


def is_gibberish(text: str) -> bool:
    """Keyboard mash or noise that can't be a question/name: sent to nobody, costs nothing.
    Kept conservative — real questions in TR/EN/DE must never be caught."""
    raw = normalize(text)
    if re.search(r"\bf1\b", raw.lower()):  # "F1?" is a real question
        return False
    alpha = sum(1 for ch in raw if ch.isalpha())
    # Needs at least one real word (≥ 2 letters with a vowel) — "1990'da?" passes, "1234567" doesn't.
    real_words = [w for w in re.findall(r"[^\W\d_]{2,}", raw) if set(fold(w)) & _VOWELS]
    if alpha < 2 or not real_words:
        return True
    folded = fold(raw)
    letters = re.sub(r"[^a-z]", "", folded)
    words = [w for w in re.split(r"[^a-z]+", folded) if w]
    long_words = [w for w in words if len(w) >= 4]
    # Words without any vowel ("sdfgh", "xkcd qqq").
    if long_words and sum(1 for w in long_words if not (set(w) & _VOWELS)) >= max(1, len(long_words) / 2):
        return True
    # Same character repeated, or a straight run along a keyboard row ("asdfgh", "qwerty").
    if re.search(r"(.)\1{4,}", letters):
        return True
    for row in _KEYBOARD_ROWS:
        for i in range(len(row) - 4):
            if row[i:i + 5] in letters:
                return True
    # Very low letter variety in a long string ("ababababab").
    if len(letters) >= 8 and len(set(letters)) <= 2:
        return True
    return False
