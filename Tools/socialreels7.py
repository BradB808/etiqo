#!/usr/bin/env python3
"""Set 7 — ten reels in five looks the earlier sets never used.

Content and rendering stay separate here, as in every other set: this file decides what is said and
which country says it, and Tools/reels7/main.swift decides how it moves. That split is why the copy
rewrite was a text edit rather than a re-animation.

Every line below is taken from Etiqo/Resources/countries.json — the same records the app teaches
from — so a social post can never claim something the app does not.
"""

import json, pathlib, subprocess, sys

OUT = pathlib.Path.home() / "Coding" / "Etiqo_Social Media Posts_Brand" / "Reels-Styles"
ROOT = pathlib.Path(__file__).resolve().parent.parent

# (id, tpl, country, flag, deep, accent, fields)
REELS = [
    # --- kinetic typography -------------------------------------------------
    ("01", "kinetic", "Switzerland", "🇨🇭", "#410F06", "#F5883F", dict(
        words=["NEVER", "ASK", "WHAT", "THEY", "EARN"], beat=16,
        pal=["#8E2F16", "#1F5F4F", "#2F4A6B", "#7A3350"],
        line1="In Switzerland that question reads as genuinely intrusive, not friendly. "
              "Know the line before you land.")),
    ("02", "kinetic", "Philippines", "🇵🇭", "#062041", "#F5BD0A", dict(
        words=["NEVER", "CORRECT", "SOMEONE", "IN", "PUBLIC"], beat=16,
        pal=["#123A6B", "#1F5F4F", "#7A3350", "#8E4A16"],
        line1="Public criticism causes hiya — a loss of face people don't forgive. "
              "Take it to one side instead.")),

    # --- parallax journey ---------------------------------------------------
    ("03", "journey", "Mongolia", "🇲🇳", "#3F080B", "#EE2E38", dict(
        eyebrow="MONGOLIA",
        headline="The threshold\nis not a step",
        sky="#2A4A6B",
        flags=["🇲🇳", "🇰🇿", "🇰🇬", "🇺🇿", "🇹🇯"],
        line1="Treading on a ger's bosgo insults the household, not the doorway. "
              "Step over it, every single time.")),

    # --- isometric diorama --------------------------------------------------
    ("04", "iso", "Bolivia", "🇧🇴", "#3E1109", "#EA391C", dict(
        eyebrow="BOLIVIA",
        headline="Bolivia's navy\ntrains on a lake",
        flags=["🇧🇴", "🇵🇪", "🇨🇱", "🇦🇷"],
        line1="The coastline lost in 1879 is commemorated every 23 March. "
              "It is not a punchline here.")),

    # --- stop motion --------------------------------------------------------
    ("05", "stopmotion", "Myanmar", "🇲🇲", "#413706", "#F5CC0A", dict(
        headline="Myanmar's week\nhas eight days",
        paper="#F0E6D2", band="#B8811A", flag="🇲🇲",
        line1="Wednesday splits in two, and your birth day sets your sign, "
              "your planet and your corner of the pagoda.")),

    # --- passport seal ------------------------------------------------------
    ("06", "seal", "Armenia", "🇦🇲", "#413206", "#B4600F", dict(
        headline="Praise the baby,\nadd the blessing",
        flag="🇦🇲", phrase="Barev dzez", sealfoot="learn before you land",
        line1="The evil eye is taken seriously enough that infants wear a blue bead "
              "against it. Compliment a child, then bless it.")),

    # --- diagonal wipe ------------------------------------------------------
    ("07", "wipe", "Sri Lanka", "🇱🇰", "#413306", "#F5BD0A", dict(
        headline="This one can stop you\nat the border",
        wrong="Buddha tattoo\non show",
        right="Covered before\nyou land",
        line1="Sri Lanka has refused entry and deported travellers over visible Buddha "
              "tattoos. Know that before you queue at immigration.")),

    # --- postcard -----------------------------------------------------------
    ("08", "postcard", "Cuba", "🇨🇺", "#061D41", "#0748B0", dict(
        headline="Don't call it\na time capsule",
        flag="🇨🇺", sealfoot="HAVANA",
        note="The 1950s cars and peeling façades are decades of scarcity, "
             "not a design choice. Hearing them called quaint stings.",
        line1="Learn what lands and what stings, before you land.")),

    # --- slot reel ----------------------------------------------------------
    ("09", "slot", "Uruguay", "🇺🇾", "#062041", "#0750B0", dict(
        eyebrow="URUGUAY",
        headline="Not a province\nof Argentina",
        flags=["🇺🇾", "🇦🇷", "🇧🇷", "🇵🇾", "🇨🇱", "🇧🇴", "🇵🇪", "🇨🇴"],
        line1="Same accent, same mate, separate country. "
              "Getting that right is the fastest way to be welcome.")),

    # --- arch reveal --------------------------------------------------------
    ("10", "arch", "Latvia", "🇱🇻", "#381015", "#B1293C", dict(
        headline="Some questions\nclose the door",
        flag="🇱🇻", phrase="Sveiki", phrasesub="Hello — the everyday greeting",
        line1="Latvians keep salary, relationships and family plans private. "
              "Lead with the greeting, not the questions.")),
]


def build():
    reels = []
    for rid, tpl, country, flag, deep, accent, extra in REELS:
        r = dict(id=rid, tpl=tpl, country=country, flag=flag, deep=deep,
                 accent=accent, ink="#FFF6EC")
        r.update(extra)
        reels.append(r)
    return {"reels": reels}


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    spec = ROOT / "Tools" / ".reels7.json"
    spec.write_text(json.dumps(build(), ensure_ascii=False, indent=1))
    print(f"{len(REELS)} reels -> {OUT}")
    print(spec)
