#!/bin/bash
# Where Finder and Terminal show a folder that macOS keeps at the top level of the Data disk, such as "macOS Install Data", and
# whether Finder can empty it. GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; sips -Z 1200 "$SHOTS/$1.png" >/dev/null 2>&1; }
D="/System/Volumes/Data"; F="$D/macOS Install Data"
place() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; sw_vers; echo "### real one?"; ls -ldO "$F" "/macOS Install Data" 2>&1; ls -la / ; echo "### top level of Data"; ls -laO "$D"; cat /usr/share/firmlinks
  sudo mkdir "$F" && sudo mkfile 300m "$F/part1" && sudo mkdir "$F/Locked Files" && sudo mkfile 5m "$F/Locked Files/x"; echo "### Terminal at /"; ls -ld "/macOS Install Data" 2>&1; ls -ldO "$F"; sudo mkdir "/macOS Install Data" 2>&1; }
finder() { open /; sleep 4; shot root; echo "### Finder's window at /"; limit 8 "$UI" texts Finder | head -40; osascript -e 'tell application "Finder" to get name of every item of (POSIX file "/" as alias)' 2>&1; osascript -e 'tell application "Finder" to close every window'
  open "$D"; sleep 4; shot data; echo "### Finder's window at $D"; osascript -e 'tell application "Finder" to get name of every item of (POSIX file "/System/Volumes/Data" as alias)' 2>&1; limit 8 "$UI" texts Finder | head -30; mdfind -name "macOS Install Data" | head -3; }
empty() { a=$(df -k "$D" | awk 'NR==2{print $4}'); limit 25 osascript -e 'tell application "Finder" to delete (POSIX file "/System/Volumes/Data/macOS Install Data/part1" as alias)' 2>&1 & sleep 9; shot delete; limit 6 "$UI" texts SecurityAgent 2>/dev/null | head; limit 6 "$UI" texts Finder | head -6; wait; ls -la "$F"
  limit 25 osascript -e 'tell application "Finder" to delete (POSIX file "/System/Volumes/Data/macOS Install Data" as alias)' 2>&1 & sleep 9; shot delete-folder; limit 6 "$UI" texts SecurityAgent 2>/dev/null | head; wait; ls -ld "$F" 2>&1; ls -la ~/.Trash; echo "free KB $a -> $(df -k "$D" | awk 'NR==2{print $4}')"; }
echo "# Lab results, folders at the top level of the Data disk, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in place finder empty; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
