#!/bin/bash
# For the guide about which apps can go, macOS 27: every app Apple puts on a Mac with its size, what Finder says when you try to
# delete one, and what deleting an app gives back. It deletes things, so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
fin() { limit 25 osascript -e "tell application \"Finder\" to $1" 2>&1 | tail -1; }
words() { limit 20 "$UI" texts "${1:-Finder}" | grep -v -E "AXCell|sidebar" | cut -c1-260 | head -${2:-30}; }
free() { diskutil info / | grep -i "container free"; }
prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; sw_vers; csrutil status; fin "activate"; }
sizes() {
  for d in /System/Applications /System/Applications/Utilities /Applications /Applications/Utilities; do echo "### $d"; ls -lO -d "$d"; du -sk "$d"/*.app 2>/dev/null | sort -rn | awk '{s=$1; $1=""; printf "%8.1f MB %s\n", s*1024/1e6, $0; t+=s} END {printf "%8.1f MB in total, %d apps\n", t*1024/1e6, NR}'; done
  echo "### Safari: where it really is"; ls -la /Applications/Safari.app 2>&1 | head -3; ls -d /System/Cryptexes/App/System/Applications/* 2>/dev/null; mdls -name kMDItemPath /Applications/Safari.app 2>&1 | head -2
}
refuse() { # what happens when somebody tries to delete Apple's apps
  for a in Chess Stocks News Photos Mail; do local p="/System/Applications/$a.app"; [ -e "$p" ] || { echo "$a: not there"; continue; }
    echo "--- $a, moved to the Trash with Finder"; fin "delete (POSIX file \"$p\" as alias)"; ls -d "$p" ~/.Trash/$a.app 2>&1; done
  echo "--- by hand, in Finder's window"; open -R /System/Applications/Chess.app; sleep 4; shot chess-1; "$UI" menus Finder 2>/dev/null | sed -n '/^ File/,/^ Edit/p' | grep -i -E "trash|delete"; "$UI" menu Finder "^Move to Trash"; sleep 3; shot chess-2; words Finder 25; for b in "^OK$" "^Cancel$"; do "$UI" press Finder "$b"; sleep 1; done
  echo "--- Command Delete"; "$UI" key 51 c; sleep 3; shot chess-3; words Finder 15; "$UI" press Finder "^(OK|Cancel)$"; "$UI" key 53
  echo "--- Terminal, administrator"; sudo rm -rf /System/Applications/Chess.app 2>&1 | head -2; ls -d /System/Applications/Chess.app
  echo "--- Safari"; fin "delete (POSIX file \"/Applications/Safari.app\" as alias)"; ls -d /Applications/Safari.app
}
storagesettings() { # what the Applications row in Storage settings shows, and whether its Delete button works
  open "x-apple.systempreferences:com.apple.settings.Storage"; sleep 25; shot storage; limit 25 "$UI" texts "System Settings" | cut -c1-200 | head -60
  "$UI" press "System Settings" "(?i)applications"; sleep 6; shot storage-apps; limit 25 "$UI" texts "System Settings" | cut -c1-200 | head -70; pkill -x "System Settings"
}
delete() { # an app that can go: how much comes back, and when
  brew install --cask vlc libreoffice 2>&1 | tail -2; for a in VLC LibreOffice; do local p="/Applications/$a.app"; [ -e "$p" ] || continue; du -sh "$p"; echo "before:"; free; fin "delete (POSIX file \"$p\" as alias)"; sleep 5; echo "in the Trash:"; free; ls ~/.Trash; "$UI" menu Finder "^Empty Trash"; sleep 2; "$UI" press Finder "^Empty Trash$"; sleep 20; echo "Trash emptied:"; free; ls -A ~/.Trash; done
  echo "--- Delete in the Apps view"; open -a Apps 2>&1 | head -1; sleep 6; shot apps-view; words Apps 20; "$UI" key 53
}
appstore() { # Apple's own free apps: what the App Store says they weigh today
  for id in 408981434:iMovie 682658836:GarageBand 409201541:Pages 409203825:Numbers 409183694:Keynote; do curl -s "https://itunes.apple.com/lookup?id=${id%%:*}&country=us" | python3 -c "import json,sys; r=json.load(sys.stdin)['results']; print('${id##*:}', [(x['version'], round(int(x['fileSizeBytes'])/1e6), 'MB', x['minimumOsVersion'], x['currentVersionReleaseDate'][:10]) for x in r])"; done
  ls -d /Applications/{iMovie,GarageBand,Pages,Numbers,Keynote}*.app 2>/dev/null
}
echo "# Lab results, which apps can go, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
step() { echo "== $1 $(date +%T)"; { echo; echo "## $*"; echo; "$@" 2>&1; } | tee -a "$OUT"; cd "$SRC"; }
step prepare; step sizes; step appstore; step refuse; step delete; step storagesettings
for f in "$SHOTS"/*.png; do sips -Z 1500 "$f" >/dev/null 2>&1; done
