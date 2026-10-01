#!/usr/bin/env python3
"""Spec for the fifty reels in the MORE posts batch. Rendered by Tools/reels9/.

Content is the kind=="reel" half of Tools/.fresh70.json — mined from countries.json, adversarially
verified, and checked by Tools/checkfresh.py against all 280 pieces already published so no rule or
custom repeats. Art direction is Tools/.more50-scenes.json.

Colours are read from each country's own record here, never from the content pass: a hallucinated
hex would otherwise silently become a reel's entire colour scheme.
"""
from __future__ import annotations
import argparse, colorsys, json, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
FRESH = ROOT / "Tools" / ".fresh70.json"
SCENES = ROOT / "Tools" / ".more50-scenes.json"
DATA = ROOT / "Etiqo" / "Resources" / "countries.json"
OUT = pathlib.Path.home() / "Coding" / "Etiqo_Social Media Posts_Brand" / "MORE posts"

LIMB = (0x8E, 0x34, 0x17)          # the mascot's limb colour; grounds must stay clear of it
MIN_LIMB_DISTANCE = 78


def hex2rgb(h):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rgb2hex(t):
    return "#%02X%02X%02X" % tuple(max(0, min(255, int(round(v)))) for v in t)


def dist(a, b):
    return sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5


def rotate_hue(h, deg):
    r, g, b = [v / 255 for v in hex2rgb(h)]
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    return rgb2hex(tuple(v * 255 for v in colorsys.hls_to_rgb((hh + deg / 360.0) % 1.0, ll, ss)))


def relight(h, lightness, lo=0.30, hi=0.60):
    r, g, b = [v / 255 for v in hex2rgb(h)]
    hh, _, ss = colorsys.rgb_to_hls(r, g, b)
    out = rgb2hex(tuple(v * 255 for v in
                        colorsys.hls_to_rgb(hh, lightness, max(lo, min(hi, ss)))))
    if dist(hex2rgb(out), LIMB) < MIN_LIMB_DISTANCE:
        out = rotate_hue(out, 42)
    return out


def build() -> dict:
    d = json.loads(DATA.read_text())
    rows = d if isinstance(d, list) else d.get("countries", d)
    rec = {r["name"]: r for r in rows}
    scenes = {s["id"]: s for s in json.loads(SCENES.read_text())["scenes"]}
    items = [i for i in json.loads(FRESH.read_text())["items"] if i["kind"] == "reel"]

    reels = []
    for k, it in enumerate(items):
        r = rec[it["country"]]
        primary = r["theme"]["primary"]
        sc = scenes.get(it["id"])
        if sc is None:
            raise SystemExit(f"no scene directed for {it['id']} {it['country']}")
        # Flag-derived theming means a dozen red flags produce a dozen identical grounds; a small
        # index-based hue nudge keeps each country its own colour without twinning neighbours.
        deep = rotate_hue(relight(primary, 0.15), ((k % 3) - 1) * 13)
        reels.append(dict(
            id=it["id"], scene=sc["name"], country=it["country"], flag=r["emojiFlag"],
            headline=it["headline"], line1=it["line1"], phrase=it.get("phrase", ""),
            native=next((p.get("native", "") for p in (r.get("phrases") or [])
                         if p.get("roman", "") == it.get("phrase")), ""),
            deep=deep, mid=relight(primary, 0.28), accent=relight(primary, 0.52, 0.45, 0.72),
            ink="#FFF6EC"))
    return {"reels": reels}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=ROOT / "Tools")
    args = ap.parse_args()
    spec = build()
    p = args.out / ".reels9.json"
    p.write_text(json.dumps(spec, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{len(spec['reels'])} reels -> {p}")
    print(f"output dir: {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
