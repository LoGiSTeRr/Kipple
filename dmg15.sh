#!/bin/bash
# Installer files for the guide "Can I delete .dmg files after installing?": how big popular ones are, what happens to an app that
# was only opened from its disk image, and when the space really comes back. GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; sips -Z 1200 "$SHOTS/$1.png" >/dev/null 2>&1; }
free() { df -k /System/Volumes/Data | awk 'NR==2{printf "%.0f", $4/1000*1.024}'; }   # MB
CASKS="google-chrome firefox zoom slack discord spotify whatsapp telegram notion figma visual-studio-code docker-desktop vlc obs steam dropbox microsoft-teams microsoft-word signal chatgpt claude iina handbrake-app blender gimp libreoffice"

sizes() { # what people download, and how big the app is once it's in Applications
  swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; sw_vers; for c in $CASKS; do (limit 240 brew fetch --cask "$c" >/dev/null 2>&1) & done; wait
  local t=0 n=0; for c in $CASKS; do f=$(brew --cache --cask "$c" 2>/dev/null); [ -f "$f" ] || { echo "- $c: not downloaded"; continue; }; r=$(readlink -f "$f" 2>/dev/null || echo "$f"); b=$(stat -f %z "$r"); t=$((t+b)); n=$((n+1)); k=${r##*.}; echo "- $c: $((b/1000000)) MB, .$k ($(basename "$r" | sed 's/^[0-9a-f]*--//'))"; done
  echo "together: $n files, $((t/1000000)) MB"; }

copy_kept() { # the normal way: drag to Applications, eject, delete the .dmg
  cp "$(readlink -f "$(brew --cache --cask firefox)")" ~/Downloads/Firefox.dmg; ls -la ~/Downloads/*.dmg; M=$(hdiutil attach ~/Downloads/Firefox.dmg -nobrowse | grep -o '/Volumes/.*' | tail -1); echo "mounted at $M"; ls "$M"; sudo rm -rf /Applications/Firefox.app; cp -R "$M/Firefox.app" /Applications/; hdiutil detach "$M"
  a=$(free); limit 30 osascript -e 'tell application "Finder" to delete (POSIX file "'"$HOME"'/Downloads/Firefox.dmg" as alias)'; b=$(free); rm -rf ~/.Trash/*; sleep 3; c=$(free); echo "free MB: before $a, in the Trash $b, Trash emptied $c"
  open -a /Applications/Firefox.app; sleep 12; pgrep -lf /Applications/Firefox.app | head -2; shot installed; pkill -f Firefox.app; sleep 2; }

from_image() { # the mistake: opened from the disk image, never copied
  cp "$(readlink -f "$(brew --cache --cask vlc)")" ~/Downloads/vlc.dmg; sudo rm -rf /Applications/VLC.app; a=$(free); hdiutil attach ~/Downloads/vlc.dmg | tail -1; sleep 4; shot image-open; M=$(ls -d /Volumes/VLC* | head -1); xattr -dr com.apple.quarantine "$M/VLC.app" 2>/dev/null
  open "$M/VLC.app"; sleep 9; ps -axo comm | grep -i "vlc" | head -3; shot running-from-image
  echo "### eject while it runs"; limit 20 osascript -e 'tell application "Finder" to eject disk "'"$(basename "$M")"'"' 2>&1; sleep 3; shot eject-while-running; ls -d "$M" 2>&1; limit 5 "$UI" texts Finder | head -12; "$UI" press Finder "^(OK|Cancel)"
  echo "### the .dmg goes to the Trash while its disk is open"; limit 30 osascript -e 'tell application "Finder" to delete (POSIX file "'"$HOME"'/Downloads/vlc.dmg" as alias)' 2>&1; sleep 2; ls ~/Downloads/*.dmg 2>&1; ls -d "$M"; b=$(free)
  limit 40 osascript -e 'tell application "Finder" to empty trash' 2>&1; sleep 4; ls -A ~/.Trash; c=$(free); echo "free MB: before $a, .dmg in the Trash $b, Trash emptied with the disk still open $c"; shot emptied; limit 5 "$UI" texts Finder | head -12; "$UI" press Finder "^(OK|Cancel|Continue)"
  ps -axo comm | grep -i "vlc" | head -2; echo "### now quit it and eject"; pkill -f VLC.app; sleep 3; hdiutil detach "$M" 2>&1 | tail -1; sleep 4; d=$(free); echo "free MB after ejecting: $d"; ls -d "$M" 2>&1; ls -d /Applications/VLC.app 2>&1; open -a VLC 2>&1; }

dock() { # what the Dock shows for an app that only ever lived in a disk image
  cp "$(readlink -f "$(brew --cache --cask iina)")" ~/Downloads/iina.dmg 2>/dev/null; hdiutil attach ~/Downloads/iina.dmg -nobrowse >/dev/null; M=$(ls -d /Volumes/IINA* | head -1); [ -d "$M/IINA.app" ] || { ls /Volumes; return; }; defaults write com.apple.dock persistent-apps -array-add "<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>$M/IINA.app</string><key>_CFURLStringType</key><integer>0</integer></dict></dict></dict>"; killall Dock; sleep 5; shot dock-1; hdiutil detach "$M"; rm ~/Downloads/iina.dmg; killall Dock; sleep 5; shot dock-2; }

find_them() { # where they lie, and the ways to find them
  mkdir -p ~/Documents/old; cp "$(readlink -f "$(brew --cache --cask vlc)")" ~/Documents/old/a.dmg; cp ~/Documents/old/a.dmg ~/Downloads/b.dmg; hdiutil create -size 20m -fs APFS -volname Mine ~/Desktop/mine.dmg >/dev/null; sleep 25
  echo "mdfind disk images:"; mdfind "kMDItemContentTypeTree == 'com.apple.disk-image'" | grep "$HOME" | head; echo "by name:"; mdfind -name .dmg | grep "$HOME" | head; echo "find:"; time find ~ -name "*.dmg" -size +10M -not -path "*/Library/Caches/Homebrew/*" 2>/dev/null | head
  open ~; sleep 2; "$UI" key 3 c; sleep 1; "$UI" type "kind:disk image"; sleep 6; shot finder-search; limit 6 "$UI" texts Finder | head -40; for v in 14 15 26; do echo; done; ls -la ~/Library/Caches/*/ 2>/dev/null | grep -i -E "\.dmg|\.pkg" | head; }

pkgs() { # a .pkg isn't needed afterwards either
  f=$(readlink -f "$(brew --cache --cask zoom)"); cp "$f" ~/Downloads/zoom.pkg; sudo installer -pkg ~/Downloads/zoom.pkg -target / | tail -1; rm ~/Downloads/zoom.pkg; open -a zoom.us; sleep 9; ps -axo comm | grep -i zoom.us | head -2; pkutil=$(pkgutil --pkgs | grep zoom); echo "receipt: $pkutil"; pkgutil --files $pkutil | wc -l; pkill -f zoom.us; }

echo "# Lab results, installer files, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in sizes copy_kept from_image dock find_them pkgs; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
