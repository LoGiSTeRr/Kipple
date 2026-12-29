# Draws the 1200x630 picture people see when someone shares a guide: site/assets/guides/og/<slug>.jpg
#   python -X utf8 scripts/make-guide-cards.py            all guides without a card
#   python -X utf8 scripts/make-guide-cards.py <slug>...  these again (after a new headline)
#   python -X utf8 scripts/make-guide-cards.py pages      the pages in pages/ (not the help), into site/assets/pages/
# Then run build-guides.mjs (build-pages.mjs for pages), which uses a guide's own card if there is one. Needs Pillow, fontTools and brotli.
# Logo, jar and colors come from site/assets/og.png, so redraw the cards if that changes (delete the folder first).
import json, os, pathlib, re, sys, tempfile, html

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "site/assets/guides/og"; OUT.mkdir(parents=True, exist_ok=True)
INK, MUTED, ACCENT = (43, 39, 33), (139, 131, 119), (14, 116, 104)
W, H, LEFT, RIGHT = 1200, 630, 70, 672  # the title's column; the jar's price tag starts at 690

def font(name):
    path = os.path.join(tempfile.gettempdir(), f"kipple-og-{name}.ttf")
    if not os.path.exists(path):
        f = TTFont(ROOT / f"site/fonts/{name}.woff2"); f.flavor = None; f.save(path)
    return path

def inter(size, weight):
    f = ImageFont.truetype(font("InterVariable"), size); f.set_variation_by_axes([min(32, max(14, size)), weight]); return f

def serif(size): return ImageFont.truetype(font("ShipporiMincho-SemiBold-latin"), size)

def words(h1):  # [(word, color)], with the part in <span class="ac"> in the accent color
    out = []
    for i, part in enumerate(re.split(r'<span class="ac">(.*?)</span>', h1)):
        out += [(w, ACCENT if i % 2 else INK) for w in html.unescape(re.sub(r"<[^>]+>", "", part)).split()]
    return out

def wrap(draw, ws, f, width=RIGHT - LEFT):
    lines, line = [], []
    for w in ws:
        if line and draw.textlength(" ".join(x for x, _ in line + [w]), font=f) > width: lines.append(line); line = [w]
        else: line.append(w)
    return lines + [line]

def card(src, out=None, line="A guide by Daniel Borodin, maker of Kipple"):
    raw = src.read_text(encoding="utf-8").replace("{{cleanerCount}}", str(len(json.loads((ROOT / "guides/cleaners.json").read_text(encoding="utf-8"))))).replace("{{testCount}}", str(len(json.loads((ROOT / "guides/tests.json").read_text(encoding="utf-8")))))
    meta = json.loads(re.match(r"\s*<!--(.*?)-->", raw, re.S).group(1))
    img = Image.open(ROOT / "site/assets/og.png").convert("RGB"); draw = ImageDraw.Draw(img)
    draw.rectangle((0, 150, RIGHT + 8, H), fill=img.getpixel((5, 300)))  # the homepage's text goes, logo and jar stay
    ws = words(meta["h1"])
    for size in range(58, 35, -2):
        f = serif(size); lines = wrap(draw, ws, f); step = round(size * 1.3)
        if len(lines) * step <= 330 and all(draw.textlength(" ".join(w for w, _ in l), font=f) <= RIGHT - LEFT for l in lines): break
    for width in range(RIGHT - LEFT, 250, -10):  # as narrow as the same number of lines allows: no lone last word
        even = wrap(draw, ws, f, width)
        if len(even) > len(lines) or any(draw.textlength(" ".join(w for w, _ in l), font=f) > width for l in even): break
        best = even
    lines = best; y = 186 + (330 - len(lines) * step) // 2
    for l in lines:
        x = LEFT
        for w, color in l: draw.text((x, y), w, font=f, fill=color); x += draw.textlength(w + " ", font=f)
        y += step
    draw.text((LEFT + 2, 540), line, font=inter(22, 450), fill=MUTED)
    out = out or OUT / f"{src.stem}.jpg"; img.save(out, quality=88, subsampling=0, optimize=True)
    print(f"{src.stem}: {len(lines)} lines at {size}, {out.stat().st_size // 1024} KB")

ask = sys.argv[1:]
if ask == ["pages"]:
    (ROOT / "site/assets/pages").mkdir(exist_ok=True)
    for src in sorted((ROOT / "pages").glob("*.html")):
        card(src, ROOT / f"site/assets/pages/{src.stem}.jpg", "kippleclean.app")
    sys.exit()
for src in sorted((ROOT / "guides").glob("*.html")):
    if src.stem in ask or (not ask and not (OUT / f"{src.stem}.jpg").exists()): card(src)
