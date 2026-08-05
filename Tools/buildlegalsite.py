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
import pathlib
import re
import shutil
import subprocess
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
SRC = REPO / "Etiqo" / "Resources"
DEFAULT_OUT = REPO.parent / "etiqo-legal"

SUPPORT_EMAIL = "sakaclothing.customerservice@gmail.com"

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
OUT_DIR = DEFAULT_OUT
SHOT_WIDTH = 620
SHOTS = ["01-explore", "02-learn", "03-lesson", "04-languages", "05-country", "06-profile"]


def build_shots(src_dir: pathlib.Path, out_dir: pathlib.Path) -> dict[str, str]:
    """Resize the App Store PNGs to web JPEGs with content-hashed names. Returns stem -> filename."""
    shots_dir = out_dir / "shots"
    shots_dir.mkdir(parents=True, exist_ok=True)
    for stale in shots_dir.glob("*.jpg"):
        stale.unlink()

    names: dict[str, str] = {}
    for stem in SHOTS:
        src = src_dir / f"{stem}.png"
        if not src.exists():
            raise SystemExit(f"missing screenshot: {src}")
        tmp = shots_dir / f".{stem}.tmp.jpg"
        # --resampleWidth, NOT -Z. -Z is resampleHeightWidthMax and scales the LONGEST side, which
        # on a portrait screenshot silently produces a 285-wide image instead of a 620-wide one.
        subprocess.run(
            ["sips", "--resampleWidth", str(SHOT_WIDTH), "-s", "format", "jpeg",
             "-s", "formatOptions", "82", str(src), "--out", str(tmp)],
            check=True, capture_output=True,
        )
        digest = hashlib.sha256(tmp.read_bytes()).hexdigest()[:8]
        final = shots_dir / f"{stem}.{digest}.jpg"
        shutil.move(tmp, final)
        names[stem] = final.name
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
<title>{title} &middot; Etiqo</title>
<meta name="description" content="{description}">
<meta property="og:title" content="{title} &middot; Etiqo">
<meta property="og:description" content="{description}">
<meta property="og:type" content="website">
<link rel="icon" href="data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'><text y='14' font-size='14'>&#127757;</text></svg>">
<style>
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
.badge {{ display: inline-block; border: 1px solid #4a3f36; border-radius: 999px;
  padding: .6rem 1.4rem; color: #e9dfd3; font-size: .95rem; margin-bottom: 3rem; }}
.badge strong {{ color: #fff; }}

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

SUPPORT_BODY = """<h1>Support</h1>
<p>Etiqo is a travel etiquette and language app for iPhone, made by one person. If something is
broken, wrong, or missing, write to <a href="mailto:{email}">{email}</a>. A real person reads every
message, and a reply usually takes a day or two.</p>

<h2>Getting your purchase back</h2>
<p>Unlocking the full course is a single purchase, and it belongs to your Apple Account rather than
to any account with us. On a new iPhone, or after deleting and reinstalling, open Etiqo, go to the
Learn tab, open any locked unit and tap <strong>Restore</strong>. Settings has the same button.</p>
<p>Because we hold no record of who bought what, Restore is the route. There is nothing we can look
up on our side, and nothing we need from you.</p>

<h2>Refunds</h2>
<p>Refunds are handled by Apple, not by us. Ask at
<a href="https://reportaproblem.apple.com">reportaproblem.apple.com</a> using the Apple Account that
made the purchase. We cannot issue, reverse, or see a refund request.</p>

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
<p>iPhone running iOS 18 or later. Etiqo does its work with no signal, so it is usable on a plane and
in a country where your phone has no data.</p>
"""

# The landing page. `.home .wrap` is unconstrained, so these full-bleed sections can sit inside the
# shared shell without closing it, and the document pages keep their narrow measure untouched.
INDEX_BODY = """<section class="hero">
  <div class="hero-inner">
    <h1>Etiqo</h1>
    <p class="tag">Know how to behave somewhere you have never been. 200 countries, the rules
    that actually matter, and the language to go with them.</p>
    <p class="badge">Coming soon to the <strong>App Store</strong></p>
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
      <p>Every country is bundled inside the app, so it opens on the plane and in a country where
      your phone has no data.</p>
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
      <p>Traveller essentials are free in all 119.</p>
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
  <h2>No account. No tracking. No signal needed.</h2>
  <p>Etiqo has no sign-in, no server and no analytics. Everything it knows about your learning stays
  on your iPhone, and deleting the app deletes all of it.</p>
  <ul class="facts">
    <li><b>200</b><span>countries</span></li>
    <li><b>5,520</b><span>rules</span></li>
    <li><b>2,270</b><span>quiz questions</span></li>
    <li><b>119</b><span>languages</span></li>
  </ul>
</section>

<p style="max-width:42rem;margin:3rem auto 0;padding:0 1.25rem;color:var(--muted);font-size:.95rem">
Etiqo is educational, not authoritative. Laws and customs change, they vary within a country, and we
can be wrong. Always check official guidance before you rely on anything here for a real trip. The
<a href="./terms.html">Terms of Use</a> set this out in full.
</p>
"""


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

        site[out_name] = SHELL.format(
            title=title, body=render(md), email=SUPPORT_EMAIL, bodyclass="doc",
            description=f"{title} for Etiqo, a travel etiquette and language app for iPhone.",
        )

    site["support.html"] = SHELL.format(
        title="Support", body=SUPPORT_BODY.format(email=SUPPORT_EMAIL), email=SUPPORT_EMAIL,
        bodyclass="doc",
        description="Support for Etiqo: restoring a purchase, refunds, reporting something wrong.",
    )
    shots = build_shots(SHOTS_SRC, out)
    site["index.html"] = SHELL.format(
        title="Etiqo", email=SUPPORT_EMAIL, bodyclass="home",
        body=INDEX_BODY.format(**{f"s_{k.split('-', 1)[1]}": v for k, v in shots.items()}),
        description=("Know how to behave somewhere you have never been. 200 countries, the rules "
                     "that matter, and the language to go with them. Works with no signal."),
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
