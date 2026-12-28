#!/bin/bash
# At which free space does macOS say "Your disk is almost full", what does the real message look like, and what does its button do?
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; UI=~/lab/ui; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "/tmp/s.png" 2>/dev/null; sips -Z 1400 /tmp/s.png --out "shots/$1.png" >/dev/null 2>&1; rm -f /tmp/s.png; }
echo "# The almost full message, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(date -u +%F) ${GITHUB_SHA::7}" > "$OUT"
swiftc -O -o "$UI" ui.swift 2>&1 | grep error; { df -g /System/Volumes/Data | tail -1; tmutil listlocalsnapshots /; } >> "$OUT"
note() { limit 8 "$UI" dump "Notification Center" 60 2>/dev/null | grep -iE "disk|storage|space|full|button" | head -12; limit 8 "$UI" dump "UserNotificationCenter" 60 2>/dev/null | grep -iE "disk|storage|space|full|button" | head -12; }
mkdir -p ~/Fill; n=0
free() { df -m /System/Volumes/Data | awk 'NR==2{print $4}'; }
to() { local want=$1 have; for k in 1 2 3 4 5 6; do have=$(free); local d=$((have-want)); [ $d -lt 25 ] && break; n=$((n+1)); mkfile ${d}m ~/Fill/f$n 2>/dev/null; sleep 2; done; }
( log stream --style compact --predicate '(eventMessage CONTAINS[c] "disk space" OR eventMessage CONTAINS[c] "almost full" OR eventMessage CONTAINS[c] "low disk" OR process == "diskspaced" OR process == "deleted") AND NOT eventMessage CONTAINS "XPC"' > ~/lab/log.txt 2>/dev/null & )
echo "free MB wanted | free MB | time | what the notification says" >> "$OUT"; seen=0
for mb in 30000 20000 15000 12000 10000 8000 6000 5000 4000 3000 2500 2000 1700 1500 1300 1100 1000 900 800 700 600 500 400 300; do to $mb; for w in 1 2 3; do sleep 16; T=$(note); [ -n "$T" ] && break; done
  echo "$mb | $(free) | $(date +%T) | $(echo "$T" | tr '\n' ';' | cut -c1-500)" >> "$OUT"; if [ -n "$T" ] || [ $mb = 10000 ] || [ $mb = 2000 ]; then shot "at-$mb"; seen=$((seen+1)); fi
  if [ -n "$T" ] && [ $seen -ge 1 ] && [ ! -e ~/lab/pressed ]; then touch ~/lab/pressed; limit 8 "$UI" press "Notification Center" "(?i)almost full|optimi|disk" >> "$OUT" 2>&1; sleep 12; shot "pressed-$mb"; osascript -e 'tell application "System Events" to get name of every process whose frontmost is true' >> "$OUT" 2>&1; "$UI" dump "System Settings" 60 | head -20 >> "$OUT"; osascript -e 'tell application "System Settings" to quit'; fi; done
shot "at-the-end"; echo "## trying to save something" >> "$OUT"; echo "hello" > ~/Documents/x.txt && echo "a small file can still be saved" >> "$OUT"; open -a TextEdit; sleep 6; shot textedit
rm -rf ~/Fill; sleep 20; echo "free again: $(free) MB" >> "$OUT"; T=$(note); echo "after making room: $T" >> "$OUT"; shot after
echo "## what the log says" >> "$OUT"; grep -iE "almost|low|threshold|notif|alert|warn|near" ~/lab/log.txt | cut -c1-260 | awk '!s[substr($0,60,80)]++' | head -60 >> "$OUT"; ps -axo comm | grep -iE "diskspaced|deleted$" >> "$OUT"
echo done >> "$OUT"
