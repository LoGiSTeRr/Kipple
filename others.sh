#!/bin/bash
# "Other Users & Shared" in Storage settings: does it really count other people's accounts? Files of known size go into the Shared folder, into
# another user's home folder and into a home folder nobody owns anymore; then we read the rows at once and again after 6 and 12 minutes.
# Creates and deletes a user, so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
put() { sudo mkdir -p "$(dirname "$2")"; sudo mkfile "${1}m" "$2"; [ -n "$3" ] && sudo chown -R "$3" "$(dirname "$2")"; }
rows() { # only the rows with their sizes
  awk '{x=$1; sub(/,.*/,"",x); print}' "$WORK/t" | sed 's/^ *//' | grep -E "of .* used|Available|[0-9] ?(GB|MB|KB)$|,[0-9]+ (Applications|Developer|Documents|macOS|System Data|Trash|Other Users|Music|Photos|Mail|Messages|iCloud|Books|Podcasts|TV)" | cut -d' ' -f2- | uniq | paste -sd'|' - | sed 's/|/ | /g'; }
settings() { # $1 name: opens the page fresh and waits until it has finished calculating
  pkill -x "System Settings"; sleep 2; open "x-apple.systempreferences:com.apple.settings.Storage"; sleep 8; local s last="" same=0; s=$(date +%s)
  for i in $(seq 1 60); do limit 20 "$UI" texts "System Settings" > "$WORK/t" 2>&1; grep -q -i "calculating" "$WORK/t" && same=0 || { [ "$(cksum < "$WORK/t")" = "$last" ] && same=$((same+1)) || same=0; last=$(cksum < "$WORK/t"); }; [ $same -ge 3 ] && break; sleep 5; done
  screencapture -x "$SHOTS/$1.png"; echo "-- $1, $(date +%T), settled after $(( $(date +%s) - s )) s, free $(diskutil info -plist /System/Volumes/Data | plutil -extract APFSContainerFree raw -)"; rows; }

prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; sw_vers; ls -la /Users /Users/Shared; sudo du -sh /Users/Shared /Users/* 2>/dev/null; settings base; }
fill() {
  sudo sysadminctl -addUser anna -fullName "Anna" -password "lab-pass-1" 2>&1 | tail -1; sudo createhomedir -c -u anna 2>&1 | tail -1
  put 1000 /Users/Shared/Games/a.bin "$USER"; settings "shared 1000 MiB"
  put 2000 /Users/anna/Movies/a.mov anna; settings "anna 2000 MiB"
  put 4000 /Users/oldhome/a.bin; settings "old home folder 4000 MiB"
  put 500 /Users/Shared/annas/a.bin anna; sudo chmod -R 700 /Users/Shared/annas; settings "in Shared, but only anna may open it, 500 MiB"; }
later() { sleep 360; settings "6 minutes later"; sleep 330; settings "12 minutes later"; }
click() { for r in "Other Users" "System Data"; do "$UI" press "System Settings" "^$r"; sleep 3; screencapture -x "$SHOTS/click-${r%% *}.png"; done; "$UI" key 53
  open -a Finder; osascript -e 'tell application "Finder" to make new Finder window to (POSIX file "/Users" as alias)' >/dev/null; sleep 3; screencapture -x "$SHOTS/finder-users.png"; du -sh /Users/* 2>&1 | tail -8; }
gone() { sudo sysadminctl -deleteUser anna -keepHome 2>&1 | tail -1; settings "account deleted, home folder kept"; sudo rm -rf /Users/anna; settings "home folder deleted"; sudo rm -rf /Users/oldhome /Users/Shared/Games /Users/Shared/annas; settings "all gone"; }

echo "# Lab results, Other Users & Shared, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in prepare fill later click gone; do echo "== $n $(date +%T)"; { echo; echo "## $n"; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
for f in "$SHOTS"/*.png; do sips -Z 1300 "$f" >/dev/null 2>&1; done
