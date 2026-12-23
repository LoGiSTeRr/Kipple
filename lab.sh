#!/bin/bash
# Tries cleaners and disk maps for the guides on kippleclean.app: what they show, and what they delete.
# It deletes files, so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
UI="$WORK/ui"; D="$WORK/Disk"
mb() { [ -e "$1" ] && du -sk "$1" 2>/dev/null | awk '{printf "%.1f MB", $1*1024/1e6}' || echo "gone"; }
blob() { mkdir -p "$(dirname "$1")"; dd if=/dev/urandom of="$1" bs=1000000 count="$2" 2>/dev/null; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }

prepare() {
  swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted
  brew install mole 2>&1 | tail -2; brew install --cask omnidisksweeper grandperspective daisydisk 2>&1 | grep -v "^==> Down" | tail -6
  for x in OmniDiskSweeper GrandPerspective DaisyDisk; do sudo xattr -dr com.apple.quarantine "/Applications/$x.app"; echo "$x $(defaults read "/Applications/$x.app/Contents/Info.plist" CFBundleShortVersionString)"; done; mo --version
}

plant() { # things a cleaner could find, with today's or an old date; $1 days old
  local old; old=$(date -v-"${1}"d +%Y%m%d%H%M)
  blob ~/Library/Caches/com.example.player/cache.bin 60
  blob ~/Library/Caches/ms-playwright/chromium-1200/browser.bin 70
  blob ~/Library/Caches/pypoetry/virtualenvs/shop-py3.13/lib/lib.bin 40
  blob ~/Library/Caches/JetBrains/IntelliJIdea2026.2/LocalHistory/changes.storageData 30
  blob ~/Library/Caches/JetBrains/IntelliJIdea2026.2/caches/content.dat 50
  blob ~/Library/Caches/pip/http-v2/x.bin 25; blob ~/.npm/_cacache/content-v2/x.bin 35; blob ~/.cache/uv/archive-v0/x/lib.bin 45
  blob ~/.cache/huggingface/hub/models--acme--mine/blobs/abc 80; blob ~/.ollama/models/blobs/sha256-abc 80
  blob ~/Library/Developer/Xcode/DerivedData/Shop-abc/Build/x.bin 90
  blob ~/Library/Developer/Xcode/Archives/2025-03-01/Shop.xcarchive/dSYMs/x.bin 30
  blob "$HOME/Library/Developer/Xcode/iOS DeviceSupport/iPhone17,1 18.2 (22C152)/Symbols/x.bin" 60
  blob "$HOME/Library/Application Support/Old Sketchbook/Drawings/holiday.sketch" 20          # an app that isn't installed, with work in it
  blob "$HOME/Library/Application Support/com.example.oldnotes/notes.sqlite" 10
  blob ~/Library/Containers/com.example.oldpaint/Data/Documents/picture.art 15
  blob "$HOME/Library/Application Support/MobileSync/Backup/00008140-0001/Manifest.db" 40
  blob ~/Library/Logs/com.example.player/log.txt 5; blob ~/Downloads/SomeApp-1.2.dmg 50; blob ~/Downloads/contract.pdf 1
  blob ~/.Trash/deleted-last-week.key 12
  blob ~/Projects/shop/node_modules/left/x.js 20; echo '{"name":"shop"}' > ~/Projects/shop/package.json
  find ~/Library/Caches/com.example.player ~/Library/Caches/ms-playwright ~/Library/Caches/pypoetry ~/Library/Caches/JetBrains "$HOME/Library/Application Support/Old Sketchbook" "$HOME/Library/Application Support/com.example.oldnotes" ~/Library/Containers/com.example.oldpaint "$HOME/Library/Developer/Xcode" "$HOME/Library/Application Support/MobileSync" ~/.cache ~/.ollama ~/.npm ~/Projects ~/.Trash ~/Downloads -exec touch -h -t "$old" {} + 2>/dev/null
}
LIST=("$HOME/Library/Caches/com.example.player" "$HOME/Library/Caches/ms-playwright" "$HOME/Library/Caches/pypoetry/virtualenvs" "$HOME/Library/Caches/JetBrains/IntelliJIdea2026.2/LocalHistory" "$HOME/Library/Caches/JetBrains/IntelliJIdea2026.2/caches" "$HOME/Library/Caches/pip" "$HOME/.npm/_cacache" "$HOME/.cache/uv" "$HOME/.cache/huggingface" "$HOME/.ollama/models" "$HOME/Library/Developer/Xcode/DerivedData" "$HOME/Library/Developer/Xcode/Archives" "$HOME/Library/Developer/Xcode/iOS DeviceSupport" "$HOME/Library/Application Support/Old Sketchbook" "$HOME/Library/Application Support/com.example.oldnotes" "$HOME/Library/Containers/com.example.oldpaint" "$HOME/Library/Application Support/MobileSync" "$HOME/Library/Logs/com.example.player" "$HOME/Downloads/SomeApp-1.2.dmg" "$HOME/Downloads/contract.pdf" "$HOME/.Trash/deleted-last-week.key" "$HOME/Projects/shop/node_modules")
state() { for p in "${LIST[@]}"; do echo "  $(mb "$p") | ${p/#$HOME/~}"; done; echo "  Trash holds: $(ls -A ~/.Trash 2>/dev/null | tr '\n' ' ')"; }

mole() {
  plant 120; echo "Planted, all 120 days old:"; state
  echo; echo '$ mo clean --dry-run'; limit 300 mo clean --dry-run </dev/null 2>&1 | sed $'s/\x1b\\[[0-9;?]*[a-zA-Z]//g' | tr '\r' '\n' | grep -v '^\s*$' | head -220
  echo; echo '$ mo clean'; yes "" | limit 420 mo clean 2>&1 | sed $'s/\x1b\\[[0-9;?]*[a-zA-Z]//g' | tr '\r' '\n' | grep -v '^\s*$' | head -220
  echo; echo "After mo clean:"; state
  echo; echo '$ mo history'; limit 30 mo history </dev/null 2>&1 | head -40; tail -40 ~/Library/Logs/mole/operations.log 2>/dev/null
  echo; echo '$ mo purge --dry-run'; limit 60 mo purge --dry-run </dev/null 2>&1 | sed $'s/\x1b\\[[0-9;?]*[a-zA-Z]//g' | head -30
  echo; echo '$ mo installer --dry-run'; limit 60 mo installer --dry-run </dev/null 2>&1 | sed $'s/\x1b\\[[0-9;?]*[a-zA-Z]//g' | head -30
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
look() { # $1 app, $2 tag : screenshot, windows
  shot "$2"; echo "-- $2"; limit 25 "$UI" dump "$1" 140; }

omni() { local A=OmniDiskSweeper; open -a $A; sleep 8; look $A omni-1; "$UI" menus $A | head -60
  open -a $A "$D"; sleep 10; look $A omni-2; "$UI" menu $A "Size Folder|Sweep|Open"; sleep 6; look $A omni-3
  "$UI" key 5 cs; sleep 2; "$UI" type "$D"; sleep 1; "$UI" key 36; sleep 2; "$UI" key 36; sleep 15; look $A omni-4
  "$UI" press $A "^(Library|Movies)"; sleep 3; look $A omni-5; "$UI" press $A "Sweep"; sleep 100; look $A omni-disk; osascript -e "tell application \"$A\" to quit"; pkill -x $A; }
grand() { local A=GrandPerspective; open -a $A "$D"; sleep 12; look $A grand-1; "$UI" menus $A | head -90
  "$UI" key 5 cs; sleep 2; "$UI" type "$D"; sleep 1; "$UI" key 36; sleep 2; shot grand-2; "$UI" key 36; sleep 15; look $A grand-3
  "$UI" menu $A "Scan [Ff]older|^Scan"; sleep 4; look $A grand-4; "$UI" press $A "^Scan$|^Open$"; sleep 12; look $A grand-5
  for p in "700 300" "300 300" "500 550"; do "$UI" click $p; sleep 1; shot "grand-click-${p/ /-}"; done; look $A grand-6; osascript -e "tell application \"$A\" to quit"; pkill -x $A; }
daisy() { local A=DaisyDisk; open -a $A "$D"; sleep 12; look $A daisy-1; "$UI" menus $A | head -70; "$UI" press $A "Continue|Try|Later|OK|Start|Skip"; sleep 6; look $A daisy-2
  open -a $A "$D"; sleep 12; look $A daisy-3; "$UI" press $A "^Scan|Scan [Ff]older"; sleep 12; look $A daisy-4; "$UI" menu $A "Scan [Ff]older"; sleep 4; look $A daisy-5
  "$UI" key 5 cs; sleep 2; "$UI" type "$D"; sleep 1; "$UI" key 36; sleep 2; "$UI" key 36; sleep 15; look $A daisy-6; osascript -e "tell application \"$A\" to quit"; pkill -x $A; }

echo "# Lab results, disk maps and Mole, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d)" > "$OUT"
for n in prepare disk omni grand daisy mole; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
