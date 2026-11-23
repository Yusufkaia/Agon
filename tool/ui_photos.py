#!/usr/bin/env python3
"""Photos for app chrome (not stories): sport tiles, AI Analiz moves, quiz packs, the
Mystery Athlete card. Choosing is done by eye, never automatically:

  python3 tool/ui_photos.py sheets [id ...]   # Commons search → numbered contact sheets
                                              #   tool/cache/ui/<id>.jpg (licence-filtered)
  python3 tool/ui_photos.py pick id=N ...     # download candidate N for id (images.py fetch);
                                              #   id=otherId:N takes a candidate from another sheet
  python3 tool/images.py build                # WebP variants + manifest

Needs normal internet (run in the user's terminal). Licences: docs/image-plan.md § 1.
"""
from __future__ import annotations

import io
import json
import sys
import time
import urllib.parse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import images as I  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "tool" / "cache" / "ui"
CANDS = OUT / "candidates.json"

QUERIES: dict[str, list[str]] = {
    # Sport tiles (AI Analiz, Trivia categories)
    "sport-football": ["footballer dribbling ball match", "soccer player shooting ball match", "Premier League match action", "football tackle ball match"],
    "sport-basketball": ["basketball game action arena", "basketball dunk game"],
    "sport-tennis": ["Wimbledon Championships forehand", "Roland Garros match forehand", "US Open tennis match action"],
    "sport-volleyball": ["volleyball spike", "volleyball attack block net", "volleyball match Olympics", "women's volleyball match"],
    "sport-formula1": ["Formula One car race track", "Formula 1 race cars"],
    # AI Analiz moves
    "move-free-kick": ["free kick football wall", "free kick taken football"],
    "move-penalty": ["penalty kick goalkeeper football", "penalty shootout football"],
    "move-long-shot": ["football player shooting ball", "footballer shot on goal"],
    "move-header": ["football header heading ball", "heading the ball football"],
    "move-cross": ["football winger ball touchline", "footballer kicking ball wing", "crossing association football"],
    "move-free-throw": ["basketball free throw", "free throw shooting basketball"],
    "move-jump-shot": ["basketball jump shot", "jumpshot basketball"],
    "move-layup": ["basketball layup", "lay-up basketball"],
    "move-rebound": ["basketball players jumping for rebound", "basketball rebound under the basket", "college basketball rebound"],
    "move-tennis-serve": ["tennis serve", "tennis player serving"],
    "move-forehand": ["tennis forehand", "forehand tennis player"],
    "move-backhand": ["tennis backhand", "two-handed backhand tennis"],
    "move-volley-serve": ["volleyball serve", "volleyball jump serve"],
    "move-spike": ["volleyball spike attack", "volleyball attack hitter"],
    "move-dig": ["volleyball dig", "volleyball reception pass bump"],
    "move-set": ["volleyball setter setting ball", "volleyball overhead pass", "setter volleyball match"],
    # Trivia packs
    "pack-ucl-nights": ["UEFA Champions League final stadium", "Champions League match night stadium"],
    "pack-f1-classics": ["Formula One 1980s historic race car", "classic Formula One car"],
    "pack-pl-giants": ["Premier League match stadium", "Old Trafford match"],
    "pack-nba-legends": ["NBA game basketball arena crowd", "NBA basketball game"],
    "pack-laliga-history": ["La Liga match Santiago Bernabeu", "La Liga football match"],
    "pack-grand-slam": ["Roland Garros court Philippe Chatrier", "US Open tennis Arthur Ashe stadium"],
    "pack-file-sultans": ["Turkey women's national volleyball team", "Türkiye kadın voleybol"],
    "pack-world-cup": ["FIFA World Cup trophy", "World Cup final stadium"],
    "pack-turkish-glory": ["Turkey national football team", "Turkish football fans flags stadium", "Turkey Euro 2008"],
    "pack-nba-finals": ["NBA Finals game", "NBA Finals arena"],
    # Mystery Athlete: a reporter interviewing a player; heads cropped out in the app
    "mystery-interview": ["football player interview microphone", "mixed zone interview footballer"],
}

PER_ID = 12
THUMB = 320


def _search(query: str) -> list[dict]:
    data = I._get({
        "action": "query", "generator": "search", "gsrnamespace": 6, "gsrlimit": 25,
        "gsrsearch": query, "prop": "imageinfo",
        "iiprop": "url|extmetadata|size|mime", "iiurlwidth": THUMB,
    })
    out = []
    rejected = I._rejected()
    for page in data.get("query", {}).get("pages", {}).values():
        info = (page.get("imageinfo") or [{}])[0]
        meta = I._meta(info)
        if page["title"] in rejected or info.get("mime") != "image/jpeg":
            continue
        if not I._allowed(meta["license"]) or not meta["author"] or (meta["width"] or 0) < 1200:
            continue
        out.append({"title": page["title"], "thumb": info.get("thumburl"), "license": meta["license"],
                    "author": meta["author"][:40], "w": meta["width"], "h": meta["height"],
                    "index": page.get("index", 99)})
    out.sort(key=lambda c: c["index"])
    return out


def cmd_sheets(ids: list[str]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    cands = json.loads(CANDS.read_text()) if CANDS.exists() else {}
    font = ImageFont.load_default(size=28) if hasattr(ImageFont, "load_default") else None
    for pid in ids or list(QUERIES):
        seen, picked = set(), []
        for q in QUERIES[pid]:
            try:
                for c in _search(q):
                    if c["title"] not in seen and len(picked) < PER_ID:
                        seen.add(c["title"])
                        picked.append(c)
            except RuntimeError as e:
                print(f"  ! {pid}: {e}")
            time.sleep(0.4)
        cands[pid] = picked
        cols, cell_w, cell_h = 3, THUMB, 240
        sheet = Image.new("RGB", (cols * cell_w, ((len(picked) + cols - 1) // cols or 1) * (cell_h + 34)), "white")
        draw = ImageDraw.Draw(sheet)
        for i, c in enumerate(picked):
            try:
                img = Image.open(io.BytesIO(I._download(c["thumb"]))).convert("RGB")
                img.thumbnail((cell_w, cell_h))
            except Exception:  # noqa: BLE001
                continue
            x, y = (i % cols) * cell_w, (i // cols) * (cell_h + 34)
            sheet.paste(img, (x, y + 34))
            draw.text((x + 6, y + 2), f"{i}  {c['w']}x{c['h']}", fill="black", font=font)
            time.sleep(0.2)
        sheet.save(OUT / f"{pid}.jpg", quality=80)
        print(f"  {pid}: {len(picked)} candidates → tool/cache/ui/{pid}.jpg")
        CANDS.write_text(json.dumps(cands, ensure_ascii=False, indent=1))


# Source crops (left, top, right, bottom as fractions) applied after download.
# mystery-interview: keep the microphone, hands and bodies, cut both faces (no likeness).
CROPS: dict[str, tuple[float, float, float, float]] = {
    "mystery-interview": (0.0, 0.38, 1.0, 1.0),
}


def apply_crops() -> None:
    sources = I._load_sources()
    for pid, (l, t, r, b) in CROPS.items():
        f = I.SRC_DIR / f"{pid}.jpg"
        entry = next((s for s in sources if s["id"] == pid), None)
        # Only a freshly downloaded original (modified=False) is cropped — never twice.
        if not f.exists() or entry is None or entry.get("modified"):
            continue
        img = Image.open(f)
        w, h = img.size
        box = (round(w * l), round(h * t), round(w * r), round(h * b))
        if (box[2] - box[0], box[3] - box[1]) != (w, h):
            img.crop(box).save(f, quality=94)
            print(f"  cropped {pid} → {box[2] - box[0]}x{box[3] - box[1]}")
        for s in sources:
            if s["id"] == pid:
                s["modified"] = True
    I.SOURCES_JSON.write_text(json.dumps(sources, ensure_ascii=False, indent=2) + "\n")


def cmd_pick(args: list[str]) -> None:
    cands = json.loads(CANDS.read_text())
    for a in args:
        pid, n = a.split("=")
        src = pid
        if ":" in n:  # id=otherSheet:N — take a candidate found under another id
            src, n = n.split(":")
        c = cands[src][int(n)]
        print(f"  {pid} ← {c['title']} [{c['license']}]")
        I.cmd_fetch(c["title"], pid, False)
        time.sleep(0.4)
    apply_crops()


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in ("sheets", "pick", "crop"):
        print(__doc__)
        sys.exit(1)
    if sys.argv[1] == "crop":
        apply_crops()
    else:
        (cmd_sheets if sys.argv[1] == "sheets" else cmd_pick)(sys.argv[2:])
