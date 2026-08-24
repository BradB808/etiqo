#!/usr/bin/env python3
"""Spec for the Ollie reel set. Rendered by Tools/reels3/main.swift.

Deliberately shares no content with the two earlier sets. Different countries, different rules,
different beats — the three sets have to be postable side by side without reading as reruns, so
this one is built almost entirely out of countries the first hundred posts never touched.

    python3 Tools/socialreels3.py
    swiftc -O Tools/ollie.swift Tools/reels3/main.swift -o /tmp/reels3
    /tmp/reels3 "$HOME/Coding/Social Media Posts/Reels-Ollie/reels3.json" \\
                "$HOME/Coding/Social Media Posts/Reels-Ollie"
"""

from __future__ import annotations

import argparse
import json
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from socialposts import BADGE_WHT, HOUSE, SHOTS, country_dark, load  # noqa: E402

OUT = pathlib.Path.home() / "Coding" / "Social Media Posts" / "All Posts" / "Reels-Ollie"

# (template, country|None, fields)
REELS: list[tuple] = [

    # ---- Ollie holds the rule up on a card -------------------------------------------------
    ("sign", "Sweden", dict(
        headline="Take a ticket.\nAlways take a ticket.",
        line1="Pharmacies, bakeries, government offices. Standing in a line that isn't there marks "
              "you out instantly.")),
    ("sign", "Finland", dict(
        headline="Finland is not\nScandinavian",
        line1="It's Nordic. Scandinavia is Denmark, Norway and Sweden — and Finns will correct you, "
              "politely, every time.")),
    ("sign", "Denmark", dict(
        headline="Don't tap your knife\nagainst your glass",
        line1="That's how you call the table to silence for a speech. Do it by accident and you "
              "will be expected to give one.")),
    ("sign", "Poland", dict(
        headline="Poland is\nCentral Europe",
        line1="'Eastern Europe' is a Cold War map, not a geographic one. Warsaw sits west of "
              "Vienna's longitude.")),
    ("sign", "Czechia", dict(
        headline="Don't open\nin Russian",
        line1="Some older Czechs learned it at school and none of them chose to. Try English, or "
              "just 'dobrý den'.")),
    ("sign", "Austria", dict(
        headline="Austrians are\nnot Germans",
        line1="Different country, different history, different accent. And leave The Sound of Music "
              "out of it — most Austrians have never seen it.")),
    ("sign", "Switzerland", dict(
        headline="No noise after 10pm.\nNone on Sunday.",
        line1="Drilling, mowing, even a loud washing machine. Building rules here are enforced by "
              "neighbours, and they do enforce them.")),
    ("sign", "Singapore", dict(
        headline="Don't bring in\nchewing gum to sell",
        line1="Personal quantities are fine. Importing it to sell is not, and the rule is real "
              "rather than the joke it's become.")),
    ("sign", "Mongolia", dict(
        headline="Never step on\na ger's threshold",
        line1="Step over it. The threshold carries the household's fortune, and treading on it is "
              "an insult to the family.")),
    ("sign", "Kazakhstan", dict(
        headline="Never put bread\nface down",
        line1="Or in the bin. Bread is treated with real reverence here — leftover pieces are set "
              "aside, never thrown out.")),
    ("sign", "Bhutan", dict(
        headline="The gho and kira\naren't costumes",
        line1="They're national dress, worn daily and required in official buildings. Wearing one "
              "as a novelty lands badly.")),
    ("sign", "Malta", dict(
        headline="Maltese is not\na dialect of Arabic",
        line1="It's the only Semitic language written in the Latin alphabet, and the only one that "
              "is an official language of the EU.")),

    # ---- something goes wrong, Ollie recoils, then it flips right ---------------------------
    ("react", "Cambodia", dict(
        headline="Never step over\nsomeone's food",
        wrong="Stepping over a person,\ntheir legs or their meal.",
        right="Walk around. Or ask them\nto move, and wait.",
        line1="")),
    ("react", "Samoa", dict(
        headline="Don't step over\nanyone on the mat",
        wrong="Walking across a mat where\npeople are seated.",
        right="Stoop, say 'tulou',\nand pass behind.",
        line1="")),
    ("react", "Kazakhstan", dict(
        headline="Count the flowers\nbefore you knock",
        wrong="An even number of stems.\nThose are for funerals.",
        right="Odd numbers only.\nThree, five, seven.",
        line1="")),
    ("react", "Uruguay", dict(
        headline="Never touch\nsomeone's mate",
        wrong="Stirring it, or wiping\nthe bombilla before you sip.",
        right="Drink it all, hand it back,\nsay gracias only when you're done.",
        line1="")),
    ("react", "Sri Lanka", dict(
        headline="Never turn your back\non a Buddha",
        wrong="Posing in front of a statue\nwith your back to it.",
        right="Stand beside it, facing\nthe same way.",
        line1="")),
    ("react", "Malaysia", dict(
        headline="Don't pat a child\non the head",
        wrong="A friendly ruffle of\na child's hair.",
        right="A hand on the shoulder,\nor nothing at all.",
        line1="")),
    ("react", "Jamaica", dict(
        headline="Don't put on\nthe accent",
        wrong="Trying out patois\nas a party trick.",
        right="Speak normally.\nListen more than you talk.",
        line1="")),
    ("react", "Costa Rica", dict(
        headline="Never lose your\ntemper in public",
        wrong="Raising your voice at\na driver or an official.",
        right="Stay pleasant. 'Con gusto'\ngets you further than anger.",
        line1="")),

    # ---- the globe spins and lands on a fact -------------------------------------------------
    ("spin", "Kazakhstan", dict(
        headline="The largest landlocked\ncountry on earth",
        line1="Bigger than all of Western Europe, with a population smaller than Poland's.")),
    ("spin", "Maldives", dict(
        headline="The flattest country\non earth",
        line1="Its highest natural point is under three metres above sea level.")),
    ("spin", "Ecuador", dict(
        headline="The furthest point\nfrom Earth's centre",
        line1="Not Everest. Chimborazo — because the equatorial bulge puts its summit further out.")),
    ("spin", "Bolivia", dict(
        headline="A landlocked country\nwith a navy",
        line1="Kept since 1963, patrolling Lake Titicaca and the rivers, waiting for a coast to "
              "come back.")),
    ("spin", "Cuba", dict(
        headline="Home to the smallest\nbird on earth",
        line1="The bee hummingbird: about five centimetres, about two grams, and found nowhere "
              "else.")),

    # ---- Ollie points at a list ---------------------------------------------------------------
    ("teach", "Sweden", dict(
        headline="Three ways to get\nservice wrong in Sweden",
        items=["Ignoring the number-ticket machine",
               "Clicking your fingers at staff",
               "Pointing at someone with one finger"])),
    ("teach", "Denmark", dict(
        headline="Three things that\nget you side-eye",
        items=["Jumping the number queue",
               "Boasting about money or rank",
               "Hugging someone you just met"])),
    ("teach", "Philippines", dict(
        headline="Christmas starts\non 1 September",
        items=["The '-ber months' arrive",
               "The carols start and don't stop",
               "It runs to the Feast of the Three Kings"])),
    ("teach", "Bhutan", dict(
        headline="Happiness is\nactually measured here",
        items=["There is a Gross National Happiness index",
               "There is a GNH Commission",
               "New policy is screened against it"])),
    ("teach", "Rwanda", dict(
        headline="Leave the plastic\nbags at home",
        items=["Banned outright since 2008",
               "Luggage is searched at Kigali airport",
               "Bring a cloth bag instead"])),

    # ---- flags burst out, then the shared rule -------------------------------------------------
    ("flagpop", "Malaysia", dict(
        flags=["🇲🇾", "🇼🇸", "🇲🇲", "🇱🇰"],
        headline="The head is sacred\nin all four",
        line1="Touching anyone's head, even a child's, is a real violation rather than a "
              "familiarity.")),
    ("flagpop", "United Arab Emirates", dict(
        flags=["🇦🇪", "🇸🇦", "🇶🇦", "🇴🇲", "🇧🇭"],
        headline="Keep both feet\nflat on the floor",
        line1="Across the Gulf, showing the sole of a shoe is a pointed insult. So is crossing an "
              "ankle over a knee.")),
    ("flagpop", "Sweden", dict(
        flags=["🇸🇪", "🇫🇮", "🇩🇰", "🇳🇴"],
        headline="Look for the\nnumber machine",
        line1="Across the Nordics the queue is a ticket, not a line. Walking to the counter without "
              "one is the visible foreigner move.")),
    ("flagpop", "Estonia", dict(
        flags=["🇪🇪", "🇱🇻", "🇨🇿", "🇵🇱"],
        headline="Don't open\nin Russian",
        line1="It is heard as a reminder of occupation, not as a helpful guess. English is fine.")),

    # ---- Ollie speaks -------------------------------------------------------------------------
    ("speak", "Türkiye", dict(native="Merhaba", headline="Hello",
                              line1="Turks drink more tea per person than any nation on earth.")),
    ("speak", "Fiji", dict(native="Bula", headline="Hello — and life, and health",
                           line1="One word, said constantly, and it means far more than hello.")),
    ("speak", "Mongolia", dict(native="Сайн байна уу?", headline="Sain baina uu?",
                               line1="Hello, and are you well. The two are the same question.")),
    ("speak", "Sri Lanka", dict(native="ආයුබෝවන්", headline="Ayubowan",
                                line1="'May you live long.' Said with palms together.")),
    ("speak", "Armenia", dict(native="Բարև ձեզ", headline="Barev dzez",
                              line1="Armenian has its own alphabet, invented in 405 AD and still "
                                    "in daily use.")),
    ("speak", "Samoa", dict(native="Talofa lava", headline="Hello, respectfully",
                            line1="Say it properly on the first day and everything after it is "
                                  "easier.")),

    # ---- a number counts ----------------------------------------------------------------------
    ("count", "Papua New Guinea", dict(
        number=800, suffix="+", headline="languages, in one country",
        line1="Roughly one in eight of every language still spoken on earth, in a country of about "
              "ten million people.")),
    ("count", "Rwanda", dict(
        number=60, suffix="%", headline="of Rwanda's MPs are women",
        line1="The highest share of any national legislature anywhere.")),
    ("count", "Costa Rica", dict(
        number=5, suffix="%", headline="of all known species",
        line1="On 0.03% of the world's land. Costa Rica also abolished its army in 1948.")),
    ("count", "Armenia", dict(
        number=301, suffix=" AD", headline="the first Christian state",
        line1="Armenia adopted Christianity as its official religion before anywhere else on "
              "earth.")),

    # ---- Ollie asks ---------------------------------------------------------------------------
    ("quiz", "Samoa", dict(headline="Which country deleted\na whole day?",
                           options=["Samoa", "Fiji", "Tonga", "Kiribati"], answer=0)),
    ("quiz", "Mongolia", dict(headline="The coldest capital\non earth is…",
                              options=["Reykjavík", "Ulaanbaatar", "Astana", "Helsinki"], answer=1)),
    ("quiz", "Bhutan", dict(headline="Which capital has no\ntraffic lights at all?",
                            options=["Thimphu", "Malé", "Vaduz", "Apia"], answer=0)),
    ("quiz", "Cambodia", dict(headline="Which flag has\na building on it?",
                              options=["Nepal", "Cambodia", "Portugal", "Spain"], answer=1)),

    # ---- Ollie presents the app ---------------------------------------------------------------
    ("promo", None, dict(house="terracotta", image="01-explore",
                         headline="200 countries,\nbefore you land",
                         line1="The rules that actually matter", badge=True)),
    ("promo", None, dict(house="green", image="02-learn",
                         headline="Learn the culture.\nThen the language.",
                         line1="Because how you behave matters more than the words", badge=True)),
]


def build() -> dict:
    by = load()
    reels = []
    for i, (tpl, country, fields) in enumerate(REELS, start=1):
        r: dict = {"id": f"{i:02d}", "tpl": tpl}
        if country:
            rec = by[country]
            top, bottom, ink, accent = country_dark(rec)
            r["eyebrow"] = f'{rec["emojiFlag"]}  {country.upper()}'
            r["bg"], r["ink"], r["accent"] = [top, bottom], ink, accent
        else:
            top, bottom, ink = HOUSE[fields.get("house", "terracotta")]
            r["bg"], r["ink"], r["accent"] = [top, bottom], ink, "#F5883F"
        for k, v in fields.items():
            if k == "house":
                continue
            if k == "image":
                r["image"] = str(SHOTS / f"{v}.jpg")
            elif k == "badge":
                r["badge"] = "wht"
            else:
                r[k] = v
        reels.append(r)
    return {"w": 1080, "h": 1920, "fps": 30, "badgeWht": str(BADGE_WHT), "reels": reels}


def captions(spec: dict) -> str:
    flat = lambda t: (t or "").replace("\n", " ").strip()
    out = ["# Etiqo — captions for the 50 Ollie reels", "",
           "**Add a trending audio track in the Instagram app before posting.** These render silent "
           "on purpose — the right track is whatever is trending on the day, which a file on disk "
           "cannot know.", "", "---", ""]
    generic = "#travel #traveltips #culturaletiquette #traveladvice #solotravel #culture #etiqo"
    for r in spec["reels"]:
        eb = r.get("eyebrow", "")
        name = eb.split("  ")[-1].strip().lower().replace(" ", "") if eb else ""
        tags = (f"#{name} #{name}travel " if name else "") + generic
        head = flat(r.get("headline"))
        out += [f'## {r["id"]}-{r["tpl"]}.mp4', ""]
        if r["tpl"] == "quiz":
            letters = "ABCD"
            out += [head, ""] + [f"{letters[i]}. {o}" for i, o in enumerate(r.get("options", []))]
            out += ["", "Drop your answer below 👇",
                    f'*(Answer: {letters[r.get("answer", 0)]} — do not post this line.)*']
        elif r["tpl"] == "speak":
            out += [f'{r.get("native")} — {head}.', "", flat(r.get("line1"))]
        elif r["tpl"] == "react":
            out += [head + ".", "", "❌ " + flat(r.get("wrong")), "✅ " + flat(r.get("right"))]
        elif r["tpl"] == "teach":
            out += [head, ""] + [f"• {i}" for i in r.get("items", [])]
        elif r["tpl"] == "count":
            out += [f'{r.get("number"):,}{r.get("suffix", "")} {head}.', "", flat(r.get("line1"))]
        else:
            out += [head + ("." if head and head[-1] not in ".?!" else ""), "", flat(r.get("line1"))]
        out += ["", tags, "", "---", ""]
    return "\n".join(out)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=OUT)
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    spec = build()
    (args.out / "reels3.json").write_text(json.dumps(spec, ensure_ascii=False, indent=1),
                                          encoding="utf-8")
    (args.out / "captions.md").write_text(captions(spec), encoding="utf-8")
    kinds: dict[str, int] = {}
    for r in spec["reels"]:
        kinds[r["tpl"]] = kinds.get(r["tpl"], 0) + 1
    print(f'wrote {args.out / "reels3.json"}  ({len(spec["reels"])} reels)')
    for k, n in sorted(kinds.items()):
        print(f"  {k:8} {n}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
