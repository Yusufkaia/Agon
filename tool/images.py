#!/usr/bin/env python3
"""Agon image pipeline (docs/image-plan.md, docs/experience-plan.md D4).

Commands
  search "<query>" [--limit N]      List Wikimedia Commons candidates with license info.
  fetch "<File:Title.jpg>" --id ID  Download a ~2000px source if the license is whitelisted
                                    and record attribution in tool/images/sources.json.
  wanted [--story ch1-s1]           For each photo in tool/images/wanted.json (athletes,
                                    venues, moments per story) list licensed candidates.
  build                             Produce responsive WebP variants (480/828/1290 px),
                                    a tiny blur preview, and assets/content/images.json.

Sources (large) live in assets_src/images/ and are NOT bundled with the app.
Only the variants in assets/images/<id>/ ship.
"""
from __future__ import annotations

import argparse
import base64
import html
import io
import json
import re
import subprocess
import sys
import urllib.parse
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT / "assets_src" / "images"
OUT_DIR = ROOT / "assets" / "images" / "photos"  # flat: Flutter asset dirs are not recursive
SOURCES_JSON = ROOT / "tool" / "images" / "sources.json"
MANIFEST = ROOT / "assets" / "content" / "images.json"

API = "https://commons.wikimedia.org/w/api.php"
UA = "AgonImagePipeline/1.0 (https://commons.wikimedia.org/wiki/Commons:API)"

WIDTHS = [480, 828, 1290]
WEBP_QUALITY = 80
PREVIEW_WIDTH = 20

# docs/image-plan.md § 1 — anything else is rejected automatically.
ALLOWED = {
    "public domain", "cc0", "pd-usgov",
    "cc by 2.0", "cc by 2.5", "cc by 3.0", "cc by 4.0",
    "cc by-sa 2.0", "cc by-sa 2.5", "cc by-sa 3.0", "cc by-sa 4.0",
}


def _download(url: str) -> bytes:
    # curl honours the system proxy setup more reliably than urllib here.
    out = subprocess.run(
        ["curl", "-sfL", "--max-time", "60", "-A", UA, url],
        check=True, capture_output=True,
    )
    return out.stdout


def _get(params: dict) -> dict:
    url = API + "?" + urllib.parse.urlencode({**params, "format": "json"})
    return json.loads(_download(url))


def _strip(value: str) -> str:
    return html.unescape(re.sub(r"<[^>]+>", "", value or "")).strip()


def _meta(info: dict) -> dict:
    m = info.get("extmetadata", {})
    g = lambda k: _strip(m.get(k, {}).get("value", ""))
    return {
        "license": g("LicenseShortName"),
        "license_url": g("LicenseUrl"),
        "author": g("Artist") or g("Credit"),
        "description": g("ImageDescription")[:200],
        "width": info.get("width"),
        "height": info.get("height"),
    }


def _allowed(lic: str) -> bool:
    return lic.lower().strip() in ALLOWED


def cmd_search(query: str, limit: int) -> None:
    data = _get({
        "action": "query", "generator": "search", "gsrnamespace": 6,
        "gsrlimit": limit, "gsrsearch": query,
        "prop": "imageinfo", "iiprop": "extmetadata|size",
    })
    for page in data.get("query", {}).get("pages", {}).values():
        meta = _meta(page["imageinfo"][0])
        ok = "OK " if _allowed(meta["license"]) else "-- "
        print(f"{ok}{page['title']}  [{meta['license']}]  {meta['width']}x{meta['height']}  by {meta['author'][:40]}")


def _load_sources() -> list[dict]:
    if SOURCES_JSON.exists():
        return json.loads(SOURCES_JSON.read_text())
    return []


def cmd_fetch(title: str, image_id: str, modified: bool) -> None:
    if not title.startswith("File:"):
        title = "File:" + title
    data = _get({
        "action": "query", "titles": title, "prop": "imageinfo",
        "iiprop": "url|extmetadata|size", "iiurlwidth": 2000,
    })
    page = next(iter(data["query"]["pages"].values()))
    if "imageinfo" not in page:
        sys.exit(f"not found: {title}")
    info = page["imageinfo"][0]
    meta = _meta(info)
    if not _allowed(meta["license"]):
        sys.exit(f"REJECTED license '{meta['license']}' for {title}")
    if not meta["author"]:
        sys.exit(f"REJECTED: no author for {title}")
    url = info.get("thumburl") or info["url"]
    raw = _download(url)
    SRC_DIR.mkdir(parents=True, exist_ok=True)
    img = Image.open(io.BytesIO(raw))
    img = ImageOps.exif_transpose(img).convert("RGB")
    dest = SRC_DIR / f"{image_id}.jpg"
    img.save(dest, quality=94)

    sources = [s for s in _load_sources() if s["id"] != image_id]
    sources.append({
        "id": image_id,
        "title": page["title"].removeprefix("File:"),
        "author": meta["author"],
        "license": meta["license"],
        "license_url": meta["license_url"],
        "source_url": "https://commons.wikimedia.org/wiki/" + urllib.parse.quote(page["title"].replace(" ", "_")),
        "modified": modified,
    })
    SOURCES_JSON.parent.mkdir(parents=True, exist_ok=True)
    SOURCES_JSON.write_text(json.dumps(sorted(sources, key=lambda s: s["id"]), ensure_ascii=False, indent=2) + "\n")
    print(f"saved {dest.relative_to(ROOT)} ({img.width}x{img.height}) [{meta['license']}]")


def cmd_build() -> None:
    sources = _load_sources()
    manifest = []
    total = 0
    for s in sources:
        src = SRC_DIR / f"{s['id']}.jpg"
        if not src.exists():
            sys.exit(f"missing source for {s['id']}: {src}")
        if not _allowed(s["license"]):
            sys.exit(f"license not allowed for {s['id']}")
        img = Image.open(src).convert("RGB")
        OUT_DIR.mkdir(parents=True, exist_ok=True)
        variants = {}
        for w in WIDTHS:
            if w > img.width and variants:
                break
            target = min(w, img.width)
            h = round(img.height * target / img.width)
            path = OUT_DIR / f"{s['id']}_w{w}.webp"
            img.resize((target, h), Image.LANCZOS).save(path, "WEBP", quality=WEBP_QUALITY, method=6)
            variants[str(target)] = str(path.relative_to(ROOT))
            total += path.stat().st_size
        ph = round(img.height * PREVIEW_WIDTH / img.width)
        buf = io.BytesIO()
        img.resize((PREVIEW_WIDTH, max(1, ph)), Image.BILINEAR).save(buf, "WEBP", quality=50)
        manifest.append({
            **s,
            "width": img.width,
            "height": img.height,
            "variants": variants,
            "preview": base64.b64encode(buf.getvalue()).decode(),
        })
    MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=1) + "\n")
    print(f"{len(manifest)} images, {total / 1024:.0f} KB of variants → {MANIFEST.relative_to(ROOT)}")


WANTED_JSON = ROOT / "tool" / "images" / "wanted.json"


def cmd_wanted(story: str | None) -> None:
    have = {s["id"] for s in _load_sources()}
    for w in json.loads(WANTED_JSON.read_text()):
        if story and w["story"] != story:
            continue
        mark = "✓ have" if w["id"] in have else "… need"
        print(f"\n[{w['story']}] {w['kind']}: {w['id']}  {mark}")
        if w["id"] in have:
            continue
        cmd_search(w["query"], 6)
        print(f"  → python3 tool/images.py fetch \"File:…\" --id {w['id']}")


def main() -> None:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("search"); s.add_argument("query"); s.add_argument("--limit", type=int, default=12)
    f = sub.add_parser("fetch"); f.add_argument("title"); f.add_argument("--id", required=True)
    f.add_argument("--modified", action="store_true")
    wa = sub.add_parser("wanted"); wa.add_argument("--story")
    sub.add_parser("build")
    a = ap.parse_args()
    if a.cmd == "search":
        cmd_search(a.query, a.limit)
    elif a.cmd == "wanted":
        cmd_wanted(a.story)
    elif a.cmd == "fetch":
        cmd_fetch(a.title, a.id, a.modified)
    else:
        cmd_build()


if __name__ == "__main__":
    main()
