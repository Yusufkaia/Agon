#!/usr/bin/env python3
"""Wikipedia helper for content verification (needs normal internet access).

  check     Open-check every source URL used in assets/content/*.json and
            content_src/guess/cases.json (missing pages, redirects) → tool/cache/wiki_check.txt
  extract   Save plain-text article extracts to tool/cache/wiki/<title>.txt so facts in
            stories/questions can be compared against the source:
              python3 tool/wiki.py extract "1998_NBA_Finals" "Giba"
            With no titles: every title referenced by a *published* story or question.
  raw       Same, but raw wikitext (.wiki) — keeps result tables and scores.
  Titles may also come from a file: @path (one title per line).

tool/cache/ is git-ignored.
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
import time
import urllib.parse
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / "tool" / "cache"
API = "https://en.wikipedia.org/w/api.php"
UA = "AgonContentCheck/1.0 (content verification; contact via repository)"


def _get(params: dict) -> dict:
    url = API + "?" + urllib.parse.urlencode({**params, "format": "json", "redirects": 1})
    # The connection is dropped now and then: retry with backoff.
    for attempt in range(5):
        try:
            out = subprocess.run(["curl", "-sfL", "--max-time", "40", "-A", UA, url],
                                 capture_output=True, check=True)
            return json.loads(out.stdout)
        except subprocess.CalledProcessError:
            time.sleep(2 ** attempt)
    raise RuntimeError(f"request failed after retries: {url[:100]}")


def _title(url: str) -> str:
    return urllib.parse.unquote(url.split("/wiki/", 1)[1]).replace("_", " ")


def _all_sources() -> dict[str, list[str]]:
    """url → where it is used."""
    used: dict[str, list[str]] = {}

    def add(u: str, where: str) -> None:
        if u.startswith("https://en.wikipedia.org/wiki/"):
            used.setdefault(u, []).append(where)

    for q in json.loads((ROOT / "assets/content/questions.json").read_text()):
        add(q.get("source") or "", f"question {q['id']}")
    for c in json.loads((ROOT / "assets/content/chapters.json").read_text()):
        for st in c["stages"]:
            for u in st.get("sources", []):
                add(u, f"story {st['id']}")
    cases = ROOT / "content_src/guess/cases.json"
    if cases.exists():
        for c in json.loads(cases.read_text()):
            for u in c.get("sources", []):
                add(u, f"guess {c['id']}")
    return used


def cmd_check() -> None:
    used = _all_sources()
    titles = sorted({_title(u) for u in used})
    bad, redirected = [], []
    for i in range(0, len(titles), 40):
        batch = titles[i:i + 40]
        data = _get({"action": "query", "titles": "|".join(batch)})
        q = data.get("query", {})
        for r in q.get("redirects", []):
            redirected.append(f"{r['from']} → {r['to']}")
        for p in q.get("pages", {}).values():
            if "missing" in p:
                bad.append(p["title"])
        time.sleep(0.5)
    lines = [f"{len(titles)} distinct Wikipedia pages checked", ""]
    lines += ["MISSING (fix these sources):"] + [f"  {t}" for t in bad] if bad else ["all pages exist"]
    if redirected:
        lines += ["", "redirects (ok, but prefer the target):"] + [f"  {r}" for r in redirected]
    CACHE.mkdir(parents=True, exist_ok=True)
    (CACHE / "wiki_check.txt").write_text("\n".join(lines) + "\n")
    print("\n".join(lines))


def cmd_extract(titles: list[str]) -> None:
    if not titles:
        titles = sorted({_title(u) for u, w in _all_sources().items()
                         if any(x.startswith(("story", "guess")) for x in w)})
    out = CACHE / "wiki"
    out.mkdir(parents=True, exist_ok=True)
    for t in titles:
        t = t.replace("_", " ")
        target = out / (re.sub(r"[^A-Za-z0-9]+", "_", t)[:80] + ".txt")
        if target.exists():
            continue
        try:
            data = _get({"action": "query", "prop": "extracts", "explaintext": 1, "exsectionformat": "plain", "titles": t})
        except RuntimeError:
            print(f"  ! skipped {t} (network) — run again later")
            continue
        for p in data.get("query", {}).get("pages", {}).values():
            text = p.get("extract") or ""
            name = re.sub(r"[^A-Za-z0-9]+", "_", p.get("title", t))[:80]
            (out / f"{name}.txt").write_text(f"# {p.get('title', t)}\n\n{text}\n")
            print(f"  saved {name}.txt ({len(text)} chars)")
        time.sleep(0.5)


def cmd_raw(titles: list[str]) -> None:
    """Raw wikitext (keeps result tables / scores that plain extracts drop)."""
    out = CACHE / "wiki"
    out.mkdir(parents=True, exist_ok=True)
    for t in titles:
        t = t.replace("_", " ")
        target = out / (re.sub(r"[^A-Za-z0-9]+", "_", t)[:80] + ".wiki")
        if target.exists():
            continue
        try:
            data = _get({"action": "query", "prop": "revisions", "rvprop": "content",
                         "rvslots": "main", "titles": t})
        except RuntimeError:
            print(f"  ! skipped {t} (network) — run again later")
            continue
        for p in data.get("query", {}).get("pages", {}).values():
            revs = p.get("revisions") or []
            text = revs[0]["slots"]["main"]["*"] if revs else ""
            name = re.sub(r"[^A-Za-z0-9]+", "_", p.get("title", t))[:80]
            (out / f"{name}.wiki").write_text(text)
            print(f"  saved {name}.wiki ({len(text)} chars)")
        time.sleep(0.5)


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in ("check", "extract", "raw"):
        print(__doc__)
        sys.exit(1)
    args = sys.argv[2:]
    # @file: one title per line (titles with non-ASCII characters / dashes)
    expanded: list[str] = []
    for a in args:
        if a.startswith("@"):
            expanded += [l.strip() for l in Path(a[1:]).read_text().splitlines() if l.strip()]
        else:
            expanded.append(a)
    if sys.argv[1] == "check":
        cmd_check()
    elif sys.argv[1] == "raw":
        cmd_raw(expanded)
    else:
        cmd_extract(expanded)
