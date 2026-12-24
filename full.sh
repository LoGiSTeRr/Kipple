#!/bin/bash
# A disk that is full to the last byte, second round: what happens after "Continue", emptying a Trash that already
# has something in it, deleting for good from Finder, copying off, and deleting a snapshot. GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; REPO="$PWD"; N=/Volumes/Notes; mkdir -p "$WORK/own" "$SHOTS"
export HOMEBREW_NO_AUTO_UPDATE=1

fill() { # fills the startup disk down to the last byte it gives out
  mkdir -p "$WORK/fill"; for bs in 1048576 65536 4096 512; do dd if=/dev/zero of="$WORK/fill/$1-$bs" bs=$bs 2>/dev/null; done; sync; sleep 2
  dd if=/dev/zero of="$WORK/fill/$1-y" bs=4096 2>/dev/null; sync; echo "- filled: $("$WORK/tool" free "$HOME")"; can; }
can() { if echo hello > "$WORK/new-$RANDOM.txt" 2>/dev/null; then echo "- a new file: can be written"; else echo "- a new file: No space left"; fi; }
try() { local w="$1"; shift; printf -- "- %s: " "$w"; local o; o=$("$@" 2>&1); local r=$?; echo "${o:-no message} (exit $r)"; }
finder() { perl -e 'alarm 45; exec @ARGV' osascript -e "with timeout of ${T:-30} seconds" -e "tell application \"Finder\" to $1" -e "end timeout"; }
shot() { screencapture -x "$N/$1.png"; }
free() { sync; sleep 4; echo "- after: $("$WORK/tool" free "$HOME")"; can; }

big() { head -c 300000000 /dev/urandom > "$WORK/own/$1"; }

main() {
  "$WORK/ui" trusted
  echo "- before: $("$WORK/tool" free "$HOME")"
  for f in film1.mov film2.mov film3.mov film4.mov film5.mov film6.mov old.mov; do big $f; done
  # A snapshot that holds 300 MB of a file deleted afterwards
  try "snapshot made with room" tmutil localsnapshot; rm "$WORK/own/old.mov"
  # Something in the Trash before the disk is full
  try "Finder, Move to Trash, with room" finder "delete (POSIX file \"$WORK/own/film1.mov\" as alias)"
  echo "- in the Trash: $(ls -A ~/.Trash | tr '\n' ' ')"
  local free want; free=$(df -k "$HOME" | awk 'NR==2{print $4}'); want=$(( (free - 1500000) * 1024 )); "$WORK/tool" reserve "$WORK/reserve1" $want; sync; sleep 3

  echo; echo "### 1. Emptying a Trash that already holds 300 MB"; fill a; shot t1-before
  osascript -e 'tell application "Finder" to activate' >/dev/null 2>&1
  try "Finder menu, Empty Trash" "$WORK/ui" menu Finder "^Empty Trash"; sleep 4; shot t1-asked; "$WORK/ui" dump Finder 40; try "pressing Empty Trash" "$WORK/ui" press Finder "^Empty Trash"; sleep 8; shot t1-after
  echo "- in the Trash: $(ls -A ~/.Trash | tr '\n' ' ')"; free

  echo; echo "### 2. Move to Trash in Finder, then Continue"; fill b
  (T=60 finder "delete (POSIX file \"$WORK/own/film2.mov\" as alias)" > "$N/f2.txt" 2>&1; echo "exit $?" >> "$N/f2.txt") & sleep 10; shot t2-asked; "$WORK/ui" dump Finder 40; try "pressing Continue" "$WORK/ui" press Finder "^Continue"; sleep 8; shot t2-after; wait %1 2>/dev/null; cat "$N/f2.txt"
  ls -l "$WORK/own/film2.mov" 2>&1; echo "- in the Trash: $(ls -A ~/.Trash | tr '\n' ' ')"; free

  echo; echo "### 3. Option-Command-Delete in Finder"; fill c
  finder "reveal (POSIX file \"$WORK/own/film3.mov\" as alias)" >/dev/null 2>&1; osascript -e 'tell application "Finder" to activate'; sleep 3; try "keys" "$WORK/ui" key 51 co; sleep 5; shot t3-asked; "$WORK/ui" dump Finder 60 | grep -i -E "delete|sure|button" | head; try "pressing Delete" "$WORK/ui" press Finder "^Delete"; sleep 8; shot t3-after
  ls -l "$WORK/own/film3.mov" 2>&1; free

  echo; echo "### 4. Copying a file off the full disk, and onto it"; fill d
  hdiutil info | grep -c Rescue; try "cp to another disk" cp "$WORK/own/film4.mov" /Volumes/Rescue/; ls -l /Volumes/Rescue/film4.mov
  try "Finder to another disk" finder "duplicate (POSIX file \"$WORK/own/film5.mov\" as alias) to (POSIX file \"/Volumes/Rescue/\" as alias)"; ls -l /Volumes/Rescue
  (T=25 finder "duplicate (POSIX file \"/Volumes/Rescue/in.mov\" as alias) to (POSIX file \"$WORK/own/\" as alias)" > "$N/f4.txt" 2>&1; echo "exit $?" >> "$N/f4.txt") & sleep 10; shot t4-onto; "$WORK/ui" dump Finder 40 | head -40; "$WORK/ui" press Finder "^(OK|Cancel|Stop)$"; wait %1 2>/dev/null; cat "$N/f4.txt"

  echo; echo "### 5. Deleting a snapshot"; fill e; tmutil listlocalsnapshots / | tail -4
  local s; s=$(tmutil listlocalsnapshots / | grep -o '[0-9]\{4\}-[0-9-]*' | tail -1); [ -n "$s" ] && try "deleting $s" sudo tmutil deletelocalsnapshots "$s"; tmutil listlocalsnapshots / | tail -2; free
  # Trash and purge as another way
  echo; echo "### 6. An app moving to the Trash, the message"; fill f; try "app" "$WORK/tool" trash "$WORK/own/film6.mov"; ls -l "$WORK/own/film6.mov"
}

if [ "$1" = part ]; then main; exit; fi
git show HEAD:full-tool.swift > "$WORK/tool.swift" 2>/dev/null || cp full-tool.swift "$WORK/tool.swift"
swiftc -O -o "$WORK/tool" "$WORK/tool.swift" 2>&1 | grep error; swiftc -O -o "$WORK/ui" ui.swift 2>&1 | grep error
dev=$(hdiutil attach -nomount ram://262144 | tr -d ' \t'); diskutil quiet erasevolume HFS+ Notes "$dev"
hdiutil create -quiet -size 2g -fs APFS -volname Rescue /tmp/rescue.dmg && hdiutil attach -quiet /tmp/rescue.dmg; head -c 500000000 /dev/urandom > /Volumes/Rescue/in.mov
echo "# Lab results, a completely full disk, second round, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d)" > $N/n.md
( sleep 900; rm -rf "$WORK/fill" "$WORK"/reserve* ) & dog=$!
perl -e 'alarm 840; exec @ARGV' bash "$PWD/full.sh" part >> $N/n.md 2>&1 || echo "(stopped or failed: $?)" >> $N/n.md
kill $dog 2>/dev/null; rm -rf "$WORK/fill" "$WORK"/reserve*; sync; sleep 5; cp $N/n.md "$OUT"; cp $N/*.png "$SHOTS/"; for f in "$SHOTS"/*.png; do sips -Z 1100 "$f" >/dev/null 2>&1; done; cat "$OUT"
