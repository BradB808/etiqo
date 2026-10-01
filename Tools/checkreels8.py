#!/usr/bin/env python3
"""Validate agent-mined reel content against the app's own data before anything is rendered.

The content for set 8 was mined and checked by language agents. Agents are good at this and still
occasionally produce a fact that is not in the file, a phrase that belongs to a different country,
or copy that drifts back into feature-speak. Rendering is 40 videos and several minutes, and a bad
claim in marketing is worse than a wasted render, so everything is re-checked here mechanically.
"""

import json, pathlib, re, sys, unicodedata

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / "Etiqo" / "Resources" / "countries.json"
CONTENT = ROOT / "Tools" / ".reels8-content.json"

# Rejected by the owner: the copy is about arriving somewhere well, never about the product.
BANNED = [r"\bfree\b", r"\bno account\b", r"\bsign[- ]?up\b", r"\bno tracking\b", r"\bno ads\b",
          r"\b119 languages\b", r"\bdownload\b", r"\bapp\b", r"\boffline\b", r"\bpaywall\b"]

# The boarding pass derives its greeting from the country record when the content pass did not
# supply one, so here we only require that the record HAS a phrase to derive.
NEEDS_PHRASE = {"seal", "arch"}
DERIVES_PHRASE = {"ticket"}
NEEDS_WORDS = {"kinetic"}
NEEDS_PAIR = {"wipe"}
NEEDS_NOTE = {"postcard"}


def norm(s):
    """Strip accents and case so a romanisation can be matched loosely against the record."""
    s = unicodedata.normalize("NFKD", s)
    return "".join(c for c in s if not unicodedata.combining(c)).lower().strip(" .,!?'")


def main():
    d = json.loads(DATA.read_text())
    rows = d if isinstance(d, list) else d.get("countries", d)
    by_name = {r["name"]: r for r in rows}

    items = json.loads(CONTENT.read_text())["reels"]
    errs, warns = [], []
    seen_country, seen_id = set(), set()

    for it in items:
        tag = f"{it.get('id','??')} {it.get('country','?')} [{it.get('tpl','?')}]"
        name, tpl = it.get("country"), it.get("tpl")

        if name not in by_name:
            errs.append(f"{tag}: not a country in countries.json")
            continue
        rec = by_name[name]
        if name in seen_country:
            errs.append(f"{tag}: duplicate country")
        seen_country.add(name)
        if it["id"] in seen_id:
            errs.append(f"{tag}: duplicate id")
        seen_id.add(it["id"])

        head, line1 = it.get("headline", ""), it.get("line1", "")
        if "\n" not in head:
            errs.append(f"{tag}: headline has no line break")
        for ln in head.split("\n"):
            if len(ln) > 32:
                errs.append(f"{tag}: headline line {len(ln)} chars: {ln!r}")
        if not (80 <= len(line1) <= 190):
            errs.append(f"{tag}: line1 is {len(line1)} chars (want 80-190)")

        for pat in BANNED:
            for field in (head, line1, it.get("note", ""), " ".join(it.get("words", []))):
                if re.search(pat, field, re.I):
                    errs.append(f"{tag}: banned copy {pat} in {field[:60]!r}")

        if tpl in NEEDS_PHRASE:
            ph = it.get("phrase", "")
            if not ph:
                errs.append(f"{tag}: {tpl} needs a phrase")
            else:
                pool = [norm(p.get("roman", "")) for p in rec.get("phrases", [])]
                pool += [norm(p.get("native", "")) for p in rec.get("phrases", [])]
                pool.append(norm((rec.get("bestPhrase") or {}).get("roman", "")
                                 if isinstance(rec.get("bestPhrase"), dict) else ""))
                if norm(ph) not in [p for p in pool if p]:
                    errs.append(f"{tag}: phrase {ph!r} is not in this country's phrases")
        if tpl in DERIVES_PHRASE:
            ph = it.get("phrase", "")
            pool = [norm(p.get("roman", "")) for p in rec.get("phrases", [])]
            pool += [norm(p.get("native", "")) for p in rec.get("phrases", [])]
            if ph and norm(ph) not in [p for p in pool if p]:
                errs.append(f"{tag}: phrase {ph!r} is not in this country's phrases")
            if not ph and not rec.get("phrases"):
                errs.append(f"{tag}: no phrase supplied and none to derive from the record")
        if tpl in NEEDS_WORDS:
            w = it.get("words", [])
            if not (4 <= len(w) <= 6):
                errs.append(f"{tag}: kinetic needs 4-6 words, got {len(w)}")
            for x in w:
                if len(x) > 11:
                    errs.append(f"{tag}: kinetic word too long: {x!r}")
        if tpl in NEEDS_PAIR and not (it.get("wrong") and it.get("right")):
            errs.append(f"{tag}: wipe needs wrong and right")
        if tpl in NEEDS_NOTE and not it.get("note"):
            errs.append(f"{tag}: postcard needs a note")

        # The claim should be traceable. Look for a decent word overlap with SOMETHING in the record.
        blob = norm(json.dumps(rec, ensure_ascii=False))
        key = [w for w in re.findall(r"[a-z]{5,}", norm(line1))
               if w not in ("before", "should", "against", "without", "people", "someone", "always",
                            "instead", "country", "little", "rather", "expect", "arrive")]
        hits = sum(1 for w in set(key) if w in blob)
        if key and hits / len(set(key)) < 0.30:
            warns.append(f"{tag}: only {hits}/{len(set(key))} content words trace back to the record")

    print(f"checked {len(items)} items")
    for w in warns:
        print("  WARN ", w)
    for e in errs:
        print("  ERROR", e)
    print(f"\n{len(errs)} errors, {len(warns)} warnings")
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())
