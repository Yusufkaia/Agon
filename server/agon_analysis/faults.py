"""Per-move checklist of common amateur faults (A5). Given to the model so it actively looks
for them instead of describing the clip in general terms — the lab showed the Flash model
missing e.g. a hop at a free-throw release that the Pro model caught.

Coaching knowledge, English only (the model answers in the user's language). Every skill in
analysis_skills.json needs an entry (tests/test_analysis.py checks it).
"""
from __future__ import annotations

FAULTS: dict[str, list[str]] = {
    "football.free_kick": [
        "plant foot too far behind or too far from the ball",
        "head lifts before contact (eyes on the goal/wall, not the ball)",
        "trunk leans back at contact, ball balloons over the bar",
        "free arm stays at the side instead of opening for balance",
        "approach too straight for a curler / too curved for a power strike",
        "follow-through stops short instead of swinging across or through",
    ],
    "football.penalty": [
        "pause or stutter in the run-up that kills momentum (or a stutter that does not freeze the keeper)",
        "head and hips open early, telegraphing the side",
        "plant foot pointing away from the target",
        "leaning back at contact, ball rises",
        "head up at contact, looking at the keeper",
    ],
    "football.long_shot": [
        "plant foot behind the ball, so the shot rises",
        "ankle not locked, contact with the toe or the side",
        "body not over the ball at contact",
        "short follow-through, no landing on the kicking foot",
        "last step too short to generate power",
    ],
    "football.header": [
        "eyes closed at contact",
        "contact with the top of the head instead of the forehead",
        "no neck/trunk snap, the ball just bounces off",
        "take-off from two feet when a one-foot jump was possible (or late jump)",
        "arms not used for height and protection",
        "unbalanced landing on one stiff leg",
    ],
    "football.cross": [
        "head down too long, no look at the box before crossing",
        "plant foot too close to the ball, cramped swing",
        "leaning back, cross flies over everyone",
        "no wrap of the foot around the ball (no curve away from the keeper)",
        "slowing down too much before the cross",
    ],
    "basketball.free_throw": [
        "feet leave the floor or the player hops at release (a free throw should be a set, grounded shot)",
        "shooting elbow flares out instead of staying under the ball",
        "guide hand pushes or twists the ball (thumb flick)",
        "no knee bend, the shot is all arms",
        "release on the way down instead of a smooth one-motion rise",
        "follow-through dropped early instead of held until the ball reaches the rim",
        "inconsistent pre-shot routine or rushed set",
    ],
    "basketball.jump_shot": [
        "drifting forward or sideways in the air instead of going straight up",
        "release after the peak of the jump (on the way down)",
        "shooting elbow out of line with the rim",
        "ball dipped too low before the shot, slow release",
        "landing far from the take-off spot or off balance",
        "guide hand interfering with the release",
    ],
    "basketball.layup": [
        "wrong foot take-off for the hand used (same-side foot)",
        "jumping too far from or too close under the basket",
        "ball not protected (held low or away from the body)",
        "no high knee drive on the jump",
        "throwing the ball at the rim instead of a soft touch off the backboard",
        "landing off balance or crossing under the basket",
    ],
    "basketball.rebound": [
        "no box-out before the jump",
        "jumping too early, ball caught on the way down",
        "one-hand grab without securing the ball",
        "elbows not out after the catch (ball exposed)",
        "landing with straight legs or off balance",
    ],
    "tennis.serve": [
        "inconsistent toss (too far forward, back or to the side)",
        "no knee bend in the trophy position",
        "contact point too low, arm bent at contact",
        "head drops before contact",
        "racket arm 'waiter's tray' position instead of a proper trophy",
        "no pronation, follow-through ends on the wrong side",
    ],
    "tennis.forehand": [
        "late unit turn, shoulders stay square to the net",
        "contact too close to or behind the body",
        "arm-only swing, no hip and shoulder rotation",
        "no low-to-high path, flat hit into the net",
        "follow-through stops at the chest instead of over the shoulder",
        "head moves or turns away at contact",
    ],
    "tennis.backhand": [
        "late shoulder turn, racket back too late",
        "contact behind the body",
        "elbow leads on a one-hander (tennis-elbow position)",
        "weight on the back foot at contact",
        "no follow-through, the swing stops at contact",
    ],
    "volleyball.serve": [
        "inconsistent toss (too high, too low, drifting)",
        "contact below full arm extension",
        "wrist not firm at contact on a float serve",
        "no step into the serve, weight stays back",
        "approach rhythm off on a jump serve (late or rushed)",
    ],
    "volleyball.spike": [
        "approach too slow or with the wrong step pattern",
        "no arm swing back on the last steps, low jump",
        "contact in front of the face instead of high and in front of the hitting shoulder",
        "elbow drops before contact",
        "broad jump forward into the net instead of up",
        "landing on one leg or with straight knees",
    ],
    "volleyball.dig": [
        "standing tall instead of a low, wide stance",
        "swinging the arms at the ball instead of a still platform",
        "platform not angled to the target",
        "contact on the hands or wrists instead of the forearms",
        "feet not moved to the ball, reaching sideways",
    ],
    "volleyball.set": [
        "ball taken below the forehead instead of above it",
        "hands not forming a window, thumbs pointing forward",
        "arms do all the work, no leg extension",
        "slapping or double contact (hands at different times)",
        "body not square to the target before the set",
        "follow-through arms not extended toward the target",
    ],
}


def for_skill(skill_id: str) -> list[str]:
    return FAULTS.get(skill_id, [])
