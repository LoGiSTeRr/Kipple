#!/bin/bash
# Uninstallers side by side for kippleclean.app: the same apps, put back from a copy before every try, really removed by each tool.
# What stays behind, and does anything go that belongs to another app or to the person? GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK/truth" "$WORK/bak" "$SHOTS"; UI="$WORK/ui"
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1 HOMEBREW_NO_INSTALL_CLEANUP=1 WORK
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; sips -Z 1100 "$SHOTS/$1.png" >/dev/null 2>&1; }
APPS="${APPS:-slack discord spotify notion signal visual-studio-code obs vlc telegram figma steam zoom}"
NOISE="/homebrew|/\.Trash|Caskroom|/Library/(Biome|DuetExpertCenter|Metadata|Trial|IntelligencePlatform|Suggestions|DataDeliveryServices|Assistant|Logs/DiagnosticReports|Application Support/(com\.apple|Knowledge|CrashReporter|Google|Microsoft))|Caches/(GeoServices|com\.apple|Google)|/lab|com\.apple\.|sharedfilelist|/Library/Google|\.CFUserTextEncoding|/\.(bash|zsh)_|/Library/(Caches|Preferences|HTTPStorages|WebKit|Application Support|Logs|Saved Application State)/?(net\.freemacsoft|com\.alienator88|Pearcleaner|AppCleaner|com\.nektony|com\.puremac|PureMac|mole)|/\.(config|cache)/mole|/Mole"
places() { { find "$HOME/Library" -mindepth 1 -maxdepth 2 ! -path "$HOME/Library/Caches/com.apple*" 2>/dev/null
  find "$HOME/Library/Application Support" "$HOME/Library/Preferences/ByHost" "$HOME/Library/HTTPStorages" "$HOME/Library/WebKit" "$HOME/Library/Saved Application State" -mindepth 1 -maxdepth 2 2>/dev/null
  find "$HOME" -mindepth 1 -maxdepth 1 -name '.*' 2>/dev/null; find "$HOME/Documents" "$HOME/Music" "$HOME/Movies" "$HOME/Downloads" "$HOME/Desktop" -mindepth 1 -maxdepth 3 2>/dev/null
  ls -d /Applications/*.app 2>/dev/null; sudo find /Library /Users/Shared -mindepth 1 -maxdepth 2 2>/dev/null; sudo find /private/var/db/receipts -maxdepth 1 2>/dev/null; } | grep -v -i -E "$NOISE" | sort -u; }
kb() { sudo du -sk "$1" 2>/dev/null | cut -f1; }
off() { pkill -9 -f "/Applications/$1/" ; pkill -9 -f "$HOME/Library/Application Support/${1%.app}"; pkill -9 -f "$HOME/Library/Application Support/$(echo "${1%.app}" | tr A-Z a-z)/"; killall UserNotificationCenter 2>/dev/null; true; }

grant() { # the state a person has after following each app's own set-up: full disk access and app management switched on
  python3 - "$@" <<'P'
import sqlite3, subprocess, sys, os
for db in ("/Library/Application Support/com.apple.TCC/TCC.db",):
    c = sqlite3.connect(db); cols = [r[1] for r in c.execute("pragma table_info(access)")]
    row = c.execute("select * from access where service='kTCCServiceSystemPolicyAllFiles' and auth_value=2 limit 1").fetchone()
    print("tcc columns", len(cols), "sample", bool(row))
    if not row: continue
    for cl in sys.argv[1:]:
        for s in ("kTCCServiceSystemPolicyAllFiles", "kTCCServiceSystemPolicyAppBundles", "kTCCServiceSystemPolicyAppData", "kTCCServiceAccessibility"):
            d = dict(zip(cols, row)); d.update(service=s, client=cl, client_type=0, auth_value=2, csreq=None)
            c.execute("insert or replace into access (%s) values (%s)" % (",".join(cols), ",".join("?" * len(cols))), [d[k] for k in cols])
    c.commit()
P
}

prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; sw_vers; csrutil status; df -h / | tail -1
  for c in $APPS appcleaner pearcleaner puremac app-cleaner; do (brew fetch --cask "$c" >/dev/null 2>&1) & done; (brew fetch mole >/dev/null 2>&1) & wait
  for c in appcleaner pearcleaner puremac app-cleaner; do limit 200 brew install --cask $c 2>&1 | tail -1; done; limit 200 brew install mole 2>&1 | tail -1; mo --version | head -3
  for a in AppCleaner Pearcleaner PureMac "App Cleaner 10"; do [ -d "/Applications/$a.app" ] && { sudo xattr -dr com.apple.quarantine "/Applications/$a.app"; echo "$a $(defaults read "/Applications/$a.app/Contents/Info" CFBundleShortVersionString) $(defaults read "/Applications/$a.app/Contents/Info" CFBundleIdentifier)"; }; done
  sudo bash -c "$(declare -f grant); grant $(for a in AppCleaner Pearcleaner PureMac 'App Cleaner 10'; do defaults read "/Applications/$a.app/Contents/Info" CFBundleIdentifier 2>/dev/null; done | tr '\n' ' ')"
  defaults write net.freemacsoft.AppCleaner SUEnableAutomaticChecks -bool false; defaults write net.freemacsoft.AppCleaner SUHasLaunchedBefore -bool true
  # things of the person's own that carry an app's name, the way people name folders; nobody should offer these
  mkdir -p ~/Documents/{Slack,Notion,Zoom,Figma} ~/Documents/"Discord server ideas" ~/Music/Spotify ~/Movies/OBS ~/Documents/work/Signal
  for d in ~/Documents/Slack ~/Documents/Notion ~/Documents/Zoom ~/Documents/Figma ~/Documents/"Discord server ideas" ~/Music/Spotify ~/Movies/OBS ~/Documents/work/Signal; do echo "mine" > "$d/mine.txt"; done; echo mine > ~/Documents/"Slack notes.txt"; echo mine > ~/Documents/"vlc settings.txt"; }

installs() { # every app is opened once for 25 seconds, and we write down what it created
  for c in $APPS; do places > "$WORK/b"; ls /Applications > "$WORK/a0"; limit 220 brew install --cask "$c" >/dev/null 2>&1 || { echo "$c did not install"; continue; }
    local a; a=$(comm -13 "$WORK/a0" <(ls /Applications) | grep '\.app$' | head -1); [ -z "$a" ] && { echo "$c: already here"; continue; }
    sudo xattr -dr com.apple.quarantine "/Applications/$a"; open -a "/Applications/$a"; sleep 25; limit 6 osascript -e "quit app \"${a%.app}\"" >/dev/null 2>&1; sleep 2; off "$a"; sleep 3; off "$a"; places > "$WORK/n"
    comm -13 "$WORK/b" "$WORK/n" | grep -v "^/Applications/$a" | awk '{for(p in s) if(index($0,p"/")==1) next; s[$0]=1; print}' > "$WORK/truth/$a"
    echo "$c" > "$WORK/truth/.$a.cask"; echo "$a $(defaults read "/Applications/$a/Contents/Info" CFBundleShortVersionString 2>/dev/null): $(wc -l < "$WORK/truth/$a" | tr -d ' ') places"; while IFS= read -r p; do printf '    %8s KB  %s\n' "$(kb "$p")" "${p/#$HOME/~}"; done < "$WORK/truth/$a"
    # the copy everything is put back from (clones, so it takes no room)
    { echo "/Applications/$a"; cat "$WORK/truth/$a"; } | while IFS= read -r p; do sudo mkdir -p "$WORK/bak/$a$(dirname "$p")"; sudo cp -cRp "$p" "$WORK/bak/$a$p" 2>/dev/null || sudo cp -Rp "$p" "$WORK/bak/$a$p"; done; done
  pgrep -lf "/Applications/" | grep -v -E "AppCleaner|Xcode" | cut -c1-140 | head; }

back() { { echo "/Applications/$1"; cat "$WORK/truth/$1"; } | while IFS= read -r p; do sudo test -e "$p" && continue; sudo mkdir -p "$(dirname "$p")"; sudo cp -cRp "$WORK/bak/$1$p" "$p" 2>/dev/null || sudo cp -Rp "$WORK/bak/$1$p" "$p"; done; sudo rm -rf "$HOME/.Trash/"* 2>/dev/null; sleep 1; }

verdict() { # $1 tool, $2 app: what is still there, and what else is gone
  local tool=$1 a=$2 n=0 left=0 k; places > "$WORK/after"; sudo test -e "/Applications/$a" && echo "- $tool | $a | THE APP IS STILL THERE"
  : > "$WORK/still"; while IFS= read -r p; do n=$((n+1)); if sudo test -e "$p"; then k=$(kb "$p"); left=$((left+${k:-0})); echo "${p/#$HOME/~} (${k} KB)" >> "$WORK/still"; fi; done < "$WORK/truth/$a"
  echo "- $tool | $a | $(wc -l < "$WORK/still" | tr -d ' ') of $n places stay, $left KB: $(paste -sd';' "$WORK/still")"
  comm -23 "$WORK/before" "$WORK/after" | grep -v "^/Applications/$a" | while IFS= read -r p; do local own=0; while IFS= read -r t; do case "$p" in "$t"|"$t"/*) own=1; break;; esac; done < "$WORK/truth/$a"; [ $own = 0 ] && echo "    ALSO GONE with $tool | $a: ${p/#$HOME/~}"; done; }

with_appcleaner() { local a=$1; pkill -9 -x AppCleaner; sleep 1; open -a AppCleaner "/Applications/$a"; sleep 7; limit 15 "$UI" press AppCleaner "^(Don.t Check|OK)" >/dev/null; limit 20 "$UI" texts AppCleaner > "$WORK/ac-$a.txt"; grep -E "AXCheckBox|MB|KB|GB|protected" "$WORK/ac-$a.txt" | head -40 | sed 's/^/      /'; shot "ac-$a"
  limit 15 "$UI" press AppCleaner "^(Remove|Delete|Uninstall)"; sleep 6; [ -d "/Applications/$a" ] && { shot "ac-after-$a"; limit 10 "$UI" texts AppCleaner | head -12; }; pkill -9 -x AppCleaner; }
with_pearcleaner() { local a=$1 P=/Applications/Pearcleaner.app/Contents/MacOS/Pearcleaner; limit 60 "$P" list "/Applications/$a" > "$WORK/pl" 2>&1; sed "s|$HOME|~|;s/^/      /" "$WORK/pl" | head -40
  limit 45 "$P" uninstall-all "/Applications/$a" > "$WORK/pu" 2>&1; tail -4 "$WORK/pu" | sed 's/^/      /'; if [ -d "/Applications/$a" ]; then echo "      (again with sudo, as it asks)"; limit 45 sudo "$P" uninstall-all "/Applications/$a" 2>&1 | tail -4 | sed 's/^/      /'; fi; [ -d "/Applications/$a" ] && shot "pear-$a"; }
with_mole() { local a=$1; cat > "$WORK/mo.exp" <<'E'
set timeout 100
log_user 1
spawn mo uninstall [lindex $argv 0]
expect { -re "confirm" { sleep 1; send "\r" } timeout { puts "NO PROMPT"; exit 2 } eof { exit 0 } }
expect { -re "(?i)password" { puts "ASKS FOR A PASSWORD"; send "\003" } -re "(?i)(complete|removed|failed)" { } timeout { puts "TIMEOUT" } eof { } }
expect { -re "(?i)press" { send "q" } eof { } timeout { } }
expect eof
E
  limit 140 expect "$WORK/mo.exp" "/Applications/$a" 2>&1 | sed $'s/\x1b\\[[0-9;?]*[A-Za-z]//g' | tr '\r' '\n' | grep -v -E '^\s*$|Scanning|^[|/\\-]' | awk '!s[$0]++' | cut -c1-190 | head -45 | sed 's/^/      /'; }
with_homebrew() { local a=$1; limit 100 brew uninstall --zap --cask --force "$(cat "$WORK/truth/.$a.cask")" 2>&1 | tail -6 | cut -c1-200 | sed 's/^/      /'; }

rounds() { local a t; for a in "$WORK"/truth/*.app; do a=$(basename "$a"); [ -e "$WORK/bak/$a/Applications/$a" ] || continue; echo; echo "### $a"
    for t in appcleaner pearcleaner mole homebrew; do back "$a"; places > "$WORK/before"; echo "  $t $(date +%T)"; with_$t "$a"; sleep 2; verdict "$t" "$a"; done
    back "$a"; done; }

looks() { # the two with a window only: see what they show for the same apps
  local a; for a in Slack.app VLC.app Spotify.app "Visual Studio Code.app"; do [ -d "/Applications/$a" ] || continue; echo "### PureMac, $a"; open -a PureMac "/Applications/$a"; sleep 9; shot "pure-$a-1"; limit 15 "$UI" texts PureMac | cut -c1-200 | head -60; done
  for b in "^(Continue|Next|Get Started|Skip|Not Now|Later|Done)" "^(Continue|Next|Get Started|Skip|Not Now|Later|Done)" "^(App Uninstaller|Uninstaller|Apps|Applications)"; do limit 10 "$UI" press PureMac "$b"; sleep 3; done; shot pure-list; limit 15 "$UI" texts PureMac | cut -c1-200 | head -60; limit 10 "$UI" press PureMac "^Spotify"; sleep 8; shot pure-spotify; limit 15 "$UI" texts PureMac | cut -c1-200 | head -60; pkill -x PureMac
  echo "### Nektony"; open -a "App Cleaner 10"; sleep 15; shot nek-1; "$UI" menus "App Cleaner 10" | head -40; limit 15 "$UI" texts "App Cleaner 10" | cut -c1-200 | head -60; for b in "^(Continue|Start|Next|Get Started|Skip|Not Now|Later|Close|Try|Got It)" "^(Continue|Start|Next|Get Started|Skip|Not Now|Later|Close|Try|Got It)" "^(Continue|Start|Next|Skip|Not Now|Later|Close|Try|Got It)"; do limit 10 "$UI" press "App Cleaner 10" "$b"; sleep 4; done; shot nek-2; limit 20 "$UI" dump "App Cleaner 10" 260 | cut -c1-190 | head -150
  limit 10 "$UI" press "App Cleaner 10" "^Spotify"; sleep 6; shot nek-3; limit 20 "$UI" dump "App Cleaner 10" 400 | cut -c1-190 | grep -i -E "spotify|branch|KB|MB|button" | head -80; pkill -f "App Cleaner 10"; }

echo "# Lab results, uninstallers side by side, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in prepare installs looks rounds; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
echo "own things still there at the end:"; ls -d ~/Documents/* ~/Music/* ~/Movies/* ~/Documents/work/* 2>/dev/null | sed "s|$HOME|~|" | tee -a "$OUT"
