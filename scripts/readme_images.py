#!/usr/bin/env python3
"""Builds the README images in docs/images from the raw captures in build/readme/shots.

Each image is an HTML page (scripts/readme_images.css plus the markup below) rendered by a headless Chrome at 2x,
then compressed. Usage: python3 scripts/readme_images.py [name ...]

The captures (build/readme/shots, not in git) come from the running apps, never mocks:
- Phone screens: `make sim` against the real Ferry Host, status bar set to 9:41 with `xcrun simctl status_bar`,
  `xcrun simctl io <sim> screenshot`. Night via `xcrun simctl ui <sim> appearance dark`, Arabic by launching with
  `-AppleLanguages "(ar)"`. Only the mode bar, More and Settings are tapped: the pad, layout controls and More's
  actions reach the real Mac. The landscape game shot is rotated with `magick -rotate -90`.
- focus-phone and focus-mac: a TextEdit note in front on the Mac; the Mac side by `screencapture -l <window id>`.
- screen and pill-full: Screen mode open on the phone (other apps hidden for the capture); the pill window by id.
- pair-ipad: an unpaired iPad simulator opening the invite from `build/hostctl pair` on a test-hooks host, then
  `build/hostctl decline`. The Mac's pairing windows refuse capture by design (PAIR-3).
"""
import glob
import html
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CSS = os.path.join(ROOT, "scripts/readme_images.css")
OUT = os.path.join(ROOT, "docs/images")
SHOTS = os.path.join(ROOT, "build/readme/shots")
# Playwright's headless shell exits cleanly after a screenshot; full Chrome in new headless mode can hang.
SHELLS = sorted(glob.glob(os.path.expanduser("~/Library/Caches/ms-playwright/chromium_headless_shell-*/*/chrome-headless-shell")))
CHROME = SHELLS[-1] if SHELLS else "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

MARK = [(15, 24, 33, 24), (48, 15, 48, 33), (24, 39, 24, 57), (39, 48, 57, 48), (66, 36, 102, 36),
        (111, 24, 129, 24), (144, 15, 144, 33), (120, 39, 120, 57), (135, 48, 153, 48)]


def mark(width):
    lines = "".join(f'<line x1="{a}" y1="{b}" x2="{c}" y2="{d}"/>' for a, b, c, d in MARK)
    return f'<svg class="mark" viewBox="0 0 168 72" width="{width}" height="{width * 72 / 168:.1f}">{lines}</svg>'


def shot(name):
    path = os.path.join(SHOTS, name + ".png")
    if not os.path.exists(path):
        sys.exit(f"missing capture: {path}")
    return "file://" + path


def phone(name, width, label=None, land=False, style="", lang="en"):
    img = f'<div class="phone{" land" if land else ""}" style="width:{width}px"><img src="{shot(name)}"></div>'
    cap = f'<div class="label" lang="{lang}">{html.escape(label)}</div>' if label else ""
    return f'<div class="col" style="{style}">{cap}{img}</div>'


def row(*cols, gap=56, align="flex-start", style=""):
    return f'<div style="display:flex;gap:{gap}px;align-items:{align};{style}">{"".join(cols)}</div>'


def page(body, night=False):
    return (f'<!doctype html><html><head><meta charset="utf-8"><link rel="stylesheet" href="file://{CSS}">'
            f'</head><body class="{"night" if night else ""}"><div class="ground"></div>{body}</body></html>')


def hero(night):
    s = "-night" if night else ""
    brand = (f'<div style="display:flex;align-items:center;gap:22px;color:var(--text)">{mark(92)}'
             f'<span class="word" style="font-size:76px;line-height:1">Ferry</span></div>')
    phones = row(phone("apps" + s, 262, style="margin-top:64px"),
                 phone("media" + s, 282),
                 phone("layouts" + s, 262, style="margin-top:64px"), gap=48)
    body = (f'<div class="stage" style="flex-direction:column;justify-content:flex-start;padding-top:56px">'
            f'{brand}<div style="margin-top:52px">{phones}</div></div>')
    return page(body, night)


TOP = "align-items:flex-start;padding-top:40px"      # phones run off the bottom edge
BOTTOM = "align-items:flex-end;padding-bottom:0"      # phones run off the top edge


def pair(a, b, la, lb, night=False, width=330, anchor=TOP):
    if anchor == BOTTOM:
        la = lb = None  # a label above a phone that runs off the top edge would be cut
    return page(f'<div class="stage" style="{anchor}">{row(phone(a, width, la), phone(b, width, lb), gap=64)}</div>', night)


def layouts():
    body = row(phone("play-presentation", 300, "Presentation"),
               phone("play-game", 600, "Game, landscape", land=True), gap=56)
    return page(f'<div class="stage" style="{TOP}">{body}</div>')


def night_arabic():
    split = ('<div style="position:absolute;inset:0 50% 0 0" class="night"><div class="ground"></div></div>')
    left = f'<div class="night" style="flex:1;display:flex;justify-content:center">{phone("layouts-night", 330, "Night")}</div>'
    right = f'<div style="flex:1;display:flex;justify-content:center">{phone("more-ar", 330, "العربية", lang="ar")}</div>'
    return page(f'{split}<div class="stage" style="{TOP}">{left}{right}</div>')


def blur_screen():
    """The Screen capture shows the owner's real desktop: blur the streamed picture so names stay private."""
    src, out = os.path.join(SHOTS, "screen.png"), os.path.join(SHOTS, "screen-private.png")
    if not os.path.exists(out) or os.path.getmtime(out) < os.path.getmtime(src):
        # The picture sits at (12, 114) points, 379 x 247, on a 3x capture.
        subprocess.run(["magick", src, "(", "+clone", "-crop", "1137x741+36+342", "-blur", "0x6", ")",
                        "-geometry", "+36+342", "-composite", out], check=True)


def crop_window():
    """Window captures carry the macOS shadow; keep only the opaque window."""
    src, out = os.path.join(SHOTS, "focus-mac.png"), os.path.join(SHOTS, "focus-mac-win.png")
    box = subprocess.run(["magick", src, "-alpha", "extract", "-threshold", "99%", "-format", "%@", "info:"],
                         check=True, capture_output=True, text=True).stdout.strip()
    subprocess.run(["magick", src, "-crop", box, "+repage", out], check=True)


def follow_focus():
    crop_window()
    mac = (f'<div class="col" style="align-self:center"><div class="label">Mac, TextEdit</div><img src="{shot("focus-mac-win")}" '
           f'style="width:560px;display:block;filter:drop-shadow(0 24px 30px rgba(31,51,40,.28))"></div>')
    phone_ = phone("focus-phone", 330)
    return page(f'<div class="stage" style="{BOTTOM}">{row(mac, phone_, gap=64, align="flex-end", style="height:100%")}</div>')


def screen():
    blur_screen()
    pill = (f'<div class="col" style="align-self:center"><div class="label">The pill on the Mac</div>'
            f'<img src="{shot("pill-full")}" style="width:460px;display:block"></div>')
    return page(f'<div class="stage" style="{TOP}">{row(phone("screen-private", 330, "Screen"), pill, gap=72)}</div>')


def pairing():
    # The iPad's lower half is empty ground, so it runs off the bottom edge.
    ipad = (f'<div class="phone" style="width:620px;border-radius:30px;padding:12px">'
            f'<img src="{shot("pair-ipad")}" style="border-radius:20px"></div>')
    return page(f'<div class="stage" style="align-items:flex-start;padding-top:56px">{ipad}</div>')


IMAGES = {
    # name: (width, height, html)
    "hero-light": (1100, 760, lambda: hero(False)),
    "hero-dark": (1100, 760, lambda: hero(True)),
    "pad": (1100, 600, lambda: pair("pad", "keyrow", "Pad", "Mac keys", anchor=BOTTOM)),
    "media-apps": (1100, 600, lambda: pair("media", "apps", "Media", "Apps")),
    "layouts": (1100, 600, layouts),
    "more": (1100, 600, lambda: pair("more", "settings", "More", "Settings")),
    "night-arabic": (1100, 600, night_arabic),
    "follow-focus": (1100, 600, follow_focus),
    "screen": (1100, 600, screen),
    "pairing": (1100, 600, pairing),
}


def render(name, width, height, markup, tmp):
    src = os.path.join(tmp, name + ".html")
    with open(src, "w") as f:
        f.write(markup)
    raw = os.path.join(tmp, name + ".png")
    subprocess.run([CHROME, "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files",
                    f"--user-data-dir={tmp}/profile", "--force-device-scale-factor=2", f"--window-size={width},{height}",
                    "--virtual-time-budget=4000", f"--screenshot={raw}", "file://" + src],
                   check=True, capture_output=True, timeout=90)
    out = os.path.join(OUT, name + ".png")
    subprocess.run(["magick", raw, "-strip", "-define", "png:compression-level=9", out], check=True)
    print(f"{name}.png  {os.path.getsize(out) // 1024} KB")


def main():
    names = sys.argv[1:] or list(IMAGES)
    os.makedirs(OUT, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="ferry-readme-")
    try:
        for n in names:
            w, h, build = IMAGES[n]
            render(n, w, h, build(), tmp)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
