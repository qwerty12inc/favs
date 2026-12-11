#!/usr/bin/env python3
"""Builds the static favs.website into public/. Run: python3 build.py

Pages live in src/*.html. The first line of each file is "<!-- title | description -->".
The output keeps the old Tilda URLs (/privacy, /terms, /eula, /cookie, /refund, /contacts):
Cloudflare Pages serves privacy.html at /privacy.
"""
import pathlib, re

ROOT = pathlib.Path(__file__).parent
SRC, OUT = ROOT / "src", ROOT / "public"

LAYOUT = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title}</title>
<meta name="description" content="{desc}">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{desc}">
<meta property="og:image" content="https://favs.website/assets/screen-map.webp">
<meta property="og:url" content="https://favs.website{path}">
<link rel="canonical" href="https://favs.website{path}">
<link rel="icon" href="/favicon.png">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="stylesheet" href="/assets/site.css">
<script src="/assets/consent.js" defer></script>
</head>
<body>
<header class="top"><div class="wrap">
  <a class="brand" href="/"><img src="/assets/icon.png" alt="">Favs</a>
  <nav class="top"><a href="/#features">Features</a><a href="/#cities">Cities</a><a href="/contacts">Contacts</a></nav>
</div></header>
{body}
<footer><div class="wrap">
  <nav><a href="/support">Support</a><a href="/delete">Delete account</a><a href="/eula">EULA</a><a href="/terms">Terms</a><a href="/privacy">Privacy Policy</a><a href="/cookie">Cookie Policy</a><a href="/refund">Refund Policy</a><a href="/contacts">Contacts</a><a href="#" onclick="return favsCookieSettings()">Cookie settings</a></nav>
  <span>&copy; 2024&ndash;2026 qwerty12, Inc.</span>
</div></footer>
<div id="consent" role="dialog" aria-label="Cookies">
  <p>We use cookies to keep the site working and, with your consent, the Meta Pixel to measure our ads. <a href="/cookie">Cookie Policy</a></p>
  <div class="row"><button data-accept>Accept all</button><button class="alt" data-reject>Only necessary</button></div>
</div>
</body>
</html>
"""


def main():
    for f in sorted(SRC.glob("*.html")):
        text = f.read_text()
        m = re.match(r"<!--\s*(.*?)\s*\|\s*(.*?)\s*-->\n", text)
        if not m:
            raise SystemExit(f"{f.name}: first line must be <!-- title | description -->")
        title, desc = m.groups()
        name = f.stem
        path = "/" if name == "index" else ("" if name == "404" else f"/{name}")
        (OUT / f.name).write_text(LAYOUT.format(title=title, desc=desc, path=path, body=text[m.end():]))
        print("built", f.name)
    # The home page is the Tilda design (exported from Tilda, text updated): copied as is.
    # Its CSS, JS, images, fonts and city photos live in public/t/.
    (OUT / "index.html").write_text((ROOT / "tilda" / "index.html").read_text())
    print("copied tilda/index.html")


if __name__ == "__main__":
    main()
