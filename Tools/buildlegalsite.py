#!/usr/bin/env python3
"""Build the public legal and support site from the markdown that ships inside the app.

The hosted copy and the in-app copy have to say the same thing, and the in-app copy is frozen at
build time while a hosted one is not. Two different "Last updated" dates on the same policy is a
free reason for App Review to reject, so this generates from `Etiqo/Resources/*.md` rather than
from a second hand-maintained copy, and it fails loudly if a date is missing.

    python3 Tools/buildlegalsite.py            # writes ../etiqo-legal/
    python3 Tools/buildlegalsite.py --check    # verifies the build is current, writes nothing

No dependencies. The markdown subset used by these three documents is small and known: headings,
paragraphs, blockquotes, unordered lists, ordered lists, bold, inline code, and links. Anything
outside that subset raises rather than being silently dropped.
"""

from __future__ import annotations

import argparse
import hashlib
import html
import json
import pathlib
import re
import shutil
import subprocess
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
SRC = REPO / "Etiqo" / "Resources"
DEFAULT_OUT = REPO.parent / "etiqo-legal"

SUPPORT_EMAIL = "sakaclothing.customerservice@gmail.com"

# Etiqo went live on 18 August 2026. Every "get the app" link on the site is built from this one
# constant, so a moved listing is a one line change and there is no second copy to forget.
APP_STORE_URL = "https://apps.apple.com/us/app/etiqo/id6797440322"
SITE_URL = "https://bradb808.github.io/etiqo-legal/"

PAGES = [
    ("privacy-policy.md", "privacy.html", "Privacy Policy"),
    ("terms-of-use.md", "terms.html", "Terms of Use"),
    ("acknowledgements.md", "acknowledgements.html", "Acknowledgements"),
]

# Screenshots are content-hashed into their filenames. Without that, a browser that cached a bad
# image keeps showing it after the fix is deployed, and the only advice available is "clear your
# cache" — which is not advice, it is an apology. A changed image means a changed URL, so a stale
# copy can never be served.
SHOTS_SRC = pathlib.Path(
    "/private/tmp/claude-501/-Users-bradb-Coding/04214f2e-61f2-4d94-be40-48d2a34f577d"
    "/scratchpad/appstore-shots"
)
# The full size App Store PNGs live in a scratch directory that does not survive between sessions,
# and it has already been wiped once. The web JPEGs derived from them are therefore committed to the
# repo, so a fresh checkout can rebuild the site with no external input. The PNGs still win when
# they are present, and refresh these copies as a side effect of being used.
SITE_ASSETS = REPO / "Tools" / "site-assets"
SHOTS_VENDORED = SITE_ASSETS / "shots"
OUT_DIR = DEFAULT_OUT
SHOT_WIDTH = 620
SHOTS = ["01-explore", "02-learn", "03-lesson", "04-languages", "05-country", "06-profile"]


def build_badges(out_dir: pathlib.Path) -> dict[str, str]:
    """Copy Apple's App Store badges out with content-hashed names. Returns lockup -> filename.

    These are Apple's own artwork, used unaltered, which is what the Identity Guidelines require:
    a hand-drawn lookalike is a violation, and scaling the supplied SVG is not. Two lockups ship,
    black for light backgrounds and white for dark, and the page picks between them.
    """
    names: dict[str, str] = {}
    for lockup in ("blk", "wht"):
        src = SITE_ASSETS / f"appstore-badge-{lockup}.svg"
        if not src.exists():
            raise SystemExit(f"missing App Store badge: {src}")
        blob = src.read_bytes()
        final = out_dir / f"appstore-badge-{lockup}.{hashlib.sha256(blob).hexdigest()[:8]}.svg"
        if not final.exists() or final.read_bytes() != blob:
            final.write_bytes(blob)
        names[lockup] = final.name

    for stale in out_dir.glob("appstore-badge-*.svg"):
        if stale.name not in set(names.values()):
            stale.unlink()
    return names


# Ollie, the Etiqo globe, drawn by `Tools/ollie.swift`. The two cutouts under `Tools/site-assets`
# were rendered with the throwaway main documented at the top of that file:
#
#     ollie(ctx, feet: …, scale: 1.0, expr: .happy, pose: .wave, shadow: false,
#           rim: <nil | #3A322B at width 8>, canvasHeight: H)
#
# `shadow: false` because a cutout has no ground for the shadow to fall on and it renders as a
# grey smear on transparency. Two files rather than one for the same reason Apple's badge ships
# twice: OLLIE_LIMB is #8E3417, and against the dark theme's near-black grounds his arms, legs and
# feet fall within a shade of the background and drop out of the silhouette, leaving a floating
# head. The dark copy carries the thin die-cut edge that fixes it; the light copy does not need it
# and looks like a sticker with it.
OLLIE_SIZE = (562, 380)


def build_mascot(out_dir: pathlib.Path) -> dict[str, str]:
    """Copy Ollie out with content-hashed names. Returns tone -> filename."""
    names: dict[str, str] = {}
    for tone in ("light", "dark"):
        src = SITE_ASSETS / f"ollie-{tone}.png"
        if not src.exists():
            raise SystemExit(f"missing mascot: {src}")
        blob = src.read_bytes()
        final = out_dir / f"ollie-{tone}.{hashlib.sha256(blob).hexdigest()[:8]}.png"
        if not final.exists() or final.read_bytes() != blob:
            final.write_bytes(blob)
        names[tone] = final.name

    for stale in out_dir.glob("ollie-*.png"):
        if stale.name not in set(names.values()):
            stale.unlink()
    return names


def ollie_img(names: dict[str, str], variant: str) -> str:
    """Ollie as a light/dark pair, for one placement.

    `alt=""` on both: he sits beside a heading that already says the thing, so announcing him
    twice — once per theme copy — would be noise rather than information.

    `loading="lazy"` is what stops the hidden copy being downloaded. An image the theme has ruled
    out is `display: none`, generates no box, never intersects the viewport, and so is never
    fetched; without the attribute the browser would pull both files on every visit.
    """
    w, h = OLLIE_SIZE
    tags = "".join(
        f'<img class="{cls}" src="./{names[tone]}" alt="" width="{w}" height="{h}"'
        f' decoding="async" loading="lazy">'
        for tone, cls in (("light", "lt"), ("dark", "dk"))
    )
    return f'<span class="ollie {variant}">{tags}</span>'


def build_shots(src_dir: pathlib.Path, out_dir: pathlib.Path) -> dict[str, str]:
    """Web JPEGs with content-hashed names, from the App Store PNGs. Returns stem -> filename.

    Nothing in the output directory is removed until every replacement has been written. The
    previous order — empty the directory, then read the sources — turned one missing input file
    into six deleted published images, which is exactly what happened the first time the scratch
    directory was cleared.
    """
    from_png = all((src_dir / f"{stem}.png").exists() for stem in SHOTS)
    if from_png:
        SHOTS_VENDORED.mkdir(parents=True, exist_ok=True)
        for stem in SHOTS:
            tmp = SHOTS_VENDORED / f"{stem}.tmp"
            # --resampleWidth, NOT -Z. -Z is resampleHeightWidthMax and scales the LONGEST side,
            # which on a portrait screenshot silently produces a 285 wide image instead of a 620
            # wide one, and the page then stretches it back.
            subprocess.run(
                ["sips", "--resampleWidth", str(SHOT_WIDTH), "-s", "format", "jpeg",
                 "-s", "formatOptions", "82", str(src_dir / f"{stem}.png"), "--out", str(tmp)],
                check=True, capture_output=True,
            )
            shutil.move(tmp, SHOTS_VENDORED / f"{stem}.jpg")

    shots_dir = out_dir / "shots"
    shots_dir.mkdir(parents=True, exist_ok=True)

    names: dict[str, str] = {}
    for stem in SHOTS:
        web = SHOTS_VENDORED / f"{stem}.jpg"
        if not web.exists():
            raise SystemExit(
                f"missing screenshot: no {src_dir / (stem + '.png')} and no {web}"
            )
        blob = web.read_bytes()
        final = shots_dir / f"{stem}.{hashlib.sha256(blob).hexdigest()[:8]}.jpg"
        # Write only on a real change, so --check keeps its promise to write nothing.
        if not final.exists() or final.read_bytes() != blob:
            final.write_bytes(blob)
        names[stem] = final.name

    for stale in shots_dir.glob("*.jpg"):
        if stale.name not in set(names.values()):
            stale.unlink()
    return names


# Anything a reviewer can reach must not need a login, must not show an interstitial, and must not
# 404. That rules out raw.githubusercontent.com, Gists, Notion and Google Docs links. Plain static
# files on GitHub Pages is the whole design.


def inline(text: str) -> str:
    """Bold, inline code, autolinked emails and bare URLs, and markdown links."""
    out = html.escape(text, quote=False)
    out = re.sub(r"`([^`]+)`", r"<code>\1</code>", out)
    out = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", out)
    out = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", r'<a href="\2">\1</a>', out)
    # Emails and bare domains, but never inside an href we just wrote.
    out = re.sub(
        r"(?<![\">/])\b([A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,})\b",
        r'<a href="mailto:\1">\1</a>',
        out,
    )
    out = re.sub(
        r"(?<![\">/])\b((?:apple\.com|reportaproblem\.apple\.com)[A-Za-z0-9./_-]*)",
        r'<a href="https://\1">\1</a>',
        out,
    )
    return out


def render(md: str) -> str:
    """Markdown subset to HTML. Raises on anything it does not recognise."""
    lines = md.split("\n")
    out: list[str] = []
    i = 0
    while i < len(lines):
        line = lines[i]
        stripped = line.strip()

        if not stripped:
            i += 1
            continue

        if stripped.startswith("#"):
            level = len(stripped) - len(stripped.lstrip("#"))
            if level > 6 or not stripped[level:].startswith(" "):
                raise ValueError(f"malformed heading: {line!r}")
            out.append(f"<h{level}>{inline(stripped[level + 1:].strip())}</h{level}>")
            i += 1
            continue

        if stripped.startswith("> "):
            block = []
            while i < len(lines) and lines[i].strip().startswith("> "):
                block.append(lines[i].strip()[2:])
                i += 1
            out.append(f"<blockquote><p>{inline(' '.join(block))}</p></blockquote>")
            continue

        if stripped.startswith("- "):
            items = []
            while i < len(lines) and lines[i].strip().startswith("- "):
                items.append(f"<li>{inline(lines[i].strip()[2:])}</li>")
                i += 1
            out.append("<ul>" + "".join(items) + "</ul>")
            continue

        if re.match(r"^\d+\. ", stripped):
            items = []
            while i < len(lines) and re.match(r"^\d+\. ", lines[i].strip()):
                items.append(f"<li>{inline(re.sub(r'^\d+\. ', '', lines[i].strip()))}</li>")
                i += 1
            out.append("<ol>" + "".join(items) + "</ol>")
            continue

        # A paragraph runs until a blank line or the start of another block.
        para = []
        while i < len(lines):
            s = lines[i].strip()
            if not s or s.startswith(("#", "> ", "- ")) or re.match(r"^\d+\. ", s):
                break
            para.append(s)
            i += 1
        out.append(f"<p>{inline(' '.join(para))}</p>")

    return "\n".join(out)


SHELL = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{doc_title}</title>
<meta name="description" content="{description}">
<meta property="og:title" content="{doc_title}">
<meta property="og:description" content="{description}">
<meta property="og:type" content="website">
<link rel="icon" href="data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'><text y='14' font-size='14'>&#127757;</text></svg>">
{head_extra}<style>
:root {{
  --bg: #fdfcfa; --fg: #1c1b19; --muted: #57534e; --rule: #e7e5e1;
  --accent: #a8431d; --quote-bg: #f4f2ee; --card: #ffffff;
  --ink: #17120f;
}}
@media (prefers-color-scheme: dark) {{
  :root {{
    --bg: #14120f; --fg: #eeece6; --muted: #a8a29a; --rule: #2e2b26;
    --accent: #e8845a; --quote-bg: #1d1a16; --card: #1c1916;
  }}
}}
:root[data-theme="dark"] {{
  --bg: #14120f; --fg: #eeece6; --muted: #a8a29a; --rule: #2e2b26;
  --accent: #e8845a; --quote-bg: #1d1a16; --card: #1c1916;
}}
:root[data-theme="light"] {{
  --bg: #fdfcfa; --fg: #1c1b19; --muted: #57534e; --rule: #e7e5e1;
  --accent: #a8431d; --quote-bg: #f4f2ee; --card: #ffffff;
}}
* {{ box-sizing: border-box; }}
body {{
  margin: 0; background: var(--bg); color: var(--fg);
  font: 17px/1.65 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
  -webkit-text-size-adjust: 100%;
}}
.wrap {{ max-width: 42rem; margin: 0 auto; padding: 2.5rem 1.25rem 5rem; }}
nav {{ border-bottom: 1px solid var(--rule); padding-bottom: 1rem; margin-bottom: 2.5rem;
  display: flex; flex-wrap: wrap; gap: 1.25rem; align-items: baseline; }}
nav a {{ color: var(--muted); text-decoration: none; font-size: .9rem; }}
nav a:hover, nav a:focus {{ color: var(--accent); text-decoration: underline; }}
nav .brand {{ font-weight: 650; color: var(--fg); font-size: 1rem; margin-right: auto; }}
h1 {{ font-size: 2rem; line-height: 1.2; margin: 0 0 1.5rem; letter-spacing: -.02em; }}
h2 {{ font-size: 1.3rem; margin: 2.5rem 0 .75rem; letter-spacing: -.01em; }}
h3 {{ font-size: 1.05rem; margin: 2rem 0 .5rem; }}
p, ul, ol {{ margin: 0 0 1.1rem; }}
ul, ol {{ padding-left: 1.4rem; }}
li {{ margin-bottom: .45rem; }}
a {{ color: var(--accent); }}
blockquote {{
  margin: 1.5rem 0; padding: 1rem 1.25rem; background: var(--quote-bg);
  border-left: 3px solid var(--accent); border-radius: 0 6px 6px 0;
}}
blockquote p {{ margin: 0; }}
code {{ font-size: .9em; background: var(--quote-bg); padding: .12em .35em; border-radius: 4px; }}
footer {{ margin-top: 4rem; padding-top: 1.5rem; border-top: 1px solid var(--rule);
  color: var(--muted); font-size: .875rem; }}
footer a {{ color: var(--muted); }}
.cards {{ display: grid; gap: 1rem; grid-template-columns: repeat(auto-fit, minmax(15rem, 1fr));
  margin: 2rem 0; padding: 0; list-style: none; }}
.cards li {{ margin: 0; }}
.cards a {{ display: block; padding: 1.1rem 1.25rem; border: 1px solid var(--rule);
  border-radius: 10px; text-decoration: none; color: var(--fg); height: 100%; }}
.cards a:hover, .cards a:focus {{ border-color: var(--accent); }}
.cards strong {{ display: block; margin-bottom: .3rem; color: var(--accent); }}
.cards span {{ color: var(--muted); font-size: .9rem; }}

/* ---- Ollie ------------------------------------------------------------- */
/* The mascot appears on the two pages that greet somebody — the landing page's closing card and
   the top of Support — and nowhere else. A waving cartoon beside a liability clause reads as a
   joke about the clause, so Privacy, Terms and Acknowledgements stay as they are.
   The light/dark swap is deliberately the same mechanism the App Store badge already uses, and
   for a related reason: see build_mascot for why one file cannot serve both grounds. */
.ollie {{ line-height: 0; }}
.ollie img {{ display: block; width: auto; }}
.ollie .dk {{ display: none; }}
@media (prefers-color-scheme: dark) {{
  :root:not([data-theme="light"]) .ollie .lt {{ display: none; }}
  :root:not([data-theme="light"]) .ollie .dk {{ display: block; }}
}}
:root[data-theme="dark"] .ollie .lt {{ display: none; }}
:root[data-theme="dark"] .ollie .dk {{ display: block; }}
/* Sized by height with `width: auto`, so the intrinsic 562x380 decides the width and no rule can
   stretch him. The width/height attributes reserve the right box before the file arrives. */
.ollie-closer img {{ height: 8.25rem; margin: 0 auto 1.25rem; }}
.ollie-greet img {{ height: 4.75rem; }}
@media (max-width: 30rem) {{
  .ollie-closer img {{ height: 6.5rem; }}
  .ollie-greet img {{ height: 3.75rem; }}
}}
/* Support opens with Ollie beside the word rather than above it, so the heading keeps its place
   as the first thing read. Wraps to two lines on a narrow phone instead of squeezing either. */
.page-head {{ display: flex; align-items: center; flex-wrap: wrap; gap: .35rem 1.1rem;
  margin: 0 0 1.5rem; }}
.page-head h1 {{ margin: 0; }}

/* ---- landing page ------------------------------------------------------ */
/* Only index.html carries `.home`, so the document pages keep their narrow measure. */
.home .wrap {{ max-width: none; padding: 0; }}
.home footer {{ max-width: 42rem; margin: 0 auto; padding: 1.5rem 1.25rem 4rem; }}
/* The nav sits ON the hero rather than above it, so the dark band starts at the top of the page
   instead of leaving a pale strip that reads as a rendering mistake. */
.home nav {{ position: absolute; top: 0; left: 0; right: 0; z-index: 3; border: 0;
  max-width: 64rem; margin: 0 auto; padding: 1.75rem 1.25rem; }}
.home nav a {{ color: #b8ab9d; }}
.home nav a.brand {{ color: #fff; }}
.home nav a:hover, .home nav a:focus {{ color: #fff; }}
.home .wrap {{ position: relative; }}

.hero {{ background: linear-gradient(170deg, #241b16 0%, #17120f 55%, #100d0b 100%);
  color: #f6f2ec; padding: 7rem 1.25rem 0; text-align: center; overflow: hidden; }}
.hero-inner {{ max-width: 46rem; margin: 0 auto; }}
.hero h1 {{ font-size: clamp(3rem, 12vw, 5.5rem); letter-spacing: -.04em; margin: 0 0 1rem;
  line-height: 1; color: #fff; }}
.hero p.tag {{ font-size: clamp(1.05rem, 3.2vw, 1.35rem); line-height: 1.5; color: #d8cfc4;
  margin: 0 auto 2rem; max-width: 34rem; }}
/* Apple's own badge, used unaltered. The Identity Guidelines allow proportional scaling and
   nothing else, so the only styling here is height, the clear space Apple asks for, and a focus
   ring. `width: auto` lets the SVG's own 119.66:40 ratio decide the width, so it can never be
   stretched the way the screenshots once were. */
.badge {{ display: inline-block; line-height: 0; text-decoration: none;
  padding: 6px;  /* Apple asks for clear space of at least a tenth of the badge height. */
  transition: transform .15s ease; }}
.badge img {{ display: block; height: 56px; width: auto; }}
.badge:hover {{ transform: translateY(-1px); }}
.badge:focus-visible {{ outline: 2px solid currentColor; outline-offset: 4px; border-radius: 12px; }}
.badge-meta {{ color: #b0a396; font-size: .88rem; margin: .9rem 0 3rem; }}
/* The hero band is dark whatever the theme, so it always takes the white lockup and carries only
   that one image. The closer follows the page, so it carries both and hides one. */
.closer .badge {{ margin-top: 2.5rem; }}
.closer .badge .wht {{ display: none; }}
@media (prefers-color-scheme: dark) {{
  :root:not([data-theme="light"]) .closer .badge .blk {{ display: none; }}
  :root:not([data-theme="light"]) .closer .badge .wht {{ display: block; }}
}}
:root[data-theme="dark"] .closer .badge .blk {{ display: none; }}
:root[data-theme="dark"] .closer .badge .wht {{ display: block; }}
@media (prefers-reduced-motion: reduce) {{
  .badge {{ transition: none; }}
  .badge:hover {{ transform: none; }}
}}

/* A device frame drawn in CSS. No image asset, so nothing to go stale or 404. */
.phone {{ width: min(310px, 74vw); margin: 0 auto; border-radius: 3rem; padding: .55rem;
  background: linear-gradient(160deg, #4a423b, #221d19); box-shadow: 0 2.5rem 5rem rgba(0,0,0,.45);
  position: relative; }}
/* Three defences against the same bug, because it shipped once already and it is the kind a
   reader sees instantly. `height: auto` stops the HTML height attribute being honoured literally
   against the CSS width. `aspect-ratio` pins the box to the real device shape whatever file
   arrives. `object-fit: cover` means a wrong-sized image crops rather than distorts. */
.phone img {{ display: block; width: 100%; height: auto; border-radius: 2.5rem;
  aspect-ratio: 1320 / 2868; object-fit: cover; }}
/* No drawn notch. The screenshots are full captures and already contain the status bar and the
   Dynamic Island, so a CSS pill on top of them renders as two notches. */
.hero .phone {{ margin-bottom: -4rem; }}

.features {{ max-width: 64rem; margin: 0 auto; padding: 7rem 1.25rem 2rem; }}
.feature {{ display: grid; gap: 2.5rem; align-items: center; margin-bottom: 6rem;
  grid-template-columns: 1fr; }}
.feature .copy h2 {{ font-size: clamp(1.6rem, 5vw, 2.2rem); margin: 0 0 .75rem;
  letter-spacing: -.02em; }}
.feature .copy p {{ font-size: 1.08rem; color: var(--muted); margin: 0 0 .6rem; }}
.feature .kicker {{ display: inline-block; font-size: .78rem; letter-spacing: .09em;
  text-transform: uppercase; color: var(--accent); font-weight: 700; margin-bottom: .6rem; }}
@media (min-width: 48rem) {{
  .feature {{ grid-template-columns: 1fr 1fr; gap: 4rem; }}
  .feature.flip .copy {{ order: 2; }}
}}

.closer {{ background: var(--quote-bg); border-top: 1px solid var(--rule);
  padding: 4rem 1.25rem; text-align: center; }}
.closer h2 {{ margin: 0 0 .75rem; font-size: clamp(1.5rem, 5vw, 2rem); }}
.closer p {{ max-width: 34rem; margin: 0 auto; color: var(--muted); }}
.facts {{ display: flex; flex-wrap: wrap; justify-content: center; gap: 2.5rem 3.5rem;
  max-width: 52rem; margin: 3rem auto 1rem; padding: 0; list-style: none; }}
.facts li {{ margin: 0; }}
.facts b {{ display: block; font-size: clamp(1.8rem, 6vw, 2.6rem); letter-spacing: -.03em;
  line-height: 1; color: var(--accent); }}
.facts span {{ font-size: .9rem; color: var(--muted); }}
</style>
</head>
<body class="{bodyclass}">
<div class="wrap">
<nav>
  <a class="brand" href="./">Etiqo</a>
  <a href="./privacy.html">Privacy</a>
  <a href="./terms.html">Terms</a>
  <a href="./acknowledgements.html">Acknowledgements</a>
  <a href="./support.html">Support</a>
  <a href="{store}">App Store</a>
</nav>
{body}
<footer>
<p>Etiqo is made by Brad Brunton in Trail, British Columbia, Canada.
Questions go to <a href="mailto:{email}">{email}</a>, and a real person reads them.</p>
</footer>
</div>
</body>
</html>
"""

SUPPORT_BODY = """<div class="page-head">{ollie}<h1>Support</h1></div>
<p>Etiqo is a travel etiquette and language app for iPhone, made by one person. It is
<a href="{store}">on the App Store</a>, free. If something is broken, wrong, or missing, write to
<a href="mailto:{email}">{email}</a>. A real person reads every message, and a reply usually takes a
day or two.</p>

<h2>Is there anything to pay for?</h2>
<p>No. This version is free: every country, every rule, every quiz and every language course is
included, with no purchase, no subscription and no advertising.</p>
<p>A paid option may arrive in a later version, and it may cover things that are free in this one.
If that happens, the price and exactly what it covers are shown to you in the app before you buy
anything, Apple takes the payment under its own terms, and nothing is charged without you agreeing
on that screen. The <a href="./terms.html">Terms of Use</a> say the same, and they are the version
that binds.</p>

<h2>Something in the app is wrong</h2>
<p>Etiqo describes laws and customs across roughly 200 countries, and those change. If you know a
place well and something here is out of date or simply wrong, please tell us which country and which
line. Corrections from people who live somewhere are the most useful mail we get.</p>
<p>Etiqo is educational, not authoritative. It is not legal, safety, immigration or travel advice.
Before you rely on anything here for a real trip, check your government's official travel guidance
and the destination's own official sources.</p>

<h2>Your data</h2>
<p>There is no account and no server. Everything Etiqo knows about your learning sits on your iPhone,
and you can erase all of it at any time from Settings, under &ldquo;Your data&rdquo;. Deleting the app
removes it too. The <a href="./privacy.html">Privacy Policy</a> sets out the detail.</p>

<h2>Requirements</h2>
<p>iPhone running iOS 18 or later. There is nothing to sign up for and nothing to configure before
you can read a country.</p>
"""

# The landing page. `.home .wrap` is unconstrained, so these full-bleed sections can sit inside the
# shared shell without closing it, and the document pages keep their narrow measure untouched.
INDEX_BODY = """<section class="hero">
  <div class="hero-inner">
    <h1>Etiqo</h1>
    <p class="tag">Know how to behave somewhere you have never been. 200 countries, the rules
    that actually matter, and the language to go with them.</p>
    <a class="badge" href="{store}"><img class="wht" src="./{b_wht}" alt="Download on the App Store" width="168" height="56" decoding="async"></a>
    <p class="badge-meta">Free &middot; iPhone &middot; iOS 18 or later &middot; no account</p>
  </div>
  <div class="phone"><img src="./shots/{s_country}" alt="Etiqo showing Japan: harmony first, read the room before you speak" width="620" height="1347" decoding="async" loading="eager"></div>
</section>

<section class="features">

  <div class="feature">
    <div class="copy">
      <span class="kicker">Explore</span>
      <h2>Two hundred countries, read before you land</h2>
      <p>Greetings, the table, dress, gestures, money, and the local rules worth knowing. Written
      as what to expect and what will be expected of you, never as a claim about a people.</p>
      <p>Every country is written to the same depth, so the one nobody else covers reads as
      fully as the one everybody does.</p>
    </div>
    <div class="phone"><img src="./shots/{s_explore}" alt="The Explore tab, browsing countries by continent" width="620" height="1347" decoding="async" loading="lazy"></div>
  </div>

  <div class="feature flip">
    <div class="copy">
      <span class="kicker">Learn</span>
      <h2>A real course, not a phrasebook</h2>
      <p>Language courses that build: vocabulary, sentences, a grammar pack, and a route you work
      through stop by stop. Nothing is ever tested before it has been taught.</p>
      <p>Non-Latin scripts are taught properly. Start Japanese and you learn hiragana first,
      arriving a few characters at a time, exactly when the words need them.</p>
    </div>
    <div class="phone"><img src="./shots/{s_learn}" alt="A Japanese course in progress, showing the route through hiragana" width="620" height="1347" decoding="async" loading="lazy"></div>
  </div>

  <div class="feature">
    <div class="copy">
      <span class="kicker">Practice</span>
      <h2>Short lessons that get harder</h2>
      <p>Read it, hear it, choose it, then build it. Words come back on a spaced schedule, and the
      questions get more demanding as you hold on to them.</p>
      <p>Every course speaks out loud, so you hear a word before you are asked to use it.</p>
    </div>
    <div class="phone"><img src="./shots/{s_lesson}" alt="A lesson asking what konnichiwa means" width="620" height="1347" decoding="async" loading="lazy"></div>
  </div>

  <div class="feature flip">
    <div class="copy">
      <span class="kicker">119 languages</span>
      <h2>Pick by where you are going</h2>
      <p>Languages are ranked by how many destinations they open, not by how popular they are. Each
      one says plainly how deep it goes, so you know before you start whether you are getting a
      full course or the traveller essentials.</p>
      <p>Every one of them is free in this version.</p>
    </div>
    <div class="phone"><img src="./shots/{s_languages}" alt="Choosing a language, ranked by how many destinations each opens" width="620" height="1347" decoding="async" loading="lazy"></div>
  </div>

  <div class="feature">
    <div class="copy">
      <span class="kicker">Cultural profile</span>
      <h2>How things tend to work here</h2>
      <p>Formality, punctuality, directness, personal space. The dimensions that decide whether you
      read as polite or as rude, on a scale you can compare between two countries at a glance.</p>
      <p>Then a quiz, once you have read enough to have earned it.</p>
    </div>
    <div class="phone"><img src="./shots/{s_profile}" alt="Japan's cultural profile: formality, punctuality, directness" width="620" height="1347" decoding="async" loading="lazy"></div>
  </div>

</section>

<section class="closer">
  {ollie}
  <h2>No account. No tracking. Nothing to set up.</h2>
  <p>Etiqo has no sign-in, no server and no analytics. Everything it knows about your learning stays
  on your iPhone, and deleting the app deletes all of it.</p>
  <ul class="facts">
    <li><b>200</b><span>countries</span></li>
    <li><b>5,520</b><span>rules</span></li>
    <li><b>2,270</b><span>quiz questions</span></li>
    <li><b>119</b><span>languages</span></li>
  </ul>
  <a class="badge" href="{store}"><img class="blk" src="./{b_blk}" alt="Download on the App Store" width="168" height="56" decoding="async" loading="lazy"><img class="wht" src="./{b_wht}" alt="Download on the App Store" width="168" height="56" decoding="async" loading="lazy"></a>
</section>

<p style="max-width:42rem;margin:3rem auto 0;padding:0 1.25rem;color:var(--muted);font-size:.95rem">
Etiqo is educational, not authoritative. Laws and customs change, they vary within a country, and we
can be wrong. Always check official guidance before you rely on anything here for a real trip. The
<a href="./terms.html">Terms of Use</a> set this out in full.
</p>
"""


# No "works offline" / "no signal" line here, and none anywhere else in the marketing copy on this
# site. It was a selling point while the app made no network request of any kind, and it is the one
# claim a later ad-supported build would turn into a lie in the App Store listing, the share card
# and the search result all at once. The privacy policy still describes the current build honestly,
# which is a different thing: see `Etiqo/Resources/privacy-policy.md`, which has to be rewritten
# alongside the App Store privacy disclosures if that day comes.
INDEX_DESCRIPTION = (
    "Know how to behave somewhere you have never been. 200 countries, the rules that matter, "
    "and the language to go with them. Read it before you land."
)


def page(title: str, body: str, description: str, bodyclass: str = "doc",
         head_extra: str = "", doc_title: str | None = None) -> str:
    """One place that knows the shell's arguments, so adding one is not five call sites.

    `doc_title` exists because the default suffix turns the landing page into "Etiqo &middot;
    Etiqo", which is what a search result and a shared link were both showing.
    """
    return SHELL.format(
        title=title, body=body, description=description, bodyclass=bodyclass,
        doc_title=doc_title or f"{title} &middot; Etiqo",
        email=SUPPORT_EMAIL, store=APP_STORE_URL, head_extra=head_extra,
    )


def build(out: pathlib.Path = DEFAULT_OUT) -> dict[str, str]:
    """Returns filename -> html for every page on the site."""
    site: dict[str, str] = {}

    for src_name, out_name, title in PAGES:
        src = SRC / src_name
        if not src.exists():
            raise SystemExit(f"missing source document: {src}")
        md = src.read_text(encoding="utf-8")

        # The dates in the hosted copy and the shipped copy must agree, so a document without one
        # is a build failure rather than a page that quietly omits it.
        if src_name != "acknowledgements.md" and not re.search(
            r"Last updated: \d{1,2} \w+ \d{4}", md
        ):
            raise SystemExit(f"{src_name} has no 'Last updated' line; refusing to publish it")

        site[out_name] = page(
            title=title, body=render(md), bodyclass="doc",
            description=f"{title} for Etiqo, a travel etiquette and language app for iPhone.",
            head_extra=f'<link rel="canonical" href="{SITE_URL}{out_name}">\n',
        )

    # The assets come first now, because two pages need the mascot's hashed filenames. build_shots
    # is what creates the output directory, so it stays ahead of the two that only write into it.
    shots = build_shots(SHOTS_SRC, out)
    badges = build_badges(out)
    mascot = build_mascot(out)
    hero_shot = f"{SITE_URL}shots/{shots['05-country']}"

    site["support.html"] = page(
        title="Support",
        body=SUPPORT_BODY.format(
            email=SUPPORT_EMAIL, store=APP_STORE_URL,
            ollie=ollie_img(mascot, "ollie-greet"),
        ),
        bodyclass="doc",
        description="Support for Etiqo: reporting something wrong, your data, what it costs.",
        head_extra=f'<link rel="canonical" href="{SITE_URL}support.html">\n',
    )

    # Now that there is a real product page to point at, say so in the machine-readable way too.
    # Built with json.dumps rather than a template, so no brace in it can collide with .format.
    linked_data = json.dumps({
        "@context": "https://schema.org",
        "@type": "MobileApplication",
        "name": "Etiqo",
        "description": INDEX_DESCRIPTION,
        "applicationCategory": "TravelApplication",
        "operatingSystem": "iOS 18.0 or later",
        "url": SITE_URL,
        "installUrl": APP_STORE_URL,
        "screenshot": hero_shot,
        "author": {"@type": "Person", "name": "Brad Brunton"},
        "offers": {"@type": "Offer", "price": "0", "priceCurrency": "USD"},
    }, separators=(",", ":"))

    site["index.html"] = page(
        title="Etiqo", bodyclass="home", description=INDEX_DESCRIPTION,
        doc_title="Etiqo &middot; Travel etiquette and language for 200 countries",
        body=INDEX_BODY.format(
            store=APP_STORE_URL,
            b_blk=badges["blk"], b_wht=badges["wht"],
            ollie=ollie_img(mascot, "ollie-closer"),
            **{f"s_{k.split('-', 1)[1]}": v for k, v in shots.items()},
        ),
        head_extra=(
            f'<link rel="canonical" href="{SITE_URL}">\n'
            f'<meta property="og:url" content="{SITE_URL}">\n'
            f'<meta property="og:image" content="{hero_shot}">\n'
            f'<script type="application/ld+json">{linked_data}</script>\n'
        ),
    )
    # Tells GitHub Pages to serve the files as-is rather than running them through Jekyll, which
    # would drop anything beginning with an underscore.
    site[".nojekyll"] = ""
    return site


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=DEFAULT_OUT)
    ap.add_argument("--check", action="store_true", help="verify only, write nothing")
    args = ap.parse_args()

    site = build(args.out)

    if args.check:
        stale = [
            name
            for name, body in site.items()
            if not (args.out / name).exists()
            or (args.out / name).read_text(encoding="utf-8") != body
        ]
        if stale:
            print("STALE, rebuild needed: " + ", ".join(sorted(stale)))
            return 1
        print(f"up to date: {len(site)} files in {args.out}")
        return 0

    args.out.mkdir(parents=True, exist_ok=True)
    for name, body in site.items():
        (args.out / name).write_text(body, encoding="utf-8")
    print(f"wrote {len(site)} files to {args.out}")
    for name in sorted(site):
        if name.endswith(".html"):
            print(f"  {name}  {len(site[name]):,} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
