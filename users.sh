#!/bin/bash
# How can the owner of a Mac see how big somebody else's account is? Same files as in others.sh, looked at with Finder's Get Info and with du in
# the Terminal app, plus a saved home folder in "Deleted Users" and a file another person shared. Only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
eval "$(sed -n '/^OUT=/,/^prepare()/p' others.sh | sed '$d')"
term() { # $1 name, $2 command: runs it in the real Terminal app, which has its own permissions
  printf '#!/bin/bash\n{ %s; } > "%s/%s.txt" 2>&1; echo finished >> "%s/%s.txt"\n' "$2" "$WORK" "$1" "$WORK" "$1" > "$WORK/$1.command"; chmod +x "$WORK/$1.command"; open -a Terminal "$WORK/$1.command"
  for i in $(seq 1 40); do grep -q finished "$WORK/$1.txt" 2>/dev/null && break; sleep 2; done; screencapture -x "$SHOTS/terminal-$1.png"; echo "-- in Terminal: $2"; cat "$WORK/$1.txt"; }
prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; sw_vers
  sudo sysadminctl -addUser anna -fullName "Anna" -password "lab-pass-1" 2>&1 | tail -1; sudo createhomedir -c -u anna 2>&1 | tail -1
  put 1000 /Users/Shared/Games/a.bin "$USER"; put 2000 /Users/anna/Movies/a.mov anna; put 300 /Users/anna/Library/Mail/m.mbox anna; ls -la /Users /Users/Shared /Users/anna; settings base; }
shared() { put 700 /Users/Shared/fromanna/b.bin anna; ls -la /Users/Shared; settings "another 700 MiB in Shared, from anna, readable"
  put 1500 "/Users/Deleted Users/old.dmg"; ls -la "/Users/Deleted Users"; settings "1500 MiB in Deleted Users"; }
terminal() { term access 'cat "/Library/Application Support/com.apple.TCC/TCC.db" | wc -c; ls ~/Library/Safari | head -3'
  term plain 'du -sh /Users/*'; term sudo 'sudo du -sh /Users/*'; term root 'sudo du -hd 1 /Users/anna | sort -rh'; }
info() { for f in anna Shared "Deleted Users"; do
    osascript -e "tell application \"Finder\"" -e "activate" -e "open information window of (POSIX file \"/Users/$f\" as alias)" -e "end tell" 2>&1 | tail -1; sleep 12; screencapture -x "$SHOTS/info-$f.png"
    echo "-- Get Info $f"; limit 20 "$UI" texts Finder | grep -i -E "size|zero|bytes|items|[0-9] [KMG]B|--" | head -12; osascript -e 'tell application "Finder" to close every information window' >/dev/null 2>&1; done; }

echo "# Lab results, how big is another account, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in prepare terminal info shared; do echo "== $n $(date +%T)"; { echo; echo "## $n"; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
for f in "$SHOTS"/*.png; do sips -Z 1300 "$f" >/dev/null 2>&1; done
