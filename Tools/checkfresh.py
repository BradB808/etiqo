#!/usr/bin/env python3
"""Verify a new batch of social content is genuinely new, and genuinely from the app.

The owner's two hard requirements for this batch:
  1. nothing repeats a rule or custom already published, and
  2. nothing is invented — every claim comes from Etiqo/Resources/countries.json.

Language agents mined and cross-checked the batch already. They are good at this and still
occasionally return a plausible fact that is not in the file, or two items from different regional
agents teaching the same custom in different countries. This re-checks both mechanically, because
"we already posted that" is the kind of mistake a follower notices and the author never does.
"""

import json, pathlib, re, sys, unicodedata
from collections import Counter

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / "Etiqo" / "Resources" / "countries.json"
USED = ROOT / "Tools" / ".used-content.json"

# What was banned is FEATURE-SPEAK about the product, not the words themselves. "Fed free the whole
# way" describes the Arbaeen pilgrimage and is exactly the kind of fact these posts exist for, so
# "free" is only a problem when it is selling the app.
BANNED = [r"\balways free\b", r"\bfree (app|forever|to use|download)\b", r"\bfor free\b",
          r"\bno account\b", r"\bsign[- ]?up\b", r"\bno tracking\b", r"\bno ads\b",
          r"\b119 languages\b", r"\bdownload\b", r"\bthe app\b", r"\boffline\b"]

# Words too generic to signal that two items teach the same thing.
STOP = set("""the a an and or but of to in on at for with from by is are be as it its this that
these those you your they their them his her not never always often here there when while what
which who how why all any some more most other another each every before after during over under
again once than then too very can will just should now people someone something anything nothing
country countries local locals travel traveller visitor guest host hosts expect usual reads
""".split())


def norm(s):
    s = unicodedata.normalize("NFKD", s or "")
    return "".join(c for c in s if not unicodedata.combining(c)).lower()


def keywords(s):
    return {w for w in re.findall(r"[a-z]{4,}", norm(s)) if w not in STOP}


def main(path):
    items = json.loads(pathlib.Path(path).read_text())
    items = items.get("items") or items.get("reels") or items
    used = json.loads(USED.read_text())
    d = json.loads(DATA.read_text())
    rows = d if isinstance(d, list) else d.get("countries", d)
    by_name = {r["name"]: r for r in rows}

    # Every published headline+body as a keyword set, for near-duplicate detection.
    used_sets = [(u[1], keywords(u[2] + " " + u[3])) for u in used]

    errs, warns = [], []
    seen_country, seen_topic, seen_id = set(), {}, set()

    for it in items:
        tag = f"{it.get('id','??')} {it.get('country','?')}"
        name = it.get("country")

        if it["id"] in seen_id:
            errs.append(f"{tag}: duplicate id")
        seen_id.add(it["id"])
        if name not in by_name:
            errs.append(f"{tag}: not a country in countries.json"); continue
        rec = by_name[name]
        if name in seen_country:
            errs.append(f"{tag}: country used twice in this batch")
        seen_country.add(name)

        # Cross-country custom duplication inside the batch.
        t = norm(it.get("topic", "")).strip()
        if t:
            if t in seen_topic:
                errs.append(f"{tag}: same custom as {seen_topic[t]} (topic {t!r})")
            else:
                seen_topic[t] = tag

        # Near-duplicate of anything already published.
        mine = keywords(it.get("headline", "") + " " + it.get("line1", ""))
        for ucountry, uset in used_sets:
            if not mine or not uset:
                continue
            overlap = len(mine & uset) / len(mine)
            if overlap >= 0.55:
                errs.append(f"{tag}: {int(overlap*100)}% keyword overlap with an existing piece "
                            f"({ucountry}) — likely the same custom")
                break
            if overlap >= 0.42:
                warns.append(f"{tag}: {int(overlap*100)}% overlap with an existing piece ({ucountry})")
                break

        head, line1 = it.get("headline", ""), it.get("line1", "")
        if "\n" not in head:
            errs.append(f"{tag}: headline has no line break")
        for ln in head.split("\n"):
            if len(ln) > 32:
                errs.append(f"{tag}: headline line {len(ln)} chars: {ln!r}")
        if not (80 <= len(line1) <= 190):
            errs.append(f"{tag}: line1 is {len(line1)} chars (want 80-190)")
        for pat in BANNED:
            if re.search(pat, head + " " + line1, re.I):
                errs.append(f"{tag}: banned copy {pat}")

        # The claim has to be traceable to this country's record.
        blob = norm(json.dumps(rec, ensure_ascii=False))
        src = it.get("source_text", "")
        if src:
            frag = norm(src)[:60]
            if frag and frag not in blob:
                key = keywords(src)
                hits = sum(1 for w in key if w in blob)
                if not key or hits / len(key) < 0.55:
                    errs.append(f"{tag}: source_text does not trace to the record")
        else:
            errs.append(f"{tag}: no source_text")

        key = keywords(line1)
        hits = sum(1 for w in key if w in blob)
        if key and hits / len(key) < 0.30:
            warns.append(f"{tag}: only {hits}/{len(key)} content words trace back to the record")

    kinds = Counter(i.get("kind") for i in items)
    print(f"checked {len(items)} items  {dict(kinds)}")
    for w in warns:
        print("  WARN ", w)
    for e in errs:
        print("  ERROR", e)
    print(f"\n{len(errs)} errors, {len(warns)} warnings")
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "Tools/.fresh70.json"))
