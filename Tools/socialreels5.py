#!/usr/bin/env python3
"""Spec for the twenty device reels. Rendered by Tools/reels5/main.swift.

Every one carries the App Store badge, so the whole risk is twenty identical phones on twenty
coloured fields. The device is staged eight ways instead: square on, tilted, turned in space with a
visible side edge, doubled, held in a hand, orbited by flags, dropped into a drawn scene, and
cropped so close the screen fills the frame.
"""
from __future__ import annotations
import argparse, json, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from socialposts import BADGE_WHT, HOUSE, SHOTS  # noqa: E402

OUT = pathlib.Path.home() / "Coding" / "Etiqo_Social Media Posts_Brand" / "Reels-AppStore"

# (style, house, shot, headline, sub, extras)
REELS = [
 ("straight","terracotta","01-explore","Arrive knowing\nhow to behave","The etiquette of two hundred countries",{}),
 ("tilt","espresso","05-country","Know what's expected\nbefore you get there","Greetings, the table, dress, gestures",{}),
 ("turn","green","02-learn","Enough language\nto be polite","Vocabulary, sentences, grammar, script",{}),
 ("spot","amber","03-lesson","Learn it in the\ndeparture lounge","Ninety seconds is a lesson",{}),
 ("bokeh","plum","04-languages","The language of\nwhere you're going","Enough to be polite before you are fluent",{}),
 ("straight","blue","06-profile","How things\nwork here","Formality, punctuality, directness, personal space",{}),
 ("flags","terracotta","01-explore","Two hundred countries.\nOne rulebook each.","The things locals never think to explain",
  {"flags":["🇯🇵","🇮🇹","🇬🇭","🇧🇷","🇳🇴","🇹🇭","🇲🇦","🇰🇷"]}),
 ("duo","espresso","05-country","Learn the culture.\nThen the language.","How you behave matters more than the words",
  {"image2":"02-learn"}),
 ("hand","green","03-lesson","Read the country\non the way to it","Short enough for a taxi queue",{}),
 ("closeup","blue","01-explore","Be a guest,\nnot a tourist","Know the rules before you need them",{}),
 ("tilt","plum","02-learn","The script, taught\nproperly","Hiragana arrives a few characters at a time",{}),
 ("turn","amber","04-languages","Say hello\nlike you mean it","The greeting decides the next ten minutes",{}),
 ("plane","espresso","05-country","Read it on the way\nto the airport","Land knowing how to behave",{}),
 ("market","terracotta","01-explore","Ready before you're\nstanding there","The rules you need at the stall, not after it",{}),
 ("flags","blue","06-profile","Compare two countries\nat a glance","Formality, punctuality, directness, personal space",
  {"flags":["🇫🇮","🇧🇷","🇯🇵","🇪🇸","🇩🇪","🇲🇽"]}),
 ("bokeh","green","03-lesson","Nothing is tested\nbefore it's taught","Which sounds obvious, and is the thing most apps get wrong",{}),
 ("spot","plum","02-learn","Not a phrasebook.\nA real course.","Vocabulary, sentences, grammar, and a route through them",{}),
 ("straight","amber","04-languages","Respect travels further\nthan fluency","Get the greeting right and the rest of the trip follows",{"ollie":True}),
 ("hand","terracotta","06-profile","Then a quiz,\nonce you've earned it","Learn a country properly and it gets stamped",{"ollie":True}),
 ("closeup","espresso","01-explore","Don't be the one\nwho gets it wrong","The mistakes people remember long after you leave",{}),
 # The launch announcement. Flags scroll behind, the phone lands, confetti fires on the beat.
 ("launch","terracotta","01-explore","Etiqo is live\non the App Store","Learn the cultural etiquette and phrases before you land, in 200 countries",
  {"flags":["🇯🇵","🇮🇹","🇬🇭","🇧🇷","🇳🇴","🇹🇭","🇲🇦","🇰🇷","🇮🇳","🇫🇷","🇪🇬","🇲🇽","🇻🇳","🇬🇷","🇪🇹","🇹🇷","🇵🇹","🇰🇪","🇨🇴","🇮🇸","🇳🇱","🇵🇪","🇸🇪","🇦🇪","🇰🇭","🇫🇯","🇨🇱","🇩🇰","🇲🇳","🇱🇰"],
   "screens":["01-explore","07-brief","02-learn","03-lesson","05-country"]}),
]

def build():
    out=[]
    for i,(style,house,shot,head,sub,extra) in enumerate(REELS, start=1):
        top,bot,ink = HOUSE[house]
        r={"id":f"{i:02d}","style":style,"bg":[top,bot],"ink":ink,"accent":"#F5883F",
           "headline":head,"line1":sub,"image":str(SHOTS/f"{shot}.jpg")}
        if "screens" in extra:
            r["screens"] = [str(SHOTS / f"{n}.jpg") for n in extra["screens"]]
        for k,v in extra.items():
            if k == "screens": continue
            r["image2"]=str(SHOTS/f"{v}.jpg") if k=="image2" else r.get("image2")
            if k!="image2": r[k]=v
        if "image2" in r and r["image2"] is None: del r["image2"]
        out.append(r)
    return {"w":1080,"h":1920,"fps":30,"badgeWht":str(BADGE_WHT),"reels":out}

def main():
    ap=argparse.ArgumentParser(); ap.add_argument("--out",type=pathlib.Path,default=OUT)
    a=ap.parse_args(); a.out.mkdir(parents=True,exist_ok=True)
    spec=build()
    (a.out/"reels5.json").write_text(json.dumps(spec,ensure_ascii=False,indent=1),encoding="utf-8")
    caps=["# Etiqo — captions for the 20 App Store reels","",
          "Every one carries the badge. Add a trending sound in the app before posting.","","---",""]
    for r in spec["reels"]:
        h=r["headline"].replace("\n"," ")
        caps+=[f'## {r["id"]}-{r["style"]}.mp4',"",h+(""if h[-1] in ".?!" else "."),"",r["line1"]+".","",
               "Etiqo teaches you how to behave in two hundred countries, before you land. On the App Store.","",
               "#travel #traveltips #culturaletiquette #traveladvice #solotravel #travelprep #etiqo","","---",""]
    (a.out/"captions.md").write_text("\n".join(caps),encoding="utf-8")
    styles={}
    for r in spec["reels"]: styles[r["style"]]=styles.get(r["style"],0)+1
    print(f'wrote {a.out/"reels5.json"}  ({len(spec["reels"])} reels)')
    for k,v in sorted(styles.items()): print(f"  {k:9} {v}")
    return 0

if __name__=="__main__": sys.exit(main())
