#!/bin/bash
# "Your disk is almost full": which settings does the program behind it still know, can the message be shown and silenced, what does its button open? Throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; UI=~/lab/ui; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "/tmp/s.png" 2>/dev/null; sips -Z 1600 /tmp/s.png --out "shots/$1.png" >/dev/null 2>&1; rm -f /tmp/s.png; }
swiftc -O -o "$UI" ui.swift 2>&1 | grep error
D=$(find /System/Library/PrivateFrameworks /System/Library/CoreServices /usr/libexec -name diskspaced -type f 2>/dev/null | head -1)
say() { echo; echo "## $1"; }
look() { for p in "Notification Center" "NotificationCenter" "UserNotificationCenter"; do limit 10 "$UI" dump "$p" 80 2>/dev/null | grep -v "^window *$" | head -25; done; }
main() { sw_vers | paste -sd' ' -; echo "program: $D"
  say "what it says about itself"; limit 10 "$D" help 2>&1 | head -40; limit 5 "$D" 2>&1 | head -20
  say "words in it"; strings -a "$D" | grep -iE "minFree|minPurge|minDisk|warning|interval|level|almost|full|optimi|storage|threshold|removeAll|checkAll|debugLog|settings:|x-apple" | sort -u | head -70
  say "its job"; L=$(ls /System/Library/LaunchAgents /System/Library/LaunchDaemons | grep -i diskspace); echo "$L"; plutil -p /System/Library/LaunchAgents/com.apple.diskspaced.plist 2>&1 | head -40; launchctl print "gui/$(id -u)/com.apple.diskspaced" 2>&1 | head -30
  say "texts of the message"; R=$(dirname "$(dirname "$D")"); find "$R" -name "*.loctable" -o -name "*.strings" | grep -iE "disk|space|storage|Localiz" | head; for f in $(find "$R" -name "*.loctable" | head -12); do plutil -convert json -o - "$f" 2>/dev/null | python3 -c "
import json,sys
d=json.load(sys.stdin)
for k,v in (d.get('en') or {}).items():
    if isinstance(v,str) and any(w in v.lower() for w in ('full','optimiz','free up','manage')): print('   ',k,'=',v[:200])" ; done
  say "what is saved for it"; defaults read com.apple.diskspaced 2>&1 | head; defaults -currentHost read com.apple.diskspaced 2>&1 | head -5
  say "is anything silencing messages here"; defaults read com.apple.ncprefs 2>/dev/null | grep -iE -B3 -A8 "diskspace|storage" | head -40; plutil -p ~/Library/DoNotDisturb/DB/Assertions.json 2>/dev/null | head -12
  osascript -e 'display notification "test from the lab" with title "Lab"'; sleep 4; shot plain-notification; look
  df -m /System/Volumes/Data | tail -1
  for try in level interval min; do say "try: $try"
    case $try in level) defaults write com.apple.diskspaced freeSpaceWarningLevel 200;; interval) defaults write com.apple.diskspaced warningInterval 5;; min) defaults write com.apple.diskspaced minFreeSpace 500; defaults write com.apple.diskspaced minDiskSize 1;; esac
    defaults write com.apple.diskspaced debugLog -bool YES
    ( log stream --style compact --predicate 'process == "diskspaced" OR (process == "NotificationCenter" AND eventMessage CONTAINS[c] "disk") OR (process == "usernoted" AND eventMessage CONTAINS[c] "disk")' > ~/lab/l-$try.txt 2>/dev/null & P=$!; sleep 75; kill $P ) &
    sleep 3; launchctl kickstart -k "gui/$(id -u)/com.apple.diskspaced" 2>&1; killall diskspaced 2>&1; limit 20 "$D" 2>&1 | head -12
    for i in 1 2 3 4; do sleep 9; T=$(look); [ -n "$T" ] && break; done; shot "try-$try"; echo "$T"; wait; grep -v "^Filtering" ~/lab/l-$try.txt | cut -c1-260 | awk '!s[substr($0,50,90)]++' | head -30; done
  say "with little space"; have=$(df -m /System/Volumes/Data | awk 'NR==2{print $4}'); mkfile $((have-1500))m ~/Fill.bin; df -m /System/Volumes/Data | tail -1; ( log stream --style compact --predicate 'process == "diskspaced"' > ~/lab/l-full.txt 2>/dev/null & P=$!; sleep 100; kill $P ) &
  sleep 3; launchctl kickstart -k "gui/$(id -u)/com.apple.diskspaced" 2>&1; limit 20 "$D" 2>&1 | head -12; for i in 1 2 3 4 5 6; do sleep 12; T=$(look); [ -n "$T" ] && break; done; shot full; echo "$T"; wait; cut -c1-260 ~/lab/l-full.txt | head -30
  limit 10 "$UI" press "Notification Center" "(?i)almost full|optimi|disk|manage" 2>&1; sleep 10; shot pressed; "$UI" dump "System Settings" 60 2>/dev/null | head -25
  open "x-apple.systempreferences:com.apple.settings.Storage"; sleep 14; shot storage; "$UI" dump "System Settings" 80 2>/dev/null | head -50
  say "Notifications settings: is there an entry for it"; open "x-apple.systempreferences:com.apple.Notifications-Settings.extension"; sleep 10; shot notif-settings; "$UI" dump "System Settings" 120 2>/dev/null | grep -iE "disk|storage|tips|feedback" | head
  rm -f ~/Fill.bin; df -m /System/Volumes/Data | tail -1; }
echo "# Lab results, the almost full message, part 2, macOS $(sw_vers -productVersion), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"; main 2>&1 | tee -a "$OUT"
