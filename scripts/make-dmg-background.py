# Draws the DMG window's background: the site's paper, an arrow from Kipple to Applications, one line of text.
#   python scripts/make-dmg-background.py
# Writes scripts/dmg/background.png (600x400) and background@2x.png (1200x800). release.sh combines them into one
# HiDPI TIFF on the Mac. The icon positions in release.sh (150,190 and 450,190) must match the arrow here.
# Also background-early.png and @2x: the same window with the first-open steps, for a DMG Apple hasn't checked yet
# (.github/workflows/early-dmg.yml).
import os
from PIL import Image, ImageDraw, ImageFont

PAPER = (245, 239, 228)
INK = (43, 39, 33)
MUTED = (107, 100, 88)
ACCENT = (14, 116, 104)

FONTS = [
    "/System/Library/Fonts/Supplemental/Georgia.ttf",
    "C:/Windows/Fonts/georgia.ttf",
]


def font(size):
    for path in FONTS:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


SIGNED = ["Then open Kipple from your Applications folder."]
EARLY = [
    "The first time, macOS says it can't check Kipple. Click Done, then open",
    "System Settings \u203a Privacy & Security, scroll down and click Open Anyway.",
]


def draw(scale, notes=SIGNED):
    w, h = 600 * scale, 400 * scale
    img = Image.new("RGB", (w, h), PAPER)
    d = ImageDraw.Draw(img)
    s = scale

    title = "Drag Kipple to Applications"
    f = font(26 * s)
    tw = d.textlength(title, font=f)
    d.text(((w - tw) / 2, 42 * s), title, font=f, fill=INK)

    f2 = font(14 * s)
    top = 330 - 11 * (len(notes) - 1)
    for i, note in enumerate(notes):
        nw = d.textlength(note, font=f2)
        d.text(((w - nw) / 2, (top + 22 * i) * s), note, font=f2, fill=MUTED)

    # The arrow between the two icons (centres at x=150 and x=450, y=190).
    y = 190 * s
    x0, x1 = 232 * s, 362 * s
    d.line([(x0, y), (x1, y)], fill=ACCENT, width=5 * s)
    d.polygon([(x1 + 18 * s, y), (x1 - 4 * s, y - 14 * s), (x1 - 4 * s, y + 14 * s)], fill=ACCENT)
    return img


here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "dmg")
os.makedirs(here, exist_ok=True)
draw(1).save(os.path.join(here, "background.png"))
draw(2).save(os.path.join(here, "background@2x.png"))
draw(1, EARLY).save(os.path.join(here, "background-early.png"))
draw(2, EARLY).save(os.path.join(here, "background-early@2x.png"))
print("Wrote scripts/dmg/background.png, background-early.png and their @2x versions")
