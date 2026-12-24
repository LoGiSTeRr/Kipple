# Do the outside links in the guides still answer? Slow and needs internet, so it's separate from check-guides.mjs:
#   python -I scripts/check-sources.py [slug ...]
# "ok" and "blocked" (the site refuses scripts: open it by hand) are fine. "GONE" and "MOVED" need a look.
import concurrent.futures, glob, html, os, re, sys, urllib.error, urllib.request
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
UA = {"User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15",
      "Accept": "text/html,application/xhtml+xml,*/*", "Accept-Language": "en-US,en"}
only = set(sys.argv[1:])
links = {}
for path in glob.glob(os.path.join(ROOT, "guides", "*.html")):
    slug = os.path.basename(path)[:-5]
    if only and slug not in only: continue
    for url in re.findall(r'href=\\?"(https?://[^"\\]+)', open(path, encoding="utf-8").read()):
        links.setdefault(html.unescape(url), set()).add(slug)

def check(url):
    target = url.split("#")[0]
    try:
        with urllib.request.urlopen(urllib.request.Request(target, headers=UA), timeout=30) as r:
            end = r.geturl()
            bare = lambda u: re.sub(r"^https?://(www\.)?|/$", "", u.split("?")[0])
            home = len([p for p in re.sub(r"^https?://[^/]+", "", end.split("?")[0]).split("/") if p]) == 0 and len(bare(target).split("/")) > 1
            return ("GONE", "leads to the front page: " + end) if home else ("ok", "") if bare(end) == bare(target) else ("moved", end)
    except urllib.error.HTTPError as e:
        return ("GONE", str(e.code)) if e.code in (404, 410) else ("blocked", str(e.code))
    except Exception as e:
        return ("no answer", str(e)[:80])

with concurrent.futures.ThreadPoolExecutor(6) as pool:
    results = dict(zip(links, pool.map(check, links)))
for url, (state, note) in sorted(results.items(), key=lambda x: x[1][0]):
    if state != "ok": print(f"{state:9} {url}  {note}  [{', '.join(sorted(links[url]))}]")
print(f"{len(links)} links: " + ", ".join(f"{sum(1 for s, _ in results.values() if s == k)} {k}" for k in sorted({s for s, _ in results.values()})))
