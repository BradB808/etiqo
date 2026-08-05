#!/usr/bin/env python3
"""Make simulator captures uploadable to App Store Connect, and prove they are.

`xcrun simctl io screenshot` writes RGBA. App Store Connect rejects any screenshot carrying an
alpha channel with `ERROR ITMS-90717`, and it does so at upload time rather than at review, so a
set that looks fine on disk fails at the last step. This flattens onto opaque white and then
re-reads every file to verify, because the failure mode of a converter that silently no-ops is a
rejection you discover an hour later.

    python3 Tools/prepshots.py <indir> <outdir>

Uses sips, which ships with macOS. No pillow, no dependencies.
"""

from __future__ import annotations

import pathlib

import struct
import subprocess
import sys

# Read off the live App Store Connect media manager on 5 August 2026, not from documentation.
# The 6.9" slot serves the 6.5", 6.7" and 6.9" displays from one upload, and Apple scales every
# smaller iPhone size down from it, so this is the only set that has to exist.
ACCEPTED_69 = {
    (1260, 2736), (2736, 1260),
    (1320, 2868), (2868, 1320),
    (1290, 2796), (2796, 1290),
}

MAX_SCREENSHOTS = 10


def png_info(path: pathlib.Path) -> tuple[int, int, int]:
    """(width, height, colour_type) straight from the IHDR chunk. Colour type 6 is RGBA, 2 is RGB."""
    with path.open("rb") as f:
        if f.read(8) != b"\x89PNG\r\n\x1a\n":
            raise ValueError(f"{path.name} is not a PNG")
        f.read(4)
        if f.read(4) != b"IHDR":
            raise ValueError(f"{path.name} has no IHDR")
        w, h, _depth, colour = struct.unpack(">IIBB", f.read(10))
    return w, h, colour


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2
    indir, outdir = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    outdir.mkdir(parents=True, exist_ok=True)

    sources = sorted(p for p in indir.glob("*.png"))
    if not sources:
        print(f"no PNGs in {indir}")
        return 1

    # sips has no working switch for this: `--setProperty hasAlpha false` exits 13 on a PNG. Core
    # Graphics does, via the same `noneSkipLast` trick already used for the app icon, so the flatten
    # is delegated to flattenshots.swift and this script's job is to VERIFY the result. Checking is
    # the point: a converter that silently no-ops looks identical on disk to one that worked.
    repo = pathlib.Path(__file__).resolve().parent
    subprocess.run(
        ["swift", str(repo / "flattenshots.swift"), str(indir), str(outdir)],
        check=True,
    )

    ok, problems = [], []
    for src in sources:
        dst = outdir / src.name
        if not dst.exists():
            problems.append((src.name, 0, 0, -1, ["was not produced by flattenshots.swift"]))
            continue

        w, h, colour = png_info(dst)
        issues = []
        if colour in (4, 6):
            issues.append(f"still has alpha (colour type {colour})")
        if (w, h) not in ACCEPTED_69:
            issues.append(f"{w}x{h} is not an accepted 6.9\" size")
        (problems if issues else ok).append((dst.name, w, h, colour, issues))

    print(f"{'file':<22} {'size':>12}  {'colour':>6}  status")
    print("-" * 62)
    for name, w, h, colour, issues in ok + problems:
        kind = {2: "RGB", 6: "RGBA", 0: "gray", 4: "gray+a", 3: "indexed"}.get(colour, str(colour))
        status = "OK" if not issues else "; ".join(issues)
        print(f"{name:<22} {w}x{h:>6}  {kind:>6}  {status}")

    print()
    if len(ok) > MAX_SCREENSHOTS:
        print(f"NOTE: {len(ok)} valid files, but App Store Connect takes at most {MAX_SCREENSHOTS}.")
    print(f"{len(ok)} uploadable, {len(problems)} rejected." if problems
          else f"All {len(ok)} uploadable. Only the first 3 appear on the install sheet.")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
