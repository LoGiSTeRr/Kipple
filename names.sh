#!/bin/bash
# Measures things for the guides on kippleclean.app. It deletes caches, simulators and snapshots to see what happens,
# so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }

# Each experiment is a function; its output goes to lab.md under a heading. One failing never stops the rest.
cd "$(dirname "$0")" || exit 1; OUT="$PWD/lab.md"; WORK="$HOME/lab"; REPO="$PWD"; mkdir -p "$WORK"
export WORK OUT REPO
size() { local k; k=$(sudo du -sk "$1" 2>/dev/null | cut -f1); [ -n "$k" ] && awk -v k="$k" 'BEGIN{b=k*1024; if(b>=1e9)printf "%.2f GB",b/1e9; else printf "%.1f MB",b/1e6}' || printf "not there"; }
free_mb() { df -k /System/Volumes/Data | awk 'NR==2{printf "%d", $4*1024/1e6}'; }
run() { echo; echo "\$ $*"; "$@" 2>&1 | head -${LINES_MAX:-40}; }
sh_() { echo; echo "\$ $1"; bash -c "$1" 2>&1 | head -${LINES_MAX:-40}; }
secs() { local s=$(date +%s); "$@" >/tmp/secs.log 2>&1; local r=$?; echo "$(( $(date +%s) - s )) s (exit $r)"; }



# What Kipple's own code (the branch for the next release) makes of real and made-up documents with names that say nothing.
prepare() {
  cd "$WORK" && git clone -q --depth 1 -b fix/macos-27-access https://github.com/LoGiSTeRr/Kipple.git app
  python3 -m venv "$WORK/py" && "$WORK/py/bin/pip" -q install reportlab pypdf pillow pymupdf 2>&1 | tail -1
  mkdir -p "$WORK/real" "$WORK/made" "$WORK/scans" "$WORK/other"
  for f in AmazonWebServices AzureInterior FlipkartInvoice NetpresseInvoice QualityHosting coolblue1 coolblue2 free_fiber oyo saeco; do
    curl -sfL -m 60 -o "$WORK/real/$f.pdf" "https://raw.githubusercontent.com/invoice-x/invoice2data/master/tests/compare/$f.pdf" || echo "missing $f"; done
  curl -sfL -m 60 -o "$WORK/other/paper-attention.pdf" https://arxiv.org/pdf/1706.03762 || echo "missing paper"
  curl -sfL -m 60 -o "$WORK/other/form-w9.pdf" https://www.irs.gov/pub/irs-pdf/fw9.pdf || echo "missing form"
  "$WORK/py/bin/python" - "$WORK" <<'P'
import io, random, sys
from reportlab.lib.pagesizes import A4
from reportlab.pdfgen import canvas
import fitz
from PIL import Image, ImageFilter
from pypdf import PdfReader, PdfWriter
root = sys.argv[1]
docs = {
 "train-ticket": ["Northline Railways", "E-ticket", "", "Passenger: Anna Keller", "Booking reference: Q7XK2M", "", "Leeds to London King's Cross", "Friday 12 March 2027", "Departs 09:15   Coach C   Seat 41A", "Price: £48.50", "", "Please show this ticket on your phone or printed."],
 "bank-statement": ["Harbour Bank", "Account statement", "", "Anna Keller", "Account number: **** 4471", "Statement period: 1 November 2026 to 30 November 2026", "", "Opening balance            1,204.18", "03 Nov  Card payment  Grocer          -42.10", "14 Nov  Salary                      2,850.00", "28 Nov  Rent                         -950.00", "Closing balance            3,062.08"],
 "payslip": ["Brightwell Studio Ltd", "Payslip", "", "Employee: Anna Keller", "Pay period: November 2026", "Pay date: 27 November 2026", "", "Gross pay            3,600.00", "Income tax            -540.00", "National Insurance    -210.00", "Net pay              2,850.00"],
 "lease": ["RESIDENTIAL TENANCY AGREEMENT", "", "This agreement is made on 4 May 2026 between", "Martin Hale (the Landlord) and Anna Keller (the Tenant).", "", "1. The Landlord lets the property at 18 Mill Lane, Leeds.", "2. The term is twelve months from 1 June 2026.", "3. The rent is £950 per month.", "", "Signed by both parties"],
 "doctors-letter": ["Riverside Clinic", "Department of Cardiology", "", "9 October 2026", "", "Dear Ms Keller,", "", "Thank you for coming to your appointment on 2 October.", "Your blood results and ECG were normal.", "We would like to see you again in twelve months.", "", "Dr. P. Osei"],
 "kitchen-receipt": ["Mill Lane Hardware", "18 Mill Lane, Leeds", "RECEIPT", "", "12/08/2026  14:22", "Paint white 5 l        24.99", "Brush set               8.50", "Total                 £33.49", "Paid by card", "Thank you"],
 "manual": ["Kettle K200", "User manual", "", "Read these instructions before you use the kettle.", "1. Fill with water up to the MAX line.", "2. Close the lid and press the switch.", "Descale once a month."],
}
def make(path, lines):
    c = canvas.Canvas(path, pagesize=A4); y = 790
    for n, line in enumerate(lines):
        c.setFont("Helvetica-Bold" if n == 0 else "Helvetica", 18 if n == 0 else 11); c.drawString(60, y, line); y -= 30 if n == 0 else 20
    c.showPage(); c.save()
for name, lines in docs.items(): make(f"{root}/made/{name}.pdf", lines)
def scan(src, dst, angle, noise, dpi=150, gray=True):   # a picture of the page and nothing else, like a scanner app makes
    pix = fitz.open(src)[0].get_pixmap(dpi=dpi); im = Image.frombytes("RGB", (pix.width, pix.height), pix.samples)
    im = im.rotate(angle, expand=True, fillcolor=(246, 244, 238)).filter(ImageFilter.GaussianBlur(0.6 if noise < 20 else 1.4))
    random.seed(1); px = im.load()
    for _ in range(im.width * im.height * noise // 100):
        x, y = random.randrange(im.width), random.randrange(im.height); r, g, b = px[x, y]; d = random.randint(-40, 40); px[x, y] = tuple(max(0, min(255, v + d)) for v in (r, g, b))
    (im.convert("L") if gray else im).save(dst, "PDF", resolution=dpi)
scan(f"{root}/made/kitchen-receipt.pdf", f"{root}/scans/receipt-straight.pdf", 0, 5)
scan(f"{root}/made/kitchen-receipt.pdf", f"{root}/scans/receipt-tilted.pdf", 4, 10)
scan(f"{root}/made/kitchen-receipt.pdf", f"{root}/scans/receipt-sideways.pdf", 90, 5)
scan(f"{root}/made/doctors-letter.pdf", f"{root}/scans/doctors-letter-poor.pdf", 2, 30, dpi=90)
scan(f"{root}/real/AmazonWebServices.pdf", f"{root}/scans/aws-invoice.pdf", 1, 5)
scan(f"{root}/real/QualityHosting.pdf", f"{root}/scans/german-invoice.pdf", -1, 5)
w = PdfWriter()
for p in PdfReader(f"{root}/real/AmazonWebServices.pdf").pages: w.add_page(p)
w.encrypt("secret"); w.write(f"{root}/other/locked-invoice.pdf")
P
  ls "$WORK"/real "$WORK"/made "$WORK"/scans "$WORK"/other
}

rename() {
  mkdir -p "$WORK/tool/Sources/tool" "$WORK/in"
  cat > "$WORK/tool/Package.swift" <<S
// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "tool", platforms: [.macOS(.v14)], dependencies: [.package(path: "$WORK/app/KippleCore")],
    targets: [.executableTarget(name: "tool", dependencies: [.product(name: "KippleCore", package: "KippleCore")])])
S
  cat > "$WORK/tool/Sources/tool/main.swift" <<'S'
import Foundation
import KippleCore
let folder = URL(fileURLWithPath: CommandLine.arguments[1]), home = URL(fileURLWithPath: CommandLine.arguments[2])
let start = Date()
let plan = await TidyPlanner(settings: TidySettings(minimumAge: 0), home: home).plan(folder: folder)
for i in plan.items.sorted(by: { $0.oldName < $1.oldName }) {
    print("\(i.oldName) | \(i.newName) | \(i.destinationFolder.lastPathComponent) | \(i.status.rawValue) | \(i.insight.kind.rawValue) \(String(format: "%.2f", i.insight.confidence)) | \(i.insight.reasons.joined(separator: "; "))")
}
for s in plan.skipped { print("skipped: \(s.name): \(s.reason)") }
print("took \(String(format: "%.1f", Date().timeIntervalSince(start))) s for \(plan.items.count) files")
S
  n=0; : > "$WORK/key"
  for f in "$WORK"/real/*.pdf "$WORK"/made/*.pdf "$WORK"/scans/*.pdf "$WORK"/other/*.pdf; do n=$((n+1)); cp "$f" "$WORK/in/document($n).pdf"; echo "document($n).pdf = $(basename "$(dirname "$f")")/$(basename "$f")" >> "$WORK/key"; done
  cat "$WORK/key"; echo; cd "$WORK/tool" && swift build 2>&1 | tail -3
  mkdir -p "$WORK/home/Documents"; .build/debug/tool "$WORK/in" "$WORK/home"
  echo; echo "Spotlight and PDF titles:"; for f in "$WORK"/real/*.pdf "$WORK"/other/*.pdf; do echo "$(basename "$f"): $(mdls -name kMDItemTitle -raw "$f" 2>/dev/null)"; done
}

# How often is Kipple right? 125 sample invoices that carry their real sender, total and date as data inside the PDF.
score() {
  cd "$WORK" && git clone -q --depth 1 https://github.com/ZUGFeRD/corpus.git corpus
  mkdir -p "$WORK/tool2/Sources/tool2"; sed 's/"tool"/"tool2"/g' "$WORK/tool/Package.swift" > "$WORK/tool2/Package.swift"
  cat > "$WORK/tool2/Sources/tool2/main.swift" <<'S'
import Foundation
import KippleCore
let root = URL(fileURLWithPath: CommandLine.arguments[1])
var out: [[String: String]] = []
let files = (FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? []).filter { $0.pathExtension.lowercased() == "pdf" }
for f in files.sorted(by: { $0.path < $1.path }) {
    let facts = FileReader.facts(for: f), i = Classifier.insight(for: facts)
    let c = i.date.map { Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: $0) }
    out.append(["path": f.path, "kind": i.kind.rawValue, "org": i.organization ?? "", "amount": i.amount.map { "\($0.amount)" } ?? "", "currency": i.amount?.currency ?? "",
                "date": c.map { String(format: "%04d%02d%02d", $0.year!, $0.month!, $0.day!) } ?? "", "guess": i.dateIsGuess ? "1" : "", "rows": facts.rows, "text": facts.text])
}
try JSONSerialization.data(withJSONObject: out).write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
S
  cd "$WORK/tool2" && swift build 2>&1 | tail -3; .build/debug/tool2 "$WORK/corpus" "$WORK/got.json"
  "$WORK/py/bin/python" - "$WORK/got.json" "$OUTDIR" <<'P'
import sys, re, json, html, hashlib, unicodedata, collections
from pypdf import PdfReader
got = json.load(open(sys.argv[1])); seen = set(); n = 0
R = collections.defaultdict(collections.Counter); bad = []
norm = lambda s: "".join(c for c in unicodedata.normalize("NFD", (s or "").lower()) if c.isalnum())
for g in got:
    b = open(g["path"], "rb").read(); h = hashlib.md5(b).hexdigest()
    if h in seen: continue
    seen.add(h); xml = None
    try:
        for name, data in PdfReader(g["path"]).attachments.items():
            if name.lower().endswith(".xml"): xml = data[0].decode("utf-8", "replace"); break
    except Exception: pass
    if not xml: continue
    x = re.sub(r"<(/?)[\w]+:", r"<\1", xml); n += 1
    m = re.search(r"<SellerTradeParty>.*?</SellerTradeParty>", x, re.S); s = re.sub(r"<DefinedTradeContact>.*?</DefinedTradeContact>", "", m.group(0), flags=re.S) if m else ""
    name = re.search(r"<Name>\s*(.*?)\s*</Name>", s, re.S); name = html.unescape(name.group(1)) if name else ""
    total = re.search(r"<GrandTotalAmount[^>]*>\s*([\d.,-]+)", x); total = total.group(1) if total else ""
    d = re.search(r"<(?:Header)?ExchangedDocument>.*?<IssueDateTime>.*?(\d{8})", x, re.S); d = d.group(1) if d else ""
    def note(what, value, ok):
        k = "none" if not value else "right" if ok else "WRONG"; R[what][k] += 1
        if k != "right": bad.append((what, k, value, {"sender": name, "total": total, "date": d}[what].replace("\n", " ").replace("\r", ""), g["path"].split("/")[-1]))
    note("sender", g["org"], norm(g["org"]) in norm(name) or norm(name) in norm(g["org"]))
    note("total", g["amount"], bool(total) and g["amount"] and abs(float(g["amount"]) - float(total)) < 0.005)
    note("date", "" if g["guess"] else g["date"], g["date"] == d); R["kind"][g["kind"]] += 1
print(n, "invoices"); [print(k, dict(v)) for k, v in R.items()]
c = collections.Counter(b[:4] for b in bad); first = {}
for b in bad: first.setdefault(b[:4], b[4])
for k, v in sorted(c.items()): print(" | ".join(map(str, k)), "|", v, "|", first[k])
json.dump(got, open(sys.argv[2] + "/got.json", "w"), ensure_ascii=False)
P
}
export OUTDIR="$(dirname "$OUT")"

if [ "$1" = part ]; then "$2"; exit $?; fi

echo "# Lab results, renaming with the next release, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d)" > "$OUT"
for e in prepare:420 rename:900 score:900; do
  n=${e%%:*}; t=${e##*:}; echo "== $n"
  { echo; echo "## $n"; echo; perl -e 'alarm shift; exec @ARGV' "$t" bash "$REPO/names.sh" part "$n" 2>&1 || echo "(stopped or failed: $?)"; } | tee -a "$OUT"
  cd "$REPO"
done
