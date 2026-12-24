#!/bin/bash
# Hands-on for the comparisons on kippleclean.app: AppCleaner against Pearcleaner on the same apps, duplicate finders on a folder with
# known copies, and what PureMac proposes. Deletes apps and files: GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK/truth" "$SHOTS"; UI="$WORK/ui"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1 WORK
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
APPS="slack discord spotify zoom signal notion vlc obs visual-studio-code firefox"
places() { { find "$HOME/Library" -mindepth 1 -maxdepth 2 ! -path "$HOME/Library/Caches/com.apple*" 2>/dev/null; find "$HOME/Library/Application Support" "$HOME/Library/Preferences/ByHost" "$HOME/Library/HTTPStorages" "$HOME/Library/WebKit" "$HOME/Library/Saved Application State" -mindepth 1 -maxdepth 2 2>/dev/null; find "$HOME" -mindepth 1 -maxdepth 1 -name '.*' 2>/dev/null; sudo find /Library -mindepth 1 -maxdepth 2 2>/dev/null; sudo find /private/var/db/receipts -maxdepth 1 2>/dev/null; } | sort -u; }
prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; sw_vers
  for c in $APPS appcleaner pearcleaner puremac duplicate-file-finder gemini; do (brew fetch --cask $c >/dev/null 2>&1) & done; (brew fetch czkawka fclones >/dev/null 2>&1) & wait
  for c in appcleaner pearcleaner puremac duplicate-file-finder gemini; do limit 200 brew install --cask $c 2>&1 | tail -1; done; limit 200 brew install czkawka fclones 2>&1 | tail -1
  for a in AppCleaner Pearcleaner PureMac "Duplicate File Finder" "Gemini 2" Gemini; do [ -d "/Applications/$a.app" ] && { sudo xattr -dr com.apple.quarantine "/Applications/$a.app"; echo "$a $(defaults read "/Applications/$a.app/Contents/Info" CFBundleShortVersionString)"; }; done; }
installs() { # every app runs once, one after another, and we write down what it created
  for c in $APPS; do places > "$WORK/b"; ls /Applications > "$WORK/a0"; limit 200 brew install --cask "$c" >/dev/null 2>&1 || { echo "$c did not install"; continue; }; local a; a=$(comm -13 "$WORK/a0" <(ls /Applications) | grep '\.app$' | head -1); [ -z "$a" ] && { echo "$c: already here"; continue; }
    sudo xattr -dr com.apple.quarantine "/Applications/$a"; open -a "/Applications/$a"; sleep 22; limit 10 osascript -e "quit app \"${a%.app}\"" >/dev/null 2>&1; sleep 3; pkill -f "/Applications/$a/"; sleep 2; places > "$WORK/n"
    comm -13 "$WORK/b" "$WORK/n" | awk '{for(p in s) if(index($0,p"/")==1) next; s[$0]=1; print}' | grep -v -i -E "/homebrew|/\.Trash|Caskroom|/Library/(Biome|DuetExpertCenter|Metadata|Trial|IntelligencePlatform|Suggestions|DataDeliveryServices|Assistant|Logs/DiagnosticReports|Application Support/(com\.apple|Knowledge|CrashReporter))|Caches/(GeoServices|com\.apple)|/lab|com\.apple\.|sharedfilelist" > "$WORK/truth/${a%.app}"
    echo "$a: $(wc -l < "$WORK/truth/${a%.app}" | tr -d ' ') places"; sed "s|$HOME|~|;s/^/    /" "$WORK/truth/${a%.app}"; done; }
compare() { python3 - "$1" "$2" "$3" <<'P'
import sys, os, re
tool, app, out = sys.argv[1:4]; home = os.environ["HOME"]
t = re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", open(out, errors="replace").read()).replace("~/", home + "/").replace("\\ ", " ")
truth = [l.rstrip("\n") for l in open(os.environ["WORK"] + "/truth/" + app)]
hit = [p for p in truth if p in t]; miss = [p for p in truth if p not in t]
seen = sorted({m.strip().rstrip("/") for m in re.findall(r"(?:%s|/Library|/private|/Applications)/[^\n|]*" % re.escape(home), t)})
extra = [s for s in seen if not any(s.startswith(p) or p.startswith(s) for p in truth) and not s.startswith("/Applications/" + app)]
print(f"{tool} | {app}: {len(hit)} of {len(truth)}; missed: {[m.replace(home,'~') for m in miss]}; extra: {[e.replace(home,'~')[:110] for e in extra][:12]}")
P
}
uninstallers() {
  local P=/Applications/Pearcleaner.app/Contents/MacOS/Pearcleaner; limit 20 "$P" --help 2>&1 | head -30
  open -a AppCleaner; sleep 6; shot ac-first; limit 15 "$UI" texts AppCleaner | head -20; "$UI" press AppCleaner "^(OK|Continue|Not Now|No|Later)"; "$UI" menus AppCleaner | grep -i -E "settings|preferences|smart|protect" ; "$UI" menu AppCleaner "^(Settings|Preferences)"; sleep 2; shot ac-settings; limit 15 "$UI" texts AppCleaner | head -40; "$UI" key 13 c
  for f in "$WORK"/truth/*; do local a; a=$(basename "$f"); [ -d "/Applications/$a.app" ] || continue
    limit 60 "$P" list "/Applications/$a.app" > "$WORK/pear" 2>&1; compare Pearcleaner "$a" "$WORK/pear"
    open -a AppCleaner "/Applications/$a.app"; sleep 7; limit 20 "$UI" dump AppCleaner 700 > "$WORK/acd"; limit 20 "$UI" texts AppCleaner > "$WORK/act"; [ "$a" = Slack ] && { shot ac-slack; head -40 "$WORK/act"; }; cat "$WORK/acd" "$WORK/act" > "$WORK/ac"; compare AppCleaner "$a" "$WORK/ac"; echo "    AppCleaner shows $(grep -c -E "AXCheckBox" "$WORK/acd") boxes, ticked $(grep -E "AXCheckBox" "$WORK/acd" | grep -c "1")"; "$UI" press AppCleaner "^(Cancel|Close|Back)" >/dev/null; done
  echo "### really removing Signal with AppCleaner, Notion with Pearcleaner"; open -a AppCleaner /Applications/Signal.app; sleep 7; shot ac-signal; "$UI" press AppCleaner "^(Remove|Delete)"; sleep 6; shot ac-removed; limit 10 "$UI" texts AppCleaner | head; while IFS= read -r p; do sudo test -e "$p" && echo "  still there: ${p/#$HOME/~}"; done < "$WORK/truth/Signal"; ls -A ~/.Trash | head -30
  limit 60 "$P" uninstall-all /Applications/Notion.app 2>&1 | tail -8; ls -d /Applications/Notion.app 2>&1; while IFS= read -r p; do sudo test -e "$p" && echo "  still there: ${p/#$HOME/~}"; done < "$WORK/truth/Notion"; ls -A ~/.Trash | head -40
  echo "### apps already gone: put Discord's app in the Trash by hand, then ask both"; mv /Applications/Discord.app ~/.Trash/; limit 90 "$P" list-orphaned > "$WORK/orph" 2>&1; compare "Pearcleaner orphaned" Discord "$WORK/orph"; wc -l < "$WORK/orph"; grep -v -i discord "$WORK/orph" | head -30
  open -a Pearcleaner; sleep 8; shot pear-main; pkill -x Pearcleaner; pkill -x AppCleaner; }
dupes() {
  local D=~/Dupes; mkdir -p "$D/A" "$D/B" "$D/Photos Library.photoslibrary/originals" "$D/.hidden" "$D/Tool.app/Contents"; f() { head -c "$2" /dev/urandom > "$1"; }
  f "$D/A/film.mov" 300000000; cp "$D/A/film.mov" "$D/B/film from email.mov"; f "$D/A/clip.mov" 200000000; cp -c "$D/A/clip.mov" "$D/B/clip copy.mov"; f "$D/A/data.bin" 100000000; ln "$D/A/data.bin" "$D/B/data second name.bin"
  f "$D/A/report.pdf" 3000000; for i in 1 2 3; do cp "$D/A/report.pdf" "$D/B/report ($i).pdf"; done; : > "$D/A/empty1"; : > "$D/B/empty2"; f "$D/A/almost.bin" 5000000; cp "$D/A/almost.bin" "$D/B/almost.bin"; printf 'x' | dd of="$D/B/almost.bin" bs=1 seek=4999999 conv=notrunc 2>/dev/null
  sips -s format jpeg -Z 1600 "$(find /System/Library/Desktop\ Pictures -name "*.heic" 2>/dev/null | head -1)" --out "$D/A/photo.jpg" >/dev/null 2>&1 || screencapture -x -t jpg "$D/A/photo.jpg"; sips -s format jpeg -Z 1200 "$D/A/photo.jpg" --out "$D/B/photo smaller.jpg" >/dev/null 2>&1; cp "$D/A/photo.jpg" "$D/Photos Library.photoslibrary/originals/1.jpg"; cp "$D/A/report.pdf" "$D/.hidden/report.pdf"; cp "$D/A/report.pdf" "$D/Tool.app/Contents/report.pdf"
  echo "planted: real copy 300 MB, Finder-style copy (shares data) 200 MB, hard link 100 MB, 3 report copies of 3 MB, 2 empty files, 1 pair that differs in one byte, photo + smaller version, copies inside a Photos library, a hidden folder and an app"; find "$D" -type f -exec stat -f '%z %i %N' {} + | sed "s|$HOME|~|"
  echo "### czkawka"; limit 60 czkawka_cli dup -d "$D" -m 1 2>&1 | tail -40; echo "### fclones"; limit 60 fclones group --hidden -s 1 "$D" 2>&1 | tail -40; limit 60 fclones group --match-links "$D" 2>/dev/null | grep -c data
  for a in "Duplicate File Finder" "Gemini 2"; do [ -d "/Applications/$a.app" ] || continue; echo "### $a"; open -a "$a" "$D"; sleep 14; shot "dup-${a%% *}-1"; limit 15 "$UI" texts "$a" | head -40; for b in "^(Accept|Agree|Continue|OK|Got It|Skip|Not Now|Start|Next|Later)" "^(Accept|Agree|Continue|OK|Got It|Skip|Not Now|Start|Next|Later)" "^(Scan|Find Duplicates|Start Scan|Scan for Duplicates)"; do "$UI" press "$a" "$b"; sleep 4; done; open -a "$a" "$D"; sleep 6; "$UI" press "$a" "^(Scan|Find Duplicates|Scan for Duplicates|Start)"; sleep 12; shot "dup-${a%% *}-2"; limit 15 "$UI" texts "$a" | head -60; "$UI" press "$a" "^(Review|Show|View|Details|Results)"; sleep 5; shot "dup-${a%% *}-3"; limit 15 "$UI" texts "$a" | head -70; pkill -f "/Applications/$a.app/"; done; }
puremac() { mkdir -p ~/Library/Caches/net.lab.app ~/Library/Caches/JetBrains/x ~/Library/Developer/Xcode/DerivedData/Lab ~/Library/Developer/Xcode/Archives/2026-01-01 ~/Library/Application\ Support/MobileSync/Backup/lab ~/Library/Logs/lab; for d in ~/Library/Caches/net.lab.app ~/Library/Caches/JetBrains/x ~/Library/Developer/Xcode/DerivedData/Lab ~/Library/Developer/Xcode/Archives/2026-01-01 ~/Library/Application\ Support/MobileSync/Backup/lab ~/Library/Logs/lab; do mkfile 60m "$d/a.bin"; done; mkfile 60m ~/Downloads/old.dmg
  open -a PureMac; sleep 10; shot pm-1; limit 15 "$UI" texts PureMac | head -40; for i in 1 2 3; do "$UI" press PureMac "^(Continue|Next|Get Started|Skip|Not Now|Later|Done|OK|Maybe Later)"; sleep 3; done; shot pm-2; limit 15 "$UI" texts PureMac | head -50; "$UI" press PureMac "^(Smart Scan|Scan|Start Scan|Scan Now)"; sleep 45; shot pm-3; limit 15 "$UI" texts PureMac | head -90; "$UI" press PureMac "^(Review|Details|Show Details|View)"; sleep 4; shot pm-4; limit 15 "$UI" texts PureMac | head -90; pkill -x PureMac; }

echo "# Lab results, uninstallers and duplicate finders, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in prepare dupes puremac installs uninstallers; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
for f in "$SHOTS"/*.png; do sips -Z 1300 "$f" >/dev/null 2>&1; done
