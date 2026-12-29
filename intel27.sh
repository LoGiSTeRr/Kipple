#!/bin/bash
# How much of your apps is code for Intel, whether an app still opens when that part is taken out, and what macOS 27 says about Intel apps.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab/thin ~/lab/main shots; UI=~/lab/ui; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "shots/$1.png" 2>/dev/null; sips -Z 1600 "shots/$1.png" >/dev/null 2>&1; }
echo "# Intel code in apps, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(sysctl -n machdep.cpu.brand_string), $(date -u +%F) ${GITHUB_SHA::7}" > "$OUT"
swiftc -O -o "$UI" ui.swift 2>&1 | grep error; "$UI" trusted >> "$OUT"
{ echo "## Rosetta"; arch -x86_64 /usr/bin/true && echo "Intel programs run"; sudo du -sh /Library/Apple/usr/share/rosetta /Library/Apple/usr/libexec/oah /var/db/oah /System/Library/PrivateFrameworks/Rosetta* 2>&1; ls -la /Library/Apple/usr/libexec/oah; } >> "$OUT" 2>&1
echo "## Apps that were there" >> "$OUT"; find /Applications /Applications/Utilities /System/Applications /System/Applications/Utilities -maxdepth 1 -name "*.app" ! -type l -print0 | xargs -0 perl -e 'alarm 400; exec @ARGV' python3 slices.py >> "$OUT" 2>&1
C="firefox telegram whatsapp obsidian discord iina keka audacity raycast rectangle cyberduck handbrake-app signal zoom slack spotify visual-studio-code vlc"
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1; for c in $C; do (limit 200 brew fetch --cask $c >/dev/null 2>&1) & [ $(jobs -r | wc -l) -ge 5 ] && wait -n 2>/dev/null; done; wait
ls /Applications > ~/lab/before.txt; for c in $C; do limit 150 brew install --cask $c >/dev/null 2>&1 || echo "not installed: $c" >> "$OUT"; done
ls /Applications | comm -13 ~/lab/before.txt - | grep '\.app$' > ~/lab/new.txt
echo "## Apps installed for this" >> "$OUT"; while read -r a; do python3 slices.py "/Applications/$a"; done < ~/lab/new.txt >> "$OUT" 2>&1
echo "## Taking it out" >> "$OUT"
seal() { codesign --verify --deep --strict "$1" 2>&1 | tail -1 | cut -c1-170 | grep . || echo "signature fine"; }
try() { local n; n=$(basename "$1" .app); open -n "$1" 2>&1 | tail -1 | cut -c1-200; sleep 9; if pgrep -f "$1/Contents/MacOS/" >/dev/null; then echo "runs"; else echo "NOT running"; fi; shot "$2-$(echo "$n" | tr ' ' '-')"; pkill -f "$1/Contents/MacOS/"; sleep 1; }
printf 'Google Chrome.app\nMicrosoft Edge.app\n' | cat ~/lab/new.txt - | while read -r a; do A="/Applications/$a"; [ -d "$A" ] || continue; case "$(python3 slices.py "$A")" in *"| 0 files with both"*) continue;; esac
  T=~/lab/thin/"$a"; ditto --arch arm64 "$A" "$T" 2>&1 | tail -1; echo "### ${a%.app}: $(du -sk "$A" | awk '{printf "%.1f", $1*1024/1e6}') MB -> $(du -sk "$T" | awk '{printf "%.1f", $1*1024/1e6}') MB with ditto --arch arm64"
  python3 slices.py --files "$A" | head -4; echo "   before: $(seal "$A") / $(spctl -a -t exec "$A" 2>&1 | tail -1 | cut -c1-120)"; echo "   after: $(seal "$T") / $(spctl -a -t exec "$T" 2>&1 | tail -1 | cut -c1-120)"; echo "   opened: $(try "$T" thin)"
  E=$(defaults read "$A/Contents/Info" CFBundleExecutable); M=~/lab/main/"$a"; cp -Rc "$A" "$M"; lipo -remove x86_64 -output "$M/Contents/MacOS/$E" "$M/Contents/MacOS/$E" 2>&1 | tail -1 | cut -c1-140
  echo "   only the main program with lipo: $(du -sk "$M" | awk '{printf "%.1f", $1*1024/1e6}') MB, $(seal "$M"), opened: $(try "$M" main)"; rm -rf "$T" "$M"; done >> "$OUT" 2>&1
echo "## An app made only for Intel" >> "$OUT"
B="/Applications/Old Scanner.app"; sudo mkdir -p "$B/Contents/MacOS"; sudo chown -R "$USER" "$B"
cat > ~/lab/old.swift <<'S'
import AppKit
let a = NSApplication.shared; a.setActivationPolicy(.regular)
let w = NSWindow(contentRect: NSRect(x: 300, y: 300, width: 420, height: 200), styleMask: [.titled, .closable], backing: .buffered, defer: false); w.title = "Old Scanner"; w.makeKeyAndOrderFront(nil); a.activate(ignoringOtherApps: true); a.run()
S
swiftc -target x86_64-apple-macos13 -O -o "$B/Contents/MacOS/Old Scanner" ~/lab/old.swift 2>&1 | grep error >> "$OUT"
plutil -create xml1 "$B/Contents/Info.plist"; for kv in "CFBundleName:Old Scanner" "CFBundleExecutable:Old Scanner" "CFBundleIdentifier:net.lab.oldscanner" "CFBundleShortVersionString:2.1" "CFBundlePackageType:APPL" "LSMinimumSystemVersion:13.0"; do plutil -insert "${kv%%:*}" -string "${kv#*:}" "$B/Contents/Info.plist"; done
codesign -s - -f "$B" 2>&1 | tail -1; /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$B"; python3 slices.py "$B" >> "$OUT"
open "$B" 2>&1 | tail -1 >> "$OUT"; sleep 8; shot intel-open; for p in "UserNotificationCenter" "CoreServicesUIAgent" "Notification Center" "NotificationCenter" "Old Scanner"; do echo "- $p:"; limit 15 "$UI" texts "$p" 2>&1 | head -14; done >> "$OUT"; pkill -f "Old Scanner"; sleep 2
fin() { osascript -e "tell application \"Finder\"" -e activate -e "$1" -e "end tell" 2>&1 | tail -c 200; }
fin "open information window of (POSIX file \"$B\" as alias)" >/dev/null; sleep 4; shot intel-info; limit 15 "$UI" texts Finder 2>&1 | head -40 >> "$OUT"; fin "close every window" >/dev/null
[ -d /Applications/Firefox.app ] && { fin "open information window of (POSIX file \"/Applications/Firefox.app\" as alias)" >/dev/null; sleep 4; shot universal-info; limit 15 "$UI" texts Finder 2>&1 | grep -iE "kind|size|universal|rosetta" >> "$OUT"; fin "close every window" >/dev/null; }
echo "## System Settings, About" >> "$OUT"; open "x-apple.systempreferences:com.apple.SystemProfiler.AboutExtension"; sleep 9; shot about; limit 20 "$UI" texts "System Settings" 2>&1 | tail -40 >> "$OUT"
limit 20 "$UI" dump "System Settings" 260 | grep -iE "AXButton" | tail -14 >> "$OUT"; P=$(limit 20 "$UI" dump "System Settings" 260 | grep -iE "AXButton.*Details" | grep -oE '\[[0-9]+,[0-9]+\]' | tail -1 | tr -d '[]' | tr ',' ' '); Q=$(limit 20 "$UI" dump "System Settings" 260 | grep -iE "Intel" | grep -oE '\[[0-9]+,[0-9]+\]' | head -1 | tr -d '[]' | cut -d, -f2)
D=$(limit 20 "$UI" dump "System Settings" 260 | grep "AXButton" | grep -oE '\[[0-9]+,[0-9]+\]' | tr -d '[]' | awk -F, -v q="${Q:-0}" 'q>0 && $2>q-14 && $2<q+14 {print $1, $2}' | tail -1); echo "Details: $P / the row at $Q / its button $D" >> "$OUT"
[ -n "${D:-$P}" ] && { "$UI" click ${D:-$P} 1; sleep 6; shot about-intel; limit 20 "$UI" texts "System Settings" 2>&1 | tail -40 >> "$OUT"; "$UI" key 53; sleep 1; }
echo "## System Settings, Storage, Applications" >> "$OUT"; open "x-apple.systempreferences:com.apple.settings.Storage"; sleep 45; limit 20 "$UI" dump "System Settings" 260 | grep -iE "Applications|AXButton" | head -30 >> "$OUT"; Y=$(limit 20 "$UI" dump "System Settings" 260 | grep -iE "AXStaticText.*Applications" | grep -oE '\[[0-9]+,[0-9]+\]' | tail -1 | tr -d '[]' | cut -d, -f2)
D=$(limit 20 "$UI" dump "System Settings" 260 | grep "AXButton" | grep -oE '\[[0-9]+,[0-9]+\]' | tr -d '[]' | awk -F, -v q="${Y:-0}" 'q>0 && $2>q-16 && $2<q+16 {print $1, $2}' | tail -1); shot storage; [ -n "$D" ] && { "$UI" click $D 1; sleep 12; shot storage-apps; limit 20 "$UI" texts "System Settings" 2>&1 | tail -70 >> "$OUT"; }
system_profiler SPApplicationsDataType -json 2>/dev/null | python3 -c "
import collections, json, sys
d = json.load(sys.stdin)['SPApplicationsDataType']; print('## System Information:', dict(collections.Counter(a.get('arch_kind', '?') for a in d))); [print('  ', a['_name'], a.get('path')) for a in d if a.get('arch_kind') in ('arch_i32_i64', 'arch_i64', 'arch_i32')][:20]" >> "$OUT" 2>&1
