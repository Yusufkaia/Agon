import json
from pathlib import Path

import pytest

from agon_analysis import prompt, quota, service, skills, validate

ROOT = Path(__file__).resolve().parents[2]
FREE_KICK = skills.get("football.free_kick")


def test_catalogue_matches_the_app():
    app = json.loads((ROOT / "assets/content/analysis_skills.json").read_text())
    srv = json.loads(skills.CATALOGUE.read_text())
    assert app == srv, "copy assets/content/analysis_skills.json to server/ (see skills.py)"
    assert "formula1" not in {s["sport"] for s in srv}


def test_schema_pins_ids_to_the_skill():
    schema = prompt.response_schema(FREE_KICK)
    phase_enum = schema["properties"]["phases"]["items"]["properties"]["phase_id"]["enum"]
    assert phase_enum == ["approach", "plant", "contact", "follow"]
    assert schema["properties"]["fixes"]["maxItems"] == 3
    assert set(schema["properties"]["profile_id"]["enum"]) == {"power", "placer", "curler", "knuckle"}


def test_prompt_carries_measurements_and_language():
    text = prompt.user_prompt(FREE_KICK, "tr", 6.4, {"plant_knee": 128.0}, {"contact": 2.1},
                              previous={"score": 61})
    ctx = json.loads(text.split("\n")[2])
    assert ctx["answer_language"] == "Turkish"
    m = ctx["measurements"][0]
    assert m == {**m, "id": "plant_knee", "value": 128.0, "in_range": False, "phase": "plant"}
    assert ctx["phases"][2]["key_moment_t"] == 2.1
    assert ctx["previous_attempt"] == {"score": 61}
    assert "generic" in prompt.SYSTEM_INSTRUCTION or "generic praise" in prompt.SYSTEM_INSTRUCTION


def _good(**over):
    raw = {
        "valid": True,
        "reject_reason": "none",
        "hook": "At 2.1 s your head lifts before contact, so your eyes are on the wall, not the ball.",
        "profile_id": "curler",
        "phases": [
            {"phase_id": "approach", "score": 80, "t": 0.8, "note": "Your last two steps shorten nicely at 0.8 s and you arrive balanced."},
            {"phase_id": "plant", "score": 82, "t": 1.9, "note": "Plant foot lands a little behind the ball at 1.9 s, knee straight."},
            {"phase_id": "contact", "score": 70, "t": 2.1, "note": "Head comes up at 2.1 s; the instep slides under the ball and it rises."},
            {"phase_id": "follow", "score": 76, "t": 2.5, "note": "Follow-through finishes across your body at 2.5 s, typical for a curler."},
        ],
        "fixes": [{"title": "Head down through contact", "t": 2.1,
                   "why": "Your head lifts at 2.1 s, which drags the trunk back and sends the ball high.",
                   "drill": "10 slow strikes looking at a dot on the ball until it has left your foot."}],
        "observations": [{"t": 1.2, "text": "Your free arm stays glued to your side during the run-up, so you rotate late."}],
        "confidence": 0.82,
    }
    raw.update(over)
    return raw


def test_valid_report_and_server_score():
    report, problems = validate.check(_good(), FREE_KICK, 3.0, {"plant_knee": 128.0}, {})
    assert problems == []
    plant = next(p for p in report["phases"] if p["phase"] == "plant")
    # 128° is off the 135–155° target → plant can't be "good" even though the model said 82.
    assert plant["score"] <= 66 and plant["verdict"] != "good"
    weights = {p["id"]: p["weight"] for p in FREE_KICK["phases"]}
    expected = round(sum(p["score"] * weights[p["phase"]] for p in report["phases"]))
    assert report["score"] == expected
    assert report["level"] == validate.level_for(expected)
    assert report["sample"] is False and report["measured"] is True
    assert report["observations"][0]["t"] == 1.2


def test_generic_or_unanchored_text_is_flagged():
    raw = _good(hook="Great job!", phases=[*_good()["phases"][:3], {"phase_id": "follow", "score": 70, "t": 9.0, "note": "Nice try, keep practicing."}])
    _, problems = validate.check(raw, FREE_KICK, 3.0, {}, {"follow": 2.4})
    joined = " ".join(problems)
    assert "hook" in joined and "follow" in joined and "outside the video" in joined


def test_missing_phase_is_flagged():
    raw = _good(phases=_good()["phases"][:3])
    report, problems = validate.check(raw, FREE_KICK, 3.0, {}, {})
    assert any("missing" in p for p in problems)
    assert not validate.usable_after_retry(report, FREE_KICK)


def test_model_rejection():
    with pytest.raises(validate.Rejected) as e:
        validate.check({"valid": False, "reject_reason": "several_people"}, FREE_KICK, 3.0, {}, {})
    assert e.value.reason == "several_people"


class FakeQuota:
    def __init__(self, used=0):
        self.n = used

    def used(self, uid):
        return self.n

    def consume(self, uid, limit):
        if self.n >= limit:
            return False
        self.n += 1
        return True


def _run(payload=None, answers=None, used=0, pro=False, uid="u1"):
    calls, deleted = [], []
    answers = list(answers or [json.dumps(_good())])

    def generate(system, user, schema, uri, mime):
        calls.append((user, uri, mime))
        return answers.pop(0) if answers else json.dumps(_good())

    q = FakeQuota(used)
    body = {"path": f"uploads/{uid}/a.mov", "skill": "football.free_kick", "duration": 3.0, "lang": "tr",
            "metrics": {"plant_knee": 128, "bogus": 3}, "phaseTimes": {"contact": 2.1}}
    body.update(payload or {})
    try:
        result = service.run(body, uid, bucket="b", is_pro=pro, generate=generate, quota_store=q,
                             delete_video=deleted.append)
        return result, calls, deleted, q, None
    except service.AnalysisError as e:
        return None, calls, deleted, q, e


def test_happy_path_consumes_quota_and_deletes_video():
    result, calls, deleted, q, err = _run()
    assert err is None and result["score"] > 0 and result["prompt"] == prompt.PROMPT_VERSION
    assert calls[0][1] == "gs://b/uploads/u1/a.mov" and calls[0][2] == "video/quicktime"
    assert result["metrics"] == {"plant_knee": 128.0}, "unknown metric ids are dropped"
    assert deleted == ["uploads/u1/a.mov"] and q.n == 1


def test_free_quota_exhausted_never_calls_the_model():
    result, calls, deleted, q, err = _run(used=1)
    assert err.code == "quota" and calls == []
    assert deleted == ["uploads/u1/a.mov"], "the upload is removed even when refused"
    _, calls, _, q, err = _run(used=1, pro=True)
    assert err is None and q.n == 2 and quota.limit(True) == 30


def test_rule_violations_get_one_retry():
    bad = json.dumps(_good(hook="Super!"))
    result, calls, _, q, err = _run(answers=[bad, json.dumps(_good())])
    assert err is None and len(calls) == 2
    assert "rejected for these reasons" in calls[1][0]
    assert q.n == 1


def test_rejected_or_failed_costs_no_quota():
    _, _, deleted, q, err = _run(answers=[json.dumps({"valid": False, "reject_reason": "no_person"})])
    assert err.code == "rejected" and err.reason == "no_person" and q.n == 0 and deleted
    _, calls, _, q, err = _run(answers=["not json", "still not json"])
    assert err.code == "failed" and len(calls) == 2 and q.n == 0


def test_someone_elses_video_is_refused():
    _, calls, deleted, _, err = _run(payload={"path": "uploads/other/a.mov"})
    assert err.code == "invalid" and calls == [] and deleted == []
    _, _, _, _, err = _run(payload={"duration": 45})
    assert err.code == "invalid"


def test_schema_asks_for_subject_and_filming_checks():
    schema = prompt.response_schema(FREE_KICK)
    assert {"subject", "filming"} <= set(schema["required"])
    assert schema["properties"]["filming"]["required"] == list(prompt.FILMING_KEYS)


def test_confidence_is_capped_without_measurements_and_for_poor_filming():
    raw = _good(confidence=0.95, filming={k: True for k in prompt.FILMING_KEYS})
    report, _ = validate.check(raw, FREE_KICK, 4.0, {}, {})
    assert report["confidence"] == validate.MAX_CONF_UNMEASURED
    assert report["filming_issues"] == []

    raw = _good(confidence=0.95, filming={**{k: True for k in prompt.FILMING_KEYS}, "single_shot": False, "side_view": False})
    report, _ = validate.check(raw, FREE_KICK, 4.0, {"plant_knee": 140.0}, {})
    assert report["confidence"] == 0.75  # measured: 0.95 − 2 × 0.1
    assert report["filming_issues"] == ["side_view", "single_shot"]

    raw = _good(confidence=0.4, filming={k: False for k in prompt.FILMING_KEYS})
    report, _ = validate.check(raw, FREE_KICK, 4.0, {}, {})
    assert report["confidence"] == validate.MIN_CONF


def test_prompt_v2_keeps_score_scale_and_wrong_move_rule():
    s = prompt.SYSTEM_INSTRUCTION
    assert "Most amateurs land between 55 and 80" in s
    assert "Never write a report for a different move" in s
    assert prompt.PROMPT_VERSION == "v2"


def test_every_skill_has_a_fault_checklist_in_the_prompt():
    from agon_analysis import faults
    assert set(faults.FAULTS) == set(skills.all_ids())
    ctx = json.loads(prompt.user_prompt(skills.get("basketball.free_throw"), "tr", 5.0, {}, {}).split("\n")[2])
    assert any("hop" in f for f in ctx["common_faults_to_check"])
