#!/bin/bash
# For the guide about moving the Photos library to an external disk, macOS 27: a small library, moved to an APFS disk and to an exFAT one.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"; L="$HOME/Pictures/Photos Library.photoslibrary"
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
look() { sleep "${2:-6}"; shot "$1"; echo "--- $1"; limit 25 "$UI" texts Photos | cut -c1-260 | head -${3:-30}; }
quit() { limit 15 osascript -e 'quit app "Photos"' >/dev/null 2>&1; sleep 4; pkill -x Photos; sleep 2; }
prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; sw_vers; mkdir -p "$WORK/pics"; local n=0; find /System/Library/Desktop\ Pictures "/System/Library/Screen Savers" -name "*.heic" -o -name "*.jpg" 2>/dev/null | head -12 | while IFS= read -r f; do n=$((n+1)); sips -s format jpeg -Z 3000 "$f" --out "$WORK/pics/p$n.jpg" >/dev/null 2>&1; done; ls "$WORK/pics" | wc -l
  hdiutil create -size 4g -fs APFS -volname Outside "$WORK/outside.dmg" >/dev/null; hdiutil create -size 4g -fs ExFAT -volname Stick "$WORK/stick.dmg" >/dev/null; hdiutil create -size 4g -fs "HFS+J" -volname Older "$WORK/older.dmg" >/dev/null; for d in outside stick older; do hdiutil attach "$WORK/$d.dmg" | tail -1; done; ls -d "$HOME/Pictures/"*; }
first() { open -a Photos; look first-start 15; for b in "Get Started" "Continue" "Not Now" "Skip"; do "$UI" press Photos "^$b"; sleep 2; done; look first-ready 5; limit 120 osascript -e 'on run a' -e 'set f to {}' -e 'repeat with p in a' -e 'set end of f to POSIX file p' -e 'end repeat' -e 'tell application "Photos" to import f skip check duplicates yes' -e 'end run' "$WORK"/pics/*.jpg 2>&1 | tail -2; look imported 10; du -sh "$L"; "$UI" key 43 c; look settings-home 4 40; "$UI" key 53; quit; }
move() { # $1 volume
  echo "### $1: $(diskutil info "/Volumes/$1" | grep "File System Personality")"; time ditto "$L" "/Volumes/$1/Photos Library.photoslibrary"; du -sh "/Volumes/$1/Photos Library.photoslibrary"; open "/Volumes/$1/Photos Library.photoslibrary"; look "$1-open" 14 40; "$UI" key 43 c; look "$1-settings" 4 50; "$UI" press Photos "Use as System Photo Library"; look "$1-system" 4 40; "$UI" key 53; "$UI" key 13 c; quit; }
finderdrag() { rm -rf "/Volumes/Outside/Photos Library.photoslibrary"; echo "### the way Apple describes: Finder"; limit 120 osascript -e "tell application \"Finder\" to duplicate (POSIX file \"$L\" as alias) to (POSIX file \"/Volumes/Outside\" as alias)" 2>&1 | tail -1; ls -la /Volumes/Outside; mv "$L" "$HOME/Pictures/Old.photoslibrary"; open -a Photos; look after-rename 14 30; quit; open "/Volumes/Outside/Photos Library.photoslibrary"; look outside-again 14 20; quit; }
unplugged() { hdiutil detach /Volumes/Outside -force; open -a Photos; look unplugged 14 40; "$UI" press Photos "(?i)open other|other library"; look other-library 4 40; quit; hdiutil attach "$WORK/outside.dmg" | tail -1; open -a Photos; look plugged-again 14 20; quit; defaults read com.apple.Photos 2>/dev/null | grep -i -E "librar" | head; ls -la "$HOME/Pictures"; }
echo "# Lab results, Photos library on an external disk, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
step() { echo "== $1 $(date +%T)"; { echo; echo "## $*"; echo; "$@" 2>&1; } | tee -a "$OUT"; cd "$SRC"; }
step prepare; step first; step move Outside; step move Stick; step move Older; step finderdrag; step unplugged
for f in "$SHOTS"/*.png; do sips -Z 1500 "$f" >/dev/null 2>&1; done
