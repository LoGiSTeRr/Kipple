# Writes the structured data (JSON-LD) search engines read from site/index.html: the app with its prices,
# its maker, and the FAQ taken from the page itself. Run after changing the FAQ or the prices:
#   python -X utf8 scripts/site-seo.py
# It replaces everything between <!-- seo:jsonld --> and <!-- /seo:jsonld --> in the page's <head>.
import html
import json
import re

PAGE = "site/index.html"
SITE = "https://kippleclean.app/"
AUTHOR = {"@type": "Person", "name": "Daniel Borodin", "url": "https://x.com/danielborodin_"}

page = open(PAGE, encoding="utf-8").read()


def text(fragment):
    """Visible text of an HTML fragment, on one line."""
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", "", fragment))).strip()


faq = [
    {"@type": "Question", "name": text(q), "acceptedAnswer": {"@type": "Answer", "text": text(a)}}
    for q, a in re.findall(r"<details><summary>(.*?)</summary><p>(.*?)</p></details>", page, re.S)
]

app = {
    "@context": "https://schema.org",
    "@type": "SoftwareApplication",
    "name": "Kipple",
    "url": SITE,
    "image": SITE + "assets/og.png",
    "applicationCategory": "UtilitiesApplication",
    "operatingSystem": "macOS 14 or later (Apple Silicon and Intel)",
    "description": (
        "Kipple shows what's filling your Mac, even System Data, cleans it safely (everything goes to the "
        "Trash first, with Put Back) and gives messy files clear names and folders. Everything stays on your Mac."
    ),
    "author": AUTHOR,
    "offers": [
        {"@type": "Offer", "name": "Free", "price": "0", "priceCurrency": "USD"},
        {"@type": "Offer", "name": "Kipple Pro (one Mac)", "price": "27", "priceCurrency": "USD"},
        {"@type": "Offer", "name": "Kipple Pro Family (up to 3 Macs)", "price": "39", "priceCurrency": "USD"},
    ],
}
site = {"@context": "https://schema.org", "@type": "WebSite", "name": "Kipple", "url": SITE}
faq_page = {"@context": "https://schema.org", "@type": "FAQPage", "mainEntity": faq}

block = "\n".join(
    '  <script type="application/ld+json">' + json.dumps(data, ensure_ascii=False) + "</script>"
    for data in (app, site, faq_page)
)
start, end = "<!-- seo:jsonld -->", "<!-- /seo:jsonld -->"
if start not in page:
    page = page.replace("</head>", f"  {start}\n  {end}\n</head>", 1)
page = re.sub(re.escape(start) + r".*?" + re.escape(end), lambda _: f"{start}\n{block}\n  {end}", page, flags=re.S)
open(PAGE, "w", encoding="utf-8", newline="\n").write(page)
print(f"Structured data written: the app, the site, and {len(faq)} FAQ answers.")
