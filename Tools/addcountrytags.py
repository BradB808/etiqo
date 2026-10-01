#!/usr/bin/env python3
"""Composite a country-attribution tag onto finished reels.

A reel that states a cultural rule has to say WHOSE rule it is. Several sets shipped without that:
the set 7 templates only drew an eyebrow for three of their eleven layouts, the set 8 scenes drew
none at all, and the multi-country flagwall and map reels showed six flags with no names beside them.

This composites the tag onto the existing video rather than re-rendering from source, so nothing
else about an already-approved reel changes.
"""

import json, pathlib, subprocess, sys, shutil

ROOT = pathlib.Path(__file__).resolve().parent.parent
BRAND = pathlib.Path.home() / "Coding" / "Etiqo_Social Media Posts_Brand"
SCRATCH = pathlib.Path("/private/tmp/claude-501/-Users-bradb-Coding/"
                       "04214f2e-61f2-4d94-be40-48d2a34f577d/scratchpad")
TAGGER = SCRATCH / "tagoverlay"
FFMPEG = "/opt/homebrew/bin/ffmpeg"


def flag_to_name():
    d = json.loads((ROOT / "Etiqo" / "Resources" / "countries.json").read_text())
    rows = d if isinstance(d, list) else d.get("countries", d)
    return {r["emojiFlag"]: r["name"] for r in rows if r.get("emojiFlag")}


def name_to_flag():
    d = json.loads((ROOT / "Etiqo" / "Resources" / "countries.json").read_text())
    rows = d if isinstance(d, list) else d.get("countries", d)
    return {r["name"]: r["emojiFlag"] for r in rows if r.get("emojiFlag")}


def targets():
    """(key, mode, label, country) for everything that states a cultural rule.

    Keyed by (folder, id): bare ids collide across folders, which silently left
    Reels-Styles-Clean/41 untagged because Reels-Scenes/41 answered to the same key first.
    """
    out = []
    f2n = flag_to_name()
    sys.path.insert(0, str(ROOT / "Tools"))

    # Sets 7 and 8 — one country each, straight from the render specs.
    for spec in (".reels7.json", ".reels8.json"):
        p = ROOT / "Tools" / spec
        if not p.exists():
            continue
        for r in json.loads(p.read_text())["reels"]:
            out.append((("STYLES", r["id"]), "single", r["country"], r["country"]))
    # 41 is the boarding-pass reel kept from an earlier cut, so it is in neither current spec.
    out.append((("STYLES", "41"), "single", "Paraguay", "Paraguay"))

    # The MORE posts batch. Its twenty stills already draw their own tag at render time, so only the
    # reels are composited here.
    p9 = ROOT / "Tools" / ".reels9.json"
    if p9.exists():
        for r in json.loads(p9.read_text())["reels"]:
            out.append((("MORE", r["id"]), "single", r["country"], r["country"]))

    # The older sets carried the country in an `eyebrow` string like "🇰🇷  SOUTH KOREA". The emoji is
    # the reliable half: resolve it to a real name so the spelling matches the app's own data.
    # Six reels from the deleted BigArt set were moved into Reels-Ollie and their ids COLLIDE with
    # the sign reels there — 01-face is Japan while 01-sign is Sweden. Keyed by full stem so the
    # wrong country cannot be stamped on them again.
    import socialreels6
    for r in socialreels6.build()["reels"]:
        eb = (r.get("eyebrow") or "").strip()
        name = f2n.get(eb.split()[0]) if eb else None
        if name:
            out.append((("OLLIE", f'{r["id"]}-{r["tpl"]}'), "single", name, name))

    import socialreels, socialreels3, socialreels4
    for mod, tag in ((socialreels, "REELS"), (socialreels3, "OLLIE"), (socialreels4, "SCENES")):
        for r in mod.build()["reels"]:
            eb = (r.get("eyebrow") or "").strip()
            if eb:
                name = f2n.get(eb.split()[0])
                if name:
                    out.append(((tag, r["id"]), "single", name, name))
                continue
            flags = r.get("flags") or (r.get("props") or {}).get("flags")
            if not flags:
                continue                  # promo reel, states no cultural rule
            names = [n for n in (f2n.get(f, "") for f in flags) if n]
            if names:
                out.append(((tag, r["id"]), "multi", "  ·  ".join(names), ""))
    return out


FOLDER_KEY = {"Reels": "REELS", "Reels-Ollie": "OLLIE", "Reels-Scenes": "SCENES",
              "Reels-Styles-Clean": "STYLES", "MORE posts": "MORE"}


def main():
    # Optional file filter, so a single missed reel can be fixed without re-encoding the rest.
    only = set(sys.argv[1:])
    if not TAGGER.exists():
        print("build Tools/tagoverlay first", file=sys.stderr)
        return 1
    tmp = SCRATCH / "tags"
    tmp.mkdir(parents=True, exist_ok=True)

    by_id = {}
    for key, mode, label, country in targets():
        by_id[key] = (mode, label, country)

    done, skipped = 0, []
    for mp4 in sorted(BRAND.rglob("*.mp4")):
        rel = mp4.relative_to(BRAND)
        folder = rel.parts[0] if len(rel.parts) > 1 else ""
        stem_id = mp4.stem.split("-")[0]
        if folder not in FOLDER_KEY:
            continue
        # Full stem first: ids are not unique inside a folder that has had files moved into it.
        key = (FOLDER_KEY[folder], mp4.stem)
        if key not in by_id:
            key = (FOLDER_KEY[folder], stem_id)
        if only and mp4.name not in only:
            continue
        if key not in by_id:
            skipped.append(str(rel))
            continue
        mode, label, country = by_id[key]
        png = tmp / f"{folder}_{stem_id}.png"
        n2f = name_to_flag()
        cmd = [str(TAGGER), str(png), mode, label, country or "", "112", n2f.get(country, "")]
        subprocess.run(cmd, check=True)
        outv = tmp / mp4.name
        subprocess.run([FFMPEG, "-v", "error", "-i", str(mp4), "-i", str(png),
                        "-filter_complex", "overlay=0:0",
                        "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p",
                        "-b:v", "12M", "-maxrate", "14M", "-bufsize", "20M",
                        "-r", "30", "-an", str(outv), "-y"], check=True)
        shutil.move(str(outv), str(mp4))
        done += 1
        print(f"  tagged {rel}  ->  {label}")
    print(f"\ntagged {done} reels")
    if skipped:
        print(f"left alone ({len(skipped)}): no cultural rule stated, or no spec entry")
        for s in skipped:
            print("   ", s)
    return 0


if __name__ == "__main__":
    sys.exit(main())
