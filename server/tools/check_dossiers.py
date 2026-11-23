#!/usr/bin/env python3
"""Cross-checks Mystery Athlete dossiers against their Wikipedia extracts (G2).

  python3 tool/wiki.py extract @tool/cache/guess60.txt   # in the user's terminal (network)
  python3 server/tools/check_dossiers.py                  # offline

For every dossier with a "source" title, each number in a fact / born / retired / team span
must appear in the source text (as written, or spelled out for small counts). Anything that
does not is listed for a manual look; a dossier with no findings is marked "verified": true.
Use --write to save the verified flags.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DOSSIERS = ROOT / "server" / "guess_athletes.json"
WIKI = ROOT / "tool" / "cache" / "wiki"
WORDS = {2: "two", 3: "three", 4: "four", 5: "five", 6: "six", 7: "seven", 8: "eight", 9: "nine", 10: "ten",
         11: "eleven", 12: "twelve", 13: "thirteen", 14: "fourteen", 15: "fifteen", 16: "sixteen",
         17: "seventeen", 18: "eighteen", 19: "nineteen", 20: "twenty", 24: "twenty-four"}


def source_text(title: str) -> str | None:
    p = WIKI / (re.sub(r"[^A-Za-z0-9]+", "_", title)[:80] + ".txt")
    return p.read_text() if p.exists() else None


def numbers(text: str) -> list[str]:
    return re.findall(r"\d[\d,.]*\d|\d", text)


def found(n: str, src: str) -> bool:
    n = n.strip(".,")
    for form in {n, n.replace(",", "")}:
        if re.search(rf"(?<![\d.,]){re.escape(form)}(?![\d]|[.,]\d)", src):
            return True
    if n.isdigit() and int(n) in WORDS and re.search(rf"\b{WORDS[int(n)]}\b", src, re.I):
        return True
    # "1991-93" style spans: the short year is covered by the full one.
    return False


def check(a: dict) -> list[str]:
    src = source_text(a.get("source") or a["name"])
    if src is None:
        return ["no source extract"]
    problems = []
    for field in ("born", "retired"):
        v = a.get(field)
        if v and str(v) not in src:
            problems.append(f"{field} {v}")
    claims = list(a["facts"]) + list(a.get("teams", []))
    for claim in claims:
        for n in numbers(claim):
            if len(n) == 2 and re.search(rf"\d{{4}}[-–]{n}\b", claim):
                continue  # "1991-93": the 2-digit end year
            if not found(n, src):
                problems.append(f"'{n}' in: {claim}")
    return problems


def main() -> None:
    data = json.loads(DOSSIERS.read_text())
    bad = 0
    for a in data["athletes"]:
        probs = check(a)
        a["verified"] = not probs
        if probs:
            bad += 1
            print(f"✗ {a['name']}")
            for p in probs:
                print(f"    {p}")
    print(f"{len(data['athletes']) - bad}/{len(data['athletes'])} dossiers check out against their sources")
    if "--write" in sys.argv:
        DOSSIERS.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    main()
