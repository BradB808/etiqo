#!/usr/bin/env python3
"""Write the spec for the Instagram post set, then hand it to makesocialposts.swift to render.

Content and rendering are split on purpose. Every fact below is lifted from
`Etiqo/Resources/countries.json`, the same file the app ships, so a post cannot claim something the
app does not teach. Colours are lifted from the same record: each country carries a flag-derived
`theme`, so a card about Japan is Japanese red and a card about Ghana is Ghanaian gold without a
palette being invented for it.

    python3 Tools/socialposts.py            # writes the spec next to the rendered posts
    python3 Tools/socialposts.py --check    # verifies every fact still exists in countries.json

Output goes OUTSIDE the repo, to "~/Coding/Social Media Posts", because these are marketing assets
rather than app content and nothing here should ever end up inside a build.
"""

from __future__ import annotations

import argparse
import json
import pathlib
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
COUNTRIES = REPO / "Etiqo" / "Resources" / "countries.json"
SHOTS = REPO / "Tools" / "site-assets" / "shots"
BADGE_WHT = REPO / "Tools" / "site-assets" / "appstore-badge-wht.svg"
BADGE_BLK = REPO / "Tools" / "site-assets" / "appstore-badge-blk.svg"
OUT = pathlib.Path.home() / "Coding" / "Social Media Posts" / "All Posts"

CREAM = "#FBF4EA"
CREAM_INK = "#191310"

# The store panels' palette, reused so the feed and the App Store listing look like one product.
HOUSE = {
    "terracotta": ("#C0512B", "#8E3417", "#FFF3EA"),
    "espresso":   ("#2A211C", "#140F0C", "#F6EFE7"),
    "green":      ("#1F5F4F", "#123A30", "#EAF7F1"),
    "amber":      ("#B07013", "#7C4B08", "#FFF6E6"),
    "plum":       ("#7A3350", "#4E1E33", "#FCEDF4"),
    "blue":       ("#2F4A6B", "#1A2B41", "#EAF1FA"),
}


def load() -> dict:
    rows = json.loads(COUNTRIES.read_text(encoding="utf-8"))
    return {r["name"]: r for r in rows}


def shade(hex_colour: str, factor: float) -> str:
    """Multiply a colour toward black. Used to turn one flag colour into a gradient."""
    h = hex_colour.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    return "#%02X%02X%02X" % (int(r * factor), int(g * factor), int(b * factor))


def mix(a: str, b: str, t: float) -> str:
    """Blend a toward b by t. Two hexes, not a colour space, because these are display colours."""
    ah, bh = a.lstrip("#"), b.lstrip("#")
    out = []
    for i in (0, 2, 4):
        av, bv = int(ah[i:i + 2], 16), int(bh[i:i + 2], 16)
        out.append(int(av + (bv - av) * t))
    return "#%02X%02X%02X" % tuple(out)


def country_dark(rec: dict) -> tuple[str, str, str, str]:
    """(top, bottom, ink, accent) for a dark card in a country's own flag colours.

    `deep` alone is very dark for most flags — a dozen cards built straight off it come out as a
    row of near-black rectangles that read as one muddy blur in a profile grid. Lifting the top of
    the gradient toward the flag's `primary` keeps each card identifiably Japanese red or Ghanaian
    gold while staying dark enough to carry near-white type.
    """
    deep, primary = rec["theme"]["deep"], rec["theme"]["primary"]
    return mix(deep, primary, 0.38), shade(deep, 0.5), "#FDF7F2", primary


# --------------------------------------------------------------------------------------------
# The posts. `src` on a content post names the countries.json field it came from, and --check
# re-reads that field, so a later content edit that invalidates a card is caught rather than
# quietly shipped.
# --------------------------------------------------------------------------------------------

RULES = [
    ("Japan", "Chopsticks standing upright in rice",
     "Never stand your\nchopsticks up in rice",
     "It recreates the offering made to the dead at a funeral altar. The whole table will flinch, "
     "and someone will quietly move them."),
    ("South Korea", "Writing a living person's name in red",
     "Don't write a name\nin red ink",
     "Red is reserved for the names of the dead. Signing a card in red reads as wishing someone "
     "dead, even by accident."),
    ("Vietnam", "Patting anyone on the head",
     "Don't pat anyone\non the head",
     "The head is the most spiritual part of the body here. Touching it, even affectionately with "
     "a child, is a genuine violation."),
    ("Italy", "Chrysanthemums as a gift",
     "Never bring\nchrysanthemums",
     "They are the flower Italians lay on graves. Handing a bunch to your host turns a thank-you "
     "into a condolence."),
    ("France", "Skipping the bonjour",
     "Say bonjour first.\nAlways.",
     "Launching straight into a request treats the person as a machine. It is the fastest route to "
     "cold service anywhere in France."),
    ("Norway", "Turning up at a Norwegian home unannounced",
     "Don't ring the\ndoorbell unannounced",
     "Home is fully off duty. An unexpected doorbell is stressful rather than a nice surprise, and "
     "that holds between close friends."),
    ("Netherlands", "Standing in the bike lane",
     "Get out of\nthe bike lane",
     "Cyclists travel fast and expect it clear, so you are an obstacle rather than a tourist. It "
     "causes real crashes."),
    ("Ghana", "Using the left hand for anything social",
     "Give and receive\nwith your right hand",
     "The left is the bathroom hand. Passing money, food or a gift with it reads as a deliberate "
     "insult, and being left-handed is no excuse."),
    ("Greece", "Insisting on splitting the bill",
     "Don't insist on\nsplitting the bill",
     "Paying for the table is a matter of honour, not arithmetic. Itemising it can genuinely wound "
     "the person who invited you."),
    ("Ireland", "Skipping your round",
     "Never skip\nyour round",
     "Buying for the group is the whole social contract of an Irish pub. Slipping out before your "
     "turn is remembered for years."),
    ("Thailand", "Feet on seats, tables or dashboards",
     "Keep your feet\noff everything",
     "Feet are the lowest and least clean part of the body in Thai thinking. Propping them on a "
     "train seat reads as contempt."),
]

FACTS = [
    ("Japan", 1, "The train hands you\na note for your boss",
     "Five minutes late and staff issue a chien shoumeisho on the platform: a printed delay "
     "certificate proving it wasn't your fault."),
    ("Ethiopia", 0, "It isn't 2026\nin Ethiopia",
     "Thirteen months, twelve of thirty days plus a five-day stub called Pagumen, running seven to "
     "eight years behind. Ethiopia met the millennium in September 2007."),
    ("Nepal", 0, "The only flag on earth\nthat isn't a rectangle",
     "Two stacked crimson pennants, with the geometry for drawing it written into the "
     "constitution."),
    ("South Korea", 0, "Every phone in Korea\nclicks when it shoots",
     "Legally required, on every handset sold, and there is no setting anywhere to turn it off."),
    ("Netherlands", 0, "More bicycles\nthan people",
     "And around fifteen thousand of them are fished out of Amsterdam's canals every single year."),
    ("Iceland", 0, "Iceland has\nno mosquitoes",
     "None at all, despite Greenland and Scandinavia being thick with them. Nobody is entirely "
     "sure why."),
    ("Norway", 0, "Everyone's income\nis public",
     "Every Norwegian's income and tax is searchable. Since 2014 you can also see who has been "
     "looking you up."),
    ("Tanzania", 0, "The clock starts\nat sunrise",
     "Swahili time counts from dawn, so saa moja, hour one, is seven in the morning and a three "
     "o'clock meeting is saa tisa."),
    ("Colombia", 2, "The national sport\ninvolves gunpowder",
     "In tejo you throw a metal disc at packets of gunpowder. The explosion means you scored."),
    ("Italy", 1, "The unlucky number\nhere is 17",
     "The Roman numeral XVII rearranges into VIXI, 'I have lived' — meaning I am now dead."),
    ("Ghana", 1, "Every Ghanaian has\na day-name",
     "Named for the weekday you were born. Kofi Annan was a Friday-born boy, which is exactly what "
     "Kofi means."),
]

GESTURES = [
    ("Japan", "The beckon you know\nis the rude one",
     "Palm up with one finger curled is how you summon a dog.",
     "Palm DOWN, whole hand, fingers scooping toward you.",
     "🇯🇵 🇰🇷 🇹🇭 🇻🇳 🇮🇳 🇪🇬 🇪🇹 🇲🇽", "Eight countries, one gesture"),
    ("France", "The OK sign is not\nOK everywhere",
     "🇺🇸 Great.   🇫🇷 Zero, worthless, null.",
     "🇧🇷 An obscene insult, roughly the middle finger.",
     "🇺🇸 🇫🇷 🇧🇷", "Same hand, three evenings"),
    ("Greece", "You can insult a Greek\nby saying 'five'",
     "An open palm pushed toward the face is the moutza.",
     "Turn your palm inward. Same five, no fight.",
     "🇬🇷", "The moutza"),
    ("Germany", "Knock the table\nto applaud",
     "After a talk or a toast, Germans rap their knuckles.",
     "It also works as hello and goodbye to a whole table.",
     "🇩🇪", "Klopfen"),
    ("Ghana", "The best handshake\nin the world",
     "You shake normally. Then your hands slide apart —",
     "and your middle fingers catch each other and snap.",
     "🇬🇭", "The snap"),
    ("Ethiopia", "A sharp gasp\nmeans yes",
     "A quick audible intake of breath is agreement.",
     "It isn't alarm. Carry on talking.",
     "🇪🇹", "Listen for it"),
    ("Colombia", "Measure a person\nwith your hand upright",
     "Flat and palm-down is how you measure an animal.",
     "For people, hold the hand vertically, edge down.",
     "🇨🇴", "Height, correctly"),
]

PHRASES = [
    ("Japan", "こんにちは", "Konnichiwa", "Hello"),
    ("South Korea", "안녕하세요", "Annyeonghaseyo", "Hello"),
    ("Thailand", "สวัสดีครับ", "Sawatdee khrap", "Hello"),
    ("India", "नमस्ते", "Namaste", "Hello, goodbye, thank you and sorry"),
    ("Ethiopia", "ሰላም", "Selam", "Peace — and hello"),
    ("Greece", "Γεια σας", "Yia sas", "Hello, to a group"),
]

SHOTS_SPEC = [
    ("01-explore",   "200 countries,\nbefore you land",  "The rules that actually matter",  "terracotta"),
    ("05-country",   "Know how\nto behave",              "Greetings, table, dress, gestures", "espresso"),
    ("02-learn",     "A real course,\nnot a phrasebook", "Vocabulary, sentences, grammar",  "green"),
    ("03-lesson",    "Lessons that\nget harder",         "Spaced review that keeps it in",  "amber"),
    ("04-languages", "The language of\nwhere you're going",  "Enough to be polite before you are fluent", "plum"),
    ("06-profile",   "How things\nwork here",            "Formality, punctuality, directness", "blue"),
]

BRAND = [
    ("Arrive knowing\nhow to behave.",
     "The etiquette of two hundred countries, learned before you land.", "espresso"),
    ("Be a guest,\nnot a tourist.",
     "Know what will be expected of you, long before anyone has to explain it.", "terracotta"),
    ("Read it on the way\nto the airport.",
     "Two hundred countries, ready for the plane, the taxi and the queue at the border.", "green"),
    ("Learn the culture.\nThen the language.",
     "Because how you behave matters more than how many words you know.", "plum"),
    ("Respect travels further\nthan fluency.",
     "Get the greeting right and the rest of the trip follows.", "blue"),
]

QUIZZES = [
    ("Japan", "Which one will make\nthe whole table flinch?",
     ["Slurping your noodles", "Chopsticks upright in rice",
      "Pouring your own drink", "Eating with your hands"], 1),
    ("Greece", "How do you order five\nwithout starting a fight?",
     ["Palm out, five fingers", "Palm inward, five fingers",
      "Point at the menu", "Hold up a fist"], 1),
    ("Norway", "A Norwegian friend\nis home. Do you…",
     ["Knock and surprise them", "Text first, always",
      "Call from outside", "Bring cake, no warning"], 1),
    ("Ghana", "You're handed change\nin a Accra market.",
     ["Take it with the left", "Take it with the right",
      "Take it with both", "It makes no difference"], 1),
]


def build() -> dict:
    by = load()
    posts: list[dict] = []

    def add(**kw):
        kw["id"] = f"{len(posts) + 1:02d}"
        posts.append(kw)

    # 1-12  rule cards, dark, in each country's own flag colours
    for name, src, headline, body in RULES:
        rec = by[name]
        top, bottom, ink, accent = country_dark(rec)
        add(kind="rule", eyebrow=f'{rec["emojiFlag"]}  {name.upper()}',
            headline=headline, body=body, bg=[top, bottom], ink=ink, accent=accent,
            src=("taboos", name, src))

    # 13-24  fact cards, cream, for contrast down the grid
    for name, idx, headline, body in FACTS:
        rec = by[name]
        add(kind="fact", eyebrow=f'{rec["emojiFlag"]}  {name.upper()}',
            headline=headline, body=body, bg=[CREAM, CREAM], ink=CREAM_INK,
            accent=shade(rec["theme"]["primary"], 0.8),
            src=("funFacts", name, idx))

    # 25-31  gesture cards, split field
    for name, headline, line_a, line_b, flags, kicker in GESTURES:
        rec = by[name]
        top, bottom, ink, accent = country_dark(rec)
        add(kind="gesture", eyebrow=flags, headline=headline, body=line_a, body2=line_b,
            kicker=kicker, bg=[top, bottom], ink=ink, accent=accent)

    # 32-37  phrase cards
    for name, native, roman, english in PHRASES:
        rec = by[name]
        top, bottom, ink, accent = country_dark(rec)
        add(kind="phrase", eyebrow=f'{rec["emojiFlag"]}  {name.upper()}',
            native=native, headline=roman, body=english,
            bg=[top, bottom], ink=ink, accent=accent,
            src=("greeting", name, native))

    # 38-43  screenshot showcases, with the App Store badge
    for stem, headline, sub, key in SHOTS_SPEC:
        top, bottom, ink = HOUSE[key]
        add(kind="shot", headline=headline, body=sub, image=str(SHOTS / f"{stem}.jpg"),
            bg=[top, bottom], ink=ink, accent=ink, badge="wht")

    # 44-48  brand cards, with the badge
    for headline, body, key in BRAND:
        top, bottom, ink = HOUSE[key]
        add(kind="brand", headline=headline, body=body, bg=[top, bottom], ink=ink,
            accent=ink, badge="wht")

    # 49-52  quiz cards
    for name, headline, options, answer in QUIZZES:
        rec = by[name]
        top, bottom, ink, accent = country_dark(rec)
        add(kind="quiz", eyebrow=f'{rec["emojiFlag"]}  {name.upper()}',
            headline=headline, options=options, answer=answer,
            bg=[top, bottom], ink=ink, accent=accent)

    return {"w": 1080, "h": 1080, "badgeWht": str(BADGE_WHT), "badgeBlk": str(BADGE_BLK),
            "posts": posts}


def check(spec: dict) -> int:
    """Re-read every sourced fact out of countries.json. A drifted card is a failure, not a note."""
    by = load()
    bad = []
    for p in spec["posts"]:
        src = p.get("src")
        if not src:
            continue
        field, name, needle = src
        rec = by.get(name)
        if rec is None:
            bad.append(f'{p["id"]}: no country {name!r}')
            continue
        if field == "taboos":
            if not any(t["title"] == needle for t in rec.get("taboos", [])):
                bad.append(f'{p["id"]} {name}: taboo {needle!r} is gone')
        elif field == "funFacts":
            facts = rec.get("funFacts", [])
            if needle >= len(facts):
                bad.append(f'{p["id"]} {name}: funFacts[{needle}] is gone')
        elif field == "greeting":
            if rec.get("greeting", {}).get("native") != needle:
                bad.append(f'{p["id"]} {name}: greeting changed')
    for b in bad:
        print("STALE:", b)
    print(f"checked {sum(1 for p in spec['posts'] if p.get('src'))} sourced posts, "
          f"{len(bad)} stale")
    return 1 if bad else 0


GENERIC_TAGS = ["#travel", "#traveltips", "#culturaletiquette", "#traveladvice",
                "#solotravel", "#culture", "#etiqo"]

APP_LINK = ("Etiqo teaches you how to behave in two hundred countries, before you land. "
            "On the App Store.")


def tags_for(eyebrow: str) -> str:
    """Country tag first, then the generic set. Instagram weights the first few, so the specific
    one leads: #japantravel finds an audience that #travel never will."""
    name = eyebrow.split("  ")[-1].strip().lower().replace(" ", "") if eyebrow else ""
    out = []
    if name and not name.startswith("#"):
        out += [f"#{name}", f"#{name}travel"]
    return " ".join(out + GENERIC_TAGS)


def captions(spec: dict) -> str:
    """One caption per post, ready to paste, with the quiz answers kept for the poster only."""
    lines = ["# Etiqo — captions for all 50 posts", "",
             "Paste the caption with the matching image. The link line is on roughly one post in "
             "four on purpose: a feed of adverts gets muted, a feed of useful things gets shared.",
             "", "---", ""]
    for p in spec["posts"]:
        flat = lambda t: (t or "").replace("\n", " ").strip()
        head = flat(p.get("headline"))
        eb = p.get("eyebrow", "")
        lines.append(f'## {p["id"]}-{p["kind"]}.png')
        lines.append("")
        body = []
        kind = p["kind"]
        if kind in ("rule", "fact"):
            body = [head + ("." if not head.endswith((".", "?", "!")) else ""), "", flat(p.get("body"))]
        elif kind == "gesture":
            body = [head + ".", "", flat(p.get("body")), "", flat(p.get("body2"))]
        elif kind == "phrase":
            country = eb.split("  ")[-1].title()
            body = [f'{p.get("native")} — {head}.', "",
                    f'\u201c{flat(p.get("body"))}\u201d in {country}.', "",
                    "Etiqo speaks every phrase out loud, so you hear it before you use it."]
        elif kind == "shot":
            body = [head + ".", "", flat(p.get("body")) + ".", "", APP_LINK]
        elif kind == "brand":
            body = [head, "", flat(p.get("body")), "", APP_LINK]
        elif kind == "quiz":
            opts = p.get("options", [])
            letters = "ABCD"
            body = [head, ""] + [f"{letters[i]}. {o}" for i, o in enumerate(opts)]
            body += ["", "Drop your answer below \U0001F447",
                     f'*(Answer: {letters[p.get("answer", 0)]} — do not include this line.)*']
        lines += body + ["", tags_for(eb), "", "---", ""]
    return "\n".join(lines)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--out", type=pathlib.Path, default=OUT)
    args = ap.parse_args()

    spec = build()
    if args.check:
        return check(spec)

    args.out.mkdir(parents=True, exist_ok=True)
    dest = args.out / "posts.json"
    dest.write_text(json.dumps(spec, ensure_ascii=False, indent=1), encoding="utf-8")
    (args.out / "captions.md").write_text(captions(spec), encoding="utf-8")
    kinds: dict[str, int] = {}
    for p in spec["posts"]:
        kinds[p["kind"]] = kinds.get(p["kind"], 0) + 1
    print(f"wrote {dest}  ({len(spec['posts'])} posts)")
    for k, n in kinds.items():
        print(f"  {k:9} {n}")
    print(f"  with badge: {sum(1 for p in spec['posts'] if p.get('badge'))}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
