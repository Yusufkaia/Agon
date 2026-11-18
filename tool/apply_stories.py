#!/usr/bin/env python3
"""Apply written stories (from a JSON file) to assets/content/chapters.json + questions.json.

  python3 tool/apply_stories.py content_src/stories/s2_ch7.json

File format: {"chapter_title": {"ch7": "…"} (optional),
              "stories": {"ch7-s1": {"title"?, "summary", "paragraphs": [...], "sources": [...],
                                     "questions": [[question, [4 options], answer_index, source], ...]}}}
Branch questions get ids <stage>-q1..q4; the stage loses its draft/verify flags.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CH = ROOT / "assets/content/chapters.json"
QS = ROOT / "assets/content/questions.json"
SPORT = {}


def main(path: str) -> None:
    data = json.loads(Path(path).read_text())
    chapters = json.loads(CH.read_text())
    questions = json.loads(QS.read_text())
    stages = {st["id"]: (c, st) for c in chapters for st in c["stages"]}
    for cid, title in data.get("chapter_title", {}).items():
        next(c for c in chapters if c["id"] == cid)["title"] = {"tr": title}
    for sid, s in data["stories"].items():
        chapter, st = stages[sid]
        if "title" in s:
            st["title"] = {"tr": s["title"]}
        st["summary"] = {"tr": s["summary"]}
        st["paragraphs"] = {"tr": s["paragraphs"]}
        st["sources"] = s["sources"]
        st.pop("draft", None)
        st.pop("verify", None)
        ids = []
        for i, (q, opts, ans, src) in enumerate(s["questions"], 1):
            qid = f"{sid}-q{i}"
            ids.append(qid)
            questions = [x for x in questions if x["id"] != qid]
            questions.append({"id": qid, "sport": chapter["sports"][0], "question": {"tr": q},
                              "options": {"tr": opts}, "answer": ans, "source": src})
        st["branch_question_ids"] = ids
        print(f"  {sid}: {st['title']['tr']} · {len(ids)} questions")
    CH.write_text(json.dumps(chapters, ensure_ascii=False, indent=2) + "\n")
    QS.write_text(json.dumps(questions, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main(sys.argv[1])
