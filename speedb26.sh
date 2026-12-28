#!/bin/bash
# Does a full disk make a Mac slower? The same jobs and the same app launches with a lot of space, 40, 10, 5 and 2 GB free, forward and backward.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
echo "# Speed and free space, macOS $(sw_vers -productVersion), $(sysctl -n machdep.cpu.brand_string), $(sysctl -n hw.ncpu) cores, $(($(sysctl -n hw.memsize)/1073741824)) GB, $(date -u +%F) ${GITHUB_SHA::7}" > "$OUT"
swiftc -O -o ~/lab/launch launch.swift || exit 1
S=$(xcode-select -p); mkdir -p ~/lab/many; cp -R "$S/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/include" ~/lab/many/ 2>/dev/null; cp -R "$S/Toolchains/XcodeDefault.xctoolchain/usr/share" ~/lab/many/ 2>/dev/null; cp -R "$S/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks" ~/lab/many/ 2>/dev/null
ditto -ck ~/lab/many ~/lab/many.zip; { du -sh ~/lab/many ~/lab/many.zip; find ~/lab/many -type f | wc -l; df -h / | tail -1; diskutil info / | grep -E "Protocol|Solid"; } >> "$OUT"
APPS=(/System/Applications/TextEdit.app /Applications/Safari.app /System/Applications/Notes.app /System/Applications/Calendar.app /System/Applications/Music.app "/Applications/Google Chrome.app" /Applications/Firefox.app); have=(); for a in "${APPS[@]}"; do [ -d "$a" ] && have+=("$a") || echo "missing $a" >> "$OUT"; done
echo "warm-up:" >> "$OUT"; limit 200 ~/lab/launch "${have[@]}" >> "$OUT"; screencapture -x shots/after-warmup.png; limit 200 ~/lab/launch "${have[@]}" >> "$OUT"
echo "free at the start: $(python3 work.py free) GB" >> "$OUT"; echo "round	job	seconds, launches in ms" >> "$OUT"
n=0; for gb in 999 2 40 5 10 999 10 5 40 2 999 2 999; do n=$((n+1)); L="$n: $(python3 work.py leave $gb)"
  limit 170 python3 work.py "$L" >> "$OUT" 2>&1
  sudo purge; sleep 1; limit 120 ~/lab/launch "${have[@]}" | sed "s/^/$L	open /" >> "$OUT"; echo "$L done $(date +%T)"
done
python3 work.py leave 999
