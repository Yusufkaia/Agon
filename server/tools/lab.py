"""Prompt lab (A5): runs the real prompt + validation against Vertex AI on local videos,
without the app, quota or Storage. Use it after every prompt change (docs/ai-analysis-plan.md § 6).

  cd server
  AGON_TOKEN=$(gcloud auth print-access-token) PYTHONPATH=. venv/bin/python tools/lab.py \
      --skill football.free_kick --runs 3 path/to/clip.mp4 [more.mp4 ...]

Prints, per run: score, phase scores, confidence, filming issues, rejection, tokens, seconds.
Costs real money (one Gemini call per run, sometimes two on a retry).
"""
from __future__ import annotations

import argparse
import json
import statistics
import subprocess
import sys
import time
from pathlib import Path

from google import genai
from google.genai import types
from google.oauth2.credentials import Credentials

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from agon_analysis import prompt, skills, validate  # noqa: E402

PROJECT = "agon-app-bcc57"


def duration_of(path: Path) -> float:
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
        capture_output=True, text=True, check=True,
    )
    return float(out.stdout.strip())


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("videos", nargs="+", type=Path)
    ap.add_argument("--skill", required=True)
    ap.add_argument("--runs", type=int, default=1)
    ap.add_argument("--model", default="gemini-3.8-flash")
    ap.add_argument("--lang", default="tr")
    ap.add_argument("--fps", type=float, default=5)
    ap.add_argument("--show", action="store_true", help="print the full report of the first run")
    a = ap.parse_args()

    import os
    token = os.environ.get("AGON_TOKEN")
    if not token:
        sys.exit("set AGON_TOKEN=$(gcloud auth print-access-token)")
    client = genai.Client(vertexai=True, project=PROJECT, location="global", credentials=Credentials(token))
    skill = skills.get(a.skill)
    if skill is None:
        sys.exit(f"unknown skill {a.skill}")
    schema = prompt.response_schema(skill)

    for video in a.videos:
        dur = duration_of(video)
        data = video.read_bytes()
        print(f"\n=== {video.name}  {dur:.1f}s  {len(data) / 1e6:.1f} MB  skill={a.skill}  model={a.model}  prompt={prompt.PROMPT_VERSION}")
        scores = []
        for run in range(a.runs):
            problems = None
            for attempt in range(2):
                started = time.monotonic()
                resp = client.models.generate_content(
                    model=a.model,
                    contents=[types.Content(role="user", parts=[
                        types.Part(inline_data=types.Blob(data=data, mime_type="video/mp4"),
                                   video_metadata=types.VideoMetadata(fps=a.fps)),
                        types.Part(text=prompt.user_prompt(skill, a.lang, dur, {}, {}, None, problems)),
                    ])],
                    config=types.GenerateContentConfig(
                        system_instruction=prompt.SYSTEM_INSTRUCTION,
                        response_mime_type="application/json",
                        response_json_schema=schema,
                        temperature=0.2, seed=7, max_output_tokens=4096,
                    ),
                )
                secs = time.monotonic() - started
                u = resp.usage_metadata
                usage = f"in {u.prompt_token_count} out {u.candidates_token_count} think {u.thoughts_token_count}  {secs:.0f}s"
                try:
                    raw = json.loads(resp.text or "")
                    report, problems = validate.check(raw, skill, dur, {}, {})
                except validate.Rejected as r:
                    print(f"  run {run + 1}: REJECTED ({r.reason})  subject={raw.get('subject')!r}  {usage}")
                    report = None
                    break
                except json.JSONDecodeError:
                    problems = ["the answer was not valid JSON for the schema"]
                    print(f"  run {run + 1}.{attempt + 1}: invalid JSON  {usage}")
                    continue
                tag = f" (retry: {problems})" if problems and attempt == 0 else ""
                if not problems or attempt == 1:
                    break
                print(f"  run {run + 1}.{attempt + 1}: problems {problems}  {usage}")
            if report is None:
                continue
            scores.append(report["score"])
            phases = " ".join(f"{p['phase']}={p['score']}" for p in report["phases"])
            print(f"  run {run + 1}: score {report['score']}  [{phases}]  conf {report['confidence']}  "
                  f"profile {report['profile']}  filming_issues {report['filming_issues']}  {usage}{tag}")
            print(f"         subject: {report['subject']}")
            print(f"         hook: {report['hook']}")
            if a.show and run == 0:
                print(json.dumps(report, ensure_ascii=False, indent=1))
        if len(scores) > 1:
            print(f"  → spread {max(scores) - min(scores)} (target ≤ 5), mean {statistics.mean(scores):.1f}")


if __name__ == "__main__":
    main()
