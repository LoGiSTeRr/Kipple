#!/bin/bash
# For the guide about mediaanalysisd, macOS 27: how big its folder is on a clean Mac, what makes it grow, and whether it can go to the Trash by hand.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"; C="$HOME/Library/Containers/com.apple.mediaanalysisd"; K="$C/Data/Library/Caches"
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
size() { echo "### $1 $(date +%T): container $(du -sh "$C" 2>&1 | cut -f1), caches $(du -sh "$K" 2>&1 | cut -f1), bundles $(find "$K" -name '*.bundle' -maxdepth 8 2>/dev/null | wc -l | tr -d ' '), unfinished $(find "$K" -name '*.tmp.*' 2>/dev/null | wc -l | tr -d ' ')"; ps -Ao %cpu,etime,comm | grep -i -E 'mediaanalysis|ANECompiler|photoanalysis' | grep -v grep; }
prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; sw_vers; ls -ld "$C"; size start; find "$C" -maxdepth 9 -not -name '.*' 2>/dev/null | sed "s#$HOME#~#" | head -60; find "$C" -type f -size +1M -exec ls -l {} \; 2>/dev/null | awk '{print $5,$9,$10,$11}' | sort -rn | head -20; man mediaanalysisd 2>&1 | head -5; ls /System/Library/LaunchAgents | grep -i -E 'mediaanalysis|photoanalysis'; plutil -p /System/Library/LaunchAgents/com.apple.mediaanalysisd.plist | head -60; }
grow() { mkdir -p "$WORK/pics"; local n=0; find /System/Library/Desktop\ Pictures -name "*.heic" -o -name "*.jpg" 2>/dev/null | head -10 | while IFS= read -r f; do n=$((n+1)); sips -s format jpeg -Z 2500 "$f" --out "$WORK/pics/p$n.jpg" >/dev/null 2>&1; done
  screencapture -x "$HOME/Desktop/text.png"; open "$HOME/Desktop/text.png"; sleep 12; shot preview; size "after Preview opened a picture with text"; pkill -x Preview
  limit 12 qlmanage -p "$HOME/Desktop/text.png" >/dev/null 2>&1; size "after Quick Look"
  open -a Photos; sleep 12; for b in "Get Started" "Continue" "Not Now"; do "$UI" press Photos "^$b"; sleep 2; done; limit 60 osascript -e 'on run a' -e 'set f to {}' -e 'repeat with p in a' -e 'set end of f to POSIX file p' -e 'end repeat' -e 'tell application "Photos" to import f skip check duplicates yes' -e 'end run' "$WORK"/pics/*.jpg 2>&1 | tail -1
  size "after an import into Photos"; limit 15 osascript -e 'quit app "Photos"' >/dev/null 2>&1; for k in 1 2 3; do sleep 60; size "waiting $k"; done; find "$K" -maxdepth 6 2>/dev/null | sed "s#$HOME#~#" | head -40; }
trash() { mkdir -p "$K"; echo "### the way a person does it: Finder"; ls -la "$K"; open "$K"; sleep 5; shot finder-folder; "$UI" texts Finder | cut -c1-200 | head -30
  [ -e "$K/com.apple.mediaanalysisd" ] || { mkdir -p "$K/com.apple.mediaanalysisd"; dd if=/dev/zero of="$K/com.apple.mediaanalysisd/x.bundle" bs=1m count=5 2>/dev/null; echo "(folder was missing, made one)"; }
  limit 40 osascript -e "tell application \"Finder\" to delete (POSIX file \"$K/com.apple.mediaanalysisd\" as alias)" 2>&1 | tail -2; sleep 3; shot after-trash; ls -la "$K" "$HOME/.Trash"; size "after the Trash"
  open "$HOME/Desktop/text.png"; sleep 15; size "Preview again"; pkill -x Preview; sleep 60; size "a minute later"; ls -la "$K"; }
switches() { open "x-apple.systempreferences:com.apple.Localization-Settings.extension"; sleep 8; shot language-region; "$UI" texts "System Settings" | cut -c1-220 | grep -i -E 'live text|select text' ; open "x-apple.systempreferences:com.apple.Spotlight-Settings.extension"; sleep 6; shot spotlight; "$UI" texts "System Settings" | cut -c1-200 | head -60; }
echo "# Lab results, mediaanalysisd, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
step() { echo "== $1 $(date +%T)"; { echo; echo "## $*"; echo; "$@" 2>&1; } | tee -a "$OUT"; cd "$SRC"; }
step prepare; step grow; step trash; step switches
for f in "$SHOTS"/*.png; do sips -Z 1500 "$f" >/dev/null 2>&1; done
