#!/bin/bash
# Disk maps for the guides on kippleclean.app, second round: OmniDiskSweeper and GrandPerspective on one folder with known
# contents. What they show, what they count, and where a deleted file goes. GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
UI="$WORK/ui"; D="$HOME/Disk"
mb() { [ -e "$1" ] && du -sk "$1" 2>/dev/null | awk '{printf "%.1f MB", $1*1024/1e6}' || echo "gone"; }
blob() { mkdir -p "$(dirname "$1")"; dd if=/dev/urandom of="$1" bs=1000000 count="$2" 2>/dev/null; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
look() { shot "$2"; echo "-- $2"; limit 25 "$UI" dump "$1" "${3:-120}"; }
trash() { echo "in the Trash: $(ls -A ~/.Trash 2>/dev/null | tr '\n' ' ')"; }

prepare() {
  swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted
  brew install --cask omnidisksweeper grandperspective 2>&1 | tail -3
  for x in OmniDiskSweeper GrandPerspective; do sudo xattr -dr com.apple.quarantine "/Applications/$x.app"; echo "$x $(defaults read "/Applications/$x.app/Contents/Info.plist" CFBundleShortVersionString)"; done; ls /Applications | grep -i -E "omni|grand"
}

disk() { # one folder with known contents
  blob "$D/Movies/film.mov" 1000; cp -c "$D/Movies/film.mov" "$D/Movies/film copy.mov"
  blob "$D/.cache/models/hidden-model.bin" 800
  blob "$D/Library/Containers/net.example.chat/Data/Media/videos.bin" 600
  blob "$D/Pictures/Photos Library.photoslibrary/originals/A/clip.mov" 500
  blob "$D/Documents/Backup/data.bin" 400; ln "$D/Documents/Backup/data.bin" "$D/Documents/Backup/same file, second name.bin"
  mkdir -p "$D/Library/Containers/com.example.docker/Data/vms"; blob "$D/Library/Containers/com.example.docker/Data/vms/Docker.raw" 300; truncate -s 20g "$D/Library/Containers/com.example.docker/Data/vms/Docker.raw"
  mkdir -p "$D/Code/shop/node_modules"; for i in $(seq 1 200); do mkdir "$D/Code/shop/node_modules/p$i"; for j in $(seq 1 60); do head -c 2000 /dev/urandom > "$D/Code/shop/node_modules/p$i/$j.js"; done; done
  sync; echo "du says: $(mb "$D"); real use is about 3.6 GB plus 49 MB of small files (the copy of film.mov shares its data)"; for x in "$D"/* "$D"/.cache; do echo "  $(mb "$x") | ${x##*/}"; done
}
omni() { local A=OmniDiskSweeper P=/Applications/OmniDiskSweeper.app; open "$P"; sleep 8; look $A omni-1; "$UI" menus $A | sed -n '/^ OmniDiskSweeper/,$p' | head -60
  "$UI" press $A "^(Agree|Accept|OK|Continue)"; sleep 2
  open -a "$P" "$D"; sleep 12; look $A omni-2 200
  for n in Movies film Documents Backup data.bin; do echo "press $n"; "$UI" press $A "^$n"; sleep 3; done; look $A omni-3 200
  echo "deleting data.bin:"; "$UI" press $A "^(Trash|Delete)"; sleep 4; look $A omni-4 200; "$UI" press $A "^(Trash|Delete|OK|Yes|Move)"; sleep 6; look $A omni-5; ls -la "$D/Documents/Backup"; trash
  osascript -e "tell application \"$A\" to activate"; local t; t=$(date +%s); open -a "$P" /; for i in $(seq 1 30); do sleep 6; "$UI" dump $A 60 > /tmp/o; grep -q -i -E "scanning|sizing|calculating" /tmp/o || break; done; echo "whole disk, about $(( $(date +%s) - t )) s"; look $A omni-disk 80
  osascript -e "tell application \"$A\" to quit"; pkill -x $A; }

grand() { local A=GrandPerspective P=/Applications/GrandPerspective.app; open -a "$P" "$D"; sleep 14; look $A grand-1
  for p in "150 220" "800 240" "800 550" "150 420" "150 590" "430 590" "572 590"; do "$UI" move $p; sleep 1; "$UI" click $p; sleep 1; "$UI" dump $A 200 | grep -E "AXStaticText .*(/|GB|MB|KB)" | head -4; shot "grand-at-${p/ /-}"; done
  echo "Info window:"; "$UI" press $A "^Info"; sleep 3; look $A grand-info 200
  "$UI" click 150 420; sleep 1; echo "deleting what is under 150,420:"; "$UI" press $A "^Delete"; sleep 4; look $A grand-delete; "$UI" press $A "^(Delete|Move|OK|Trash)"; sleep 4; look $A grand-deleted; trash; for x in "$D"/* "$D"/.cache; do echo "  $(mb "$x") | ${x##*/}"; done
  "$UI" menu $A "^Settings"; sleep 3; look $A grand-settings 200; "$UI" key 13 c; sleep 1
  local t; t=$(date +%s); open -a "$P" /; sleep 5; for i in $(seq 1 40); do "$UI" dump $A 60 > /tmp/g; grep -q -i -E "progress|scanning|cancel|abort" /tmp/g || break; sleep 5; done; echo "whole disk, about $(( $(date +%s) - t )) s"; look $A grand-disk 80
  osascript -e "tell application \"$A\" to quit"; pkill -x $A; }

echo "# Lab results, disk maps second round, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d)" > "$OUT"
for n in prepare disk omni grand; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
for f in "$SHOTS"/*.png; do sips -Z 1100 "$f" >/dev/null 2>&1; done
