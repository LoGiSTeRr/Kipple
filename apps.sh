#!/bin/bash
# Three cleaners with a window, on the same planted files as Mole: what they tick by themselves, what goes to the Trash,
# and what is gone at once. For the guides on kippleclean.app. Deletes files, so GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1; OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
UI="$WORK/ui"
blob() { mkdir -p "$(dirname "$1")"; dd if=/dev/urandom of="$1" bs=1000000 count="$2" 2>/dev/null; }
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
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
P=(Library/Caches/com.example.player Library/Caches/ms-playwright Library/Caches/pypoetry/virtualenvs Library/Caches/JetBrains/IntelliJIdea2026.2/LocalHistory
 Library/Caches/JetBrains/IntelliJIdea2026.2/caches Library/Caches/pip .npm/_cacache .cache/uv .cache/huggingface .ollama/models Library/Developer/Xcode/DerivedData
 Library/Developer/Xcode/Archives "Library/Developer/Xcode/iOS DeviceSupport" "Library/Application Support/Old Sketchbook" "Library/Application Support/com.example.oldnotes"
 Library/Containers/com.example.oldpaint "Library/Application Support/MobileSync" Library/Logs/com.example.player Downloads/SomeApp-1.2.dmg Downloads/contract.pdf
 .Trash/deleted-last-week.key Projects/shop/node_modules)
state() { for x in "${P[@]}"; do if [ -e "$HOME/$x" ]; then echo "  $(du -sk "$HOME/$x" | awk '{printf "%.1f MB",$1*1024/1e6}') | ~/$x"; else echo "  gone | ~/$x"; fi; done; echo "  in the Trash: $(ls -A ~/.Trash 2>/dev/null | tr '\n' ',')"; df -k / | awk 'NR==2{printf "  free: %.2f GB\n",$4*1024/1e9}'; }
allow() { sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier_type,indirect_object_identifier,flags,last_modified) VALUES('kTCCServiceSystemPolicyAllFiles','$1',0,2,4,1,0,'UNUSED',0,strftime('%s','now'));" && echo "full disk access given to $1"; }

drive() { # $1 app name, $2 short name, then patterns in the order they should be tried in every step
  local A=$1 s=$2 i pat hit last="" same=0; shift 2
  for i in $(seq 1 16); do
    limit 40 "$UI" dump "$A" 260 > "$WORK/d" 2>&1; screencapture -x "$SHOTS/$s-$i.png" 2>/dev/null
    echo; echo "-- $s step $i"; cut -c1-150 "$WORK/d" | grep -v 'AXButton \[[0-9,-]*\] *$' | head -110
    grep -q "^not running" "$WORK/d" && { pgrep -fl "$A" | head -3; return; }
    if grep -q -i -E "scanning|cleaning|removing|stop scan|analy[sz]ing" "$WORK/d" && [ "$i" -lt 14 ]; then sleep 20; continue; fi
    hit=""; for pat in "$@"; do hit=$(limit 40 "$UI" press "$A" "$pat"); case "$hit" in pressed*) break;; *) hit="";; esac; done
    echo ">> ${hit:-nothing to press}"; [ -z "$hit" ] && break
    [ "$hit" = "$last" ] && same=$((same+1)) || same=0; last=$hit; [ $same -ge 2 ] && { echo ">> the same button three times, stopping"; break; }
    sleep 9
  done; }
tool() { # $1 app name, $2 short name, patterns
  local A=$1 s=$2 b; b=$(defaults read "/Applications/$A.app/Contents/Info" CFBundleIdentifier 2>/dev/null); echo "$A $(defaults read "/Applications/$A.app/Contents/Info" CFBundleShortVersionString), $b"
  [ -n "$b" ] || return; sudo xattr -dr com.apple.quarantine "/Applications/$A.app"; allow "$b"; rm -rf ~/.Trash/*; plant 120; echo "Before:"; state
  open -a "/Applications/$A.app"; sleep 12; drive "$@"; sleep 5; echo; echo "After $A:"; state
  limit 40 "$UI" menu "$A" "^(Settings|Preferences)"; sleep 4; screencapture -x "$SHOTS/$s-settings.png"; limit 40 "$UI" dump "$A" 260 | grep -i -E "trash|permanent|delete|remov|AXCheckBox|AXRadio" | head -30
  osascript -e "tell application \"$A\" to quit" 2>/dev/null; sleep 2; pkill -f "/Applications/$A.app"; sleep 2; }

prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; csrutil status
  brew install --cask puremac 2>&1 | tail -1
  curl -sL https://www.drbuho.com/download/buhocleaner.dmg -o /tmp/b.dmg; curl -sL "https://nektony.com/download/mac-cleaner-pro/dmg/mac-cleaner-pro.dmg" -o /tmp/n.dmg
  for d in b n; do ls -l /tmp/$d.dmg; mkdir -p /tmp/m$d; yes | hdiutil attach -quiet -nobrowse -mountpoint /tmp/m$d /tmp/$d.dmg; ls /tmp/m$d; for x in /tmp/m$d/*.app; do cp -R "$x" /Applications/; done; done; ls /Applications | grep -i -E "pure|buho|clean"; }
GO='^(Continue|Next|Get Started|Start Using|Agree|Accept|I Agree|Skip|Later|Not Now|Maybe Later|Got It|Close Tour|Start Free Trial|Start Trial|Try Free|Try for Free|Free Trial|Use Free|Allow Later|Set Up Later|Grant Later|OK)( |$|…)'
pure() { tool PureMac pure "$GO" '^(Scan this Mac|Start Scan|Scan Now|Scan)( |$|…)' '^(Review|Clean|Clean Up|Clean Selected|Move to Trash|Remove|Delete)( |$|…|[0-9])'; }
buho() { tool BuhoCleaner buho "$GO" '^(Scan|Start Scan|Scan Now)( |$|…)' '^Flash Clean' '^(Clean|Remove|Delete|Confirm)( |$|…)'; }
nek() { local A; A=$(ls /Applications | grep -i -E "maccleaner|mac cleaner|MacCleaner Pro" | head -1); tool "${A%.app}" nek "$GO" '^(Scan|Start Scan|Scan Now|Analyze)( |$|…)' '^(Clean Up Mac|Clean up Mac)' '^(Review|Review and Remove|Clean|Clean Up|Remove|Delete|Confirm)( |$|…)'; }

echo "# Lab results, three cleaners with a window, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d)" > "$OUT"
for n in prepare pure buho nek; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
for f in "$SHOTS"/*.png; do sips -Z 1100 "$f" >/dev/null 2>&1; done
