#!/usr/bin/env python3
"""Apply the content-safety patches to countries.json, or report what would happen.

    python3 Tools/applycontentpatch.py <patchdir>            # dry run, changes nothing
    python3 Tools/applycontentpatch.py <patchdir> --apply
    python3 Tools/applycontentpatch.py <patchdir> --apply --drop drops.json

**Matching does not trust the `jsonPath` field.** An agent-authored path like `modules[0]['body']`
is a second description of the same edit, and the two can disagree; a path that is subtly wrong
would either crash or, worse, write to the wrong field. Instead every edit is located by searching
that country's record for its exact `before` string. Byte-for-byte or not at all.

The three outcomes are reported separately because they mean different things:

- **matched once** — safe, applied.
- **not found** — the `before` was retyped rather than copied, or the field was already edited by an
  earlier patch in this run. The edit is DROPPED. This is the failure mode that silently ships the
  risk, so it is counted loudly rather than logged quietly.
- **matched more than once** — the same sentence appears twice in one country. Replacing all of them
  is usually right and occasionally not, so these are applied but listed individually for review.
"""

from __future__ import annotations

import argparse
import collections
import json
import pathlib
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
COUNTRIES = REPO / "Etiqo" / "Resources" / "countries.json"


def walk_replace(node, before: str, after: str) -> int:
    """Replace whole-string equality only, recursively. Returns how many nodes changed.

    Whole-string rather than substring, deliberately. A substring replace on a 6MB corpus is how you
    turn "the fine is 500 dirhams" into a mangled sentence somewhere else that happened to contain
    the same clause.
    """
    hits = 0
    if isinstance(node, dict):
        for k, v in node.items():
            if isinstance(v, str):
                if v == before:
                    node[k] = after
                    hits += 1
            else:
                hits += walk_replace(v, before, after)
    elif isinstance(node, list):
        for i, v in enumerate(node):
            if isinstance(v, str):
                if v == before:
                    node[i] = after
                    hits += 1
            else:
                hits += walk_replace(v, before, after)
    return hits


def count_occurrences(node, needle: str) -> int:
    """How many whole-string matches exist, without mutating anything."""
    n = 0
    if isinstance(node, dict):
        for v in node.values():
            n += (v == needle) if isinstance(v, str) else count_occurrences(v, needle)
    elif isinstance(node, list):
        for v in node:
            n += (v == needle) if isinstance(v, str) else count_occurrences(v, needle)
    return n


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("patchdir", type=pathlib.Path)
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--drop", type=pathlib.Path,
                    help="JSON list of {id, before} the verifiers rejected")
    args = ap.parse_args()

    data = json.loads(COUNTRIES.read_text(encoding="utf-8"))
    by_id = {c["id"]: c for c in data}

    dropped_keys = set()
    if args.drop and args.drop.exists():
        for d in json.loads(args.drop.read_text(encoding="utf-8")):
            dropped_keys.add((d.get("id"), d.get("before")))

    edits = []
    for f in sorted(args.patchdir.glob("slice-*.json")):
        try:
            edits.extend(json.loads(f.read_text(encoding="utf-8")))
        except json.JSONDecodeError as e:
            print(f"!! {f.name} is not valid JSON: {e}", file=sys.stderr)
            return 1

    applied = missing = multi = skipped = 0
    lens = collections.Counter()
    problems: list[str] = []

    for e in edits:
        cid, before, after = e.get("id"), e.get("before"), e.get("after")
        if not cid or before is None or after is None:
            problems.append(f"malformed edit: {json.dumps(e)[:120]}")
            continue
        if (cid, before) in dropped_keys:
            skipped += 1
            continue
        country = by_id.get(cid)
        if country is None:
            problems.append(f"{cid}: no such country id")
            missing += 1
            continue
        if before == after:
            skipped += 1
            continue

        n = count_occurrences(country, before)
        if n == 0:
            missing += 1
            problems.append(f"{cid} [{e.get('lens','?')}]: before not found — {before[:70]!r}")
            continue
        if n > 1:
            multi += 1
            problems.append(f"{cid}: before appears {n}x, all replaced — {before[:60]!r}")

        if args.apply:
            walk_replace(country, before, after)
        applied += 1
        lens[e.get("lens", "?")] += 1

    print(f"{'APPLIED' if args.apply else 'DRY RUN'}: {len(edits)} edits read")
    print(f"  matched and {'applied' if args.apply else 'appliable'}: {applied}")
    print(f"  before-string NOT FOUND (dropped):   {missing}")
    print(f"  matched more than once:              {multi}")
    print(f"  skipped (verifier-rejected or noop): {skipped}")
    if lens:
        print("  by lens: " + ", ".join(f"{k}={v}" for k, v in lens.most_common()))

    if problems:
        print(f"\n{len(problems)} things to look at:")
        for p in problems[:60]:
            print(f"  {p}")
        if len(problems) > 60:
            print(f"  ... and {len(problems) - 60} more")

    if args.apply:
        # Same formatting the file already uses, so the diff is only the content that changed.
        COUNTRIES.write_text(
            json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        print(f"\nwrote {COUNTRIES}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
