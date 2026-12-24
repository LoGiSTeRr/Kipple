#!/bin/bash
# What Kipple's own code names real files whose names say nothing. Only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
REPO="$PWD"; WORK="$HOME/lab"; OUT="$1"; mkdir -p "$WORK"/{docs,photos,in,tool/Sources/tool,home/Documents}
UA="kipple-lab/1.0 (automated test)"
get() { curl -sfL -m 60 -A "$UA" -o "$2" "$1" || echo "missing $1"; }

documents() {
  for f in AmazonWebServices AzureInterior FlipkartInvoice NetpresseInvoice QualityHosting coolblue1 free_fiber oyo saeco; do
    get "https://raw.githubusercontent.com/invoice-x/invoice2data/master/tests/compare/$f.pdf" "$WORK/docs/$f.pdf" & done
  get https://arxiv.org/pdf/1706.03762 "$WORK/docs/paper-attention.pdf" &
  get https://www.irs.gov/pub/irs-pdf/fw9.pdf "$WORK/docs/form-w9.pdf" &
  get https://www.irs.gov/pub/irs-pdf/p501.pdf "$WORK/docs/irs-publication-501.pdf" &
  get https://www.gutenberg.org/ebooks/1342.epub3.images "$WORK/docs/pride-and-prejudice.epub" &
  get https://www.gutenberg.org/cache/epub/1342/pg1342.txt "$WORK/docs/pride-and-prejudice.txt" &
  local poi=https://raw.githubusercontent.com/apache/poi/trunk/test-data
  for f in document/SampleDoc.docx document/SampleDoc.doc document/60329.docx document/heading123.docx slideshow/SampleShow.pptx slideshow/SampleShow.ppt \
           slideshow/pptx2svg.pptx slideshow/themes.pptx spreadsheet/SampleSS.xlsx spreadsheet/SampleSS.xls spreadsheet/WithChart.xlsx spreadsheet/Formatting.xlsx; do
    get "$poi/$f" "$WORK/docs/poi-$(basename "$f")" & done
  get https://www.w3schools.com/html/mov_bbb.mp4 "$WORK/docs/bunny.mp4" &
  get https://raw.githubusercontent.com/scikit-image/scikit-image/main/pyproject.toml "$WORK/docs/pyproject.toml" &
  get https://github.com/apache/poi/archive/refs/heads/trunk.zip "$WORK/docs/source-code.zip" &
  wait
  # Made here: a workbook, a spreadsheet as text, a calendar, a contact, an email.
  printf 'Date,Shop,Amount\n2026-11-02,Mill Lane Hardware,33.49\n2026-11-04,Grocer,42.10\n' > "$WORK/docs/spending.csv"
  printf 'BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VEVENT\r\nDTSTART:20270312T091500Z\r\nSUMMARY:Dentist appointment\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n' > "$WORK/docs/dentist.ics"
  printf 'BEGIN:VCARD\r\nVERSION:3.0\r\nN:Keller;Anna;;;\r\nFN:Anna Keller\r\nEND:VCARD\r\n' > "$WORK/docs/contact.vcf"
  printf 'From: Brightwell Studio <hello@example.com>\r\nSubject: Your quote for the kitchen\r\nDate: Mon, 02 Nov 2026 10:00:00 +0000\r\nContent-Type: text/plain\r\n\r\nHello Anna\r\n' > "$WORK/docs/mail.eml"
  printf '# Packing list for Norway\n\n- boots\n- raincoat\n' > "$WORK/docs/packing.md"
}

photos() {
  python3 - "$WORK/photos" "$UA" <<'P'
import json, sys, time, urllib.error, urllib.parse, urllib.request
out, ua = sys.argv[1:3]
wanted = ["sandy beach sea", "mountain landscape alps", "city skyline", "birthday cake candles", "restaurant dish plate", "flower bouquet", "pizza", "sunset over sea",
          "domestic cat", "pet dog", "ski slope skiers", "rock concert stage", "waterfall", "old castle", "car parked street", "motorcycle", "bicycle", "wedding couple",
          "fireworks", "forest path", "group of people portrait", "office desk computer", "living room", "horse field", "bird on branch", "christmas tree lights",
          "football match", "till receipt", "airplane airport", "library books", "snow street winter", "cup of coffee"]
def ask(url):
    for wait in (3, 10, 25, 0):
        time.sleep(0.6)
        try: return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": ua}), timeout=40).read()
        except urllib.error.HTTPError as e:
            if e.code != 429 or not wait: raise
            time.sleep(wait)
for q in wanted:
    p = {"action": "query", "generator": "search", "gsrsearch": q + " filetype:bitmap", "gsrnamespace": 6, "gsrlimit": 4, "prop": "imageinfo",
         "iiprop": "url|mime", "iiurlwidth": 1280, "format": "json"}
    try: reply = json.loads(ask("https://commons.wikimedia.org/w/api.php?" + urllib.parse.urlencode(p)))
    except Exception as e: print("missing", q, e); continue
    if "query" not in reply: print("missing", q, str(reply)[:200]); continue
    for n, page in enumerate(reply["query"]["pages"].values()):
        info = page["imageinfo"][0]
        if info["mime"] != "image/jpeg": continue
        name = f"{q.replace(' ', '-')}-{n}.jpg"
        try: open(f"{out}/{name}", "wb").write(ask(info.get("thumburl") or info["url"])); print(f"{name} = {page['title']}")
        except Exception as e: print(f"missing {name}: {e}")
P
}

tool() {
  cat > "$WORK/tool/Package.swift" <<S
// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "tool", platforms: [.macOS(.v14)], dependencies: [.package(path: "$REPO/KippleCore")],
    targets: [.executableTarget(name: "tool", dependencies: [.product(name: "KippleCore", package: "KippleCore")])])
S
  cat > "$WORK/tool/Sources/tool/main.swift" <<'S'
import Foundation
import KippleCore
let folder = URL(fileURLWithPath: CommandLine.arguments[1]), home = URL(fileURLWithPath: CommandLine.arguments[2])
let start = Date()
let plan = await TidyPlanner(settings: TidySettings(minimumAge: 0), home: home).plan(folder: folder)
for i in plan.items { print("\(i.oldName)\t\(i.newName)\t\(i.destinationFolder.lastPathComponent)\t\(i.status.rawValue)\t\(i.insight.kind.rawValue)") }
for s in plan.skipped { print("skipped: \(s.name): \(s.reason)") }
FileHandle.standardError.write(Data("took \(String(format: "%.1f", Date().timeIntervalSince(start))) s for \(plan.items.count) files\n".utf8))
S
  (cd "$WORK/tool" && swift build 2>&1 | tail -3)
}

# "fetch" gets the files, while the tests run. Without it: names them.
if [ "$2" = fetch ]; then documents; photos > "$OUT/photo-key.txt" 2>&1; exit 0; fi
tool
swift "$REPO/lab/labels.swift" "$OUT" "$WORK/photos" > "$OUT/photos.txt" 2>&1
n=0; : > "$WORK/key"
for f in "$WORK"/docs/*; do n=$((n+1)); cp "$f" "$WORK/in/document ($n).${f##*.}"; printf 'document (%s).%s\t%s\n' "$n" "${f##*.}" "$(basename "$f")" >> "$WORK/key"; done
n=1000; for f in "$WORK"/photos/*.jpg; do n=$((n+1)); cp "$f" "$WORK/in/IMG_$n.JPG"; printf 'IMG_%s.JPG\t%s\n' "$n" "$(basename "$f")" >> "$WORK/key"; done
"$WORK/tool/.build/debug/tool" "$WORK/in" "$WORK/home" > "$WORK/got" 2> "$WORK/took"
awk -F'\t' 'NR==FNR{k[$1]=$2; next} {print k[$1] "  ->  " $2 "   [" $3 ", " $4 ", " $5 "]"}' "$WORK/key" "$WORK/got" | sort | tee "$OUT/real.txt"
cat "$WORK/took" | tee -a "$OUT/real.txt"
