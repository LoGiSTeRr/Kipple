"""Generates a placeholder Kipple app icon (all macOS sizes). Replace with a designed icon later.
Usage: python scripts/make_icon.py
"""
import json, os
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "Kipple", "Assets.xcassets", "AppIcon.appiconset")
os.makedirs(OUT, exist_ok=True)

S = 1024
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
# macOS icon grid: ~824px rounded square centered.
m = 100
top, bottom = (126, 214, 190), (46, 140, 160)
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).rounded_rectangle([m, m, S - m, S - m], radius=185, fill=255)
grad = Image.new("RGBA", (S, S))
gd = ImageDraw.Draw(grad)
for y in range(S):
    t = y / S
    gd.line([(0, y), (S, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)) + (255,))
img.paste(grad, (0, 0), mask)
# A tidy stack of three bars, the top one shorter: "less clutter".
white = (255, 255, 255, 240)
bars = [(300, 330, 620), (300, 470, 724), (300, 610, 724)]
for x0, y0, x1 in bars:
    d.rounded_rectangle([x0, y0, x1, y0 + 92], radius=46, fill=white)
d.ellipse([650, 318, 742, 410], fill=(255, 255, 255, 150))

images = []
for pt in (16, 32, 128, 256, 512):
    for scale in (1, 2):
        px = pt * scale
        name = f"icon_{pt}x{pt}{'@2x' if scale == 2 else ''}.png"
        img.resize((px, px), Image.LANCZOS).save(os.path.join(OUT, name))
        images.append({"idiom": "mac", "scale": f"{scale}x", "size": f"{pt}x{pt}", "filename": name})
with open(os.path.join(OUT, "Contents.json"), "w") as f:
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
print("wrote", len(images), "icons to", os.path.abspath(OUT))
