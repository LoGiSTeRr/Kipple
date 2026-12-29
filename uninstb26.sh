#!/bin/bash
# Uninstallers, second round for kippleclean.app: Homebrew's --zap and a person's own folders, and the three tools the first round didn't get to run
# (Pearcleaner in its window, Mole by the app's name, PureMac's uninstaller). GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
APPS="slack figma spotify visual-studio-code obs zoom"
sed '/^echo "# Lab results/,$d' uninst26.sh > /tmp/uninst-parts.sh; . /tmp/uninst-parts.sh

plant() { mkdir -p ~/Documents/{Slack,Notion,Figma} "$HOME/Documents/Zoom/2026-12-28 10.00.00 Team meeting" ~/Documents/"Discord server ideas" ~/Music/Spotify ~/Movies/OBS ~/Documents/work/Signal
  for d in ~/Documents/Slack ~/Documents/Notion ~/Documents/Zoom ~/Documents/Figma ~/Documents/"Discord server ideas" ~/Music/Spotify ~/Movies/OBS ~/Documents/work/Signal; do echo "mine" > "$d/mine.txt"; done
  [ -e "$HOME/Documents/Zoom/2026-12-28 10.00.00 Team meeting/video1.mp4" ] || mkfile 20m "$HOME/Documents/Zoom/2026-12-28 10.00.00 Team meeting/video1.mp4"; }
trash() { echo "      in the Trash now:"; ls -A ~/.Trash | grep -v DS_Store | head -40 | sed 's/^/        /'; }
own() { for d in Documents/Zoom Documents/Figma Documents/Slack Documents/Notion Music/Spotify Movies/OBS Documents/work/Signal; do [ -e "$HOME/$d/mine.txt" ] || echo "    OWN FOLDER GONE: ~/$d"; done; }

zaps() { # what --zap really does with folders in Documents, with and without it, and with "rmdir" lists
  echo "### zoom, plain uninstall"; plant; rm -rf ~/.Trash/*; limit 200 brew install --cask zoom 2>&1 | tail -1; open -a zoom.us; sleep 15; pkill -9 -f zoom.us; limit 100 brew uninstall --cask zoom 2>&1 | tail -30 | cut -c1-200; own; trash; echo "      left with zoom in the name:"; { find ~/Library /Library -maxdepth 3 -iname '*zoom*' 2>/dev/null; } | sed "s|$HOME|~|;s/^/        /" | head -40
  echo "### zoom, with --zap"; plant; rm -rf ~/.Trash/*; limit 200 brew install --cask zoom 2>&1 | tail -1; open -a zoom.us; sleep 15; pkill -9 -f zoom.us; date +%T; limit 100 brew uninstall --zap --cask zoom 2>&1 | cut -c1-200; date +%T; own; trash; find ~/.Trash -maxdepth 4 -path '*Zoom*' | sed "s|$HOME|~|;s/^/        /" | head -20
  open ~/.Trash; sleep 4; osascript -e 'tell application "Finder" to activate' -e 'tell application "Finder" to select (first item of trash whose name starts with "Zoom")' 2>&1; sleep 2; shot zap-trash; osascript -e 'tell application "System Events" to tell process "Finder" to get {name, enabled} of menu items of menu 1 of menu bar item "File" of menu bar 1' 2>&1 | cut -c1-900
  "$UI" menu Finder "^Put Back$"; sleep 4; own; ls -la ~/Documents/Zoom 2>&1 | head -5; shot zap-putback
  for c in bruno scummvm-app openttd actual; do echo "### $c"; case $c in bruno) d=~/Documents/bruno;; scummvm-app) d=~/Documents/"ScummVM Savegames";; openttd) d=~/Documents/OpenTTD;; actual) d=~/Documents/Actual;; esac
    rm -rf ~/.Trash/*; limit 200 brew install --cask $c 2>&1 | tail -1; mkdir -p "$d"; echo mine > "$d/mine.txt"; limit 100 brew uninstall --zap --cask $c 2>&1 | cut -c1-170 | tail -25; [ -e "$d/mine.txt" ] && echo "    STILL THERE: ${d/#$HOME/~}/mine.txt" || echo "    OWN FOLDER GONE: ${d/#$HOME/~}"; trash; done
  echo "### bruno, folder empty"; rm -rf ~/Documents/bruno; limit 200 brew install --cask bruno 2>&1 | tail -1; mkdir -p ~/Documents/bruno; limit 100 brew uninstall --zap --cask bruno 2>&1 | tail -4 | cut -c1-170; [ -d ~/Documents/bruno ] && echo "empty folder still there" || echo "empty folder gone"; rm -rf ~/.Trash/*; }

lists() { # which boxes are ticked by themselves
  local a; for a in zoom.us.app Figma.app OBS.app; do back "$a"; plant; echo "### AppCleaner, $a"; pkill -9 -x AppCleaner; sleep 1; open -a AppCleaner "/Applications/$a"; sleep 7; limit 15 "$UI" press AppCleaner "^(Don.t Check|OK)" >/dev/null; limit 20 "$UI" dump AppCleaner 200 | cut -c1-170 | sed "s|$HOME|~|"; pkill -9 -x AppCleaner; done; }

with_pearcleaner() { local a=$1; pkill -9 -x Pearcleaner; sleep 1; open "pear://uninstallApp?path=/Applications/$a"; sleep 14; for b in "^(Close|Continue|Skip|Done|Later|Not Now|Got it)"; do limit 10 "$UI" press Pearcleaner "$b"; sleep 2; done
  shot "pear-$a"; limit 25 "$UI" dump Pearcleaner 260 | cut -c1-170 | sed "s|$HOME|~|;s/^/      /"; limit 15 "$UI" press Pearcleaner "^(Uninstall|Remove|Delete)"; sleep 5; shot "pear-b-$a"; limit 15 "$UI" texts Pearcleaner | cut -c1-170 | head -30 | sed 's/^/      /'
  limit 10 "$UI" press Pearcleaner "^(Yes|OK|Uninstall|Remove|Delete|Confirm)"; sleep 8; shot "pear-c-$a"; own; trash; pkill -9 -x Pearcleaner; }
with_mole() { local a=$1 n; n=$(cat "$WORK/truth/.$a.cask"); case $n in visual-studio-code) n="Visual Studio Code";; zoom) n="zoom.us";; obs) n=OBS;; esac; cat > "$WORK/mo.exp" <<'E'
set timeout 100
log_user 1
spawn mo uninstall [lindex $argv 0]
expect { -re "(?i)(confirm|enter to|press enter|\\[y)" { sleep 1; send "\r" } -re "(?i)no (matching )?application" { puts "NOT FOUND"; exit 3 } timeout { puts "NO PROMPT"; exit 2 } eof { exit 0 } }
expect { -re "(?i)password:" { puts "ASKS FOR A PASSWORD"; send "\003" } -re "(?i)(uninstalled|complete|failed|freed)" { } timeout { puts "TIMEOUT" } eof { exit 0 } }
expect { -re "(?i)press" { send "q" } eof { exit 0 } timeout { } }
exit 0
E
  limit 220 expect "$WORK/mo.exp" "$n" 2>&1 | sed $'s/\x1b\\[[0-9;?]*[A-Za-z]//g' | tr '\r' '\n' | grep -v -E '^\s*$|Scanning|^[|/\\-]|[⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏⠖⠲]' | awk '!s[$0]++' | cut -c1-190 | head -60 | sed "s|$HOME|~|;s/^/      /"; own; trash; }
with_puremac() { local a=$1 n=${1%.app}; pkill -9 -x PureMac; sleep 1; open -a PureMac; sleep 7; limit 10 "$UI" press PureMac "^Uninstaller$"; sleep 9; [ "$a" = Slack.app ] && { shot pure-apps; limit 20 "$UI" dump PureMac 220 | cut -c1-150 | sed 's/^/      /'; }
  case $a in zoom.us.app) n="[Zz]oom";; esac; limit 10 "$UI" press PureMac "^$n"; sleep 7; shot "pure-$a"; limit 20 "$UI" texts PureMac | cut -c1-190 | sed "s|$HOME|~|;s/^/      /" | tail -45
  limit 10 "$UI" press PureMac "^(Uninstall|Remove|Move to Trash|Delete)( |$|…)"; sleep 5; shot "pure-b-$a"; limit 10 "$UI" press PureMac "^(Uninstall|Remove|Move to Trash|Delete|Confirm|OK)( |$|…)"; sleep 8; shot "pure-c-$a"; own; trash; pkill -9 -x PureMac; }

rounds() { local a t; for a in "$WORK"/truth/*.app; do a=$(basename "$a"); [ -e "$WORK/bak/$a/Applications/$a" ] || continue; echo; echo "### $a"
    for t in pearcleaner mole puremac; do back "$a"; plant; places > "$WORK/before"; echo "  $t $(date +%T)"; with_$t "$a"; sleep 2; verdict "$t" "$a"; done; done; }

sed -i '' 's/for c in \$APPS appcleaner pearcleaner puremac app-cleaner; do/for c in $APPS appcleaner pearcleaner puremac bruno scummvm-app openttd actual; do/' /tmp/uninst-parts.sh 2>/dev/null
echo "# Lab results, uninstallers, second round, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in prepare zaps installs lists rounds; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
echo "own things still there at the end:"; ls -d ~/Documents/* ~/Music/* ~/Movies/* ~/Documents/work/* 2>/dev/null | sed "s|$HOME|~|" | tee -a "$OUT"
