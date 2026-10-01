#!/usr/bin/env python3
"""Spec for the twenty square posts in the MORE posts batch. Rendered by Tools/posts2/main.swift.

Content comes from Tools/.fresh70.json — mined from countries.json, adversarially verified, and
checked by Tools/checkfresh.py against all 280 pieces already published so nothing repeats.

Ten layouts across twenty posts, assigned by what the content IS rather than round-robin: a phrase
wants its script as the hero, a fact wants a numeral, a prohibition wants a hard slab. Two posts
share a layout at most, and never consecutively — the grid is what someone sees when they decide
whether to follow, so it must not read as one card ten times.
"""
from __future__ import annotations
import argparse, colorsys, json, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
FRESH = ROOT / "Tools" / ".fresh70.json"
DATA = ROOT / "Etiqo" / "Resources" / "countries.json"
OUT = pathlib.Path.home() / "Coding" / "Etiqo_Social Media Posts_Brand" / "MORE posts"

# Which layouts suit which kind of content. A phrase wants its script as the hero; a fact wants a
# numeral or a medallion; a prohibition wants a hard slab.
BY_FIELD = {
    "phrases": ["script", "medallion", "keyline"],
    "funFacts": ["numeral", "medallion", "keyline", "halftone"],
    "taboos": ["slab", "diagonal", "halftone", "stack"],
    "etiquetteChecklist": ["ribbon", "stack", "frame"],
    "tipping": ["frame", "halftone", "ribbon"],
}
ALL_LAYOUTS = ["slab", "diagonal", "medallion", "script", "numeral",
               "frame", "ribbon", "halftone", "stack", "keyline"]


def hex2rgb(h):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rgb2hex(t):
    return "#%02X%02X%02X" % tuple(max(0, min(255, int(round(v)))) for v in t)


def relight(h, lightness, min_sat=0.34, max_sat=0.62):
    """Pin a flag colour to a usable lightness while keeping its hue.

    Flag primaries run from near-black to near-white. Used raw, half of them are unreadable as a
    ground and the other half glow. Pinning lightness is what makes twenty countries produce twenty
    usable cards rather than twenty gambles.
    """
    r, g, b = [v / 255 for v in hex2rgb(h)]
    hh, _, ss = colorsys.rgb_to_hls(r, g, b)
    return rgb2hex(tuple(v * 255 for v in
                         colorsys.hls_to_rgb(hh, lightness, max(min_sat, min(max_sat, ss)))))


def build() -> dict:
    d = json.loads(DATA.read_text())
    rows = d if isinstance(d, list) else d.get("countries", d)
    rec = {r["name"]: r for r in rows}
    items = [i for i in json.loads(FRESH.read_text())["items"] if i["kind"] == "post"]

    # Greedy balance: from the layouts that suit this content, take the one used least so far, and
    # never repeat the previous two. Round-robin alone left four of the ten layouts unused.
    counts = {l: 0 for l in ALL_LAYOUTS}
    posts, used_run = [], []
    for k, it in enumerate(items):
        r = rec[it["country"]]
        primary = r["theme"]["primary"]
        pool = BY_FIELD.get(it["source_field"], ALL_LAYOUTS)
        fresh = [p for p in pool if p not in used_run[-2:]] or pool
        layout = min(fresh, key=lambda p: (counts[p], ALL_LAYOUTS.index(p)))
        counts[layout] += 1
        used_run.append(layout)

        posts.append(dict(
            id=it["id"], layout=layout, country=it["country"], flag=r["emojiFlag"],
            headline=it["headline"], line1=it["line1"],
            phrase=it.get("phrase", ""),
            native=next((p.get("native", "") for p in (r.get("phrases") or [])
                         if p.get("roman", "") == it.get("phrase")), ""),
            deep=relight(primary, 0.15), mid=relight(primary, 0.26),
            accent=relight(primary, 0.52, 0.45, 0.72), ink="#FFF6EC"))
    return {"posts": posts}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=ROOT / "Tools")
    args = ap.parse_args()
    spec = build()
    p = args.out / ".posts2.json"
    p.write_text(json.dumps(spec, ensure_ascii=False, indent=1), encoding="utf-8")
    from collections import Counter
    print(f"{len(spec['posts'])} posts -> {p}")
    print(dict(Counter(x["layout"] for x in spec["posts"])))
    print(f"output dir: {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
