#!/bin/bash
# Do apps open faster after their caches are cleared? The same launches with caches, right after deleting them, and once more. And after emptying the memory.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
echo "# Speed and caches, macOS $(sw_vers -productVersion), $(sysctl -n machdep.cpu.brand_string), $(sysctl -n hw.ncpu) cores, $(($(sysctl -n hw.memsize)/1073741824)) GB, $(date -u +%F) ${GITHUB_SHA::7}" > "$OUT"
swiftc -O -o ~/lab/launch launch.swift || exit 1
APPS=(/System/Applications/TextEdit.app /Applications/Safari.app /System/Applications/Notes.app /System/Applications/Calendar.app /System/Applications/Music.app /System/Applications/Maps.app "/System/Applications/App Store.app" "/Applications/Google Chrome.app" /Applications/Firefox.app "/Applications/Visual Studio Code.app")
have=(); for a in "${APPS[@]}"; do [ -d "$a" ] && have+=("$a") || echo "missing $a" >> "$OUT"; done
go() { limit 200 ~/lab/launch "${have[@]}" | sed "s/^/$1	/" >> "$OUT"; }
go "warm-up 1"; screencapture -x shots/warm.png; go "warm-up 2"
for r in 1 2 3 4; do
  du -sk ~/Library/Caches | awk -v r=$r '{print "round " r ": caches " $1 " KB"}' >> "$OUT"
  go "$r a with caches, memory warm"
  sudo purge; sleep 2; go "$r b with caches, memory emptied"
  find ~/Library/Caches -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
  for c in ~/Library/Containers/*/Data/Library/Caches; do rm -rf "${c:?}"/* 2>/dev/null; done
  rm -rf "$HOME/Library/Application Support/Google/Chrome/Default/Code Cache" "$HOME/Library/Application Support/Code/CachedData" "$HOME/Library/Application Support/Code/Cache" 2>/dev/null
  du -sk ~/Library/Caches | awk '{print "deleted, left " $1 " KB"}' >> "$OUT"
  sudo purge; sleep 2; go "$r c caches just deleted, memory emptied"
  sudo purge; sleep 2; go "$r d second time after that, memory emptied"
done
