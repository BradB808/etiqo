#!/usr/bin/env python3
"""Spec for ten Instagram ADVERTS. Rendered by Tools/adreels/main.swift.

These are paid-placement ads, not editorial posts, and that changes the brief:

  - The hook has to land inside the first ~1.5s, because a paid impression is skippable and most
    are skipped. Every scene opens on movement, not on a title card.
  - The product has to be visibly on screen. An ad that never shows the app is a poster.
  - The App Store badge is the call to action and appears in all ten, held for the last two seconds
    rather than flashed at the end.
  - The copy still leads with the traveller's problem, not the feature list. What the owner rejected
    was "free / no account / no tracking / 119 languages" AS the selling point; saying plainly what
    the app does for you is the job of an advert.

Ten different IDEAS, not ten stagings of the same phone — the device sets already cover staging.
"""
from __future__ import annotations
import argparse, json, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from socialposts import BADGE_WHT, HOUSE, SHOTS  # noqa: E402

OUT = pathlib.Path.home() / "Coding" / "Etiqo_Social Media Posts_Brand" / "insta ads"

# (id, scene, house, shot, headline, sub, cta, extras)
ADS = [
    ("01", "mistake-montage", "espresso", "05-country",
     "Three ways to get it\nwrong before lunch",
     "The mistakes locals notice and never mention",
     "Know them before you go",
     {"flags": ["🇯🇵", "🇮🇳", "🇬🇷"]}),

    ("02", "before-you-land", "blue", "07-brief",
     "You have forty minutes\nand a country to learn",
     "The brief is shorter than the drinks service",
     "Read it before you land",
     {}),

    ("03", "flag-rush", "terracotta", "01-explore",
     "Two hundred countries.\nOne rulebook each.",
     "The things locals never think to explain",
     "Find yours",
     {"flags": ["🇯🇵", "🇮🇹", "🇬🇭", "🇧🇷", "🇳🇴", "🇹🇭", "🇲🇦", "🇰🇷", "🇮🇳", "🇫🇷",
                "🇪🇬", "🇲🇽", "🇻🇳", "🇬🇷", "🇹🇷", "🇵🇹", "🇰🇪", "🇨🇴", "🇮🇸", "🇵🇪"],
      "land": "🇯🇵"}),

    ("04", "two-doors", "green", "05-country",
     "Same trip.\nTwo very different welcomes",
     "Getting it right is the whole difference",
     "Be the one they invite in",
     {}),

    ("05", "rule-stack", "plum", "01-explore",
     "Five thousand rules\nnobody writes down",
     "Greetings, the table, dress, money, gestures",
     "All of it, in your pocket",
     {}),

    ("06", "ninety-seconds", "amber", "03-lesson",
     "Ninety seconds\nis a lesson",
     "Learn it in the queue, not on the plane",
     "Start on the way to the airport",
     {}),

    ("07", "say-it-right", "espresso", "02-learn",
     "Say hello like\nyou mean it",
     "The greeting decides the next ten minutes",
     "Learn the words that matter",
     {"native": "こんにちは", "roman": "Konnichiwa", "gloss": "Hello — the daytime greeting",
      "flag": "🇯🇵"}),

    ("08", "stamp-collect", "terracotta", "06-profile",
     "Learn a country properly\nand it gets stamped",
     "Read it, take the quiz, earn the seal",
     "Start collecting",
     {"flags": ["🇯🇵", "🇮🇹", "🇬🇭", "🇧🇷", "🇳🇴", "🇹🇭"]}),

    ("09", "room-warms", "blue", "05-country",
     "The room can tell\nyou did the reading",
     "Respect travels further than fluency",
     "Arrive knowing",
     {}),

    ("10", "hero-turn", "espresso", "01-explore",
     "Etiqo",
     "Travel etiquette and language for two hundred countries",
     "Download on the App Store",
     {"flags": ["🇯🇵", "🇮🇹", "🇬🇭", "🇧🇷", "🇳🇴", "🇹🇭", "🇲🇦", "🇰🇷", "🇮🇳", "🇫🇷", "🇪🇬", "🇲🇽"],
      "screens": ["01-explore", "07-brief", "02-learn", "03-lesson", "05-country"]}),
]


def build() -> dict:
    ads = []
    for aid, scene, house, shot, headline, sub, cta, extra in ADS:
        top, deep, ink = HOUSE[house]
        a = dict(id=aid, scene=scene, top=top, deep=deep, ink=ink,
                 headline=headline, sub=sub, cta=cta,
                 image=str(SHOTS / f"{shot}.jpg"), badge=str(BADGE_WHT))
        if "screens" in extra:
            extra["screens"] = [str(SHOTS / f"{s}.jpg") for s in extra["screens"]]
        a.update(extra)
        ads.append(a)
    return {"ads": ads}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=pathlib.Path(__file__).resolve().parent)
    args = ap.parse_args()
    spec = build()
    p = args.out / ".ads.json"
    p.write_text(json.dumps(spec, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{len(spec['ads'])} ads -> {p}")
    print(f"output dir: {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
