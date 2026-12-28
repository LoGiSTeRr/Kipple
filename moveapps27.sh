#!/bin/bash
# macOS 27, for four guides on kippleclean.app: apps on another disk, apps opened from a .dmg, screenshot names, the Homebrew cache.
# It moves and deletes things, so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
fin() { limit 60 osascript -e "tell application \"Finder\" to $1" 2>&1 | tail -1; }
words() { limit 20 "$UI" texts "${1:-Finder}" | grep -v -E "AXCell|sidebar" | cut -c1-260 | head -${2:-25}; }
ask() { for p in "CoreServicesUIAgent" "UserNotificationCenter" "Finder"; do echo "[$p]"; words "$p" 12; done; }
names() { python3 -c "import os,sys; [print(ascii(n)) for n in sorted(os.listdir(os.path.expanduser(sys.argv[1]))) if not n.startswith('.')]" "$1"; }
prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; sw_vers; fin "activate"; }
homebrew() {
  local C; C=$(brew --cache); size() { echo "$1: cache $(du -sk "$C" | cut -f1) KB, installed $(du -sk "$(brew --cellar)" | cut -f1) KB"; }
  brew --version | head -1; size "as it came"; ls "$C"; du -sk "$C"/* | sort -rn | head -8
  limit 240 brew install ffmpeg >/dev/null 2>&1; size "after installing ffmpeg"
  brew cleanup -n | tail -4; limit 120 brew cleanup 2>&1 | tail -2; size "after brew cleanup"
  limit 120 brew cleanup --prune=30 2>&1 | tail -2; size "after --prune=30"
  brew cleanup --prune=all -n | tail -2; limit 120 brew cleanup --prune=all 2>&1 | tail -2; size "after --prune=all"; du -sk "$C"/* | sort -rn | head -8
  limit 120 brew cleanup -s --prune=all 2>&1 | tail -2; size "after -s --prune=all"; du -sk "$C"/* | sort -rn | head -8
  echo "--- helpers"; HOMEBREW_NO_AUTOREMOVE=1 brew uninstall ffmpeg 2>&1 | tail -1; brew cleanup -n 2>&1 | head -12; limit 120 brew cleanup 2>&1 | head -4; size "after cleanup without ffmpeg"
  echo "--- the folder thrown away"; mv "$C" ~/.Trash/HomebrewCache; limit 120 brew install jq 2>&1 | tail -2; size "after deleting the folder and installing jq"; }
screens() {
  local S=com.apple.screencapture; shoot() { "$UI" key 20 cs; sleep 7; }; rm -f ~/Desktop/Screenshot*; mkdir -p ~/Desktop/Kept; shoot; echo "as it comes:"; names ~/Desktop
  defaults write $S name "Shot"; defaults write $S include-date -bool false; shoot; shoot; echo "own name, no date, two shots:"; names ~/Desktop; mv ~/Desktop/Shot*.png ~/Desktop/Kept/; shoot; echo "both moved away, one more:"; names ~/Desktop; echo "in Kept:"; names ~/Desktop/Kept
  defaults delete $S include-date; defaults write $S name ""; shoot; echo "empty name:"; names ~/Desktop
  defaults delete $S; echo "--- choosing a place in the Options menu"; "$UI" key 23 cs; sleep 4; "$UI" popup screencaptureui "Options" "Documents" 2>&1 | tail -1; sleep 2; shot options; defaults read $S; "$UI" key 53; sleep 1; shoot; echo "Desktop:"; names ~/Desktop; echo "Documents:"; names ~/Documents
  mkdir -p ~/Pictures/Shots; defaults write $S location ~/Pictures/Shots; defaults write $S location-last ~/Pictures/Shots; shoot; echo "location by hand after that:"; names ~/Pictures/Shots; names ~/Documents; defaults read $S; defaults delete $S; }
apps() { limit 400 brew fetch --cask firefox vlc >/dev/null 2>&1; ls -d /Applications/*.app; for a in firefox vlc; do ls -la "$(brew --cache --cask $a)" | cut -c1-160; done; }
fromdmg() {
  local v=~/Downloads/vlc.dmg A; mkdir -p ~/Downloads; cp "$(brew --cache --cask vlc)" "$v"; xattr -w com.apple.quarantine "0083;$(printf %x "$(date +%s)");Safari;" "$v"; open "$v"; sleep 10; ls /Volumes; A=$(ls -d /Volumes/VLC*/VLC.app | head -1); open "$A"; sleep 12; shot dmg-open; ask; "$UI" press CoreServicesUIAgent "^Open$"; sleep 10; echo "running from:"; ps -axo comm | grep -i "vlc" | head -3
  echo "--- eject while it runs"; fin "eject disk \"$(basename "$(dirname "$A")")\""; sleep 4; shot dmg-eject; ask; "$UI" key 53; ls /Volumes
  echo "--- the .dmg to the Trash while it runs"; fin "delete (POSIX file \"$v\" as alias)"; sleep 2; pgrep -x VLC >/dev/null && echo "VLC still runs"; ls ~/.Trash; pkill -x VLC; sleep 3; for x in /Volumes/VLC*; do diskutil eject "$x" 2>&1 | tail -1; done; rm -f ~/.Trash/vlc.dmg; ls -d /Applications/VLC.app 2>&1; mdfind "kMDItemCFBundleIdentifier == 'org.videolan.vlc'"; open -b org.videolan.vlc 2>&1 | head -2; }
external() {
  hdiutil create -size 4g -fs APFS -volname Extern "$WORK/ext.sparseimage" -type SPARSE >/dev/null; hdiutil attach "$WORK/ext.sparseimage" >/dev/null; mkdir -p /Volumes/Extern/Applications
  hdiutil attach "$(brew --cache --cask firefox)" -nobrowse >/dev/null; sudo rm -rf /Applications/Firefox.app; cp -R /Volumes/Firefox/Firefox.app /Applications/; diskutil eject /Volumes/Firefox | tail -1; open /Applications/Firefox.app; sleep 15; pkill -x firefox; sleep 3; du -sh /Applications/Firefox.app ~/Library/Application\ Support/Firefox; free() { df -k / | awk 'NR==2{print $4" KB free"}'; }; free
  echo "--- moved with Finder"; fin "move (POSIX file \"/Applications/Firefox.app\" as alias) to (POSIX file \"/Volumes/Extern/Applications\" as alias)"; sleep 3; ls -d /Applications/Firefox.app /Volumes/Extern/Applications/Firefox.app; [ -e /Volumes/Extern/Applications/Firefox.app ] || ditto /Applications/Firefox.app /Volumes/Extern/Applications/Firefox.app; echo "original deleted by hand:"; fin "delete (POSIX file \"/Applications/Firefox.app\" as alias)"; rm -rf ~/.Trash/Firefox.app; sleep 5; free
  echo "--- does it open there"; open /Volumes/Extern/Applications/Firefox.app; sleep 15; pgrep -lf "Extern/Applications/Firefox" | head -1 | cut -c1-120; shot ext-running; codesign -v --deep /Volumes/Extern/Applications/Firefox.app && echo "signature fine"; echo "--- eject while it runs"; diskutil eject /Volumes/Extern 2>&1 | tail -2; pkill -x firefox; sleep 4; ls -ld ~/Library/Application\ Support/Firefox
  echo "--- found by Spotlight"; sleep 20; mdfind "kMDItemCFBundleIdentifier == 'org.mozilla.firefox'"; mdutil -s /Volumes/Extern; echo "--- an alias in Applications"; fin "make new alias file at (POSIX file \"/Applications\" as alias) to (POSIX file \"/Volumes/Extern/Applications/Firefox.app\" as alias)"; ls -la /Applications | grep -i firefox; open /Applications/Firefox.app 2>&1 | head -1; open "/Applications/Firefox.app alias" 2>&1 | head -1; sleep 8; pgrep -lf "Extern/Applications/Firefox" | head -1 | cut -c1-120; pkill -x firefox; sleep 3
  echo "--- the disk is gone"; diskutil eject /Volumes/Extern | tail -1; open -b org.mozilla.firefox 2>&1 | head -2; for f in /Applications/Firefox*; do echo "$f"; open "$f" 2>&1 | head -2; done; sleep 4; shot ext-gone; ask; "$UI" key 53; echo "--- and back"; hdiutil attach "$WORK/ext.sparseimage" >/dev/null; sleep 3; open -b org.mozilla.firefox; sleep 10; pgrep -lf "Extern/Applications/Firefox" | head -1 | cut -c1-120; pkill -x firefox
  echo "--- an ExFAT stick"; hdiutil create -size 1g -fs ExFAT -volname STICK "$WORK/stick.dmg" >/dev/null; hdiutil attach "$WORK/stick.dmg" >/dev/null; cp -R /Volumes/Extern/Applications/Firefox.app /Volumes/STICK/ 2>&1 | head -3; du -sh /Volumes/STICK/Firefox.app; codesign -v --deep /Volumes/STICK/Firefox.app 2>&1 | head -3; open /Volumes/STICK/Firefox.app 2>&1 | head -2; sleep 12; pgrep -lf "STICK/Firefox" | head -1 | cut -c1-120; shot ext-exfat; ask | head -20; pkill -x firefox
  hdiutil attach "$(brew --cache --cask vlc)" -nobrowse >/dev/null; cp -R /Volumes/VLC*/VLC.app /Volumes/STICK/ 2>&1 | head -3; codesign -v --deep /Volumes/STICK/VLC.app 2>&1 | head -3; open /Volumes/STICK/VLC.app 2>&1 | head -2; sleep 8; pgrep -lf "STICK/VLC" | head -1; pkill -x VLC; }
appstoresetting() { open -a "App Store"; sleep 12; "$UI" menu "App Store" "Settings"; sleep 5; shot appstore; words "App Store" 40; pkill -x "App Store"; }
echo "# Lab results, apps on another disk and more, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
step() { echo "== $1 $(date +%T)"; { echo; echo "## $*"; echo; "$@" 2>&1; } | tee -a "$OUT"; cd "$SRC"; }
step prepare; step screens; step apps; step external; step fromdmg; step appstoresetting; step homebrew
for f in "$SHOTS"/*.png; do sips -Z 1400 "$f" >/dev/null 2>&1; done
