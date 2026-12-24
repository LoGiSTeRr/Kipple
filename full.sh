#!/bin/bash
# A disk that is full to the last byte, second round: what happens after "Continue", emptying a Trash that already
# has something in it, deleting for good from Finder, copying off. On a small disk of its own: filling the startup disk
# made GitHub lose the Mac. Throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; REPO="$PWD"; N=/Volumes/Notes; mkdir -p "$WORK/own" "$SHOTS"
export HOMEBREW_NO_AUTO_UPDATE=1

V=/Volumes/Small
fill() { # fills the small disk down to the last byte it gives out
  mkdir -p "$V/fill"; for bs in 1048576 65536 4096 512; do dd if=/dev/zero of="$V/fill/$1-$bs" bs=$bs 2>/dev/null; done; sync; sleep 2
  dd if=/dev/zero of="$V/fill/$1-y" bs=4096 2>/dev/null; sync; echo "- filled: $("$WORK/tool" free "$V")"; can; }
trash() { echo "- in the Trash: $(ls -A "$V/.Trashes/$(id -u)" 2>&1 | tr '\n' ' ')"; }
can() { if echo hello > "$V/new-$RANDOM.txt" 2>/dev/null; then echo "- a new file: can be written"; else echo "- a new file: No space left"; fi; }
try() { local w="$1"; shift; printf -- "- %s: " "$w"; local o; o=$("$@" 2>&1); local r=$?; echo "${o:-no message} (exit $r)"; }
finder() { perl -e 'alarm 45; exec @ARGV' osascript -e "with timeout of ${T:-30} seconds" -e "tell application \"Finder\" to $1" -e "end timeout"; }
shot() { screencapture -x "$N/$1.png"; }
free() { sync; sleep 4; echo "- after: $("$WORK/tool" free "$V")"; can; }

big() { head -c 300000000 /dev/urandom > "$V/$1"; }

main() {
  "$WORK/ui" trusted
  for f in film1 film2 film3 film4 film5 film6; do big $f.mov; done; echo "- before: $("$WORK/tool" free "$V")"
  # Something in the Trash before the disk is full
  try "Finder, Move to Trash, with room" finder "delete (POSIX file \"$V/film1.mov\" as alias)"; trash

  echo; echo "### 2. Move to Trash in Finder, then Continue"; fill b
  (T=60 finder "delete (POSIX file \"$V/film2.mov\" as alias)" > "$N/f2.txt" 2>&1; echo "exit $?" >> "$N/f2.txt") & sleep 10; shot t2-asked; "$WORK/ui" dump Finder 40; try "pressing Continue" "$WORK/ui" press Finder "^(Continue|Delete)"; sleep 8; shot t2-after; wait %1 2>/dev/null; cat "$N/f2.txt"
  ls -l "$V/film2.mov" 2>&1; trash; free

  echo; echo "### 3. Option-Command-Delete in Finder"; fill c
  finder "reveal (POSIX file \"$V/film3.mov\" as alias)" >/dev/null 2>&1; osascript -e 'tell application "Finder" to activate'; sleep 3; try "keys" "$WORK/ui" key 51 co; sleep 5; shot t3-asked; "$WORK/ui" dump Finder 60 | grep -i -E "delete|sure|button" | head; try "pressing Delete" "$WORK/ui" press Finder "^Delete"; sleep 8; shot t3-after
  ls -l "$V/film3.mov" 2>&1; trash; free

  echo; echo "### 4. Copying a file off the full disk"; fill d
  try "cp to another disk" cp "$V/film4.mov" "$WORK/"; ls -l "$WORK/film4.mov"
  try "Finder to another disk" finder "duplicate (POSIX file \"$V/film5.mov\" as alias) to (POSIX file \"$WORK/own/\" as alias)"; ls -l "$WORK/own"

  echo; echo "### 6. An app moving to the Trash, the message"; try "app" "$WORK/tool" trash "$V/film6.mov"; ls -l "$V/film6.mov"; trash; can

  echo; echo "### 1. Emptying a Trash that already holds 300 MB"; fill a; shot t1-before
  osascript -e 'tell application "Finder" to activate' >/dev/null 2>&1
  try "Finder menu, Empty Trash" "$WORK/ui" menu Finder "^Empty Trash"; sleep 4; shot t1-asked; "$WORK/ui" dump Finder 40; try "pressing Empty Trash" "$WORK/ui" press Finder "^Empty Trash"; sleep 10; shot t1-after
  trash; free
}

if [ "$1" = part ]; then main; exit; fi
git show HEAD:full-tool.swift > "$WORK/tool.swift" 2>/dev/null || cp full-tool.swift "$WORK/tool.swift"
swiftc -O -o "$WORK/tool" "$WORK/tool.swift" 2>&1 | grep error; swiftc -O -o "$WORK/ui" ui.swift 2>&1 | grep error
dev=$(hdiutil attach -nomount ram://262144 | tr -d ' \t'); diskutil quiet erasevolume HFS+ Notes "$dev"
hdiutil create -quiet -size 3g -fs APFS -volname Small /tmp/small.dmg && hdiutil attach -quiet /tmp/small.dmg; df -k $V | tail -1
echo "# Lab results, a completely full disk, second round, a 3 GB disk image, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d)" > $N/n.md
perl -e 'alarm 840; exec @ARGV' bash "$PWD/full.sh" part >> $N/n.md 2>&1 || echo "(stopped or failed: $?)" >> $N/n.md
cp $N/n.md "$OUT"; cp $N/*.png "$SHOTS/"; for f in "$SHOTS"/*.png; do sips -Z 1100 "$f" >/dev/null 2>&1; done; cat "$OUT"
