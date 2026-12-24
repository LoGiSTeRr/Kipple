#!/bin/bash
# Tries things in the Finder for the guides on kippleclean.app: .dmg files, renaming photos, screenshot names, Disk Utility.
# It deletes files, so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
UI="$WORK/ui"; mb() { [ -e "$1" ] && du -sk "$1" 2>/dev/null | awk '{printf "%.1f MB", $1*1024/1e6}' || echo "gone"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
measure() { cd "$(getconf DARWIN_USER_TEMP_DIR)/.." && du -hd 2 . | sort -rh | head -15; cd "$SRC"; }
prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; brew install exiftool 2>&1 | tail -1; }

diskutility() {
  open -a "Disk Utility"; sleep 6; "$UI" menus "Disk Utility" | head -70; "$UI" menu "Disk Utility" "Show All Devices"; sleep 3; shot du-all; "$UI" dump "Disk Utility" 160
  "$UI" press "Disk Utility" "^Container disk"; sleep 3; shot du-container; "$UI" dump "Disk Utility" 200; "$UI" press "Disk Utility" "^(Macintosh HD - Data|Data)"; sleep 2; shot du-data; "$UI" menu "Disk Utility" "Get Info"; sleep 2; shot du-info; "$UI" dump "Disk Utility" 200
  pkill -x "Disk Utility"
}
dmgs() {
  mkdir -p ~/Downloads; for c in firefox google-chrome vlc discord slack spotify obs whatsapp docker-desktop zoom; do brew fetch --cask $c >/dev/null 2>&1; f=$(brew --cache --cask $c); [ -f "$f" ] || { echo "$c: nothing"; continue; }
    case "$f" in *.dmg) m=$(mktemp -d); hdiutil attach -nobrowse -quiet -mountpoint "$m" "$f" <<< Y && for a in "$m"/*.app; do echo "$c: $(basename "$f" | sed 's/^[0-9a-f]*--//') $(mb "$f"), app inside $(mb "$a")"; done; hdiutil detach -quiet "$m";; *) echo "$c: $(basename "$f") $(mb "$f")";; esac; done
  local d=~/Downloads/Firefox.dmg; cp "$(brew --cache --cask firefox)" "$d"
  echo "--- 1. the usual way: copy to Applications, eject, throw the .dmg away"
  open "$d"; sleep 8; ls /Volumes; osascript -e 'tell application "Finder" to duplicate application file "Firefox.app" of disk "Firefox" to folder "Applications" of startup disk' 2>&1 | tail -1; osascript -e 'tell application "Finder" to eject disk "Firefox"'; sleep 2
  osascript -e "tell application \"Finder\" to delete (POSIX file \"$d\" as alias)" -e 'tell application "Finder" to empty trash' 2>&1 | tail -1; sleep 3; ls "$d" 2>&1
  open -a /Applications/Firefox.app; sleep 10; pgrep -lf "/Applications/Firefox.app/Contents/MacOS/firefox" | head -1 | cut -c1-120; codesign -v /Applications/Firefox.app && echo "signature fine without the .dmg"; pkill -x firefox
  echo "--- 2. the app opened from the disk image, never copied"
  local v=~/Downloads/vlc.dmg; cp "$(brew --cache --cask vlc)" "$v"; open "$v"; sleep 8; ls /Volumes; A=$(ls -d /Volumes/VLC*/VLC.app); open "$A"; sleep 8; ps -axo comm | grep -i "vlc" | head -3; shot dmg-window
  echo "eject while it runs:"; hdiutil detach "$(dirname "$A")" 2>&1 | head -2; osascript -e 'tell application "Finder" to eject (every disk whose ejectable is true)' 2>&1; sleep 3; shot dmg-eject; ls /Volumes
  echo "throwing away the .dmg while it's open:"; osascript -e "tell application \"Finder\" to delete (POSIX file \"$v\" as alias)" 2>&1 | tail -1; sleep 2; ls ~/.Trash /Volumes; osascript -e 'tell application "Finder" to empty trash' 2>&1 | tail -1; sleep 3; ls -A ~/.Trash; ls /Volumes; pgrep -x VLC >/dev/null && echo "VLC still runs"
  pkill -x VLC; sleep 2; for x in /Volumes/VLC*; do hdiutil detach "$x" 2>&1 | head -1; done; ls -d "$A" 2>&1; ls /Applications | grep -i vlc || echo "no VLC in Applications: it's gone with the .dmg"
  echo "--- 3. finding them"; mdutil -s /; mdfind -onlyin ~ 'kMDItemContentTypeTree == "public.disk-image"' | head
}
photos() {
  local P=~/Desktop/Photos; mkdir -p "$P"; local src; src=$(find /System/Library/Desktop\ Pictures /System/Library/CoreServices -name "*.heic" -o -name "*.jpg" 2>/dev/null | head -1); echo "from $src"; sips -s format jpeg -Z 800 "$src" --out "$WORK/base.jpg" >/dev/null
  local i=0; for d in "2023:07:14 10:22:31" "2023:07:14 10:22:31" "2024:12:25 09:05:00" "2025:03:02 18:40:12"; do i=$((i+1)); cp "$WORK/base.jpg" "$P/IMG_10$i.JPG"; exiftool -q -overwrite_original "-DateTimeOriginal=$d" "-CreateDate=$d" "$P/IMG_10$i.JPG"; touch -t 202606010800 "$P/IMG_10$i.JPG"; touch -t 202608150930 "$P/IMG_10$i.JPG"; done
  exiftool -T -filename -DateTimeOriginal "$P"; for f in "$P"/*; do stat -f "%N created %SB modified %Sm" "$f"; done; mdls -name kMDItemContentCreationDate "$P/IMG_101.JPG"
  open "$P"; sleep 3; "$UI" key 0 c; sleep 1; "$UI" menus Finder | sed -n '/File/,/Edit/p' | head -60; "$UI" menu Finder "^Rename"; sleep 2; shot rename-1; "$UI" dump Finder 120
  "$UI" press Finder "Replace Text"; sleep 1; "$UI" type "Format"; "$UI" key 36; sleep 1; shot rename-2; "$UI" dump Finder 120
  "$UI" press Finder "Name and Index"; sleep 1; "$UI" type "Name and Date"; "$UI" key 36; sleep 1; shot rename-3; "$UI" dump Finder 120; "$UI" press Finder "^Rename$"; sleep 3; shot rename-4; ls -1 "$P" | cat -v; "$UI" key 6 c; sleep 3; echo "after Undo:"; ls -1 "$P" | cat -v
  echo "--- Rename again"; "$UI" key 0 c; "$UI" menu Finder "^Rename"; sleep 2; shot rename-5; "$UI" dump Finder 120; "$UI" key 53
  echo "--- exiftool"; cp -R "$P" "$WORK/ex"; cd "$WORK/ex" || return; ls -1; exiftool '-TestName<DateTimeOriginal' -d '%Y-%m-%d %H.%M.%S%%-c.%%le' . ; exiftool '-FileName<DateTimeOriginal' -d '%Y-%m-%d %H.%M.%S%%-c.%%le' . ; ls -1; exiftool -T -filename -DateTimeOriginal .
  sips -s format heic "$(ls "$P"/* | head -1)" --out "$WORK/one.heic" >/dev/null 2>&1; exiftool -T -filename -DateTimeOriginal "$WORK/one.heic"
}
screens() {
  ls -1 ~/Desktop | cat -v; defaults read com.apple.screencapture 2>&1; "$UI" key 20 cs; sleep 7; ls -1 ~/Desktop | cat -v; ls ~/Desktop | grep -i screen | xxd | head -5
  defaults write com.apple.screencapture name "Shot"; "$UI" key 20 cs; sleep 7; echo "name set, nothing restarted:"; ls -1 ~/Desktop | cat -v; killall SystemUIServer; sleep 3; "$UI" key 20 cs; sleep 7; echo "after killall SystemUIServer:"; ls -1 ~/Desktop | cat -v
  defaults write com.apple.screencapture include-date -bool false; killall SystemUIServer; sleep 3; "$UI" key 20 cs; sleep 7; "$UI" key 20 cs; sleep 7; echo "include-date off, two shots:"; ls -1 ~/Desktop | cat -v
  mkdir -p ~/Pictures/Screenshots; defaults write com.apple.screencapture location ~/Pictures/Screenshots; killall SystemUIServer; sleep 3; "$UI" key 20 cs; sleep 7; echo "location set:"; ls -1 ~/Pictures/Screenshots | cat -v
  defaults delete com.apple.screencapture name; defaults delete com.apple.screencapture include-date; defaults delete com.apple.screencapture location; killall SystemUIServer; sleep 3; "$UI" key 20 cs; sleep 7; echo "back to normal:"; ls -1 ~/Desktop | cat -v
  "$UI" key 23 cs; sleep 3; shot screen-toolbar; "$UI" key 53
}
echo "# Lab results, Finder, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in measure prepare diskutility photos screens dmgs; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
