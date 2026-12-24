#!/bin/bash
# Which files keep the Trash from emptying? The same cases on macOS 15, 26 and 27, for a guide on kippleclean.app.
# It deletes things, so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"; D="$HOME/Desktop/T"; mkdir -p "$D"
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
fin() { limit 25 osascript -e "tell application \"Finder\" to $1" 2>&1 | tail -1; }
bin() { fin "delete (POSIX file \"$1\" as alias)" | cut -c1-160; }
say() { limit 20 "$UI" texts Finder | grep -v -E "AXCell|AXRadioButton|AXButton (Share|Add Tags|Edit Tags|Search|back|forward|this button|Eject)|available$|^window|,[0-9]+ (Recents|Shared|Favorites|Applications|Desktop|Documents|Downloads|Locations|iCloud Drive|runner|Macintosh HD|AirDrop|Tags|Trash|Red|Orange|Yellow|Green|Blue|Purple|Gray|All Tags|Network|Computer.*)$" | cut -c1-260 | head -12; }
left() { echo "left in the Trash: $(ls -A ~/.Trash 2>&1 | grep -v DS_Store | tr '\n' ' ')"; }
empty() { # $1 name: Finder > Empty Trash, like a person, and every question it asks
  fin "close windows" >/dev/null; fin "activate" >/dev/null; sleep 1; "$UI" menu Finder "^Empty Trash" >/dev/null; sleep 2; "$UI" press Finder "^Empty Trash$"; sleep 5; shot "$1"; echo "says:"; say; left; }
dismiss() { for b in "^(Continue|Skip|Remove All Items|Remove Unlocked Items)$" "^(OK|Stop|Cancel)$"; do "$UI" press Finder "$b" | grep pressed; sleep 2; done; "$UI" key 53; sleep 1; left; }
clean() { sudo chflags -R noschg,nouchg ~/.Trash/* 2>/dev/null; chmod -RN ~/.Trash/* 2>/dev/null; sudo rm -rf ~/.Trash/* 2>/dev/null; }
prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; sw_vers; csrutil status; id -un; sudo -n true && echo "sudo without a password"; clean; }

byhand() { echo "--- a locked file, moved to the Trash with Command-Delete"; echo x > "$D/locked.txt"; chflags uchg "$D/locked.txt"; fin "reveal (POSIX file \"$D/locked.txt\" as alias)" >/dev/null; fin "activate" >/dev/null; sleep 2; "$UI" key 51 c; sleep 3; shot byhand-1; echo "says:"; say; "$UI" press Finder "^(Continue|OK|Yes|Move to Trash|Move)$"; sleep 3; shot byhand-2; say; left; ls -lO "$D" ~/.Trash; }
locked() { ls -lO ~/.Trash | tail -1; [ -e ~/.Trash/locked.txt ] || { chflags nouchg "$D/locked.txt"; mv "$D/locked.txt" ~/.Trash/; chflags uchg ~/.Trash/locked.txt; }; empty locked; dismiss; }
open_file() { head -c 5000000 /dev/urandom > "$D/open.bin"; tail -f "$D/open.bin" >/dev/null & local T=$!; bin "$D/open.bin"; empty open_file; dismiss; kill $T; }
open_doc() { echo "hello" > "$D/letter.txt"; open -a TextEdit "$D/letter.txt"; sleep 5; bin "$D/letter.txt"; shot open_doc-0; empty open_doc; dismiss; pgrep -x TextEdit >/dev/null && echo "TextEdit still runs"; pkill -x TextEdit; }
running_app() { cp -R /System/Applications/Calculator.app "$D/Calc.app"; open "$D/Calc.app"; sleep 5; pgrep -lf Calc.app | head -1; bin "$D/Calc.app"; empty running_app; dismiss; pgrep -lf Calc.app | head -1; pkill -f Calc.app; }
mounted_dmg() { hdiutil create -size 20m -fs APFS -volname LabDisk "$D/lab.dmg" >/dev/null 2>&1; hdiutil attach "$D/lab.dmg" >/dev/null 2>&1; bin "$D/lab.dmg"; empty mounted_dmg; dismiss; ls /Volumes | tr '\n' ' '; hdiutil detach /Volumes/LabDisk 2>&1 | tail -1; }
admins_folder() { mkdir "$D/rootish"; sudo mkdir "$D/rootish/inner"; sudo touch "$D/rootish/inner/file"; sudo chown -R root:wheel "$D/rootish/inner"; bin "$D/rootish"; empty admins_folder; dismiss; clean; }
forbidden() { echo x > "$D/acl.txt"; bin "$D/acl.txt"; chmod +a "everyone deny delete" ~/.Trash/acl.txt; empty forbidden; dismiss; clean; }
system_lock() { echo x > "$D/schg.txt"; bin "$D/schg.txt"; sudo chflags schg ~/.Trash/schg.txt; empty system_lock; dismiss; clean; }
long_path() { ( cd "$D" && for i in $(seq 1 26); do n=$(printf 'a-very-long-folder-name-number-%02d-of-many' "$i"); mkdir "$n" && cd "$n" || break; done; echo x > file.txt; pwd | wc -c ); bin "$D/a-very-long-folder-name-number-01-of-many"; empty long_path; dismiss; clean; }
many() { mkdir "$D/many"; (cd "$D/many" && perl -e 'for(1..100000){open F,">f$_";close F}'); bin "$D/many"; fin "close windows" >/dev/null; "$UI" menu Finder "^Empty Trash" >/dev/null; sleep 2; local s; s=$(date +%s); "$UI" press Finder "^Empty Trash$"; sleep 1; shot many; while [ -n "$(ls -A ~/.Trash | grep -v DS_Store)" ] && [ $(( $(date +%s) - s )) -lt 180 ]; do sleep 1; done; echo "100,000 files gone after $(( $(date +%s) - s )) s"; }
deep() { ( cd "$D" && for i in $(seq 1 26); do n=$(printf 'a-very-long-folder-name-number-%02d-of-many' "$i"); mkdir "$n" && cd "$n" || break; done; echo x > file.txt ); bin "$D/a-very-long-folder-name-number-01-of-many"; }
depth() { find ~/.Trash -type d | wc -l; }
long_continue() { deep; empty long_continue; for i in 1 2 3 4 5; do "$UI" press Finder "^Continue$" | grep pressed || break; sleep 3; shot "long_continue-$i"; echo "folders left: $(depth)"; say; done; left; clean; }
long_rename() { deep; local p="$HOME/.Trash"; for i in 1 2 3 4 5 6; do n=$(printf 'a-very-long-folder-name-number-%02d-of-many' "$i"); fin "set name of (POSIX file \"$p/$n\" as alias) to \"$i\""; p="$p/$i"; done; find ~/.Trash -type d | tail -1 | wc -c; empty long_rename; left; dismiss; clean; }
long_now() { deep; fin "open trash" >/dev/null; sleep 2; fin "select item 1 of trash" >/dev/null; sleep 1; "$UI" menu Finder "^Delete Immediately" ; sleep 2; shot long_now-1; say; "$UI" press Finder "^Delete$"; sleep 4; shot long_now-2; say; left; dismiss; clean; }
long_terminal() { deep; rm -rf ~/.Trash/a-very-long-folder-name-number-01-of-many; echo "rm: exit $?"; left; clean; }
long_out() { deep; mv ~/.Trash/a-very-long-folder-name-number-01-of-many/a-very-long-folder-name-number-02-of-many/a-very-long-folder-name-number-03-of-many/a-very-long-folder-name-number-04-of-many "$D/"; bin "$D/a-very-long-folder-name-number-04-of-many"; empty long_out; dismiss; clean; }
readonly_disk() { local w="$WORK/ro"; mkdir -p "$w"; echo x > "$w/a.txt"; hdiutil create -srcfolder "$w" -volname ReadOnly -format UDZO "$WORK/ro.dmg" >/dev/null 2>&1; hdiutil attach "$WORK/ro.dmg" >/dev/null 2>&1; fin "reveal (POSIX file \"/Volumes/ReadOnly/a.txt\" as alias)" >/dev/null; fin "activate" >/dev/null; sleep 2; "$UI" key 51 c; sleep 3; shot readonly; echo "says:"; say; "$UI" key 53; hdiutil detach /Volumes/ReadOnly 2>&1 | tail -1; }

echo "# Lab results, the Trash on macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
[ -n "$STEPS" ] || STEPS="prepare byhand locked open_file open_doc running_app mounted_dmg admins_folder forbidden system_lock long_path many readonly_disk"
for n in $STEPS; do echo "== $n $(date +%T)"; { echo; echo "## $n"; $n 2>&1 | grep -v "is deprecated"; } | tee -a "$OUT"; cd "$SRC"; done
for f in "$SHOTS"/*.png; do sips -Z 1500 "$f" >/dev/null 2>&1; done
