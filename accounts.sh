#!/bin/bash
# others.sh said that "Other Users & Shared" leaves out other accounts, users.sh said it counts them. The difference: whether the account was there
# before Storage settings was opened for the first time. This settles it: everything in place first, then look; then the same again with an account
# made later, before and after the storage services are started anew (what a restart of the Mac does). Only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
eval "$(sed -n '/^OUT=/,/^settings()/p' others.sh | sed '$d')"
settings() { # opens the page fresh and waits until every row has its number and nothing moves anymore
  pkill -x "System Settings"; sleep 2; open "x-apple.systempreferences:com.apple.settings.Storage"; sleep 8; local s last="" same=0; s=$(date +%s)
  for i in $(seq 1 48); do limit 20 "$UI" texts "System Settings" > "$WORK/t" 2>&1
    if [ "$(cksum < "$WORK/t")" = "$last" ] && rows | grep -qE "System Data \| [0-9]"; then same=$((same+1)); else same=0; fi; last=$(cksum < "$WORK/t"); [ $same -ge 3 ] && break; sleep 4; done
  screencapture -x "$SHOTS/$1.png"; echo "-- $1, $(date +%T), after $(( $(date +%s) - s )) s, free $(diskutil info -plist /System/Volumes/Data | plutil -extract APFSContainerFree raw -)"; rows; }
user() { sudo sysadminctl -addUser "$1" -fullName "$1" -password "lab-pass-1" 2>&1 | tail -1; sudo createhomedir -c -u "$1" 2>&1 | tail -1; }
anew() { pkill -x "System Settings"; sleep 1; echo "storage services:"; pgrep -il storage; sudo pkill -i storage; sleep 4; echo "after:"; pgrep -il storage; }

first() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; sw_vers -productVersion; user anna
  put 1000 /Users/Shared/Games/a.bin "$USER"; put 2000 /Users/anna/Movies/a.mov anna
  put 4000 /Users/oldhome/Movies/a.mov; sudo chown -R 599:20 /Users/oldhome; sudo chmod -R 700 /Users/oldhome
  put 500 /Users/Shared/annas/a.bin anna; sudo chmod -R 700 /Users/Shared/annas
  sudo du -sh /Users/*; settings "1 Shared 1000, anna 2000, old home folder 4000, closed folder in Shared 500"; }
minus() { sudo rm -rf /Users/Shared/annas; settings "2 without the closed folder in Shared"; sudo rm -rf /Users/oldhome; settings "3 without the old home folder"; }
gone() { sudo sysadminctl -deleteUser anna -keepHome 2>&1 | tail -1; ls /Users; settings "4 anna's account deleted, her folder kept"; anew; settings "5 the same, storage services started anew"; sudo rm -rf /Users/anna; settings "6 anna's folder deleted"; }
later() { user bert; put 3000 /Users/bert/Movies/b.mov bert; settings "7 new account bert with 3000, made after the first look"; anew; settings "8 the same, storage services started anew"; }

echo "# Lab results, other accounts in Storage settings, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in first minus gone later; do echo "== $n $(date +%T)"; { echo; echo "## $n"; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
for f in "$SHOTS"/*.png; do sips -Z 1300 "$f" >/dev/null 2>&1; done
