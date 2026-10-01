#!/usr/bin/env python3
"""Set 8 — forty more reels in the set 7 styles.

Content comes from an agent pass that mined and adversarially verified items straight out of
Etiqo/Resources/countries.json (Tools/.reels8-content.json). This file does the *visual* half:
it derives each reel's palette, patterns, neighbour flags and template-specific furniture from the
country's own record, so forty reels are forty different colour schemes rather than one scheme
repeated.

Rendered by Tools/reels7 (main.swift + extra.swift), which is shared with set 7.
"""

import json, pathlib, colorsys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = pathlib.Path.home() / "Coding" / "Etiqo_Social Media Posts_Brand" / "Reels-Styles-Clean"
CONTENT = ROOT / "Tools" / ".reels8-content.json"
DATA = ROOT / "Etiqo" / "Resources" / "countries.json"

# The mascot's limbs are #8E3417. Any ground within this distance of it swallows the arms and legs
# whole. The die-cut rim in ollie.swift is the real fix, but keeping grounds away from the limb
# colour costs nothing and means the rim never has to work hard.
LIMB = (0x8E, 0x34, 0x17)
MIN_LIMB_DISTANCE = 78


def hex2rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rgb2hex(t):
    return "#%02X%02X%02X" % tuple(max(0, min(255, int(round(v)))) for v in t)


def dist(a, b):
    return sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5


def shade(h, k):
    """Multiply toward black. k=0.6 is a 40% darker version of the same hue."""
    return rgb2hex(tuple(v * k for v in hex2rgb(h)))


def tint(h, k):
    """Lift toward white."""
    r, g, b = hex2rgb(h)
    return rgb2hex((r + (255 - r) * k, g + (255 - g) * k, b + (255 - b) * k))


def rotate_hue(h, deg):
    r, g, b = [v / 255 for v in hex2rgb(h)]
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    hh = (hh + deg / 360.0) % 1.0
    return rgb2hex(tuple(v * 255 for v in colorsys.hls_to_rgb(hh, ll, ss)))


def ground(h, target_l=0.24):
    """Force a colour to a usable background lightness, keeping its hue.

    Flag primaries run from near-black to near-white. Used raw as a full-frame ground, half of them
    are unreadable and the other half glow. Pinning lightness is what makes forty different
    countries produce forty usable grounds rather than forty gambles.
    """
    r, g, b = [v / 255 for v in hex2rgb(h)]
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    out = rgb2hex(tuple(v * 255 for v in colorsys.hls_to_rgb(hh, target_l, max(0.28, min(0.62, ss)))))
    if dist(hex2rgb(out), LIMB) < MIN_LIMB_DISTANCE:
        out = rotate_hue(out, 42)
    return out


def accent_of(primary):
    """A readable accent: the flag colour, lifted if it is too dark to sit under cream type."""
    r, g, b = [v / 255 for v in hex2rgb(primary)]
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    ll = max(0.42, min(0.62, ll))
    return rgb2hex(tuple(v * 255 for v in colorsys.hls_to_rgb(hh, ll, max(0.45, ss))))


def load_countries():
    d = json.loads(DATA.read_text())
    rows = d if isinstance(d, list) else d.get("countries", d)
    return {r["name"]: r for r in rows}


def neighbours(rec, by_sub, by_region, n):
    """Flags for the marquees and reels: same subregion first, then the wider region.

    A slot reel whose confusables are picked at random from the whole world is not a quiz, it is a
    screensaver. Neighbours are what make the landing feel like an answer.
    """
    out = []
    for pool in (by_sub.get(rec.get("subregion"), []), by_region.get(rec.get("region"), [])):
        for other in pool:
            if other["name"] == rec["name"]:
                continue
            if other["emojiFlag"] in out:
                continue
            out.append(other["emojiFlag"])
            if len(out) >= n:
                return out
    return out


HOUSE_PAL = ["#1F5F4F", "#2F4A6B", "#7A3350", "#B06010", "#3E4A57", "#5B3A6E", "#166B62"]


def build():
    countries = load_countries()
    by_sub, by_region = {}, {}
    for r in countries.values():
        by_sub.setdefault(r.get("subregion"), []).append(r)
        by_region.setdefault(r.get("region"), []).append(r)

    items = json.loads(CONTENT.read_text())["reels"]
    reels = []
    for k, it in enumerate(items):
        name = it["country"]
        rec = countries.get(name)
        if rec is None:
            raise SystemExit(f"unknown country in content: {name}")
        # Colours come from the record, never from the content pass — a hallucinated hex would
        # otherwise silently become a reel's entire colour scheme.
        deep, primary = rec["theme"]["deep"], rec["theme"]["primary"]
        # Flag-derived theming means a dozen red flags produce a dozen identical grounds. A small
        # index-based hue nudge keeps each country recognisably its own colour while stopping two
        # consecutive posts from looking like the same reel re-captioned.
        deep = rotate_hue(deep, ((k % 3) - 1) * 13)
        flag = rec["emojiFlag"]
        accent = accent_of(primary)
        tpl = it["tpl"]

        r = dict(id=it["id"], tpl=tpl, country=name, flag=flag,
                 deep=deep, accent=accent, ink="#FFF6EC",
                 headline=it["headline"], line1=it["line1"])

        if tpl == "kinetic":
            # Four grounds that cut against each other: the country's own hue, then house colours
            # rotated per reel so consecutive kinetic posts never share a sequence.
            pal = [ground(primary, 0.26)]
            for j in range(3):
                pal.append(ground(HOUSE_PAL[(k * 3 + j) % len(HOUSE_PAL)], 0.24 + 0.02 * j))
            r.update(words=[w.upper() for w in it["words"]], beat=16, pal=pal)
        elif tpl == "journey":
            r.update(eyebrow=name.upper(), sky=ground(rotate_hue(primary, 180), 0.30),
                     flags=[flag] + neighbours(rec, by_sub, by_region, 4))
        elif tpl == "iso":
            r.update(eyebrow=name.upper(), flags=[flag] + neighbours(rec, by_sub, by_region, 3))
        elif tpl == "stopmotion":
            r.update(paper="#F0E6D2", band=shade(accent, 0.78))
        elif tpl == "seal":
            r.update(accent=shade(accent, 0.82), phrase=it["phrase"],
                     sealfoot="learn before you land")
        elif tpl == "wipe":
            r.update(wrong=it["wrong"], right=it["right"])
        elif tpl == "postcard":
            r.update(note=it["note"], sealfoot=(rec.get("capital") or name).upper()[:12])
        elif tpl == "slot":
            r.update(eyebrow=name.upper(),
                     flags=[flag] + neighbours(rec, by_sub, by_region, 7))
        elif tpl == "arch":
            r.update(phrase=it["phrase"], phrasesub=it.get("phrasesub", ""))
        elif tpl == "splitflap":
            r.update(board=name.upper())
        elif tpl == "ticket":
            # The pass needs a real greeting whether or not the content pass supplied one, so it
            # falls back to the country's own first phrase rather than to nothing.
            ph = it.get("phrase") or ""
            if not ph:
                pool = rec.get("phrases") or []
                ph = (pool[0].get("roman") or pool[0].get("native")) if pool else ""
            r.update(phrase=ph)
        else:
            raise SystemExit(f"unknown template: {tpl}")
        reels.append(r)
    return {"reels": reels}


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    spec = ROOT / "Tools" / ".reels8.json"
    out = build()
    spec.write_text(json.dumps(out, ensure_ascii=False, indent=1))
    from collections import Counter
    print(f"{len(out['reels'])} reels -> {OUT}")
    print(dict(Counter(r["tpl"] for r in out["reels"])))
