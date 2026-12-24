#!/bin/bash
# What the rows in System Settings › General › Storage really count, on macOS 27: files of known size go into known places and we read
# the rows before and after. Creates and deletes a second user, so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
put() { sudo mkdir -p "$(dirname "$2")"; sudo mkfile "${1}m" "$2"; [ -n "$3" ] && sudo chown -R "$3" "$(dirname "$2")"; }
free_() { diskutil info -plist /System/Volumes/Data | plutil -extract APFSContainerFree raw -; }

read_settings() { # $1 name: opens the page fresh, waits until it has finished calculating, prints the rows
  pkill -x "System Settings"; sleep 2; open "x-apple.systempreferences:com.apple.settings.Storage"; sleep 8
  local s; s=$(date +%s); local last="" same=0
  for i in $(seq 1 40); do limit 20 "$UI" texts "System Settings" > "$WORK/t" 2>&1; grep -q -i "calculating" "$WORK/t" && same=0 || { [ "$(cksum < "$WORK/t")" = "$last" ] && same=$((same+1)) || same=0; last=$(cksum < "$WORK/t"); }; [ $same -ge 3 ] && break; sleep 5; done
  echo "-- $1: settled after $(( $(date +%s) - s )) s, free in the container $(free_)"; shot "settings-$1"; awk '{x=$1; sub(/,.*/,"",x); print}' "$WORK/t" | grep -v "^window" | sed 's/^ *//' | cut -c1-220 | sed -n 1,140p
}

prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; sw_vers; id -un; ls -la /Users /Users/Shared; dscl . list /Users UniqueID | awk '$2>=500'; df -k / /System/Volumes/Data; diskutil apfs list | sed -n 1,80p
  tmutil listlocalsnapshots /; sudo du -xhd 1 /System/Volumes/Data 2>/dev/null | sort -rh | head -20; }

numbers() { # the same disk, asked six ways at the same moment
  read_settings base; "$UI" dump "System Settings" 260 | grep -i -E "button|info" | head -40
  open -a Finder; osascript -e 'tell application "Finder" to make new Finder window to startup disk' >/dev/null; sleep 2; limit 20 "$UI" texts Finder | grep -i "available"
  osascript -e 'tell application "Finder" to get {capacity, free space} of startup disk'; df -H /System/Volumes/Data; df -h /System/Volumes/Data; diskutil info / | grep -i -E "space|size"; system_profiler SPStorageDataType | head -14
  sudo du -xsk /System/Volumes/Data 2>/dev/null; osascript -l JavaScript -e 'ObjC.import("Foundation"); var u=$.NSURL.fileURLWithPath("/"); ["NSURLVolumeAvailableCapacityKey","NSURLVolumeAvailableCapacityForImportantUsageKey","NSURLVolumeAvailableCapacityForOpportunisticUsageKey"].map(k=>{var r=Ref(); u.getResourceValueForKeyError(r,$(k),null); return k+" "+ObjC.unwrap(r[0])}).join("\n")'
}

places1() { # sizes are 100 MB times a power of two, so a sum says which files a row counted
  local H="$HOME"
  put 100 "$H/Documents/lab/a.bin" "$USER"; put 200 "$H/Desktop/lab/a.bin" "$USER"; put 400 "$H/Downloads/lab/a.bin" "$USER"; put 800 "$H/Projects/a.bin" "$USER"
  put 1600 "$H/.hiddenthing/a.bin" "$USER"; put 3200 "$H/Library/Application Support/LabApp/a.bin" "$USER"; put 6400 "$H/Library/Caches/net.lab.app/a.bin" "$USER"
  echo "100 Documents, 200 Desktop, 400 Downloads, 800 ~/Projects, 1600 ~/.hiddenthing, 3200 ~/Library/Application Support/LabApp, 6400 ~/Library/Caches/net.lab.app"; read_settings places1
  sudo rm -rf "$H/Documents/lab" "$H/Desktop/lab" "$H/Downloads/lab" "$H/Projects" "$H/.hiddenthing" "$H/Library/Application Support/LabApp" "$H/Library/Caches/net.lab.app"; }
places2() { local H="$HOME"
  put 100 "$H/Movies/lab/a.mov" "$USER"; put 200 "$H/Music/lab/a.wav" "$USER"; put 400 "$H/Pictures/lab/a.jpg" "$USER"; put 800 "/Library/Application Support/LabApp/a.bin"; put 1600 "/opt/lab/a.bin"; put 3200 "/private/var/tmp/lab/a.bin"; put 6400 "$H/.Trash/lab/a.bin" "$USER"
  echo "100 Movies, 200 Music, 400 Pictures, 800 /Library/Application Support/LabApp, 1600 /opt/lab, 3200 /private/var/tmp, 6400 Trash"; read_settings places2
  sudo rm -rf "$H/Movies/lab" "$H/Music/lab" "$H/Pictures/lab" "/Library/Application Support/LabApp" /opt/lab /private/var/tmp/lab "$H/.Trash/lab"; }

others() { # "Other Users & Shared"
  sudo sysadminctl -addUser anna -fullName "Anna" -password "lab-pass-1" 2>&1 | tail -2; sudo createhomedir -c -u anna 2>&1 | tail -1; ls -la /Users
  read_settings newuser; put 1000 /Users/Shared/Games/a.bin "$USER"; read_settings shared1000
  put 2000 /Users/anna/Movies/a.mov anna; read_settings anna2000; put 4000 "/Users/oldhome/a.bin"; read_settings oldhome4000
  "$UI" press "System Settings" "Other Users"; sleep 4; shot others-pressed; limit 20 "$UI" texts "System Settings" | cut -c1-240 | tail -40; "$UI" key 53
  echo "as this user: du of the other home"; du -sh /Users/anna 2>&1 | tail -3; ls /Users/anna/Movies 2>&1
  open -a Finder; osascript -e 'tell application "Finder" to make new Finder window to (POSIX file "/Users" as alias)'; sleep 2; shot others-finder; osascript -e 'tell application "Finder" to make new Finder window to (POSIX file "/Users/anna" as alias)'; sleep 2; shot others-finder-anna; osascript -e 'tell application "Finder" to close windows'
  open "x-apple.systempreferences:com.apple.Users-Groups-Settings.extension"; sleep 6; shot users-pane; limit 20 "$UI" texts "System Settings" | tail -30; "$UI" press "System Settings" "Anna"; sleep 3; shot users-anna; limit 20 "$UI" texts "System Settings" | tail -30
  "$UI" press "System Settings" "Delete"; sleep 3; shot users-delete; limit 20 "$UI" texts "System Settings" | tail -30; "$UI" key 53; sleep 1; "$UI" key 53
  sudo sysadminctl -deleteUser anna -keepHome 2>&1 | tail -2; ls -la /Users "/Users/Deleted Users" 2>&1; read_settings anna-gone-home-kept
  sudo rm -rf /Users/anna "/Users/anna (Deleted)" /Users/oldhome /Users/Shared/Games; read_settings all-gone; }

echo "# Lab results, Storage settings, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in prepare numbers places1 places2 others; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
for f in "$SHOTS"/*.png; do sips -Z 1300 "$f" >/dev/null 2>&1; done
