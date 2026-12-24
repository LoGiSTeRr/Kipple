#!/bin/bash
# For the guide about the Documents row in Storage settings, macOS 27: which folders does the row count, which of them does its own
# File Browser leave out, how small a file still shows up under Large Files, and does the row change when a hidden folder is gone?
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
sizes() { for f in "$HOME"/* "$HOME"/.[!.]*; do [ -e "$f" ] || continue; k=$(du -skx "$f" 2>/dev/null | cut -f1); [ "${k:-0}" -gt 5000 ] && echo "$k $(ls -ldO "$f" | awk '{print $5}') $(basename "$f")"; done | sort -rn | awk '{printf "%10.2f GB  %-10s %s\n", $1*1024/1e9, $2, $3; if ($3 != "Library") s += $1} END {printf "%10.2f GB  everything but Library\n", s*1024/1e9}'; }
prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; sw_vers; local H="$HOME"
  mkdir -p "$H/Documents/Projects" "$H/Desktop" "$H/.hiddenapp" "$H/Music" "$H/Pictures" "$H/Public" "$H/VMs/Windows.pvm" "$H/New Folder"
  mkfile 2100m "$H/Documents/Projects/interview.mov"; mkfile 1200m "$H/Desktop/desk.zip"; mkfile 3300m "$H/.hiddenapp/model.gguf"; mkfile 800m "$H/Pictures/scan.tif"; mkfile 700m "$H/Music/song.wav"; mkfile 2600m "$H/VMs/Windows.pvm/disk.hdd"
  for m in 20 40 60 90 110; do mkfile ${m}m "$H/New Folder/file-$m.bin"; done; sizes; }
row() { osascript -e 'quit app "System Settings"'; sleep 3; open "x-apple.systempreferences:com.apple.settings.Storage"; sleep ${2:-75}; shot "storage-$1"; limit 25 "$UI" dump "System Settings" 400 > "$WORK/d"
  limit 20 "$UI" texts "System Settings" | cut -c1-160 | grep -A3 -E " (Documents|Applications|Developer|macOS|Photos|Music|Other Users|System Data|iCloud)" | grep -v "Show Detail" | head -50; }
browser() { local xy; xy=$(grep -E "AXStaticText \[[0-9]+,[0-9]+\] Documents" "$WORK/d" | tail -1 | sed -E 's/.*\[[0-9]+,([0-9]+)\].*/\1/'); "$UI" click 842 "$xy"; sleep 10; shot large
  echo "### Large Files"; limit 25 "$UI" texts "System Settings" | cut -c1-140 | grep -E ",(265|693)" | head -60
  "$UI" press "System Settings" "^File Browser"; sleep 60; shot browser; echo "### File Browser"; limit 25 "$UI" texts "System Settings" | cut -c1-140 | awk -F, '$1+0 > 235 && $1+0 < 620' | head -70; }
gone() { rm -rf "$HOME/.hiddenapp"; sizes | tail -1; row after 90; }
echo "# Lab results, the Documents row, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
step() { echo "== $1 $(date +%T)"; { echo; echo "## $*"; echo; "$@" 2>&1; } | tee -a "$OUT"; cd "$SRC"; }
step prepare; step row before 90; step browser; step gone
for f in "$SHOTS"/*.png; do sips -Z 1500 "$f" >/dev/null 2>&1; done
