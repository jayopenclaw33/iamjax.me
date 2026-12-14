#!/usr/bin/env python3
"""Static accessibility guard for iamjax.me (stdlib only, no network).

Fails (exit 1) if a published page loses a protection added in the
December 2026 accessibility pass:
  - <html lang>, exactly one <main>, a skip link, zoom not blocked
  - every <img> has an alt attribute, no autoplay video without muted+controls
  - pages on the shared stylesheet restore the saved "Pause motion" choice before paint
  - the shared stylesheet keeps the reduced-motion switch, the pause rule and the toggle
  - text colour tokens meet WCAG AA (4.5:1) on the page background
  - the accessibility statement exists and is linked from every footer
Run:  docker run --rm --network none -v "$PWD":/w -w /w python:3.12-slim python3 -I tools/a11y_static_check.py
"""
import pathlib
import re
import sys
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parent.parent
SITE = "https://iamjax.me"
fails = []


def fail(where, msg):
    fails.append(f"{where}: {msg}")


def lum(hexcol):
    h = hexcol.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def ratio(a, b):
    la, lb = lum(a), lum(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def pages_from_sitemap():
    tree = ET.parse(ROOT / "sitemap.xml")
    ns = {"s": "http://www.sitemaps.org/schemas/sitemap/0.9"}
    out = []
    for loc in tree.findall(".//s:loc", ns):
        path = loc.text.strip()[len(SITE):] or "/"
        f = ROOT / path.lstrip("/")
        if path.endswith("/"):
            f = f / "index.html"
        out.append((path, f))
    return out


def check_page(path, f):
    if not f.exists():
        return fail(path, f"in sitemap but {f.relative_to(ROOT)} is missing")
    s = f.read_text(encoding="utf-8")
    if not re.search(r'<html[^>]*\blang="[a-z]{2}', s):
        fail(path, "missing <html lang>")
    if len(re.findall(r"<main\b", s)) != 1:
        fail(path, "must have exactly one <main>")
    if not re.search(r'<a[^>]+href="#main"[^>]*>\s*Skip', s):
        fail(path, "missing skip link to #main")
    if not re.search(r'<main\b[^>]*\bid="main"', s):
        fail(path, "skip link target: <main id=\"main\"> missing")
    vp = re.search(r'<meta name="viewport" content="([^"]*)"', s)
    if not vp:
        fail(path, "missing viewport meta")
    elif re.search(r"user-scalable\s*=\s*(no|0)|maximum-scale\s*=\s*(1(\.0+)?|0?\.\d+)\s*(,|$)", vp.group(1)):
        fail(path, "viewport blocks zoom")
    for img in re.findall(r"<img\b[^>]*>", s):
        if not re.search(r'\balt="', img):
            fail(path, f"img without alt: {img[:80]}")
    for v in re.findall(r"<video\b[^>]*>", s):
        if "autoplay" in v and not ("muted" in v and "controls" in v):
            fail(path, "autoplay video without muted+controls")
    if "/assets/site.css" in s and "jax-motion" not in s:
        fail(path, "uses site.css but does not restore the saved Pause motion choice")
    if "/legal/accessibility.html" not in s:
        fail(path, "footer does not link the accessibility statement")


def check_shared():
    css = (ROOT / "assets/site.css").read_text(encoding="utf-8")
    js = (ROOT / "assets/site.js").read_text(encoding="utf-8")
    if "prefers-reduced-motion:reduce" not in css.replace(" ", ""):
        fail("site.css", "reduced-motion rule removed")
    if "html.motion-paused" not in css or "animation-play-state:paused" not in css:
        fail("site.css", "pause-motion rule removed")
    if "motion-toggle" not in js or "Pause motion" not in js:
        fail("site.js", "Pause motion button removed")
    m = re.search(r"--bg:(#[0-9a-fA-F]{6})", css)
    if not m:
        return fail("site.css", "--bg is not a 6-digit hex colour; contrast not checked")
    bg = m.group(1)
    for tok in ("--dim", "--muted", "--ink"):
        m = re.search(tok + r":(#[0-9a-fA-F]{6})", css)
        if not m:
            fail("site.css", f"{tok} not a hex colour")
        elif ratio(m.group(1), bg) < 4.5:
            fail("site.css", f"{tok} {m.group(1)} on {bg} is {ratio(m.group(1), bg):.2f}:1, needs 4.5")
    for f in sorted((ROOT / "legal").glob("*.html")):
        s = f.read_text(encoding="utf-8")
        cols = dict(re.findall(r"(--[a-z-]+):\s*(#[0-9A-Fa-f]{6})", s))
        for tok in ("--gray", "--gray-light"):
            if tok in cols and ratio(cols[tok], cols.get("--black", "#0D0D0D")) < 4.5:
                fail(f"legal/{f.name}", f"{tok} {cols[tok]} fails 4.5:1")


def main():
    pages = pages_from_sitemap()
    if not any(p == "/legal/accessibility.html" for p, _ in pages):
        fail("sitemap.xml", "accessibility statement not listed")
    for path, f in pages:
        check_page(path, f)
    check_shared()
    print(f"pages checked: {len(pages)}")
    for x in fails:
        print("FAIL", x)
    print("RESULT:", "FAIL" if fails else "PASS")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
