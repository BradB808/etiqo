#!/usr/bin/env python3
"""Eight value reels for the MORE posts batch. Rendered by Tools/reels3/main.swift (the Ollie set).

These carry no country rule — they are about what the app is FOR: arriving somewhere as a guest
rather than a tourist, learning how a place works before you land, and fitting into a room instead
of standing out in it.

Because they state no cultural rule they get NO country tag. A country label on a piece that names
no country would be inventing an attribution, which is the mistake the tagging pass exists to
prevent.

Voice: the traveller's problem, never the feature list. "free", "no account", "no tracking",
"119 languages" and course counts were explicitly rejected by the owner and must not come back.
"""
from __future__ import annotations
import argparse, json, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Tools"))
from socialposts import HOUSE, SHOTS, shade  # noqa: E402

OUT = pathlib.Path.home() / "Coding" / "Etiqo_Social Media Posts_Brand" / "MORE posts"

# (id, tpl, house, fields)
VALUE = [
    ("71", "sign", "terracotta", dict(
        headline="Be a guest,\nnot a tourist",
        line1="The difference is whether you learned anything about the place before you got off "
              "the plane.")),

    ("72", "spin", "green", dict(
        headline="Respect travels further\nthan fluency",
        line1="Nobody expects you to be fluent. Getting the greeting right is what decides the next "
              "ten minutes.")),

    ("73", "teach", "espresso", dict(
        headline="Three things that mark\nyou out as a visitor",
        items=["Walking in without a greeting",
               "Starting to eat before the host does",
               "Photographing people without asking"],
        line1="None of them are rude at home. All three are noticed here, and nobody will tell you.")),

    ("74", "sign", "blue", dict(
        headline="Every room has rules\nnobody says out loud",
        line1="Locals never explain them because they have never had to. That is exactly why you "
              "arrive not knowing.")),

    ("75", "spin", "plum", dict(
        headline="You are a guest in\nsomeone's home country",
        line1="Behave the way you would in their house and the doors open. It is not complicated, "
              "it is just unfamiliar.")),

    ("76", "teach", "amber", dict(
        headline="Learning the culture\nis the whole point",
        items=["How people greet each other",
               "How the table works",
               "What the doorway expects of you"],
        line1="Three things, learned before you land, and you stop being the person the room is "
              "working around.")),

    ("77", "sign", "green", dict(
        headline="Fitting in beats\nstanding out",
        line1="Getting it right is quiet. Nobody praises you for it. They simply treat you like "
              "someone who belongs there.")),

    ("78", "promo", "terracotta", dict(
        image=str(SHOTS / "07-brief.jpg"), badge="wht",
        headline="Read the country\non the way to it",
        line1="Land knowing how to behave")),
]


def build() -> dict:
    reels = []
    for rid, tpl, house, extra in VALUE:
        top, deep, ink = HOUSE[house]
        r = dict(id=rid, tpl=tpl, eyebrow="", bg=[top, shade(deep, 0.45)], ink=ink, accent=top)
        r.update(extra)
        reels.append(r)
    return {"reels": reels}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=ROOT / "Tools")
    args = ap.parse_args()
    spec = build()
    p = args.out / ".reels12.json"
    p.write_text(json.dumps(spec, ensure_ascii=False, indent=1), encoding="utf-8")
    from collections import Counter
    print(f"{len(spec['reels'])} value reels -> {p}")
    print(dict(Counter(x["tpl"] for x in spec["reels"])))
    return 0


if __name__ == "__main__":
    sys.exit(main())
