#!/usr/bin/env python3
"""Spec for the scene reel set. Rendered by Tools/reels4/main.swift.

The variety pass. Ollie carries four of these; the rest are carried by a drawn place — a cabin, a
laid table, a departure board, a passport being stamped, an entryway, a market — or by the flags,
which are the one piece of artwork Etiqo already owns two hundred of.

    python3 Tools/socialreels4.py
    swiftc -O Tools/ollie.swift Tools/scenes.swift Tools/reels4/main.swift -o /tmp/reels4
    /tmp/reels4 "$HOME/Coding/Social Media Posts/Reels-Scenes/reels4.json" \\
                "$HOME/Coding/Social Media Posts/Reels-Scenes"
"""

from __future__ import annotations

import argparse
import json
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from socialposts import BADGE_WHT, HOUSE, SHOTS, country_dark, load, mix  # noqa: E402

OUT = pathlib.Path.home() / "Coding" / "Social Media Posts" / "Reels-Scenes"

REELS: list[tuple] = [

    # ---- a laid table -------------------------------------------------------------------------
    ("table", "South Korea", dict(
        headline="Never pour\nyour own drink",
        props=["plate", "glass", "cutlery"],
        line1="Drinking is a mutual act here. Fill everyone else's glass and someone will fill "
              "yours — and use both hands for an elder.")),
    ("table", "Japan", dict(
        headline="Never blow your nose\nat the table",
        props=["bowl", "chopsticksRest", "cup"],
        line1="Sniffing is tolerated. Clearing your nose in front of food is not. Step out to the "
              "bathroom.")),
    ("table", "Georgia", dict(
        headline="Don't clink through\nthe memorial toast",
        props=["plate", "glass", "cutlery"],
        line1="It is taken standing, in silence, and without touching glasses. It is the one toast "
              "of the night nobody talks through.")),
    ("table", "Russia", dict(
        headline="Don't sit at the\ncorner of the table",
        props=["plate", "cutlery", "bread"],
        line1="Unmarried guests get moved away from it. The corner seat is said to keep you single "
              "for seven years.")),
    ("table", "Greece", dict(
        headline="It's Greek coffee,\nnot Turkish",
        props=["cup", "plate"],
        line1="The name carries the weight of 1922 and Cyprus. The correction will be immediate, "
              "and good-natured.")),
    ("table", "India", dict(
        headline="Never refuse\nprasad",
        props=["plate", "cup"],
        line1="It is food that has been offered and blessed, so turning it down rejects the "
              "blessing rather than the sweet. Take it in your right hand.")),
    ("table", "Turkmenistan", dict(
        headline="Never lay bread\nface down",
        props=["bread", "plate", "cup"],
        line1="Çörek is sworn on, shared, and never wasted. Binning a crust or dropping a loaf "
              "genuinely upsets people.")),
    ("table", "France", dict(
        headline="Keep your voice down\nin a restaurant",
        props=["plate", "cutlery", "glass"],
        line1="Volume is the tourist giveaway. A table that carries across the room earns silent "
              "hostility nobody will ever mention.")),

    # ---- a wall of flags ----------------------------------------------------------------------
    ("flagwall", None, dict(
        house="terracotta", cols=4, highlight=-1,
        flags=["🇸🇦", "🇦🇪", "🇶🇦", "🇴🇲", "🇧🇭", "🇰🇼", "🇯🇴", "🇾🇪"],
        headline="Right hand only,\nright across the Gulf",
        line1="Give, receive and eat with the right. The left is reserved for bathroom hygiene, "
              "and being left-handed is not an excuse.")),
    ("flagwall", None, dict(
        house="blue", cols=3, highlight=-1,
        flags=["🇯🇵", "🇰🇷", "🇳🇴", "🇫🇮", "🇹🇷", "🇮🇳"],
        headline="Shoes off,\nevery time",
        line1="In all six, walking into a home in outdoor shoes marks you as oblivious. Look for "
              "the shoes by the door and copy.")),
    ("flagwall", None, dict(
        house="plum", cols=3, highlight=-1,
        flags=["🇷🇺", "🇺🇦", "🇬🇪", "🇦🇲", "🇰🇿", "🇵🇱"],
        headline="Count the stems\nbefore you knock",
        line1="Even numbers of flowers are for funerals across this whole region. Buy three, five "
              "or seven.")),
    ("flagwall", None, dict(
        house="green", cols=4, highlight=-1,
        flags=["🇦🇪", "🇴🇲", "🇶🇦", "🇲🇦", "🇹🇳", "🇯🇴", "🇧🇳", "🇲🇻"],
        headline="Don't eat in the street\nduring Ramadan",
        line1="Eating, drinking or smoking in public during daylight is an offence in several of "
              "these, and rude in all of them.")),
    ("flagwall", None, dict(
        house="amber", cols=3, highlight=-1,
        flags=["🇪🇹", "🇹🇭", "🇯🇵", "🇮🇷", "🇳🇵"],
        headline="Five countries.\nFive different years.",
        line1="Ethiopia runs seven years behind, Thailand counts from the Buddhist era, and Nepal "
              "uses Bikram Sambat.")),
    ("flagwall", None, dict(
        house="espresso", cols=4, highlight=-1,
        flags=["🇬🇭", "🇪🇹", "🇪🇬", "🇮🇳", "🇵🇰", "🇲🇳", "🇸🇳", "🇲🇦"],
        headline="The left hand\nis the wrong hand",
        line1="Money, food, gifts, documents. All of it moves with the right in every one of "
              "these.")),

    # ---- the departure board ------------------------------------------------------------------
    ("board", "Iceland", dict(word="ICELAND",
                              headline="Beer was illegal here\nuntil 1989",
                              line1="1 March is still marked as Bjórdagurinn — Beer Day.")),
    ("board", "Malta", dict(word="MALTA",
                            headline="Older than\nthe pyramids",
                            line1="The Ġgantija temples on Gozo went up around 3600 BC — before "
                                  "Giza, and before Stonehenge.")),
    ("board", "Austria", dict(word="AUSTRIA",
                              headline="The snow globe\nwas invented here",
                              line1="Vienna, 1900, by Erwin Perzy. His family's workshop still "
                                    "makes them there by hand.")),
    ("board", "Czechia", dict(word="CZECHIA",
                              headline="The word 'robot'\nwas invented here",
                              line1="Coined in Prague for Karel Čapek's 1920 play R.U.R., from "
                                    "robota — forced labour.")),
    ("board", "Luxembourg", dict(word="LUXEMBOURG",
                                 headline="A landlocked country\nwith a space law",
                                 line1="In 2017 it gave companies ownership of what they extract "
                                       "in space.")),

    # ---- the passport stamp -------------------------------------------------------------------
    ("stamp", "Japan", dict(word="JAPAN",
                            headline="Forty rules\nbefore you land",
                            line1="Greetings, the table, dress, gestures, money and the local "
                                  "rules worth knowing.")),
    ("stamp", "Brazil", dict(word="BRAZIL",
                             headline="The only country to\nplay every World Cup",
                             line1="And the only one to have won five.")),
    ("stamp", "Egypt", dict(word="EGYPT",
                            headline="95% of Egyptians live\non 5% of Egypt",
                            line1="Packed along the Nile and its delta. The rest is desert.")),
    ("stamp", "Peru", dict(word="PERU",
                           headline="Three thousand\nkinds of potato",
                           line1="First domesticated near Lake Titicaca, thousands of years ago.")),
    ("stamp", None, dict(word="SEALED", house="terracotta",
                         headline="Read a country.\nEarn the stamp.",
                         line1="Etiqo gives you a passport. Finish a country's modules and its "
                               "quiz, and it gets sealed.", badge=True)),

    # ---- a route across a map -----------------------------------------------------------------
    ("map", None, dict(house="green", flags=["🇹🇭", "🇰🇭", "🇻🇳", "🇱🇦", "🇲🇾"],
                       headline="One trip.\nFive rulebooks.",
                       line1="Feet, heads, hands and chopsticks all mean different things across "
                             "these five borders.")),
    ("map", None, dict(house="plum", flags=["🇭🇷", "🇷🇸", "🇧🇦", "🇲🇪", "🇦🇱"],
                       headline="Five countries,\none very careful map",
                       line1="Borders, names and recent history are live subjects here. Listen "
                             "first and don't offer a verdict.")),
    ("map", None, dict(house="amber", flags=["🇹🇷", "🇬🇪", "🇦🇲", "🇺🇿", "🇰🇿", "🇨🇳"],
                       headline="The Silk Road,\nstill has rules",
                       line1="Bread, thresholds, toasts and tea. Six countries where hospitality "
                             "is a set of precise obligations.")),
    ("map", None, dict(house="terracotta", flags=["🇸🇳", "🇬🇭", "🇳🇬", "🇨🇮", "🇧🇯"],
                       headline="West Africa\nstarts with a greeting",
                       line1="Skipping the greeting to get to the question is the single fastest "
                             "way to get nowhere.")),
    ("map", None, dict(house="blue", flags=["🇨🇴", "🇪🇨", "🇵🇪", "🇧🇴", "🇨🇱"],
                       headline="Down the Andes,\nmind the words",
                       line1="'Indio' is a slur in four of these. Say Quechua, Aymara, Mapuche — "
                             "the specific name is always better.")),

    # ---- the app ------------------------------------------------------------------------------
    ("phone", None, dict(house="terracotta", image="01-explore", ollie=True,
                         headline="200 countries,\nbefore you land",
                         line1="The rules that actually matter", badge=True)),
    ("phone", None, dict(house="espresso", image="05-country",
                         headline="Know how\nto behave",
                         line1="Greetings, the table, dress, gestures", badge=True)),
    ("phone", None, dict(house="green", image="02-learn", ollie=True,
                         headline="A real course,\nnot a phrasebook",
                         line1="Vocabulary, sentences, grammar, script", badge=True)),
    ("phone", None, dict(house="amber", image="03-lesson",
                         headline="Lessons that\nget harder",
                         line1="Spaced review that keeps it in", badge=True)),
    ("phone", None, dict(house="blue", image="06-profile", ollie=True,
                         headline="How things\nwork here",
                         line1="Formality, punctuality, directness", badge=True)),

    # ---- the cabin ----------------------------------------------------------------------------
    ("plane", None, dict(house="espresso", ollie=True,
                         headline="It works\non the plane",
                         line1="No account, no server, no network request of its own. Etiqo opens "
                               "with no signal at all.", badge=True)),
    ("plane", None, dict(house="blue",
                         headline="Twelve hours is\nenough to prepare",
                         line1="Two hundred countries are already inside the app. Read the one "
                               "you're flying to before the wheels touch down.", badge=True)),
    ("plane", "Japan", dict(
        headline="Don't take a call\non a Japanese train",
        line1="The carriage is treated as shared quiet space. You'll get stares, and near the "
              "priority seats someone may actually ask you to stop.")),
    ("plane", "Chile", dict(
        headline="Declare the food.\nAll of it.",
        line1="Chile's agricultural inspection is one of the strictest on earth. An undeclared "
              "apple is a real fine.")),

    # ---- the entryway -------------------------------------------------------------------------
    ("door", "Norway", dict(
        headline="Shoes off.\nNon-negotiable.",
        line1="Universal here. Walking past the hallway in outdoor shoes marks you as either "
              "oblivious or deliberately rude.")),
    ("door", "Japan", dict(
        headline="The genkan is\nnot a hallway",
        line1="It's the step where outside stops. Shoes off there, and never step on it in socks "
              "you're about to wear inside.")),
    ("door", "Finland", dict(
        headline="Wash before\nyou get in",
        line1="The sauna is not a bath. Shower first, every time — and it is a place for calm "
              "rather than for a party.")),
    ("door", "Mongolia", dict(
        headline="Step over\nthe threshold",
        line1="Never on it. A ger's threshold carries the household's fortune, and treading on it "
              "insults the family.")),

    # ---- the market ---------------------------------------------------------------------------
    ("market", "Morocco", dict(
        headline="Nine thousand lanes,\nno cars",
        line1="Fes el-Bali is often called the world's largest car-free urban area. It runs on "
              "donkeys, handcarts and shouted warnings.")),
    ("market", "Türkiye", dict(
        headline="The tea is\nnot optional",
        line1="Turks drink more tea per person than any nation on earth, and refusing a glass in a "
              "shop reads as refusing the conversation.")),
    ("market", "Egypt", dict(
        headline="Haggling is\na conversation",
        line1="Rushing it, or refusing to start, is the rude part. So is quoting a price you have "
              "no intention of paying.")),
    ("market", "Ghana", dict(
        headline="Greet first.\nAsk second.",
        line1="Walking up to a stall and opening with a price marks you out instantly. Say good "
              "morning, and mean it.")),

    # ---- Ollie --------------------------------------------------------------------------------
    ("ollie", "Bhutan", dict(headline="No traffic lights\nin the capital",
                             line1="One was installed in Thimphu, everyone hated it, and it was "
                                   "taken out again.")),
    ("ollie", "Samoa", dict(headline="Samoa deleted\n30 December 2011",
                            line1="It jumped west across the date line, and that day simply never "
                                  "happened.")),
    ("ollie", "Kazakhstan", dict(headline="Every apple\nstarted here",
                                 line1="Almaty means something close to 'father of apples', and the "
                                       "wild ancestor still grows in the hills above it.")),
    ("ollie", "Uruguay", dict(headline="More mate than\nanyone on earth",
                              line1="Driving, working or jogging with a thermos wedged under one "
                                    "arm is entirely normal here.")),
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
        # Table reels get a cloth tinted from the country's own flag colour, lightened so type on
        # the plate still reads.
        if tpl == "table" and country:
            r["cloth"] = mix(by[country]["theme"]["primary"], "#FFFFFF", 0.62)
        for k, v in fields.items():
            if k == "house":
                continue
            if k == "image":
                r["image"] = str(SHOTS / f"{v}.jpg")
            elif k == "badge":
                r["badge"] = "wht"
            elif k == "ollie":
                r["ollie"] = True
            else:
                r[k] = v
        reels.append(r)
    return {"w": 1080, "h": 1920, "fps": 30, "badgeWht": str(BADGE_WHT), "reels": reels}


def captions(spec: dict) -> str:
    flat = lambda t: (t or "").replace("\n", " ").strip()
    out = ["# Etiqo — captions for the 50 scene reels", "",
           "**Add a trending audio track in the Instagram app before posting.**", "", "---", ""]
    generic = "#travel #traveltips #culturaletiquette #traveladvice #solotravel #culture #etiqo"
    for r in spec["reels"]:
        eb = r.get("eyebrow", "")
        name = eb.split("  ")[-1].strip().lower().replace(" ", "") if eb else ""
        tags = (f"#{name} #{name}travel " if name else "") + generic
        head = flat(r.get("headline"))
        out += [f'## {r["id"]}-{r["tpl"]}.mp4', "",
                head + ("." if head and head[-1] not in ".?!" else ""), "",
                flat(r.get("line1")), "", tags, "", "---", ""]
    return "\n".join(out)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=OUT)
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    spec = build()
    (args.out / "reels4.json").write_text(json.dumps(spec, ensure_ascii=False, indent=1),
                                          encoding="utf-8")
    (args.out / "captions.md").write_text(captions(spec), encoding="utf-8")
    kinds: dict[str, int] = {}
    for r in spec["reels"]:
        kinds[r["tpl"]] = kinds.get(r["tpl"], 0) + 1
    print(f'wrote {args.out / "reels4.json"}  ({len(spec["reels"])} reels)')
    for k, n in sorted(kinds.items()):
        print(f"  {k:9} {n}")
    print(f'  with Ollie: {sum(1 for r in spec["reels"] if r.get("ollie") or r["tpl"] == "ollie")}')
    return 0


if __name__ == "__main__":
    sys.exit(main())
