# Renders site/assets/og.png, the 1200x630 card shown when someone shares the site.
#   git show origin/ci-logs:screenshots/04b-storage-cleaned-light.png > jar.png
#   python -X utf8 scripts/make-og-image.py jar.png
# Needs Pillow and fontTools (pip install pillow fonttools brotli). Run from the repo root.
import os, sys, tempfile

from fontTools.ttLib import TTFont

from PIL import Image, ImageDraw, ImageFont, ImageFilter

S = tempfile.gettempdir()
SHOT = sys.argv[1] if len(sys.argv) > 1 else "jar.png"

inter = os.path.join(S, "kipple-og-Inter.ttf")

if not os.path.exists(inter):

    f = TTFont("site/fonts/InterVariable.woff2"); f.flavor = None; f.save(inter)

W, H = 1200, 630

bg = (245, 239, 228); ink = (43, 39, 33); muted = (139, 131, 119); accent = (14, 116, 104)

card = Image.new("RGB", (W, H), bg)

# the jar, cropped from the CI screenshot of the app

jar = Image.open(SHOT).convert("RGB").crop((236, 120, 700, 636))

scale = 500 / jar.height

jar = jar.resize((int(jar.width * scale), 500), Image.LANCZOS)

x0 = W - jar.width - 70

# soften the crop's left edge into the paper

mask = Image.new("L", jar.size, 255)

d = ImageDraw.Draw(mask)

for i in range(60):

    d.line([(i, 0), (i, jar.height)], fill=int(255 * i / 60))

card.paste(jar, (x0, 76), mask)

draw = ImageDraw.Draw(card)

serif = ImageFont.truetype("Kipple/Resources/Fonts/ShipporiMincho-SemiBold.ttf", 54)

def inter_at(size, weight):

    f = ImageFont.truetype(inter, size); f.set_variation_by_axes([min(32, max(14, size)), weight]); return f

sans = inter_at(26, 500)

small = inter_at(21, 450)

icon = Image.open("site/assets/icon.png").convert("RGBA").resize((64, 64), Image.LANCZOS)

card.paste(icon, (70, 70), icon)

draw.text((150, 84), "Kipple", font=inter_at(34, 600), fill=ink)

y = 214

draw.text((70, y), "Room to", font=serif, fill=ink)

draw.text((70 + draw.textlength("Room to ", font=serif), y), "breathe.", font=serif, fill=accent)

draw.text((70, y + 74), "Files in their place.", font=serif, fill=ink)

draw.text((72, y + 178), "Mac cleaner and file organizer in one.", font=sans, fill=muted)

draw.text((72, y + 218), "Trash first · undo built in · nothing uploaded · $27 once", font=small, fill=muted)

print("text right edge", 70 + draw.textlength("Files in their place.", font=serif), "jar left", x0)

card.save("site/assets/og.png", optimize=True)

print("saved", os.path.getsize("site/assets/og.png"))

