#!/usr/bin/env python3
"""Spec for the thirty art-first reels. Rendered by Tools/reels6/main.swift.

Inverted from the earlier sets: the artwork fills the frame and the words drop to a subtitle bar,
so the FRAME has to carry the idea. Every template is either two characters doing something to each
other, one face big enough to read across a room, or a flag at nine hundred points.
"""
from __future__ import annotations
import argparse, json, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from socialposts import HOUSE, country_dark, load, mix  # noqa: E402

OUT = pathlib.Path.home() / "Coding" / "Social Media Posts" / "All Posts" / "Reels-BigArt"

P = lambda skin,hair,hairC,shirt: {"skin":skin,"hair":hair,"hairC":hairC,"shirt":shirt}
S = ["#F2C9A0","#E0A878","#C98A5E","#A2683F","#6E4526"]
H = ["#2A1B14","#4A2C1A","#7A4A24","#1B1B20","#8E6A3A"]
T = ["#C0512B","#1F5F4F","#2F4A6B","#7A3350","#B07013","#3E4A57"]

REELS = [
 # face — Ollie huge, expression is the post
 ("face","Japan","Chopsticks upright?\nThe table goes quiet.","It recreates an offering to the dead",{"start":"neutral","end":"shocked"}),
 ("face","Norway","Don't ring the bell\nunannounced","Home is fully off duty here",{"start":"neutral","end":"worried"}),
 ("face","Ghana","Give with the right hand","The left is the bathroom hand, and being left-handed is no excuse",{"start":"thinking","end":"delighted"}),
 ("face","Greece","Never split the bill","Paying for the table is a matter of honour",{"start":"neutral","end":"worried"}),
 ("face","Türkiye","Never refuse the tea","Turks drink more per person than any nation on earth",{"start":"thinking","end":"delighted"}),
 ("face","Brazil","👌 is not OK here","It's an obscene insult, roughly the middle finger",{"start":"neutral","end":"shocked"}),
 # greet — two people, the correct greeting
 ("greet","Japan","Bow. Don't shake.","Mirror the depth of their bow and lower your eyes",{"greet":"bow","flag":"🇯🇵","floor":"#6B4B31"}),
 ("greet","Thailand","Palms together, head down","The wai. The height of your hands signals their status",{"greet":"palms","flag":"🇹🇭","floor":"#7A5233"}),
 ("greet","India","Namaste works everywhere","Hello, goodbye, thank you and sorry, in one move",{"greet":"palms","flag":"🇮🇳","floor":"#6B4B31"}),
 ("greet","Ethiopia","Bow, hand on the chest","A mark of respect to elders, and immediately well received",{"greet":"bow","flag":"🇪🇹","floor":"#5C4028"}),
 ("greet","Netherlands","Three kisses. Right cheek first.","Two is a half-finished greeting",{"greet":"wave","flag":"🇳🇱","floor":"#6B4B31"}),
 ("greet","Fiji","Bula.","One word, said constantly, and it means far more than hello",{"greet":"wave","flag":"🇫🇯","floor":"#7A5233"}),
 # tabletwo — two diners, one gets it wrong
 ("tabletwo","South Korea","Never pour your own","Fill everyone else's glass and someone will fill yours",{"props":["plate","glass","cutlery"]}),
 ("tabletwo","Japan","Never pass food chopstick to chopstick","It mirrors a funeral rite. Put it on their plate instead",{"props":["bowl","chopsticksRest","cup"]}),
 ("tabletwo","Georgia","Don't clink the memorial toast","Taken standing, in silence, and without touching glasses",{"props":["plate","glass"]}),
 ("tabletwo","Ethiopia","Right hand only","Eating or passing with the left is immediately visible",{"props":["plate","bread"]}),
 ("tabletwo","France","Bread goes on the table","Not on your plate. And never start before the host",{"props":["plate","bread","glass"]}),
 ("tabletwo","Kazakhstan","Never put bread face down","Bread is treated with real reverence here",{"props":["bread","plate","cup"]}),
 # bigflag — one enormous flag
 ("bigflag","Nepal","The only flag that isn't a rectangle","Two stacked crimson pennants, with the geometry in the constitution",{"flag":"🇳🇵"}),
 ("bigflag","Cambodia","The only flag with a building on it","Angkor Wat, right in the middle",{"flag":"🇰🇭"}),
 ("bigflag","Denmark","The oldest flag still in use","The Dannebrog is said to have fallen out of the sky in 1219",{"flag":"🇩🇰"}),
 ("bigflag","Switzerland","One of only two square flags","The other is the Vatican's",{"flag":"🇨🇭"}),
 ("bigflag","South Africa","Six colours, one flag","The anthem moves through five of the country's languages too",{"flag":"🇿🇦"}),
 # street — vendor and customer
 ("street","Morocco","Greet before you haggle","Rushing straight to a price is the rude part",{}),
 ("street","Ghana","Right hand for the money","Handing change with the left reads as a deliberate insult",{}),
 ("street","Türkiye","The tea comes first","Refusing the glass reads as refusing the conversation",{}),
 ("street","Vietnam","Both hands, and a small bow","For money, cards and anything handed to someone older",{}),
 # doorstep — shoes off at the door
 ("doorstep","Norway","Shoes off. Always.","Walking past the hallway in outdoor shoes marks you instantly",{}),
 ("doorstep","Japan","The genkan is where outside stops","Shoes off on the step, never past it",{}),
 ("doorstep","South Korea","Look for the shoes by the door","And copy whatever everyone else has done",{}),
]

def build():
    by = load(); out=[]
    for i,(tpl,country,head,sub,extra) in enumerate(REELS, start=1):
        rec = by[country]
        top,bot,ink,accent = country_dark(rec)
        r={"id":f"{i:02d}","tpl":tpl,"bg":[top,bot],"accent":accent,
           "eyebrow":f'{rec["emojiFlag"]}  {country.upper()}',"headline":head,"line1":sub}
        # A cast drawn from the index, so no two reels put the same two people on screen.
        r["a"]=P(S[i%5],["short","bun","curly","cap","long"][i%5],H[i%5],T[i%6])
        r["b"]=P(S[(i+2)%5],["long","short","bun","curly","cap"][(i+3)%5],H[(i+1)%5],T[(i+3)%6])
        if tpl=="tabletwo": r["cloth"]=mix(rec["theme"]["primary"],"#FFFFFF",0.62)
        r.update(extra)
        out.append(r)
    return {"w":1080,"h":1920,"fps":30,"reels":out}

def main():
    ap=argparse.ArgumentParser(); ap.add_argument("--out",type=pathlib.Path,default=OUT)
    a=ap.parse_args(); a.out.mkdir(parents=True,exist_ok=True)
    spec=build()
    (a.out/"reels6.json").write_text(json.dumps(spec,ensure_ascii=False,indent=1),encoding="utf-8")
    caps=["# Etiqo — captions for the 30 art-first reels","",
          "Add a trending sound in the app before posting.","","---",""]
    gen="#travel #traveltips #culturaletiquette #traveladvice #solotravel #culture #etiqo"
    for r in spec["reels"]:
        nm=r["eyebrow"].split("  ")[-1].strip().lower().replace(" ","")
        h=r["headline"].replace("\n"," ")
        caps+=[f'## {r["id"]}-{r["tpl"]}.mp4',"",h+(""if h[-1] in ".?!" else "."),"",r["line1"]+".","",
               f"#{nm} #{nm}travel "+gen,"","---",""]
    (a.out/"captions.md").write_text("\n".join(caps),encoding="utf-8")
    k={}
    for r in spec["reels"]: k[r["tpl"]]=k.get(r["tpl"],0)+1
    print(f'wrote {a.out/"reels6.json"}  ({len(spec["reels"])} reels)')
    for x,v in sorted(k.items()): print(f"  {x:9} {v}")
    return 0

if __name__=="__main__": sys.exit(main())
