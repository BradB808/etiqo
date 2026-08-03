#!/usr/bin/env python3
"""Work out when each writing system row should be taught, and write it into a course file.

Usage:
    python3 Tools/stagescript.py Etiqo/Resources/course-japanese.json [--dry-run]

Why this exists rather than an authoring instruction.

The alphabet comes before the first word. That is the rule, and it is right. But scripts.json now
teaches 1509 characters, and a Japanese course that puts all 35 of its rows in the prologue asks a
learner for roughly 29 alphabet stops before their first word. Ten was already too many.

So a row is taught by the first unit whose words actually need it. That is a mechanical fact about
the content, not a judgement call, so it is computed here once instead of being hand written into
118 course files and got wrong in most of them.

Two details that are easy to get wrong and are the reason this is a script and not a one liner:

  Rows can teach multi character units. Hiragana きゃ is one taught item, not き followed by ゃ, so
  matching walks the text longest first and only falls back to single characters.

  Not every character belongs to a script. Punctuation, digits, spaces, Latin letters and the
  ideographic comma are never gated, because no syllabary teaches them and treating them as
  untaught would block a sentence for having a comma in it.
"""

import json
import sys
import unicodedata
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SCRIPTS = REPO / "Etiqo" / "Resources" / "scripts.json"

# Never gated. A zero width joiner is a real character in Sinhala conjuncts but it is a joining
# instruction rather than a letter, so it is transparent here for the same reason a space is.
TRANSPARENT = {"‍", "‌", "️"}


def is_gated(ch: str) -> bool:
    """True when a character is something a writing system row could plausibly teach."""
    if ch.isspace() or ch in TRANSPARENT:
        return False
    cat = unicodedata.category(ch)
    # P* punctuation, N* numbers, S* symbols, C* control. None of these are taught as letters.
    if cat[0] in {"P", "N", "S", "C", "Z"}:
        return False
    # Latin is the script the learner already reads, and a romanisation is never gated.
    return "LATIN" not in unicodedata.name(ch, "")


def load_rows(script_ids):
    """Every taught string from the named scripts, longest first so きゃ beats き."""
    scripts = json.loads(SCRIPTS.read_text(encoding="utf-8"))["scripts"]
    taught = []  # (text, row_id)
    for sid in script_ids:
        script = scripts.get(sid)
        if not script:
            print(f"  warning: scriptIds names {sid!r}, which scripts.json does not have")
            continue
        for row in script["rows"]:
            rid = row.get("id")
            if not rid:
                print(f"  warning: {sid} has a row with no id, skipping")
                continue
            for c in row["chars"]:
                taught.append((c["c"], rid))
    taught.sort(key=lambda t: -len(t[0]))
    return taught


def rows_needed(text: str, taught):
    """Which rows this text needs. Longest match wins, so a two character kana counts once."""
    needed, i = set(), 0
    while i < len(text):
        for form, rid in taught:
            if text.startswith(form, i):
                needed.add(rid)
                i += len(form)
                break
        else:
            i += 1
    return needed


def stage(path: Path, dry_run: bool = False) -> int:
    course = json.loads(path.read_text(encoding="utf-8"))
    script_ids = course.get("scriptIds") or []
    if not script_ids:
        print(f"{path.name}: Latin script, nothing to stage")
        return 0

    taught = load_rows(script_ids)
    all_rows = []
    for _, rid in taught:
        if rid not in all_rows:
            all_rows.append(rid)

    units = course.get("units") or []
    unit_order = {u["id"]: i for i, u in enumerate(units)}
    vocab_by_unit, sent_by_unit = {}, {}
    for v in course.get("vocab") or []:
        vocab_by_unit.setdefault(v.get("unit"), []).append(v.get("native", ""))
    for s in course.get("sentences") or []:
        sent_by_unit.setdefault(s.get("unit"), []).append(s.get("native", ""))

    # The earliest unit index that needs each row.
    first_need = {}
    for uid, idx in unit_order.items():
        text = "".join(vocab_by_unit.get(uid, []) + sent_by_unit.get(uid, []))
        for rid in rows_needed(text, taught):
            first_need[rid] = min(first_need.get(rid, idx), idx)

    # Unit 0's rows are the base inventory: they have to exist before the first word, which is what
    # the alphabet prologue is for. Everything else arrives with the unit that first needs it.
    prologue = [r for r in all_rows if first_need.get(r) == 0]
    staged = {}
    for rid, idx in first_need.items():
        if idx > 0:
            staged.setdefault(units[idx]["id"], []).append(rid)

    never = [r for r in all_rows if r not in first_need]

    for u in units:
        rows = sorted(staged.get(u["id"], []), key=all_rows.index)
        u["teachesScriptRows"] = rows
    course["prologueScriptRows"] = sorted(prologue, key=all_rows.index)

    chars_of = {}
    scripts = json.loads(SCRIPTS.read_text(encoding="utf-8"))["scripts"]
    for sid in script_ids:
        for row in scripts.get(sid, {}).get("rows", []):
            if row.get("id"):
                chars_of[row["id"]] = len(row["chars"])

    p_chars = sum(chars_of.get(r, 0) for r in prologue)
    print(f"{path.name}: {len(all_rows)} rows across {', '.join(script_ids)}")
    print(f"  prologue      {len(prologue):>3} rows, {p_chars:>4} characters")
    for u in units:
        rows = u["teachesScriptRows"]
        if rows:
            n = sum(chars_of.get(r, 0) for r in rows)
            print(f"  {u['id']:<13} {len(rows):>3} rows, {n:>4} characters   {', '.join(rows)}")
    if never:
        n = sum(chars_of.get(r, 0) for r in never)
        print(f"  not taught    {len(never):>3} rows, {n:>4} characters   (no word in this course needs them)")

    if dry_run:
        print("  dry run, nothing written")
        return 0

    path.write_text(json.dumps(course, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"  written")
    return 0


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    dry = "--dry-run" in sys.argv
    if not args:
        print(__doc__)
        sys.exit(2)
    for a in args:
        stage(Path(a), dry)
