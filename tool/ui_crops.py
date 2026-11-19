#!/usr/bin/env python3
"""Preview how chrome photos are cropped in their cards (BoxFit.cover + alignment),
so heads/subjects can be checked by eye without running the app:

  python3 tool/ui_crops.py   → tool/cache/ui/crops.jpg
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets_src" / "images"
OUT = ROOT / "tool" / "cache" / "ui" / "crops.jpg"

# Card aspect ratios (width / height) as laid out on a 393-pt-wide iPhone.
SPORT_TILE, MOVE_TILE, BANNER, HERO, QUIZ, MYSTERY = 0.92, 0.82, 1.9, 2.1, 1.08, 1.96


def crop(img: Image.Image, aspect: float, ax: float = 0, ay: float = 0) -> Image.Image:
    """BoxFit.cover with Flutter Alignment(ax, ay)."""
    w, h = img.size
    if w / h > aspect:
        nw = round(h * aspect)
        x = round((w - nw) * (ax + 1) / 2)
        return img.crop((x, 0, x + nw, h))
    nh = round(w / aspect)
    y = round((h - nh) * (ay + 1) / 2)
    return img.crop((0, y, w, y + nh))


def items() -> list[tuple[str, str, float, float, float]]:
    out = []
    for s in ("football", "basketball", "tennis", "volleyball", "formula1"):
        out.append((f"sport-{s}", f"sport-{s}", SPORT_TILE, 0, 0))
    for sk in json.loads((ROOT / "assets/content/analysis_skills.json").read_text()):
        fx, fy = sk.get("image_focus", [0, 0])
        out.append((sk["id"], sk["image"], MOVE_TILE, fx, fy))
    q = json.loads((ROOT / "assets/content/quizzes.json").read_text())
    for p in q["heroes"]:
        out.append((p["id"], p["image"], HERO, *p.get("image_focus", [0, 0])))
    for p in q["for_you"]:
        out.append((p["id"], p["image"], QUIZ, *p.get("image_focus", [0, 0])))
    out.append(("mystery", "mystery-interview", MYSTERY, -0.4, 0))
    return out


def main() -> None:
    cells = []
    for label, img_id, aspect, ax, ay in items():
        f = SRC / f"{img_id}.jpg"
        if not f.exists():
            continue
        c = crop(Image.open(f).convert("RGB"), aspect, ax, ay)
        c.thumbnail((300, 200))
        cells.append((label, c))
    cols, cw, ch = 4, 310, 236
    sheet = Image.new("RGB", (cols * cw, ((len(cells) + cols - 1) // cols) * ch), "white")
    d = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=20)
    for i, (label, c) in enumerate(cells):
        x, y = (i % cols) * cw, (i // cols) * ch
        d.text((x + 4, y + 2), label, fill="black", font=font)
        sheet.paste(c, (x + 4, y + 28))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT, quality=82)
    print(f"{len(cells)} crops → {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
