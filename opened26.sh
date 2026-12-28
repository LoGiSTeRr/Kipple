#!/bin/bash
# What counts as "opened" for macOS? Every way of using a file, on its own file, and what the Mac writes down afterwards.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; UI=~/lab/ui; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "shots/$1.png" 2>/dev/null; sips -Z 1400 "shots/$1.png" >/dev/null 2>&1; }
echo "# What counts as opened, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(date -u +%F) ${GITHUB_SHA::7}" > "$OUT"
swiftc -O -o "$UI" ui.swift 2>&1 | grep error
D=~/Documents/Old; mkdir -p "$D" ~/Documents/Elsewhere; mdutil -s / >> "$OUT" 2>&1
mk() { case "$1" in *.png) sips -s format png -z 300 400 /System/Library/CoreServices/DefaultDesktop.heic --out "$D/$1" >/dev/null 2>&1 || cp got.png "$D/$1";; *.pdf) cupsfilter -m application/pdf ~/lab/base.txt > "$D/$1" 2>/dev/null;; *) echo "Old words in $1" > "$D/$1";; esac; touch -t 202301010900 "$D/$1"; }
echo "A page of text" > ~/lab/base.txt
F="00-nothing.txt 01-doubleclick.txt 02-open-command.txt 03-spacebar.txt 03-spacebar.pdf 04-open-panel.txt 05-another-app.txt 06-cat.txt 07-python.txt 08-copied.txt 09-moved.txt 10-renamed.txt 11-getinfo.txt 12-in-a-web-page.png 13-preview.png 14-preview.pdf 15-duplicated.txt 16-edited-elsewhere.txt 17-zipped.txt 18-gallery-view.png"
for f in $F; do mk "$f"; done; ls -la "$D" >> "$OUT"
info() { local p="$1"; printf '%s | last used: %s | times used: %s | attribute: %s | read: %s | changed: %s\n' "${p##*/}" "$(mdls -raw -name kMDItemLastUsedDate "$p" | cut -c1-19)" "$(mdls -raw -name kMDItemUseCount "$p")" "$(xattr "$p" 2>/dev/null | grep -c lastuseddate)" "$(stat -f %Sa -t '%Y-%m-%d %H:%M' "$p")" "$(stat -f %Sm -t '%Y-%m-%d %H:%M' "$p")"; }
sleep 20; echo "## Before" >> "$OUT"; find "$D" -type f | sort | while read -r f; do info "$f"; done >> "$OUT"
finder() { osascript -e "tell application \"Finder\"" -e activate -e "$1" -e "end tell" 2>&1 | tail -c 200; }
sel() { finder "reveal (POSIX file \"$D/$1\" as alias)" >/dev/null; sleep 2; }
q() { osascript -e "tell application \"$1\" to quit saving no" 2>/dev/null; sleep 1; }
echo "## Doing" >> "$OUT"
finder "open (POSIX file \"$D/01-doubleclick.txt\" as alias)" >> "$OUT"; sleep 4; shot doubleclick; q TextEdit
open "$D/02-open-command.txt"; sleep 4; q TextEdit
sel 03-spacebar.txt; "$UI" key 49; sleep 5; shot spacebar-txt; "$UI" key 53; sleep 1
sel 03-spacebar.pdf; "$UI" key 49; sleep 5; shot spacebar-pdf; "$UI" key 53; sleep 1
open -a TextEdit; sleep 4; "$UI" key 31 c; sleep 3; "$UI" key 5 cs; sleep 2; "$UI" type "$D/04-open-panel.txt"; sleep 1; "$UI" key 36; sleep 2; "$UI" key 36; sleep 4; shot open-panel; q TextEdit
open -a Safari "$D/05-another-app.txt"; sleep 6; shot another-app
cat "$D/06-cat.txt" >/dev/null; python3 -c "import sys; open(sys.argv[1]).read()" "$D/07-python.txt"
cp "$D/08-copied.txt" ~/Documents/Elsewhere/; finder "move (POSIX file \"$D/09-moved.txt\" as alias) to (POSIX file \"$HOME/Documents/Elsewhere\" as alias)" >/dev/null
finder "set name of (POSIX file \"$D/10-renamed.txt\" as alias) to \"10-renamed-now.txt\"" >/dev/null; finder "open information window of (POSIX file \"$D/11-getinfo.txt\" as alias)" >/dev/null; sleep 3; shot getinfo
echo "<h1>Page</h1><img src=\"12-in-a-web-page.png\">" > "$D/page.html"; open -a Safari "$D/page.html"; sleep 6; shot web-page; q Safari
open "$D/13-preview.png"; sleep 5; shot preview-png; open "$D/14-preview.pdf"; sleep 5; q Preview
finder "duplicate (POSIX file \"$D/15-duplicated.txt\" as alias)" >/dev/null; echo "one more line" >> "$D/16-edited-elsewhere.txt"; (cd "$D" && zip -q ~/lab/z.zip 17-zipped.txt)
finder "set current view of (make new Finder window to (POSIX file \"$D\" as alias)) to icon view" >/dev/null; sel 18-gallery-view.png; "$UI" key 21 c; sleep 6; shot gallery; "$UI" key 19 c; sleep 3
(cd ~/lab && mkdir -p web && echo "Fresh download" > web/fresh.txt && zip -q web/fresh.zip web/fresh.txt && cd web && python3 -m http.server 8099 >/dev/null 2>&1 &) ; sleep 2; open -a Safari "http://127.0.0.1:8099/fresh.zip"; sleep 8; "$UI" press Safari "^Allow" >/dev/null 2>&1; sleep 6; ls -laR ~/Downloads | head -20 >> "$OUT"; shot download; q Safari
curl -s -o ~/Downloads/curl.txt http://127.0.0.1:8099/fresh.txt; sleep 40
echo "## After" >> "$OUT"; find "$D" ~/Documents/Elsewhere ~/Downloads -type f ! -name '.*' | sort | while read -r f; do info "$f"; done | tee ~/lab/after.txt >> "$OUT"
echo "## Which searches find a file that was never opened" >> "$OUT"
for Q in 'kMDItemLastUsedDate < $time.today(-30)' 'kMDItemLastUsedDate < $time.today(-365)' 'kMDItemLastUsedDate != "*"' '!(kMDItemLastUsedDate >= $time.today(-30))' 'kMDItemContentModificationDate < $time.today(-365)' 'kMDItemContentModificationDate < $time.today(-365) && kMDItemLastUsedDate != "*"' 'kMDItemContentModificationDate < $time.today(-365) && !(kMDItemLastUsedDate >= $time.today(-365))'; do echo "$Q -> $(mdfind -onlyin "$D" "$Q" | sed 's#.*/##' | sort | tr '\n' ' ' | cut -c1-700)" >> "$OUT"; done
echo "## Moved to the Trash and back, and after an old date is set by hand" >> "$OUT"
finder "delete (POSIX file \"$D/01-doubleclick.txt\" as alias)" >/dev/null; sleep 3; info ~/.Trash/01-doubleclick.txt >> "$OUT" 2>&1; rm -rf ~/lab/c; cp -R "$D" ~/lab/c; cp -Rp "$D" ~/Documents/Kept; sleep 15; echo "copied with cp -R: $(info ~/lab/c/02-open-command.txt)" >> "$OUT"; echo "copied with dates: $(info ~/Documents/Kept/02-open-command.txt)" >> "$OUT"
echo "## The columns in Finder" >> "$OUT"
finder "close windows" >/dev/null; finder "set current view of (make new Finder window to (POSIX file \"$D\" as alias)) to list view" >/dev/null; sleep 2; finder "set bounds of front window to {60, 60, 1380, 760}" >/dev/null; "$UI" key 38 c; sleep 4; "$UI" dump Finder 200 | grep -iE "date|opened|sort|group|column" | head -30 >> "$OUT"; shot view-options
"$UI" press Finder "^Date Last Opened" >> "$OUT" 2>&1; sleep 3; shot column-on; "$UI" key 38 c; sleep 2; shot column
echo "## Searching in Finder" >> "$OUT"
"$UI" key 3 c; sleep 3; "$UI" dump Finder 260 | grep -iE "kind|created|modified|opened|any|popup" | head -20 >> "$OUT"; shot search; "$UI" popup Finder "^Kind" "Last opened date" >> "$OUT" 2>&1; sleep 3; shot search-opened; "$UI" dump Finder 260 | grep -iE "opened|within|exactly|before|after|today" | head -20 >> "$OUT"; "$UI" popup Finder "within last" "before" >> "$OUT" 2>&1; sleep 3; shot search-before
echo "## Storage settings" >> "$OUT"; mkfile 300m ~/Documents/big.bin; touch -t 202301010900 ~/Documents/big.bin; open "x-apple.systempreferences:com.apple.settings.Storage"; sleep 40; "$UI" dump "System Settings" 300 | grep -iE "doc|download|last|accessed|recommend" | head -30 >> "$OUT"; shot storage
echo done >> "$OUT"
