#!/bin/bash
# What counts as opened, part 2: a real double-click, the Open window, files last opened years ago, and which searches find them.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; UI=~/lab/ui; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "shots/$1.png" 2>/dev/null; sips -Z 1600 "shots/$1.png" >/dev/null 2>&1; }
echo "# What counts as opened, part 2, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(date -u +%F) ${GITHUB_SHA::7}" > "$OUT"
swiftc -O -o "$UI" ui.swift 2>&1 | grep error; "$UI" trusted >> "$OUT"
D=~/Documents/Papers; mkdir -p "$D"
words() { echo "Made up for a test: $1" > ~/lab/base.txt; case "$1" in *.pdf) cupsfilter -m application/pdf ~/lab/base.txt > "$D/$1" 2>/dev/null;; *) cp ~/lab/base.txt "$D/$1";; esac; }
# name | changed | last opened (empty = never)
opened() { python3 -c "import struct,sys,datetime; print(struct.pack('<qq', int(datetime.datetime(int(sys.argv[1]),int(sys.argv[2]),int(sys.argv[3]),10).timestamp()), 0).hex())" "$@"; }
one() { local n="$1" m="$2" o="$3"; case "$n" in *.mov) mkfile 420m "$D/$n";; *.dmg) mkfile 260m "$D/$n";; *.zip) mkfile 180m "$D/$n";; *) words "$n";; esac
  touch -t "$m" "$D/$n"; [ -n "$o" ] && xattr -wx "com.apple.lastuseddate#PS" "$(opened $o)" "$D/$n"; mdimport "$D/$n"; }
one "Rental agreement.pdf" 202403011200 ""; one "Blood test.pdf" 202405201200 ""; one "Recovery codes.txt" 202301151200 ""; one "Old printer installer.dmg" 202208101200 ""
one "Summer 2023.mov" 202308201200 "2024 3 9"; one "Budget 2023.txt" 202312301200 "2023 12 30"; one "Client files.zip" 202402021200 "2024 2 5"; one "Meeting notes.txt" 202310101200 ""; one "Letter to the bank.txt" 202311111200 ""; one "Packing list.txt" 202306061200 ""; one "Recipe.txt" 202302021200 ""; one "Speech.txt" 202302031200 ""
info() { local p="$1"; printf '%s | last opened: %s | times: %s | changed: %s\n' "${p##*/}" "$(mdls -raw -name kMDItemLastUsedDate "$p" | cut -c1-19)" "$(mdls -raw -name kMDItemUseCount "$p")" "$(stat -f %Sm -t '%Y-%m-%d' "$p")"; }
all() { find "$D" -type f ! -name '.*' | sort | while read -r f; do info "$f"; done; }
sleep 25; { echo "## Before"; all; } >> "$OUT"
finder() { osascript -e "tell application \"Finder\"" -e activate -e "$1" -e "end tell" 2>&1 | tail -c 200; }
q() { osascript -e "tell application \"$1\" to quit saving no" 2>/dev/null; sleep 1; }
where() { "$UI" dump Finder 400 | grep -F "$1" | grep -oE '\[[0-9]+,[0-9]+\]' | head -1 | tr -d '[]' | tr ',' ' '; }
echo "## Doing" >> "$OUT"
finder "set current view of (make new Finder window to (POSIX file \"$D\" as alias)) to list view" >/dev/null; sleep 2; finder "set bounds of front window to {40, 60, 1400, 640}" >/dev/null; sleep 2; shot list
P=$(where "Meeting notes.txt"); echo "Meeting notes.txt is at $P" >> "$OUT"; [ -n "$P" ] && { "$UI" click $P 1; sleep 2; "$UI" click $P 2; }; sleep 6; shot doubleclick; "$UI" dump TextEdit 20 >> "$OUT" 2>&1; q TextEdit
finder "activate" >/dev/null; P=$(where "Recipe.txt"); [ -n "$P" ] && "$UI" click $P 1; sleep 1; "$UI" key 31 c; sleep 6; shot command-o; "$UI" dump TextEdit 10 >> "$OUT" 2>&1; q TextEdit
finder "activate" >/dev/null; P=$(where "Letter to the bank.txt"); [ -n "$P" ] && "$UI" click $P 1; sleep 1; "$UI" key 49; sleep 5; shot spacebar; "$UI" key 53; sleep 1
finder "activate" >/dev/null; P=$(where "Speech.txt"); [ -n "$P" ] && "$UI" click $P 1; sleep 1; "$UI" key 49; sleep 4; "$UI" press Finder "Open with TextEdit" >> "$OUT" 2>&1; sleep 5; shot spacebar-then-open; q TextEdit
open -a TextEdit; sleep 5; "$UI" key 31 c; sleep 4; "$UI" key 5 cs; sleep 3; "$UI" type "$D/Packing list.txt"; sleep 2; "$UI" key 36; sleep 3; "$UI" key 36; sleep 4; shot open-window; "$UI" dump TextEdit 12 >> "$OUT" 2>&1; q TextEdit
sleep 40; { echo "## After"; all; } >> "$OUT"
echo "## Searches in the Terminal" >> "$OUT"
for Q in 'kMDItemLastUsedDate < $time.today(-365)' 'kMDItemLastUsedDate != "*"' '!(kMDItemLastUsedDate >= $time.today(-365))' 'kMDItemContentModificationDate < $time.today(-365)' 'kMDItemLastUsedDate < $time.today(-365) || kMDItemLastUsedDate != "*"' 'kMDItemFSSize > 100000000 && (kMDItemLastUsedDate < $time.today(-365) || (kMDItemLastUsedDate != "*" && kMDItemContentModificationDate < $time.today(-365)))'; do echo "$Q -> $(mdfind -onlyin "$D" "$Q" | sed 's#.*/##' | sort | tr '\n' ',' | cut -c1-700)" >> "$OUT"; done
echo "### the command of the guide" >> "$OUT"; (time (mdfind -0 -onlyin ~ 'kMDItemFSSize > 100000000 && (kMDItemLastUsedDate < $time.today(-365) || (kMDItemLastUsedDate != "*" && kMDItemContentModificationDate < $time.today(-365)))' | xargs -0 du -h | sort -rh | head -30)) 2>&1 | sed "s|$HOME|~|" >> "$OUT"
echo "## The column in Finder" >> "$OUT"
finder "activate" >/dev/null; "$UI" key 38 c; sleep 3; "$UI" press Finder "^Date Last Opened" >> "$OUT" 2>&1; sleep 2; shot view-options; "$UI" key 38 c; sleep 2; shot column
"$UI" dump Finder 400 | grep -iE "AXButton.*(Date|Name|Size|Kind)" >> "$OUT"; P=$(where "Date Last Opened"); [ -n "$P" ] && { "$UI" click $P 1; sleep 3; shot column-sorted-1; "$UI" texts Finder | head -90 > ~/lab/s1.txt; "$UI" click $P 1; sleep 3; shot column-sorted-2; "$UI" texts Finder | head -90 > ~/lab/s2.txt; }
{ echo "### sorted once"; cat ~/lab/s1.txt; echo "### sorted twice"; cat ~/lab/s2.txt; } >> "$OUT"
echo "## The search in Finder" >> "$OUT"
"$UI" key 3 c; sleep 3; "$UI" press Finder "^.?Papers.?$" >> "$OUT" 2>&1; "$UI" popup Finder "^Kind" "Last opened date" 2>&1 | tail -1 >> "$OUT"; sleep 2; "$UI" popup Finder "within last" "before" 2>&1 | tail -1 >> "$OUT"; sleep 5; shot search-before
"$UI" dump Finder 260 | grep -vE "AXRow|AXStaticText \[1[0-9][0-9]," | head -70 >> "$OUT"
echo "### a second line with Option" >> "$OUT"
P=$("$UI" dump Finder 300 | grep -iE "AXButton.*(add|plus|\+)" | grep -oE '\[[0-9]+,[0-9]+\]' | head -1 | tr -d '[]' | tr ',' ' '); echo "plus at $P" >> "$OUT"; [ -n "$P" ] && "$UI" optclick $P; sleep 3; shot search-none-1; "$UI" popup Finder "^Any" "None" >> "$OUT" 2>&1; sleep 2; shot search-none-2; "$UI" dump Finder 260 | grep -iE "popup|button|field" | head -40 >> "$OUT"
echo "### Other" >> "$OUT"; finder "close windows" >/dev/null; finder "make new Finder window to (POSIX file \"$D\" as alias)" >/dev/null; sleep 2; "$UI" key 3 c; sleep 3; "$UI" popup Finder "^Kind" "Other" 2>&1 | tail -1 >> "$OUT"; sleep 3; shot other; "$UI" dump Finder 900 | grep -iE "opened|used|raw|query|access" | head -20 >> "$OUT"; "$UI" type "raw"; sleep 2; shot other-raw; "$UI" key 53
echo "## Storage settings" >> "$OUT"; mkdir -p ~/Movies; open "x-apple.systempreferences:com.apple.settings.Storage"; sleep 80; shot storage; "$UI" press "System Settings" "(?i)documents.*(info|more|show)|(info|more|show).*documents" >> "$OUT" 2>&1; sleep 5; shot storage-documents; limit 20 "$UI" texts "System Settings" | cut -c1-200 | head -90 >> "$OUT"; "$UI" press "System Settings" "^Last Accessed" >> "$OUT" 2>&1; sleep 3; shot storage-sorted
echo done >> "$OUT"
