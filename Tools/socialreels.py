#!/usr/bin/env python3
"""Write the spec for the Instagram Reel set, then hand it to makesocialreels.swift to render.

Same rule as the still posts: every fact comes out of `Etiqo/Resources/countries.json`, and the
colours come from each country's own flag-derived theme. What is different is that a reel has to
have something HAPPEN in it, so each entry names a template and the cast it needs — an actor, a
prop, a wrong version and a right version — rather than just a headline and a body.

    python3 Tools/socialreels.py
    swift Tools/makesocialreels.swift "~/Coding/Social Media Posts/Reels/reels.json" <same dir>
"""

from __future__ import annotations

import argparse
import json
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from socialposts import (BADGE_WHT, HOUSE, SHOTS, country_dark, load)  # noqa: E402

OUT = pathlib.Path.home() / "Coding" / "Social Media Posts" / "All Posts" / "Reels"

# (template, country|None, fields). Country supplies the flag, the eyebrow and the palette.
REELS: list[tuple] = [

    # ---- the flagship: the rule Etiqo is best known for, played out rather than stated ----
    ("ricebowl", "Japan", dict(
        headline="Never do this with\nyour chopsticks",
        line1="Standing them upright recreates the offering made to the dead at a funeral altar. "
              "The whole table goes quiet.")),

    # ---- wrong, then right ----
    ("xcheck", "Japan", dict(
        headline="You've been calling\npeople over wrong",
        wrong="Palm up, one finger curled.\nThat's how you call a dog.", wrongEmoji="☝️",
        right="Palm DOWN, whole hand,\nfingers scooping toward you.", rightEmoji="🤲",
        line1="Works in Japan, Korea, Thailand, Vietnam, India, Egypt, Ethiopia and Mexico.")),
    ("xcheck", "France", dict(
        headline="Don't tell a French chef\nthe meal was 👌",
        wrong="The OK ring means zero.\nWorthless. Null.", wrongEmoji="👌",
        right="Use a thumbs up, or just\nsay c'était délicieux.", rightEmoji="👍",
        line1="In Brazil the same ring is an obscene insult.")),
    ("xcheck", "Greece", dict(
        headline="How to order five\nwithout starting a fight",
        wrong="Palm out, five fingers.\nThat's the moutza — an insult.", wrongEmoji="🖐️",
        right="Turn your palm inward.\nSame five, no fight.", rightEmoji="🤚",
        line1="An open palm pushed at someone's face is the classic Greek insult.")),
    ("xcheck", "Egypt", dict(
        headline="Which hand\nyou hand it with",
        wrong="The left hand is reserved\nfor bathroom hygiene.", wrongEmoji="🤚",
        right="Money, food and gifts\nall move with the right.", rightEmoji="🫱",
        line1="The same rule runs through Ghana, Ethiopia, Morocco, Senegal and India.")),
    ("xcheck", "Morocco", dict(
        headline="Watch where\nyour shoe points",
        wrong="Ankle over knee, sole\nfacing someone. Contempt.", wrongEmoji="👞",
        right="Both feet flat, off\nthe furniture.", rightEmoji="🦶",
        line1="Shoes are unclean, so a sole aimed at a person is a pointed insult.")),
    ("xcheck", "Nigeria", dict(
        headline="Never beckon with\none finger here",
        wrong="A single crooked finger\nis how you call a dog.", wrongEmoji="☝️",
        right="Whole hand, palm down,\nfingers scooping.", rightEmoji="🤲",
        line1="And the open palm pushed forward, waka, is worse than the middle finger.")),
    ("xcheck", "Vietnam", dict(
        headline="Stop pointing\nat people",
        wrong="An index finger aimed at\na person reads as rude.", wrongEmoji="👉",
        right="Use a flat open hand,\nor a nod of the chin.", rightEmoji="🖐️",
        line1="Pointing at menus and objects is completely fine.")),
    ("xcheck", "New Zealand", dict(
        headline="Two fingers, and\nwhich way they face",
        wrong="Back of the hand outward\nis strongly offensive.", wrongEmoji="✌️",
        right="Palm outward is peace.\nSame fingers, opposite meaning.", rightEmoji="✌️",
        line1="Same rule in Britain, Australia and Ireland.")),

    # ---- a character says the rule ----
    ("bubble", "Spain", dict(
        headline="Don't walk through town\nin your swimwear",
        actor="🧑", prop="🩳",
        line1="Fine on the beach, fined off it. Several Spanish coastal towns issue real "
              "penalties for it.")),
    ("bubble", "Portugal", dict(
        headline="'Obrigado' or 'obrigada'\ndepends on you",
        actor="🧕", prop="🇵🇹",
        line1="It agrees with the speaker, not the person you're thanking. A woman says obrigada.")),
    ("bubble", "Iceland", dict(
        headline="Don't hug an Icelander\nyou just met",
        actor="🧔", prop="🤗",
        line1="It reads as invasive rather than friendly. Icelanders keep a wide personal bubble.")),
    ("bubble", "Germany", dict(
        headline="No drilling after 10pm.\nOr on a Sunday.",
        actor="🧑‍🔧", prop="🔇",
        line1="Ruhezeit is real. Neighbours call the Ordnungsamt, and repeat noise brings fines.")),
    ("bubble", "Indonesia", dict(
        headline="Never lose your\ntemper in public",
        actor="🧑", prop="😤",
        line1="Raising your voice loses you the argument and the room. Calm gets you further "
              "than being right.")),
    ("bubble", "Kenya", dict(
        headline="Don't ask a Kenyan\nwhich tribe they are",
        actor="🧑🏿", prop="🚫",
        line1="It's intrusive, politically loaded, and the answer can put the person at risk.")),
    ("bubble", "Australia", dict(
        headline="Never call a New Zealander\nAustralian",
        actor="🧑", prop="🇳🇿",
        line1="Or the reverse. It is the fastest way to lose a room in either country.")),
    ("bubble", "New Zealand", dict(
        headline="Don't perform a haka\nfor fun",
        actor="🧑", prop="🪶",
        line1="It carries real meaning. Imitating the whetero, the tongue, casually is worse "
              "again.")),
    ("bubble", "Brazil", dict(
        headline="Don't praise Argentina's\nfootball team",
        actor="🧑", prop="⚽",
        line1="Ranking Messi above Pelé in a Brazilian bar is a decision, not an observation.")),
    ("bubble", "Mexico", dict(
        headline="Mexicans are\nAmericans too",
        actor="🧑", prop="🌎",
        line1="America is a continent here. Using it to mean the US alone lands badly across "
              "Latin America.")),

    # ---- a number that counts ----
    ("count", "Indonesia", dict(
        number=17000, suffix="", prop="🏝️",
        headline="islands in Indonesia",
        line1="The world's largest archipelago. About 6,000 of them are inhabited.")),
    ("count", "Peru", dict(
        number=3000, suffix="+", prop="🥔",
        headline="varieties of potato",
        line1="All from Peru, where the plant was first domesticated near Lake Titicaca.")),
    ("count", "Colombia", dict(
        number=1900, suffix="", prop="🦜",
        headline="bird species in Colombia",
        line1="More than any other country on earth. About a fifth of the world's total.")),
    ("count", None, dict(
        number=200, suffix="", prop="🌍", house="terracotta",
        headline="countries, before you land",
        line1="Read the one you are flying to before the wheels leave the ground.", badge=True)),
    ("count", None, dict(
        number=5520, suffix="", prop="📖", house="green",
        headline="rules nobody tells you",
        line1="Greetings, the table, dress, gestures and money. The things locals never think to "
              "explain, because to them it is obvious.", badge=True)),

    # ---- same thing, different country ----
    ("versus", "France", dict(
        headline="One hand.\nThree meanings.",
        sides=[dict(flag="🇺🇸", emoji="👌", label="Great"),
               dict(flag="🇫🇷", emoji="👌", label="Zero. Worthless.", bad=True),
               dict(flag="🇧🇷", emoji="👌", label="Obscene insult", bad=True)],
        line1="Same hand. Three very different evenings.")),
    ("versus", "New Zealand", dict(
        headline="Two fingers,\ntwo outcomes",
        sides=[dict(flag="🕊️", emoji="✌️", label="Palm out: peace"),
               dict(flag="🇳🇿", emoji="✌️", label="Palm in: obscene", bad=True)],
        line1="Also Britain, Australia and Ireland.")),
    ("versus", "Russia", dict(
        headline="Whistling at\na match",
        sides=[dict(flag="🌍", emoji="😗", label="Approval, mostly"),
               dict(flag="🇷🇺", emoji="😗", label="Booing", bad=True)],
        line1="In Russia whistling is disapproval. Join the clapping instead.")),
    ("versus", "Ghana", dict(
        headline="The left hand,\ntwo continents",
        sides=[dict(flag="🇪🇺", emoji="🤚", label="Nobody notices"),
               dict(flag="🇬🇭", emoji="🤚", label="A real insult", bad=True)],
        line1="Ghana, Egypt, Ethiopia, Morocco, Senegal, India. Use the right hand.")),

    # ---- script, sound, meaning ----
    ("phrase", "Vietnam", dict(native="Xin chào", headline="Xin chao", line1="Hello",
                               line2="Etiqo speaks every phrase out loud.")),
    ("phrase", "Egypt", dict(native="السلام عليكم", headline="As-salaamu alaykum",
                             line1="Peace be upon you",
                             line2="The reply is wa alaikum as-salaam.")),
    ("phrase", "Russia", dict(native="Здравствуйте", headline="Zdravstvuyte", line1="Hello, formally",
                              line2="Worth the mouthful. The casual privet is for friends.")),
    ("phrase", "China", dict(native="你好", headline="Nǐ hǎo", line1="Hello",
                             line2="Etiqo teaches the script properly, a few characters at a time.")),
    ("phrase", "Georgia", dict(native="გამარჯობა", headline="Gamarjoba", line1="Hello",
                               line2="Georgian has its own alphabet, and no relatives anywhere.")),
    ("phrase", "Kenya", dict(native="Habari yako?", headline="Habari yako?", line1="How are you?",
                             line2="Swahili opens doors across six countries.")),

    # ---- the app itself ----
    ("phone", None, dict(house="terracotta", image="01-explore",
                         headline="200 countries,\nbefore you land",
                         line1="The rules that actually matter", badge=True)),
    ("phone", None, dict(house="espresso", image="05-country",
                         headline="Know how\nto behave",
                         line1="Greetings, the table, dress, gestures", badge=True)),
    ("phone", None, dict(house="green", image="02-learn",
                         headline="A real course,\nnot a phrasebook",
                         line1="Vocabulary, sentences, grammar, script", badge=True)),
    ("phone", None, dict(house="amber", image="03-lesson",
                         headline="Lessons that\nget harder",
                         line1="Spaced review that keeps it in", badge=True)),
    ("phone", None, dict(house="plum", image="04-languages",
                         headline="The language of\nwhere you're going",
                         line1="Enough to be polite before you are fluent", badge=True)),
    ("phone", None, dict(house="blue", image="06-profile",
                         headline="How things\nwork here",
                         line1="Formality, punctuality, directness", badge=True)),

    # ---- ask, don't tell ----
    ("quiz", "Ghana", dict(headline="You're handed change\nin Accra. Which hand?",
                           options=["Left", "Right", "Both", "Doesn't matter"], answer=1)),
    ("quiz", "Brazil", dict(headline="What does 👌\nmean in Brazil?",
                            options=["Great", "Zero", "An obscene insult", "Two, please"], answer=2)),
    ("quiz", "Japan", dict(headline="Your train is six\nminutes late. You get…",
                           options=["An apology", "A refund", "A note for your boss",
                                    "Nothing"], answer=2)),
    ("quiz", "Ethiopia", dict(headline="Which country is\nrunning seven years behind?",
                              options=["Nepal", "Ethiopia", "Iran", "Thailand"], answer=1)),

    # ---- one rule, many flags ----
    ("flagrush", "Japan", dict(flags=["🇯🇵", "🇰🇷", "🇹🇭", "🇻🇳", "🇮🇳", "🇪🇬", "🇪🇹", "🇲🇽"],
                               headline="Beckon palm DOWN\nin all eight",
                               line1="Palm up with one finger curled is how you summon an animal.")),
    ("flagrush", "Japan", dict(flags=["🇯🇵", "🇰🇷", "🇻🇳"],
                               headline="Same bowl.\nSame silence.",
                               line1="Chopsticks upright in rice recreates an offering to the dead "
                                     "in all three.")),
    ("flagrush", "Ghana", dict(flags=["🇬🇭", "🇪🇹", "🇪🇬", "🇲🇦", "🇸🇳", "🇮🇳"],
                               headline="Right hand only",
                               line1="Give, receive and eat with the right. Being left-handed is "
                                     "not an excuse.")),

    # ---- pure delight ----
    ("pop", "Nepal", dict(prop="🇳🇵", headline="The only flag\nthat isn't a rectangle",
                          line1="Two stacked crimson pennants, with the geometry for drawing it "
                                "written into the constitution.")),
    ("pop", "Iceland", dict(prop="🦟", headline="Iceland has\nno mosquitoes",
                            line1="None at all, despite Greenland and Scandinavia being thick "
                                  "with them. Nobody is quite sure why.")),
    ("pop", None, dict(prop="✈️", house="espresso", headline="Read it on the way\nto the airport",
                       line1="Two hundred countries, ready for the plane, the taxi and the queue "
                             "at the border.", badge=True)),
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
            r["bg"], r["ink"], r["accent"] = [top, bottom], ink, ink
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
    lines = ["# Etiqo — captions for all 50 reels", "",
             "**Add a trending audio track in the Instagram app before you post.** These render "
             "silent on purpose: Reels reach is driven hard by audio, and the track you want is "
             "whatever is trending the day you post, which is not something a file on disk can "
             "know.", "", "---", ""]
    generic = "#travel #traveltips #culturaletiquette #traveladvice #solotravel #culture #etiqo"
    for r in spec["reels"]:
        eb = r.get("eyebrow", "")
        name = eb.split("  ")[-1].strip().lower().replace(" ", "") if eb else ""
        tags = (f"#{name} #{name}travel " if name else "") + generic
        lines += [f'## {r["id"]}-{r["tpl"]}.mp4', ""]
        head = flat(r.get("headline"))
        if r["tpl"] == "quiz":
            letters = "ABCD"
            lines += [head, ""]
            lines += [f'{letters[i]}. {o}' for i, o in enumerate(r.get("options", []))]
            lines += ["", "Drop your answer below 👇",
                      f'*(Answer: {letters[r.get("answer", 0)]} — do not post this line.)*']
        elif r["tpl"] == "phrase":
            lines += [f'{r.get("native")} — {head}.', "", flat(r.get("line1")), "",
                      flat(r.get("line2"))]
        elif r["tpl"] == "xcheck":
            lines += [head + ".", "", flat(r.get("wrong")), "", "→ " + flat(r.get("right")), "",
                      flat(r.get("line1"))]
        elif r["tpl"] == "count":
            lines += [f'{r.get("number"):,}{r.get("suffix", "")} {head}.', "", flat(r.get("line1"))]
        else:
            lines += [head + ("." if head and head[-1] not in ".?!" else ""), "",
                      flat(r.get("line1"))]
        lines += ["", tags, "", "---", ""]
    return "\n".join(lines)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=OUT)
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    spec = build()
    (args.out / "reels.json").write_text(json.dumps(spec, ensure_ascii=False, indent=1),
                                         encoding="utf-8")
    (args.out / "captions.md").write_text(captions(spec), encoding="utf-8")
    kinds: dict[str, int] = {}
    for r in spec["reels"]:
        kinds[r["tpl"]] = kinds.get(r["tpl"], 0) + 1
    print(f'wrote {args.out / "reels.json"}  ({len(spec["reels"])} reels)')
    for k, n in sorted(kinds.items()):
        print(f"  {k:9} {n}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
