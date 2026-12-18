"""Kipple's app icon: the jar (oak lid, five pebbles) on paper, the same mark as the site's favicon
(design/favicon-jar.png, chosen by Daniel), laid out on the macOS icon grid with its drop shadow.

Writes every size of Kipple/Assets.xcassets/AppIcon.appiconset, design/app-icon.png (1024 master) and
site/assets/icon.png (the logo the website shows in its header, buttons and demo).
Usage: python scripts/make_icon.py
"""
import json, os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "Kipple", "Assets.xcassets", "AppIcon.appiconset")
os.makedirs(OUT, exist_ok=True)

S = 1024
K = 4                      # drawn 4x larger, then scaled down: smooth edges
Z = S * K
TILE = 824                 # macOS grid: an 824 px rounded square centred in 1024
M = (S - TILE) // 2
U = TILE / 512 * K         # the favicon was drawn on a 512 grid: one of its units, here

PAPER_TOP, PAPER_BOTTOM = (250, 246, 238), (240, 232, 218)
PAPER = (245, 239, 228)
INK = (43, 39, 33)
OAK, OAK_SHADE = (205, 176, 133), (186, 155, 112)
PEBBLES = [  # (x, y, radius) on the 512 grid, colour
    ((186, 282, 28), (166, 155, 218)),
    ((250.5, 282, 38.5), (127, 211, 160)),
    ((318, 280, 30), (232, 163, 135)),
    ((200, 360, 46), (224, 163, 90)),
    ((300, 362, 50), (134, 169, 218)),
]


def at(x, y):
    """A point on the favicon's 512 grid, in this canvas."""
    return (M * K + x * U, M * K + y * U)


def box(x0, y0, x1, y1):
    return [*at(x0, y0), *at(x1, y1)]


# The tile: paper with a soft top-to-bottom light.
tile_mask = Image.new("L", (Z, Z), 0)
ImageDraw.Draw(tile_mask).rounded_rectangle(box(0, 0, 512, 512), radius=115 * U, fill=255)
paper = Image.new("RGBA", (Z, Z))
pd = ImageDraw.Draw(paper)
for y in range(Z):
    t = min(1, max(0, (y - M * K) / (TILE * K)))
    pd.line([(0, y), (Z, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(PAPER_TOP, PAPER_BOTTOM)) + (255,))
art = Image.new("RGBA", (Z, Z), (0, 0, 0, 0))
art.paste(paper, (0, 0), tile_mask)
d = ImageDraw.Draw(art)

# The jar: a thick ink outline around paper.
d.rounded_rectangle(box(128, 149, 385, 425), radius=48 * U, fill=INK)
d.rounded_rectangle(box(150, 171, 363, 403), radius=27 * U, fill=PAPER)

# Pebbles, each with a small highlight, inside the glass (clipped to the jar's inner edge).
pebbles = Image.new("RGBA", (Z, Z), (0, 0, 0, 0))
pd = ImageDraw.Draw(pebbles)
for (x, y, r), colour in PEBBLES:
    pd.ellipse(box(x - r, y - r, x + r, y + r), fill=colour)
for (x, y, r), _ in PEBBLES:
    hx, hy = x - 0.32 * r, y - 0.42 * r
    pd.ellipse(box(hx - 0.27 * r, hy - 0.17 * r, hx + 0.27 * r, hy + 0.17 * r), fill=(255, 255, 255, 235))
inside = Image.new("L", (Z, Z), 0)
ImageDraw.Draw(inside).rounded_rectangle(box(150, 171, 363, 403), radius=27 * U, fill=255)
clipped = Image.new("RGBA", (Z, Z), (0, 0, 0, 0))
clipped.paste(pebbles, (0, 0), Image.composite(pebbles.getchannel("A"), Image.new("L", (Z, Z), 0), inside))
art = Image.alpha_composite(art, clipped)
d = ImageDraw.Draw(art)

# The oak lid, over the jar's rim, a touch darker along its bottom edge.
d.rounded_rectangle(box(179, 98, 333, 155), radius=12 * U, fill=OAK_SHADE)
d.rounded_rectangle(box(179, 98, 333, 149), radius=12 * U, fill=OAK)

# A hairline around the tile, so it holds on light backgrounds too.
ImageDraw.Draw(art).rounded_rectangle(box(0, 0, 512, 512), radius=115 * U, outline=(0, 0, 0, 22), width=K * 2)

art = art.resize((S, S), Image.LANCZOS)

# macOS drop shadow under the tile.
shadow_mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(shadow_mask).rounded_rectangle([M, M + 12, S - M, S - M + 12], radius=185, fill=90)
shadow_mask = shadow_mask.filter(ImageFilter.GaussianBlur(22))
icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
icon.putalpha(shadow_mask)
icon = Image.alpha_composite(icon, art)

icon.save(os.path.join(ROOT, "design", "app-icon.png"))
# The website shows the tile itself (no shadow, no grid margin): it rounds and rings it in CSS.
art.crop((M, M, S - M, S - M)).resize((256, 256), Image.LANCZOS).save(
    os.path.join(ROOT, "site", "assets", "icon.png"), optimize=True)

images = []
for pt in (16, 32, 128, 256, 512):
    for scale in (1, 2):
        px = pt * scale
        name = f"icon_{pt}x{pt}{'@2x' if scale == 2 else ''}.png"
        icon.resize((px, px), Image.LANCZOS).save(os.path.join(OUT, name), optimize=True)
        images.append({"idiom": "mac", "scale": f"{scale}x", "size": f"{pt}x{pt}", "filename": name})
with open(os.path.join(OUT, "Contents.json"), "w") as f:
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
print("wrote", len(images), "icons to", os.path.abspath(OUT), "+ design/app-icon.png + site/assets/icon.png")
