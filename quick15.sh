#!/bin/bash
# Three short questions for the guides: what is in "Relocated Items" and can it go, what is in the CloudKit cache and what happens
# when it's deleted, and what Android Studio, its SDK and its emulator take. GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; sips -Z 1200 "$SHOTS/$1.png" >/dev/null 2>&1; }
free() { df -k /System/Volumes/Data | awk 'NR==2{printf "%.0f", $4/1000*1.024}'; }   # MB
mb() { sudo du -sk "$1" 2>/dev/null | awk '{printf "%.0f MB", $1/1000*1.024}'; }

relocated() { # what it is, what's inside, whether Finder deletes it
  swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; sw_vers; ls -la@ /Users/Shared; ls -la ~/Desktop | head; for d in "/Users/Shared/Relocated Items" "/Users/Shared/Previously Relocated Items"; do [ -e "$d" ] || { echo "no $d"; continue; }
    echo "### $d, $(mb "$d")"; stat -f "%Sp %Su %Sg %SB" "$d"; sudo find "$d" -exec stat -f "%z %Sp %Su %Sm %N" {} \; | head -60
    find "$d" -name "*.pdf*" | head -1 | while read -r p; do echo "the PDF: $p"; cat > "$WORK/pdf.swift" <<'E'
import PDFKit
if let d = PDFDocument(url: URL(fileURLWithPath: CommandLine.arguments[1])) { print(d.pageCount, "pages"); print(d.string ?? "") }
E
      swift "$WORK/pdf.swift" "$p" 2>/dev/null | head -80; done
    open "$d"; sleep 4; shot relocated; a=$(free); limit 40 osascript -e 'tell application "Finder" to delete (POSIX file "'"$d"'" as alias)' 2>&1 & sleep 9; shot relocated-delete; limit 6 "$UI" texts SecurityAgent 2>/dev/null | head -12; limit 6 "$UI" texts Finder 2>/dev/null | head -8; wait; ls -d "$d" 2>&1; ls -la ~/.Trash 2>&1 | head
    limit 60 osascript -e 'tell application "Finder" to empty trash' 2>&1 & sleep 10; shot relocated-empty; limit 6 "$UI" texts Finder | head -12; limit 5 "$UI" press Finder "^(OK|Continue|Empty Trash)"; wait; echo "Trash afterwards:"; ls -laO ~/.Trash 2>&1 | head; echo "free $a -> $(free)"; done; }

cloudkit() { # the folder, who uses it, and what happens without it
  for d in ~/Library/Caches/CloudKit ~/Library/Caches/com.apple.cloudkit* ~/Library/Containers/*/Data/Library/Caches/CloudKit ~/Library/"Group Containers"/*/Library/Caches/CloudKit; do [ -e "$d" ] && echo "- ${d/#$HOME/~}: $(mb "$d")"; done
  [ -d ~/Library/Caches/CloudKit ] && { ls -laR ~/Library/Caches/CloudKit | head -50; lsof +D ~/Library/Caches/CloudKit 2>/dev/null | awk '{print $1}' | sort | uniq -c; }
  man cloudd 2>/dev/null | col -b | head -20; man -k cloudkit 2>/dev/null | head; mkdir -p ~/Library/Caches/CloudKit/lab-test; d=~/Library/Caches/CloudKit; limit 30 osascript -e 'tell application "Finder" to delete (POSIX file "'"$d"'" as alias)' 2>&1; ls -d "$d" 2>&1
  killall cloudd bird 2>/dev/null; for a in Notes Reminders Safari Freeform; do open -a "$a"; sleep 4; done; sleep 25; echo "after opening Notes, Reminders, Safari and Freeform:"; ls -la "$d" 2>&1 | head; mb "$d"; for a in Notes Reminders Safari Freeform; do osascript -e "quit app \"$a\"" 2>/dev/null; done; }

android() { # sizes on this Mac, one system image, one simulated phone, and the ways to get rid of them
  S=${ANDROID_HOME:-$HOME/Library/Android/sdk}; echo "SDK: $S, $(mb "$S")"; for f in "$S"/*; do [ -d "$f" ] && echo "- $(basename "$f"): $(mb "$f")"; done; ls "$S/ndk" "$S/platforms" "$S/build-tools" "$S/system-images" 2>/dev/null
  SM=$(ls "$S"/cmdline-tools/*/bin/sdkmanager 2>/dev/null | tail -1); AM="$(dirname "$SM")/avdmanager"; [ -x "$SM" ] || { echo "no sdkmanager"; return; }
  I=$("$SM" --list 2>/dev/null | grep -oE "system-images;android-3[56];google_apis_playstore;arm64-v8a" | sort -u | tail -1); echo "image: $I"; a=$(free); yes | limit 900 "$SM" "$I" emulator platform-tools >/dev/null 2>&1; echo "free MB $a -> $(free)"; for f in "$S/emulator" "$S/system-images"; do echo "- $(basename "$f"): $(mb "$f")"; done; ls "$S/system-images"/*
  echo no | "$AM" create avd -n Test_Phone -k "$I" -d pixel_8 2>&1 | tail -1; ls -la ~/.android ~/.android/avd ~/.android/avd/*.avd; echo "a new phone: $(mb ~/.android/avd)"; grep -E "disk.dataPartition|sdcard|snapshot|fastboot" ~/.android/avd/*.avd/config.ini
  ("$S/emulator/emulator" -avd Test_Phone -no-window -no-audio -no-boot-anim -gpu swiftshader_indirect > "$WORK/emu.log" 2>&1 &); sleep 150; echo "after 2.5 minutes: $(mb ~/.android/avd)"; tail -8 "$WORK/emu.log"; "$S/platform-tools/adb" devices; "$S/platform-tools/adb" shell getprop sys.boot_completed 2>&1 | head -1
  "$S/platform-tools/adb" emu kill 2>&1 | head -1; sleep 20; pkill -f qemu-system; ls -la ~/.android/avd/*.avd; [ -d ~/.android/avd/Test_Phone.avd/snapshots ] && echo "snapshots: $(mb ~/.android/avd/Test_Phone.avd/snapshots)"
  b=$(free); "$AM" delete avd -n Test_Phone 2>&1 | tail -1; ls -la ~/.android/avd; echo "phone deleted: free $b -> $(free)"; b=$(free); "$SM" --uninstall "$I" 2>&1 | tail -1; sleep 3; echo "image removed: free $b -> $(free)"; ls -la "$S/system-images" 2>&1; ls -la ~/.android; }

studio() { # Android Studio itself and what it leaves
  limit 900 brew install --cask android-studio 2>&1 | tail -2; echo "app: $(mb "/Applications/Android Studio.app")"; open -a "Android Studio"; sleep 45; shot studio; for d in ~/Library/Caches/Google ~/Library/"Application Support"/Google ~/Library/Logs/Google ~/Library/Preferences/com.google.android.studio.plist ~/.android ~/.gradle ~/AndroidStudioProjects ~/Library/Android; do [ -e "$d" ] && { echo "- ${d/#$HOME/~}: $(mb "$d")"; ls "$d" 2>/dev/null | head -6; }; done
  pkill -f "Android Studio"; brew info --cask --json=v2 android-studio 2>/dev/null | python3 -c 'import json,sys; print(json.dumps(json.load(sys.stdin)["casks"][0]["artifacts"])[:900])'; }

echo "# Lab results, Relocated Items, CloudKit and Android, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in relocated cloudkit android studio; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
