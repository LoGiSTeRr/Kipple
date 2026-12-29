#!/bin/bash
# What the current Mac version of Cleaner One Pro (Trend Micro) is made of, for kippleclean.app. Only looks: the app is opened once, nothing is clicked,
# no terms are accepted, nothing is scanned or cleaned. GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1; mkdir -p shots; OUT="$PWD/lab.md"; UI=/tmp/ui; W=/tmp/c1; mkdir -p $W
limit() { local s=$1; shift; perl -e 'alarm shift; exec @ARGV' "$s" "$@"; }
shot() { screencapture -x "/tmp/s.png" 2>/dev/null; sips -Z 1600 /tmp/s.png --out "shots/$1.png" >/dev/null 2>&1; rm -f /tmp/s.png; }
say() { echo; echo "## $1"; }
swiftc -O -o "$UI" ui.swift 2>&1 | grep error
URL='https://gr.trendmicro.com/GREntry/NonPayment?Target=TrendCleaner&OS=Mac&SP=&PID=TCP60&FunID=Download&VID=COPG0002&Locale=en-us'
main() { sw_vers | paste -sd' ' -
  say "download from the maker's own page"; curl -sL -m 240 -A "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/19.0 Safari/605.1.15" -w '%{url_effective} %{size_download} %{http_code}\n' -o $W/dl "$URL"; file $W/dl | cut -c1-200; shasum -a 256 $W/dl
  if head -c 300 $W/dl | grep -qi '<html\|<!doctype'; then grep -oE 'https?://[^"'"'"' <>]+\.(dmg|zip|pkg)[^"'"'"' <>]*' $W/dl | sort -u | head; L=$(grep -oE 'https?://[^"'"'"' <>]+\.(dmg|zip|pkg)' $W/dl | head -1); [ -n "$L" ] && curl -sL -m 240 -w '%{url_effective} %{size_download}\n' -o $W/dl "$L"; fi
  mkdir -p $W/x; case "$(file -b $W/dl)" in *Zip*) ditto -x -k $W/dl $W/x;; *xar*) pkgutil --expand-full $W/dl $W/x/pkg;; *) mv $W/dl $W/dl.dmg; hdiutil attach -nobrowse -readonly -mountpoint $W/m $W/dl.dmg </dev/null 2>&1 | tail -2; ls -la $W/m; cp -R $W/m/*.app $W/x/ 2>/dev/null;; esac
  A=$(find $W/x -maxdepth 4 -name '*.app' -type d | head -1); echo "app: $A"; [ -n "$A" ] || { ls -R $W/x | head -30; return; }
  sudo cp -R "$A" /Applications/; A="/Applications/$(basename "$A")"; xattr -w com.apple.quarantine "0081;$(printf %x $(date +%s));Safari;" "$A"
  say "who made it"; I="$A/Contents/Info.plist"; for k in CFBundleIdentifier CFBundleShortVersionString CFBundleVersion LSMinimumSystemVersion NSHumanReadableCopyright LSUIElement; do echo "$k: $(plutil -extract $k raw "$I" 2>&1 | head -1)"; done
  du -sh "$A"; B="$A/Contents/MacOS/$(plutil -extract CFBundleExecutable raw "$I")"; echo "archs: $(lipo -archs "$B")"; codesign -dvv "$A" 2>&1 | grep -E "Identifier|Authority|Team|Timestamp|flags"; spctl -a -vv "$A" 2>&1; xcrun stapler validate "$A" 2>&1 | tail -1
  say "rights it asks for"; codesign -d --entitlements - --xml "$A" 2>/dev/null | plutil -p - 2>/dev/null | head -40; plutil -p "$I" | grep -i UsageDescription
  say "programs inside"; find "$A" -type f -perm +111 | while read -r f; do file -b "$f" | grep -q Mach-O && echo "$(du -k "$f" | cut -f1) KB  $(lipo -archs "$f" 2>/dev/null)  ${f#$A/}"; done | sort -rn | head -40; find "$A" -name '*.plist' -path '*Launch*' | head; ls "$A/Contents/Library" 2>/dev/null
  say "names of servers written in it"; find "$A" -type f -size +4k | while read -r f; do strings -a "$f" 2>/dev/null; done | grep -oE 'https?://[A-Za-z0-9.-]+\.[a-z]{2,}' | sort | uniq -c | sort -rn | head -60
  say "names of browser history files written in it"; for s in 'History.db' 'places.sqlite' 'Chrome/Default/History' '/History' 'search_keywords' 'appletuner' 'DrCleaner' 'Dr. Cleaner'; do echo "[$s]"; grep -rlaF "$s" "$A" 2>/dev/null | sed "s|$A/||" | head -6 | while read -r f; do echo "   $f"; strings -a "$A/$f" | grep -F "$s" | sort -u | head -6 | cut -c1-160 | sed 's/^/      /'; done; done
  say "first start, nothing clicked"; find ~/Library /Library -maxdepth 3 2>/dev/null | sort > $W/before
  sudo tcpdump -l -n -i any 'port 53' > $W/dns0 2>/dev/null & T=$!; sleep 25; sudo pkill tcpdump; echo "names asked for before it runs:"; grep -oE '(A|AAAA|HTTPS)\? [^ ]+' $W/dns0 | awk '{print $2}' | sort | uniq -c | sort -rn | head -20
  sudo tcpdump -l -n -i any 'port 53' > $W/dns1 2>/dev/null & open "$A"; sleep 6; shot c1-a; limit 15 "$UI" dump "$(basename "$A" .app)" 80 | cut -c1-260; limit 8 osascript -e 'tell application "System Events" to get name of every process whose background only is false' 2>&1
  for k in 1 2 3 4 5 6 7 8 9 10 11 12; do sudo lsof -nP -i -a -c Cleaner -c Trend 2>/dev/null | awk 'NR>1{print $1,$9,$10}'; sleep 3; done | sort -u | head -20; shot c1-b; limit 15 "$UI" texts "$(basename "$A" .app)" | cut -c1-300 | head -40
  sudo pkill tcpdump; echo "names asked for while its first window is open:"; grep -oE '(A|AAAA|HTTPS)\? [^ ]+' $W/dns1 | awk '{print $2}' | sort | uniq -c | sort -rn | head -40
  find ~/Library /Library -maxdepth 3 2>/dev/null | sort > $W/after; echo "new files:"; comm -13 $W/before $W/after | grep -i -E "trend|cleaner" | sed "s|$HOME|~|" | head -20; ps ax | grep -i -E "cleaner|trend" | grep -v grep | cut -c1-200
}
echo "# Cleaner One Pro, looked at, macOS $(sw_vers -productVersion), $(date -u +%F) ${GITHUB_SHA::7}" > "$OUT"; main 2>&1 | tee -a "$OUT"
