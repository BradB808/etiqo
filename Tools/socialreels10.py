#!/usr/bin/env python3
"""Spec for the fifty card reels in the MORE posts batch. Rendered by Tools/makesocialreels.swift.

These use the simple card templates from the first reel set — xcheck, bubble, versus, phrase, count,
pop, quiz — rather than the one-off animated scenes. That is a deliberate reversal: the bespoke
scenes were built first and the owner, looking at real output, asked for this style instead.

Content is the kind=="reel" half of Tools/.fresh70.json, mined from countries.json, adversarially
verified and checked against all 280 previously published pieces so nothing repeats. The template
assignment and its fields come from Tools/.fitted50.json, which only chooses a PRESENTATION for
each verified fact — it never introduces a new claim.

Colours are read from each country's own record, never from the content pass: a hallucinated hex
would otherwise silently become a reel's entire colour scheme.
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

# Fields each template actually consumes, so nothing stray reaches the renderer.
FIELDS = {
    "phrase":  ["native", "headline", "line1", "line2"],
    "xcheck":  ["headline", "wrong", "wrongEmoji", "right", "rightEmoji", "line1"],
    "bubble":  ["headline", "actor", "prop", "line1"],
    "versus":  ["headline", "sides", "line1"],
    "count":   ["number", "suffix", "prop", "headline", "line1"],
    "pop":     ["prop", "headline", "line1"],
    "quiz":    ["headline", "options", "answer", "line1"],
}


def build() -> dict:
    d = json.loads(DATA.read_text())
    rows = d if isinstance(d, list) else d.get("countries", d)
    rec = {r["name"]: r for r in rows}
    verified = {i["id"]: i for i in json.loads(FRESH.read_text())["items"] if i["kind"] == "reel"}
    fitted = {i["id"]: i for i in json.loads(FITTED.read_text())["items"]}

    reels = []
    for rid in sorted(verified):
        v = verified[rid]
        f = fitted.get(rid)
        if f is None:
            raise SystemExit(f"no template fitted for {rid} {v['country']}")
        tpl = f["tpl"]
        if tpl not in FIELDS:
            raise SystemExit(f"{rid}: unknown template {tpl!r}")
        r = rec[v["country"]]
        top, bottom, ink, accent = country_dark(r)
        out = dict(id=rid, tpl=tpl, eyebrow=f'{r["emojiFlag"]}  {v["country"].upper()}',
                   bg=[top, bottom], ink=ink, accent=accent)
        for k in FIELDS[tpl]:
            val = f.get(k)
            if val in (None, ""):
                if k in ("suffix", "line2"):
                    val = ""
                else:
                    raise SystemExit(f"{rid} ({tpl}): missing required field {k!r}")
            out[k] = val
        reels.append(out)
    return {"reels": reels}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=ROOT / "Tools")
    args = ap.parse_args()
    spec = build()
    p = args.out / ".reels10.json"
    p.write_text(json.dumps(spec, ensure_ascii=False, indent=1), encoding="utf-8")
    from collections import Counter
    print(f"{len(spec['reels'])} reels -> {p}")
    print(dict(Counter(x["tpl"] for x in spec["reels"])))
    print(f"output dir: {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
