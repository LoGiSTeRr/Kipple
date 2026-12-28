#!/bin/bash
# What Mac cleaners leave behind themselves: installed, opened once without agreeing to anything, dragged to the Trash. Kipple is in the same test.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; WORK="$HOME/lab"; mkdir -p "$WORK/left" shots; UI="$WORK/ui"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1 HOMEBREW_NO_INSTALL_CLEANUP=1
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "shots/$1.png" 2>/dev/null; sips -Z 1300 "shots/$1.png" >/dev/null 2>&1; }
NOISE="/homebrew|/\.Trash|Caskroom|/Library/(Biome|DuetExpertCenter|Metadata|Trial|IntelligencePlatform|Suggestions|DataDeliveryServices|Assistant|Logs/DiagnosticReports|Application Support/(com\.apple|Knowledge|CrashReporter|Google|Microsoft))|Caches/(GeoServices|com\.apple|Google)|/lab|com\.apple\.|sharedfilelist|/Library/Google|\.CFUserTextEncoding|/\.(bash|zsh)_"
places() { { find "$HOME/Library" -mindepth 1 -maxdepth 2 ! -path "$HOME/Library/Caches/com.apple*" 2>/dev/null
  find "$HOME/Library/Application Support" "$HOME/Library/Preferences/ByHost" "$HOME/Library/HTTPStorages" "$HOME/Library/WebKit" "$HOME/Library/Saved Application State" -mindepth 1 -maxdepth 2 2>/dev/null
  find "$HOME" -mindepth 1 -maxdepth 1 -name '.*' 2>/dev/null; find "$HOME/Documents" "$HOME/Downloads" "$HOME/Desktop" -mindepth 1 -maxdepth 2 2>/dev/null
  ls -d /Applications/*.app 2>/dev/null; sudo find /Library /Users/Shared -mindepth 1 -maxdepth 2 2>/dev/null; sudo find /private/var/db/receipts -maxdepth 1 2>/dev/null; } | grep -v -i -E "$NOISE" | sort -u; }
kb() { sudo du -sk "$1" 2>/dev/null | cut -f1; }
running() { ps -axo pid,user,comm | grep -iE "macpaw|cleanmymac|ccleaner|piriform|daisydisk|onyx|titanium|freemacsoft|appcleaner|pearcleaner|alienator|diskdrill|cleverfiles|disk drill|kipple" | grep -v -E "grep|/lab/" | sed 's/^/    /'; launchctl list | grep -iE "macpaw|cleanmymac|ccleaner|piriform|daisydisk|freemacsoft|alienator|cleverfiles|kipple" | sed 's/^/    user job /'; sudo launchctl list | grep -iE "macpaw|cleanmymac|ccleaner|piriform|daisydisk|freemacsoft|alienator|cleverfiles|kipple" | sed 's/^/    system job /'; }
finder() { limit 40 osascript -e "tell application \"Finder\" to $1" 2>&1 | tail -c 300; }
round() { local name="$1" cask="$2" a
  echo; echo "### $name"; places > "$WORK/b"; ls /Applications > "$WORK/a0"
  if [ "$cask" = kipple ]; then curl -sL -o "$WORK/k.dmg" "$(curl -s https://api.github.com/repos/LoGiSTeRr/Kipple/releases | python3 -c "import json,sys; r=json.load(sys.stdin); print([a['browser_download_url'] for x in r for a in x['assets'] if a['name'].endswith('.dmg')][0])")"; hdiutil attach -nobrowse -quiet -mountpoint "$WORK/kv" "$WORK/k.dmg"; cp -R "$WORK"/kv/*.app /Applications/; hdiutil detach -quiet "$WORK/kv"
  else limit 260 brew install --cask "$cask" 2>&1 | tail -2; fi
  a=$(comm -13 "$WORK/a0" <(ls /Applications) | grep '\.app$' | head -1); [ -z "$a" ] && { echo "did not install"; return; }
  sudo xattr -dr com.apple.quarantine "/Applications/$a"; echo "$a $(defaults read "/Applications/$a/Contents/Info" CFBundleShortVersionString 2>/dev/null), $(kb "/Applications/$a") KB"
  open -a "/Applications/$a"; sleep 60; shot "$cask-open"; echo "  running while it's open:"; running
  limit 8 osascript -e "quit app \"${a%.app}\"" 2>&1 | tail -1; sleep 6; echo "  still running after Quit:"; running
  echo "  to the Trash: $(finder "delete (POSIX file \"/Applications/$a\" as alias)" | tail -1)"; sleep 12; shot "$cask-trashed"; [ -d "/Applications/$a" ] && { echo "  FINDER DID NOT MOVE IT, moving it by hand"; sudo mv "/Applications/$a" "$HOME/.Trash/" ; sleep 5; }
  sudo rm -rf "$HOME/.Trash/"* 2>/dev/null; sleep 25; places > "$WORK/n"; echo "  running after the app is gone:"; running
  comm -13 "$WORK/b" "$WORK/n" | awk '{for(p in s) if(index($0,p"/")==1) next; s[$0]=1; print}' > "$WORK/left/$cask"; local t=0 k; echo "  left behind: $(wc -l < "$WORK/left/$cask" | tr -d ' ') places"
  while IFS= read -r p; do k=$(kb "$p"); t=$((t+${k:-0})); printf '    %8s KB  %s\n' "$k" "${p/#$HOME/~}"; done < "$WORK/left/$cask"; echo "  together $t KB"; }
{ echo "# What Mac cleaners leave behind, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(date -u +%F) ${GITHUB_SHA::7}"; swiftc -O -o "$UI" ui.swift 2>&1 | grep error; for c in cleanmymac ccleaner daisydisk onyx appcleaner pearcleaner disk-drill; do (brew fetch --cask "$c" >/dev/null 2>&1) & done; wait
round Kipple kipple; round CleanMyMac cleanmymac; round CCleaner ccleaner; round DaisyDisk daisydisk; round OnyX onyx; round AppCleaner appcleaner; round Pearcleaner pearcleaner; round "Disk Drill" disk-drill
echo; echo "### what may run in the background at the end"; sudo sfltool dumpbtm 2>/dev/null | grep -iE "name:|disposition|url:" | grep -iE -B1 -A1 "macpaw|clean|piriform|daisy|cleverfiles|kipple" | head -60; echo done; } 2>&1 | tee "$OUT"
