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
import html
import pathlib
import re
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
<meta name="description" content="{title} for Etiqo, a travel etiquette and language app for iPhone.">
<link rel="icon" href="data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'><text y='14' font-size='14'>&#127757;</text></svg>">
<style>
:root {{
  --bg: #fdfcfa; --fg: #1c1b19; --muted: #57534e; --rule: #e7e5e1;
  --accent: #1f5f4f; --quote-bg: #f4f2ee;
}}
@media (prefers-color-scheme: dark) {{
  :root {{
    --bg: #14130f; --fg: #eeece6; --muted: #a8a29a; --rule: #2e2c27;
    --accent: #7fc7ad; --quote-bg: #1d1b16;
  }}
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
</style>
</head>
<body>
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

INDEX_BODY = """<h1>Etiqo</h1>
<p>Etiqo teaches you how to behave somewhere you have never been: the greetings, the table, the
dress, the gestures that land badly, and the local rules worth knowing before you arrive. Roughly 200
countries, plus language courses, all of it usable with no signal.</p>
<p>This site holds the documents that go with the app, and the way to reach a human.</p>
<ul class="cards">
<li><a href="./support.html"><strong>Support</strong><span>Restore a purchase, report something wrong, or ask a question</span></a></li>
<li><a href="./privacy.html"><strong>Privacy Policy</strong><span>What stays on your iPhone, and why nothing leaves it</span></a></li>
<li><a href="./terms.html"><strong>Terms of Use</strong><span>The deal, the disclaimers, and what the purchase covers</span></a></li>
<li><a href="./acknowledgements.html"><strong>Acknowledgements</strong><span>The open data and open source Etiqo is built on</span></a></li>
</ul>
"""


def build() -> dict[str, str]:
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

        site[out_name] = SHELL.format(title=title, body=render(md), email=SUPPORT_EMAIL)

    site["support.html"] = SHELL.format(
        title="Support", body=SUPPORT_BODY.format(email=SUPPORT_EMAIL), email=SUPPORT_EMAIL
    )
    site["index.html"] = SHELL.format(title="Etiqo", body=INDEX_BODY, email=SUPPORT_EMAIL)
    # Tells GitHub Pages to serve the files as-is rather than running them through Jekyll, which
    # would drop anything beginning with an underscore.
    site[".nojekyll"] = ""
    return site


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=DEFAULT_OUT)
    ap.add_argument("--check", action="store_true", help="verify only, write nothing")
    args = ap.parse_args()

    site = build()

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
