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

# Before launch the offers are pre-orders, so search engines and AI summaries don't call Kipple available yet.
# The Release workflow writes the new version here and runs this script again.
LAUNCHED = "launched: true" in open("site/config.js", encoding="utf-8").read()
AVAILABILITY = "https://schema.org/InStock" if LAUNCHED else "https://schema.org/PreOrder"

app = {
    "@context": "https://schema.org",
    "@type": "SoftwareApplication",
    "name": "Kipple",
    "url": SITE,
    "image": SITE + "assets/og.png",
    "screenshot": SITE + "assets/og.png",
    "softwareVersion": "1.0.1",
    "applicationCategory": "UtilitiesApplication",
    "operatingSystem": "macOS 14 or later (Apple Silicon and Intel)",
    "description": (
        "Kipple is an AI Mac cleaner and file organizer. It explains what fills your Mac, even System Data and big "
        "folders nobody recognizes, cleans safely (removals go to the Trash first, with Put Back) and gives messy "
        "files clear names and folders. Your files stay on your Mac."
    ),
    "featureList": [
        "AI analysis: what big unknown folders are, whether they come back by themselves and whether they can go",
        "Plain-English explanations of System Data",
        "Files read on the Mac by on-device AI, named by what's inside and sorted into folders",
        "Clean up with the Trash first and Put Back",
        "Duplicate finder",
        "Menu bar warning before the disk fills up",
    ],
    "author": AUTHOR,
    "offers": [
        {"@type": "Offer", "name": "Free", "price": "0", "priceCurrency": "USD", "url": SITE + "pricing"},
        {"@type": "Offer", "name": "Kipple Pro (one Mac)", "price": "27", "priceCurrency": "USD", "url": SITE + "pricing"},
        {"@type": "Offer", "name": "Kipple Pro Family (up to 3 Macs)", "price": "39", "priceCurrency": "USD", "url": SITE + "pricing"},
    ],
}
for offer in app["offers"]:
    offer["availability"] = AVAILABILITY
# Who publishes Kipple, with the jar as its logo (what search engines show beside the site's name).
org = {
    "@context": "https://schema.org",
    "@type": "Organization",
    "@id": SITE + "#org",
    "name": "Kipple",
    "url": SITE,
    "logo": SITE + "icon-512.png",
    "email": "hello@kippleclean.app",
    "founder": [AUTHOR, {"@type": "Person", "name": "Fakhraddin Yuzbashev"}],
    "sameAs": [AUTHOR["url"]],
}
app["publisher"] = {"@id": SITE + "#org"}
site = {"@context": "https://schema.org", "@type": "WebSite", "name": "Kipple", "url": SITE,
        "publisher": {"@id": SITE + "#org"}}
faq_page = {"@context": "https://schema.org", "@type": "FAQPage", "mainEntity": faq}

block = "\n".join(
    '  <script type="application/ld+json">' + json.dumps(data, ensure_ascii=False) + "</script>"
    for data in (app, org, site, faq_page)
)
start, end = "<!-- seo:jsonld -->", "<!-- /seo:jsonld -->"
if start not in page:
    page = page.replace("</head>", f"  {start}\n  {end}\n</head>", 1)
page = re.sub(re.escape(start) + r".*?" + re.escape(end), lambda _: f"{start}\n{block}\n  {end}", page, flags=re.S)
open(PAGE, "w", encoding="utf-8", newline="\n").write(page)
print(f"Structured data written: the app, its publisher, the site, and {len(faq)} FAQ answers.")
