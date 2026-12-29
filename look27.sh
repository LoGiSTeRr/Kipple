#!/bin/bash
# Three small questions on macOS 27: where the free space is shown and which number each place gives, why an app can't be deleted, and what Unsupported Apps are.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; UI=~/lab/ui; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }; say() { echo "$*" >> "$OUT"; }
shot() { screencapture -x /tmp/s.png 2>/dev/null; sips -Z 1600 /tmp/s.png --out "shots/$1.png" >/dev/null 2>&1; rm -f /tmp/s.png; }
say "# Free space, stuck apps, unsupported apps, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(date -u +%F) ${GITHUB_SHA::7}"
swiftc -O -o "$UI" ui.swift 2>&1 | grep error; T() { limit 12 "$UI" texts "$1" 2>/dev/null; }
say "## the free space, everywhere at the same moment"
osascript -e 'tell application "Finder" to activate' -e 'tell application "Finder" to open home' >/dev/null; sleep 3; "$UI" menu Finder "^Show Status Bar" >> "$OUT"; sleep 2; shot status-bar; T Finder | grep -i "available" >> "$OUT"
osascript -e 'tell application "Finder" to open information window of startup disk' >/dev/null 2>&1; sleep 5; shot get-info; T "Finder" | grep -iE "capacity|available|used|purgeable" >> "$OUT"; osascript -e 'tell application "Finder" to close windows' >/dev/null 2>&1; osascript -e 'tell application "Finder" to close every window' >/dev/null 2>&1
open -a "Disk Utility"; sleep 9; shot disk-utility; T "Disk Utility" | grep -iE "free|used|available|capacity|GB" | head -20 >> "$OUT"; limit 10 osascript -e 'quit app "Disk Utility"' >/dev/null 2>&1
say "df -h: $(df -h /System/Volumes/Data | tail -1)"; diskutil info / | grep -iE "free|total space" >> "$OUT"; say "Finder by script: $(osascript -e 'tell application "Finder" to get free space of startup disk')"
osascript -e 'tell application "Finder" to set shows hard disks of Finder preferences to true' >/dev/null 2>&1; osascript -e 'tell application "Finder" to activate' -e 'tell application "Finder" to set shows item info of icon view options of window of desktop to true' >> "$OUT" 2>&1; sleep 4; shot desktop-item-info
open "x-apple.systempreferences:com.apple.settings.Storage"; for w in $(seq 1 24); do sleep 15; T "System Settings" > /tmp/t.txt; grep -qi "calculating" /tmp/t.txt || { grep -qE "System Data" /tmp/t.txt && break; }; done; say "Storage settings ready after about $((w*15)) s:"; grep -iE "GB|used" /tmp/t.txt | head -20 >> "$OUT"; shot storage
say "## Applications in Storage settings"; "$UI" dump "System Settings" 300 2>/dev/null | grep -n -iE "Applications|AXButton" | head -30 >> "$OUT"
osascript -e 'quit app "System Settings"' >/dev/null 2>&1
say "## deleting an app with Command-Delete"
cp -R /System/Applications/TextEdit.app /tmp/T.app 2>/dev/null; for n in Plain Rooted Locked Running; do mkdir -p "/Applications/$n.app/Contents/MacOS"; cp ~/lab/ui "/Applications/$n.app/Contents/MacOS/$n"; printf '<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleExecutable</key><string>%s</string><key>CFBundleIdentifier</key><string>lab.%s</string><key>CFBundleName</key><string>%s</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>' $n $n $n > "/Applications/$n.app/Contents/Info.plist"; done
cat > /tmp/r.swift <<'S'
import AppKit
let a = NSApplication.shared; a.setActivationPolicy(.regular); let w = NSWindow(contentRect: NSRect(x: 300, y: 300, width: 300, height: 120), styleMask: [.titled], backing: .buffered, defer: false); w.title = "Running"; w.makeKeyAndOrderFront(nil); a.run()
S
swiftc -O -o "/Applications/Running.app/Contents/MacOS/Running" /tmp/r.swift 2>&1 | grep error; codesign -s - --force "/Applications/Running.app" 2>/dev/null; sudo chown -R root:wheel /Applications/Rooted.app; chflags uchg /Applications/Locked.app; open /Applications/Running.app; sleep 5
del() { open -R "$1"; sleep 3; "$UI" key 51 c; sleep 5; shot "delete-$2"; say "### $2"; T Finder | grep -v -iE "^window|AXRadio" | grep -iE "trash|delete|open|password|can.t|locked|continue|modif|allow|system|required|cancel" | head -8 >> "$OUT"; limit 6 "$UI" texts SecurityAgent 2>/dev/null | head -8 >> "$OUT"; "$UI" key 53; sleep 2; [ -e "$1" ] && say "still there" || say "gone; in the Trash: $(ls ~/.Trash | tr '\n' ' ')"; "$UI" key 53; osascript -e 'tell application "Finder" to close every window' >/dev/null 2>&1; }
del /Applications/Plain.app plain; del /Applications/Rooted.app owned-by-the-system; del /Applications/Locked.app locked; del /Applications/Running.app running; del /System/Applications/Chess.app chess; [ -d /Applications/Safari.app ] && del /Applications/Safari.app safari
say "after Force Quit:"; pkill -x Running; sleep 2; del /Applications/Running.app running-after-quit
say "## the Apps window"; open -a Apps 2>/dev/null || open /System/Applications/Apps.app; sleep 5; shot apps; "$UI" dump Apps 60 2>/dev/null | head -20 >> "$OUT"; "$UI" key 53
echo done >> "$OUT"
