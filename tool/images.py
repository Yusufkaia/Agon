#!/usr/bin/env python3
"""Agon image pipeline (docs/image-plan.md, docs/experience-plan.md D4).

Commands
  search "<query>" [--limit N]      List Wikimedia Commons candidates with license info.
  fetch "<File:Title.jpg>" --id ID  Download a ~2000px source if the license is whitelisted
                                    and record attribution in tool/images/sources.json.
  auto [--story ch1-s1] [--dry]   Fully automatic: for every photo in wanted.json pick the best
                                    license-checked Commons candidate, download it, build the
                                    variants and attach it to the story (writes review.md).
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
BUDGET = {480: 60_000, 828: 130_000, 1290: 220_000}  # bytes per variant (test limit: 250 KB)
PREVIEW_WIDTH = 20

# docs/image-plan.md § 1 — anything else is rejected automatically.
ALLOWED = {
    "public domain", "cc0", "pd-usgov",
    "cc by 2.0", "cc by 2.5", "cc by 3.0", "cc by 4.0",
    "cc by-sa 2.0", "cc by-sa 2.5", "cc by-sa 3.0", "cc by-sa 4.0",
}


def _download(url: str) -> bytes:
    # curl honours the system proxy setup more reliably than urllib here.
    # Wikimedia rate-limits and drops connections now and then: retry with backoff.
    import time
    last: Exception | None = None
    for attempt in range(5):
        try:
            out = subprocess.run(
                ["curl", "-sfL", "--max-time", "60", "-A", UA, url],
                check=True, capture_output=True,
            )
            return out.stdout
        except subprocess.CalledProcessError as e:
            last = e
            time.sleep(2 ** attempt)
    raise RuntimeError(f"download failed after retries: {url[:120]}") from last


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


REJECTED_JSON = Path(__file__).resolve().parent / "images" / "rejected.json"


def _rejected() -> set[str]:
    """Files a human marked wrong (wrong person, statue, namesake venue…): never pick again."""
    return set(json.loads(REJECTED_JSON.read_text())) if REJECTED_JSON.exists() else set()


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
            resized = img.resize((target, h), Image.LANCZOS)
            # Size budget per width: start at WEBP_QUALITY, step down until it fits
            # (busy crowd/track shots and tall portraits otherwise reach ~500 KB).
            budget = BUDGET.get(w, 240_000)
            q = WEBP_QUALITY
            while True:
                resized.save(path, "WEBP", quality=q, method=6)
                if path.stat().st_size <= budget:
                    break
                if q > 60:
                    q -= 5
                else:  # quality floor reached: shrink by 10 % instead of blurring further
                    target = round(target * 0.9)
                    h = round(img.height * target / img.width)
                    resized = img.resize((target, h), Image.LANCZOS)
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
REVIEW_MD = ROOT / "tool" / "images" / "review.md"
CHAPTERS_JSON = ROOT / "assets" / "content" / "chapters.json"

BAD_WORDS = ("via", "vista", "aerial", "skysat", "street", "road", "villino", "logo", "signature", "stamp", "caricature", "statue", "mural", "jersey", "shirt",
             "card", "flag", "map", "plan", "poster", "ticket", "coin", "banknote", "autograph",
             "drawing", "painting", "cartoon", "lego", "figure", "doll", "grave", "tomb",
             "graffiti", "socks", "museum", "musee", "museo", "torcedores", "fans", "supporters", "car", "helmet",
             "wax", "tussauds", "sculpture", "bust", "plaque", "estatua", "szobra", "placa", "huellas",
             "bridge", "advertisement", "suit", "concert", "tour", "accident", "crash", "red carpet")
STOP = {"the", "of", "de", "la", "stadium", "stadyumu", "arena", "circuit", "park", "center", "centre",
        "court", "2008", "2016", "2019", "2023", "2024", "2021", "1950", "pole", "coach", "mercedes",
        "ferrari", "liverpool", "bulls", "cavaliers", "wimbledon", "real", "madrid", "atletico",
        "arsenal", "barcelona", "united", "manchester", "scoreboard", "volleyball", "women", "s",
        "national", "team", "turkey", "rio", "dream"}


def _fold(t: str) -> str:
    import unicodedata
    t = t.lower().replace("ı", "i")
    return "".join(c for c in unicodedata.normalize("NFKD", t) if not unicodedata.combining(c))


def _tokens(q: str) -> list[str]:
    return [t for t in re.split(r"[^a-z0-9]+", _fold(q)) if t and t not in STOP and not t.isdigit()]


def _name_tokens(w: dict) -> list[str]:
    """Tokens of the person's name (the query minus club/sport words), for athletes."""
    return [t for t in _tokens(w["query"]) if t not in ("fc", "nba", "f1", "olympics", "atletico")] or _tokens(w["query"])


def _same_subject(article: str, query: str) -> bool:
    """Wikipedia article is about exactly this subject: "Michael Jordan" ≠ "Michael B. Jordan",
    "Diego Maradona" ≠ "Stadio Diego Armando Maradona"."""
    a = _fold(re.sub(r"\s*\(.*?\)", "", article))
    a_words = [x for x in re.split(r"[^a-z0-9]+", a) if x]
    q_words = [x for x in re.split(r"[^a-z0-9]+", _fold(query)) if x]
    return a_words == q_words or a_words == [x for x in q_words if x not in STOP]


def _score(w: dict, title: str, meta: dict) -> float:
    """Higher is better; negative = reject."""
    name = _fold(title.removeprefix("File:"))
    if any(b in re.split(r"[^a-z0-9]+", name) for b in BAD_WORDS):
        return -1
    if not _allowed(meta["license"]) or not meta["author"]:
        return -1
    width, height = meta.get("width") or 0, meta.get("height") or 0
    if width < 1000 or meta.get("mime") not in ("image/jpeg",):
        return -1
    toks = _tokens(w["query"])
    # whole-word match only: "regla" must not match "Reglas generales…", "spectrum" not "ZXSpectrum"
    words = set(re.split(r"[^a-z0-9]+", name))
    hit = sum(1 for t in toks if t in words)
    need = 1 if len(toks) <= 1 else min(2, len(toks))
    if w["kind"] == "athlete":
        need = len(_name_tokens(w))  # every part of the person's name must be in the file name
    if hit < need:
        return -1
    score = hit * 10 + min(width, 4000) / 400
    if w["kind"] == "athlete":
        # portraits / action shots: prefer portrait-ish or square crops
        if height >= width * 0.9:
            score += 3
        if any(k in name for k in ("cropped", "portrait", "headshot")):
            score += 2
    else:
        if width > height:
            score += 3
    if "cc by" in meta["license"].lower():
        score += 0.5
    return score


WIKI_API = "https://en.wikipedia.org/w/api.php"


def _wiki_get(params: dict) -> dict:
    url = WIKI_API + "?" + urllib.parse.urlencode({**params, "format": "json"})
    return json.loads(_download(url))


def _article_images(article: str, w: dict) -> list[tuple[float, str, dict]]:
    """Licensed photos shown in a specific Wikipedia article (lead image first, then gallery)."""
    import time
    out: list[tuple[float, str, dict]] = []
    time.sleep(0.3)
    pages = _wiki_get({"action": "query", "prop": "pageimages|images", "piprop": "name", "imlimit": 60,
                       "titles": article, "redirects": 1}).get("query", {}).get("pages", {})
    names: list[str] = []
    for p in pages.values():
        if p.get("pageimage"):
            names.append("File:" + p["pageimage"])
        names += [i["title"] for i in p.get("images", [])]
    seen = set()
    for n in names:
        if n in seen or not n.lower().endswith((".jpg", ".jpeg")):
            continue
        seen.add(n)
        low = _fold(n)
        if any(b in re.split(r"[^a-z0-9]+", low) for b in BAD_WORDS) or "commons-logo" in low:
            continue
        time.sleep(0.25)
        data = _get({"action": "query", "titles": n, "prop": "imageinfo", "iiprop": "extmetadata|size|mime"})
        for page in data.get("query", {}).get("pages", {}).values():
            if "imageinfo" not in page:
                continue
            meta = _meta(page["imageinfo"][0])
            meta["mime"] = page["imageinfo"][0].get("mime")
            if _allowed(meta["license"]) and meta["author"] and (meta["width"] or 0) >= 1000 and meta["mime"] == "image/jpeg":
                lead = 100.0 if n == names[0] else 50.0
                out.append((lead + min(meta["width"], 4000) / 1000, page["title"], meta))
        if len(out) >= 4:
            break
    rej = _rejected()
    out = [o for o in out if o[1] not in rej]
    out.sort(key=lambda x: -x[0])
    return out


def _lead_candidate(w: dict) -> tuple[float, str, dict] | None:
    """The main photo of the Wikipedia article about the subject: guaranteed to show the
    right person/venue. Only used when it lives on Commons under an allowed license."""
    import time
    if w.get("article"):  # explicit article: no guessing
        imgs = _article_images(w["article"], w)
        return imgs[0] if imgs else None
    time.sleep(0.4)
    hits = _wiki_get({"action": "query", "list": "search", "srsearch": w["query"], "srlimit": 3}) \
        .get("query", {}).get("search", [])
    for h in hits:
        title = h["title"]
        if not _same_subject(title, w["query"]):
            continue  # a different article that merely shares words → never trust its photo
        time.sleep(0.3)
        pages = _wiki_get({"action": "query", "prop": "pageimages", "piprop": "name",
                           "titles": title, "redirects": 1}).get("query", {}).get("pages", {})
        for p in pages.values():
            img = p.get("pageimage")
            if not img:
                continue
            time.sleep(0.3)
            data = _get({"action": "query", "titles": "File:" + img, "prop": "imageinfo",
                         "iiprop": "extmetadata|size|mime"})
            for page in data.get("query", {}).get("pages", {}).values():
                if "imageinfo" not in page:
                    continue  # non-free file hosted on en.wikipedia, not on Commons
                meta = _meta(page["imageinfo"][0])
                meta["mime"] = page["imageinfo"][0].get("mime")
                if (_allowed(meta["license"]) and meta["author"] and (meta["width"] or 0) >= 800
                        and meta["mime"] == "image/jpeg"):
                    if page["title"] not in _rejected():
                        return (100.0, page["title"], meta)
    return None


def _candidates(w: dict) -> list[tuple[float, str, dict]]:
    import time
    time.sleep(0.4)
    data = _get({
        "action": "query", "generator": "search", "gsrnamespace": 6, "gsrlimit": 30,
        "gsrsearch": w["query"], "prop": "imageinfo", "iiprop": "extmetadata|size|mime",
    })
    out = []
    for page in data.get("query", {}).get("pages", {}).values():
        meta = _meta(page["imageinfo"][0])
        meta["mime"] = page["imageinfo"][0].get("mime")
        sc = _score(w, page["title"], meta)
        if sc >= 0 and page["title"] not in _rejected():
            out.append((sc, page["title"], meta))
    out.sort(key=lambda x: -x[0])
    return out


def cmd_auto(story: str | None, dry: bool) -> None:
    wanted = json.loads(WANTED_JSON.read_text())
    have = {s["id"] for s in _load_sources()}
    picked: dict[str, tuple[str, dict]] = {}
    report = ["# Fotoğraf seçimleri (otomatik)", "",
              "Her satırı kontrol et: yanlış kişi/mekan varsa `assets_src/images/<id>.jpg` ve "
              "`tool/images/sources.json` kaydını silip `tool/images.py build` çalıştır; id'yi "
              "`wanted.json`'da başka bir sorguyla değiştir.", "",
              "| Hikaye | Tür | id | Seçilen dosya | Lisans | Yazar |", "|---|---|---|---|---|---|"]
    missing = []
    for w in wanted:
        if story and w["story"] not in story.split(","):
            continue
        if w["id"] in have:
            continue
        if w["id"] in picked:
            continue
        try:
            lead = _lead_candidate(w)
            cands = [lead] if lead else _candidates(w)
        except RuntimeError as e:
            print(f"  ! {w['story']} {w['id']}: {e}")
            missing.append(w)
            continue
        if not cands:
            missing.append(w)
            print(f"  ✗ {w['story']} {w['id']}: no licensed candidate for '{w['query']}'")
            continue
        score, title, meta = cands[0]
        picked[w["id"]] = (title, meta)
        print(f"  ✓ {w['story']} {w['id']} ← {title} [{meta['license']}] score {score:.1f}")
        how = "makale ana foto" if score >= 100 else "arama"
        report.append(f"| {w['story']} | {w['kind']} | {w['id']} | {title.removeprefix('File:')} ({how}) | "
                      f"{meta['license']} | {meta['author'][:40]} |")
        if not dry:
            cmd_fetch(title, w["id"], False)
    if missing:
        report += ["", "## Bulunamayanlar (elle ara: `python3 tool/images.py search \"…\"`)", ""]
        report += [f"- {m['story']} · {m['id']} · sorgu: {m['query']}" for m in missing]
    if dry:
        print("\n(dry run — nothing downloaded)")
        return
    # attach to stories in priority order: athlete (cover) → moment → venue → landscape
    chapters = json.loads(CHAPTERS_JSON.read_text())
    stages = {st["id"]: st for c in chapters for st in c["stages"]}
    have_now = {s["id"] for s in _load_sources()}
    for kind_order in (("athlete",), ("moment",), ("venue",), ("landscape",)):
        for w in wanted:
            if w["kind"] in kind_order and w["id"] in have_now and w["story"] in stages:
                ids = stages[w["story"]].setdefault("image_ids", [])
                if w["id"] not in ids:
                    ids.append(w["id"])
    CHAPTERS_JSON.write_text(json.dumps(chapters, ensure_ascii=False, indent=2) + "\n")
    cmd_build()
    cmd_review()
    print(f"\nreview → {REVIEW_MD.relative_to(ROOT)}")


def cmd_review() -> None:
    """Full review table of every attached photo + what is still missing (offline)."""
    wanted = json.loads(WANTED_JSON.read_text())
    by = {s["id"]: s for s in _load_sources()}
    rows = ["# Fotoğraf seçimleri", "",
            "Kontrol: yanlış kişi/mekân görürsen satırı bildir (ya da dosya adını `tool/images/rejected.json`'a ekle).", "",
            "| Hikaye | Tür | id | Dosya | Lisans | Yazar |", "|---|---|---|---|---|---|"]
    missing = []
    for w in wanted:
        s = by.get(w["id"])
        if not s:
            missing.append(w)
            continue
        rows.append(f"| {w['story']} | {w['kind']} | {w['id']} | [{s['title'].removeprefix('File:')}]({s['source_url']}) | "
                    f"{s['license']} | {(s.get('author') or '')[:40]} |")
    rows += ["", f"## Bulunamayanlar ({len(missing)})", ""]
    rows += [f"- {m['story']} · {m['kind']} · {m['query']}" for m in missing]
    REVIEW_MD.write_text("\n".join(rows) + "\n")
    print(f"review → {REVIEW_MD.relative_to(ROOT)} ({len(wanted) - len(missing)} attached, {len(missing)} missing)")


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
    au = sub.add_parser("auto"); au.add_argument("--story"); au.add_argument("--dry", action="store_true")
    sub.add_parser("build")
    sub.add_parser("review")
    a = ap.parse_args()
    if a.cmd == "review":
        cmd_review()
    elif a.cmd == "search":
        cmd_search(a.query, a.limit)
    elif a.cmd == "auto":
        cmd_auto(a.story, a.dry)
    elif a.cmd == "wanted":
        cmd_wanted(a.story)
    elif a.cmd == "fetch":
        cmd_fetch(a.title, a.id, a.modified)
    else:
        cmd_build()


if __name__ == "__main__":
    main()
