#!/usr/bin/env python3
"""Convert twenty of the MORE posts card reels to the Ollie templates.

Rendered by Tools/reels3/main.swift, which is the mascot set. The card templates and the Ollie
templates take almost the same fields, so this is a re-presentation of already-verified content
rather than new content: xcheck carries a wrong/right pair and so does react; phrase carries a
native form and so does speak; count and quiz are identical.

Which twenty were chosen: a spread across every card template and across regions, so the thirty
that stay behind are still varied. Nothing about the facts changes.
"""
from __future__ import annotations
import argparse, json, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Tools"))
from socialposts import country_dark  # noqa: E402

FRESH = ROOT / "Tools" / ".fresh70.json"
FITTED = ROOT / "Tools" / ".fitted50.json"
DATA = ROOT / "Etiqo" / "Resources" / "countries.json"
OUT = pathlib.Path.home() / "Coding" / "Etiqo_Social Media Posts_Brand" / "MORE posts"

# card template -> Ollie template, and the fields the Ollie one consumes.
MAP = {
    "xcheck": ("react", ["headline", "wrong", "right", "line1"]),
    "bubble": ("sign",  ["headline", "line1"]),
    "versus": ("sign",  ["headline", "line1"]),
    "phrase": ("speak", ["native", "headline", "line1"]),
    "count":  ("count", ["number", "suffix", "headline", "line1"]),
    "quiz":   ("quiz",  ["headline", "options", "answer", "line1"]),
    "pop":    ("spin",  ["headline", "line1"]),
}

# Twenty ids, spread across templates and regions.
CONVERT = ["21", "26", "35", "38", "42", "60",          # xcheck -> react
           "28", "31", "40", "63",                       # bubble -> sign
           "27", "33", "56",                             # phrase -> speak
           "51", "58",                                   # count  -> count
           "53", "67",                                   # quiz   -> quiz
           "36", "68",                                   # pop    -> spin
           "46"]                                         # versus -> sign


def build() -> dict:
    d = json.loads(DATA.read_text())
    rows = d if isinstance(d, list) else d.get("countries", d)
    rec = {r["name"]: r for r in rows}
    verified = {i["id"]: i for i in json.loads(FRESH.read_text())["items"] if i["kind"] == "reel"}
    fitted = {i["id"]: i for i in json.loads(FITTED.read_text())["items"]}

    reels = []
    for rid in CONVERT:
        f, v = fitted[rid], verified[rid]
        tpl, fields = MAP[f["tpl"]]
        r = rec[v["country"]]
        top, bottom, ink, accent = country_dark(r)
        out = dict(id=rid, tpl=tpl, eyebrow=f'{r["emojiFlag"]}  {v["country"].upper()}',
                   bg=[top, bottom], ink=ink, accent=accent)
        for k in fields:
            val = f.get(k)
            if val in (None, ""):
                if k == "suffix":
                    val = ""
                elif k == "line1" and tpl == "react":
                    val = v["line1"]          # react tolerates an empty note, but ours never is
                else:
                    raise SystemExit(f"{rid} ({f['tpl']}->{tpl}): missing field {k!r}")
            out[k] = val
        # `speak` shows the meaning as its headline; the romanisation is the native line.
        if tpl == "speak" and not out.get("native"):
            raise SystemExit(f"{rid}: speak needs a native form")
        reels.append(out)
    return {"reels": reels}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=ROOT / "Tools")
    args = ap.parse_args()
    spec = build()
    p = args.out / ".reels11.json"
    p.write_text(json.dumps(spec, ensure_ascii=False, indent=1), encoding="utf-8")
    from collections import Counter
    print(f"{len(spec['reels'])} Ollie reels -> {p}")
    print(dict(Counter(x["tpl"] for x in spec["reels"])))
    return 0


if __name__ == "__main__":
    sys.exit(main())
