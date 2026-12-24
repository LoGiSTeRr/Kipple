#!/bin/bash
# Second part for the guide about freeing space without deleting: is an app still signed and does it still open after macOS's hidden
# compression, does a file stay compressed when it's changed or copied, what does Preview's "Reduce File Size" do to a scan.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; W="$HOME/lab"; mkdir -p "$W" shots; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
mb() { du -sk "$1" | awk '{printf "%.1f MB", $1*1024/1e6}'; }
free() { df -k /System/Volumes/Data | awk 'NR==2{printf "%.1f MB free\n", $4*1024/1e6}'; }

apps() {
  limit 400 brew install --cask vlc firefox 2>&1 | tail -2
  for a in VLC Firefox; do
    local o="/Applications/$a.app" n="$W/$a.app"; [ -e "$o" ] || { echo "$a missing"; continue; }
    echo "### $a"; free
    /usr/bin/time -p ditto --hfsCompression "$o" "$n" 2>&1 | head -1
    echo "before $(mb "$o"), after $(mb "$n")"; free
    echo "signature before: $(codesign --verify --deep --strict "$o" 2>&1 && echo fine)"
    echo "signature after:  $(codesign --verify --deep --strict "$n" 2>&1 && echo fine)"
    echo "Apple's check after: $(spctl -a -vv "$n" 2>&1 | head -2 | tr '\n' ' ')"
    echo "different files: $(diff -rq "$o" "$n" 2>&1 | wc -l)"
    echo "compressed files: $(find "$n" -type f -flags +compressed | wc -l) of $(find "$n" -type f | wc -l)"
    rm -rf "$o"; mv "$n" "$o"; sync; sleep 5; echo "after the swap:"; free
    xattr -dr com.apple.quarantine "$o" 2>/dev/null; open -a "$o"; sleep 15
    echo "runs: $(pgrep -fl "$a.app/Contents/MacOS" | head -1)"; screencapture -x "shots/$a.png"; osascript -e "quit app \"$a\"" ; sleep 3
    osascript -e "tell application \"Finder\" to get {size, physical size} of (POSIX file \"$o\" as alias)" 2>&1
  done; }

file() { # one text file: compressed, then opened, changed and copied
  log show --last 10m --style syslog > "$W/a.txt" 2>/dev/null; ls -la "$W/a.txt"; echo "plain: $(mb "$W/a.txt")"
  ditto --hfsCompression "$W/a.txt" "$W/b.txt"; echo "compressed: $(mb "$W/b.txt")"; ls -lO "$W/b.txt"
  cp "$W/b.txt" "$W/c.txt"; echo "copy with cp: $(mb "$W/c.txt")"; cp -c "$W/b.txt" "$W/d.txt"; echo "copy like Finder's: $(mb "$W/d.txt")"; ls -lO "$W/d.txt"
  echo "one more line" >> "$W/b.txt"; sync; echo "after adding a line: $(mb "$W/b.txt")"; ls -lO "$W/b.txt"
  osascript -e "tell application \"Finder\" to get {size, physical size} of (POSIX file \"$W/d.txt\" as alias)" 2>&1; }

scan() { # a scan is a PDF full of photos
  local n=0; find /System/Library/Desktop\ Pictures /System/Library/CoreServices \( -name "*.heic" -o -name "*.jpg" \) -size +500k 2>/dev/null | head -8 | while IFS= read -r f; do n=$((n+1)); sips -s format jpeg -s formatOptions 90 -Z 3000 "$f" --out "$W/p$n.jpg" >/dev/null 2>&1; done
  ls -la "$W"/p*.jpg
  cat > "$W/pdf.js" <<'E'
ObjC.import('Quartz'); ObjC.import('Cocoa');
function run(a) {
  var d = $.PDFDocument.alloc.init;
  for (var i = 1; i < a.length; i++) { var im = $.NSImage.alloc.initWithContentsOfFile(a[i]); if (!im.isNil()) d.insertPageAtIndex($.PDFPage.alloc.initWithImage(im), d.pageCount); }
  d.writeToFile(a[0] + '/scan.pdf');
  var f = $.QuartzFilter.quartzFilterWithURL($.NSURL.fileURLWithPath('/System/Library/Filters/Reduce File Size.qfilter'));
  var s = $.PDFDocument.alloc.initWithURL($.NSURL.fileURLWithPath(a[0] + '/scan.pdf'));
  var o = $.NSMutableDictionary.alloc.init; o.setObjectForKey(f, $('QuartzFilter')); s.writeToFileWithOptions(a[0] + '/small.pdf', o); return s.pageCount;
}
E
  limit 120 osascript -l JavaScript "$W/pdf.js" "$W" "$W"/p*.jpg; ls -la "$W"/*.pdf
  for f in scan small; do sips -s format png "$W/$f.pdf" --out "$SRC/shots/$f.png" >/dev/null 2>&1; done
  ls /System/Library/Filters | head -20; }

photo() { # the same photo as HEIC, at different qualities, and the free tools that come with macOS
  for q in default 90 80 60; do if [ $q = default ]; then sips -s format heic "$W/p1.jpg" --out "$W/h$q.heic"; else sips -s format heic -s formatOptions $q "$W/p1.jpg" --out "$W/h$q.heic"; fi >/dev/null 2>&1; done
  ls -la "$W"/p1.jpg "$W"/h*.heic; for q in default 60; do sips -s format jpeg -s formatOptions 90 -Z 1200 "$W/h$q.heic" --out "$SRC/shots/h$q.jpg" >/dev/null 2>&1; done; sips -Z 1200 "$W/p1.jpg" --out "$SRC/shots/orig.jpg" >/dev/null 2>&1; }

echo "# Lab results, compressing, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
step() { echo "== $1 $(date +%T)"; { echo; echo "## $*"; echo; "$@" 2>&1; } | tee -a "$OUT"; cd "$SRC"; }
step file; step scan; step photo; step apps
