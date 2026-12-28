#!/bin/bash
# Moving files to another disk to make room: what Finder does with drag, Command-drag and Command-Option-V, what gets lost on exFAT,
# how copies that share their data grow, and what happens when the other disk is full halfway. The "external disks" are disk images.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; UI=~/lab/ui; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x /tmp/s.png 2>/dev/null; sips -Z 1400 /tmp/s.png --out "shots/$1.png" >/dev/null 2>&1; rm -f /tmp/s.png; }
say() { echo "$*" >> "$OUT"; }
say "# Moving files to another disk, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(date -u +%F) ${GITHUB_SHA::7}"
swiftc -O -o "$UI" ui.swift 2>&1 | grep error; say "$("$UI" trusted)"; say "periodic: $(command -v periodic || echo 'no such command'); /etc/periodic: $(ls /etc/periodic 2>&1 | tr '\n' ' ')"
free() { df -m "$1" | awk 'NR==2{print $4}'; }
hdiutil create -size 3g -fs APFS -volname ExtAPFS -type UDIF ~/lab/a.dmg >/dev/null; hdiutil create -size 3g -fs ExFAT -volname ExtFAT -type UDIF ~/lab/f.dmg >/dev/null; hdiutil create -size 600m -fs APFS -volname Small -type UDIF ~/lab/s.dmg >/dev/null
for d in a f s; do hdiutil attach ~/lab/$d.dmg >/dev/null; done; sleep 3; mount | grep -E "Ext|Small" >> "$OUT"
D=~/Documents/Trip; mkdir -p "$D"; mk() { mkfile -n 1m /tmp/x; dd if=/dev/urandom of="$1" bs=1m count=$2 2>/dev/null; }
mk "$D/video.mov" 300; mk "$D/photo.jpg" 5; cp -c "$D/video.mov" "$D/video copy.mov"; echo hi > "$D/notes: draft.txt"; touch -t 201906151200 "$D/photo.jpg"; SetFile -d "06/15/2018 10:00:00" "$D/photo.jpg" 2>/dev/null
xattr -w com.apple.metadata:_kMDItemUserTags '<?xml version="1.0"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><array><string>Red
6</string></array></plist>' "$D/photo.jpg"; ln -s video.mov "$D/link to video"; mkdir "$D/My.app"; echo x > "$D/My.app/run"; chmod +x "$D/My.app/run"
osascript -e 'tell application "Finder" to set comment of (POSIX file "'"$D/photo.jpg"'" as alias) to "beach"' >/dev/null 2>&1
say "## the folder: du $(du -sm "$D" | cut -f1) MB by du; free before $(free "$HOME")"
info() { [ -e "$1" ] || { say "- $1: not there"; return; }; say "- $1: made $(stat -f %SB "$1"), changed $(stat -f %Sm "$1"), tag $(mdls -raw -name kMDItemUserTags "$1" 2>/dev/null | tr -d '\n '), extras $(xattr "$1" | tr '\n' ' '), size $(stat -f %z "$1")"; }
info "$D/photo.jpg"
# 1. Finder: copy, paste and "move item here" with the keys, as a person would do it
paste_to() { # paste_to <volume> <c or co> <name of the photo>
  open -R "$D"; sleep 3; "$UI" key 8 c; sleep 1; open "/Volumes/$1"; sleep 3; "$UI" key 9 $2; sleep 2; shot "$3-1"; for i in $(seq 1 25); do sleep 1; pgrep -x cp >/dev/null; done; shot "$3-2"
  say "after $3: on $1: $(ls "/Volumes/$1/Trip" 2>&1 | tr '\n' ';'); original: $(ls "$D" 2>&1 | wc -l | tr -d ' ') things"; }
paste_to ExtFAT c copy-fat; ls -la@ /Volumes/ExtFAT/Trip >> "$OUT" 2>&1; info "/Volumes/ExtFAT/Trip/photo.jpg"; say "used on exFAT: $(du -sm /Volumes/ExtFAT/Trip 2>/dev/null | cut -f1) MB; hidden ._ files: $(find /Volumes/ExtFAT/Trip -name '._*' | wc -l | tr -d ' ')"; ls -l /Volumes/ExtFAT/Trip/My.app 2>&1 >> "$OUT"
say "Finder's menu on Edit with Option:"; "$UI" menus Finder 2>/dev/null | grep -iE "paste|move item" >> "$OUT"
B=$(free "$HOME"); paste_to ExtAPFS co move-apfs; info "/Volumes/ExtAPFS/Trip/photo.jpg"; say "used on APFS: $(du -sm /Volumes/ExtAPFS/Trip 2>/dev/null | cut -f1) MB; disk images: free on ExtAPFS $(free /Volumes/ExtAPFS)"; sleep 12; say "free at home: $B before the move, $(free "$HOME") after; in the Trash: $(ls ~/.Trash 2>&1 | tr '\n' ';')"
# 2. Undo after a move between disks
"$UI" key 6 c; sleep 20; say "after Command-Z: original: $(ls "$D" 2>&1 | tr '\n' ';') | on ExtAPFS: $(ls /Volumes/ExtAPFS/Trip 2>&1 | tr '\n' ';')"; shot undo
# 3. The other disk is too small
[ -d "$D" ] || { mkdir -p "$D"; cp -R /Volumes/ExtAPFS/Trip/ "$D/" 2>/dev/null; }; mk "$D/second.mov" 400; mk "$D/third.mov" 300
say "## moving $(du -sm "$D" | cut -f1) MB to a disk with $(free /Volumes/Small) MB free"; paste_to Small co small; "$UI" texts Finder 2>/dev/null | head -12 >> "$OUT"; say "originals still there: $(ls "$D" | tr '\n' ';')"; "$UI" key 53
# 4. Delete on the external disk: where does it go, does the space come back?
say "## deleting on the external disk"; F=$(free /Volumes/ExtFAT); osascript -e 'tell application "Finder" to delete (POSIX file "/Volumes/ExtFAT/Trip" as alias)' >/dev/null 2>&1; sleep 4; say "free on ExtFAT: $F before, $(free /Volumes/ExtFAT) after moving to the Trash; $(ls -la /Volumes/ExtFAT/.Trashes 2>&1 | tail -3 | tr '\n' ';')"
osascript -e 'with timeout of 40 seconds
tell application "Finder" to empty trash
end timeout' >/dev/null 2>&1; sleep 6; say "after emptying: $(free /Volumes/ExtFAT)"
# 5. Drag with and without Command, with the mouse
mkdir -p ~/Desktop/DragMe; mk ~/Desktop/DragMe/a.bin 20; echo done >> "$OUT"
