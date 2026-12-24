#!/bin/bash
# For the guide about CapCut's cache: how big the app is, whether it's sandboxed, and which folders it really makes on a Mac. Pages on the web
# name four different places. The app is only opened; nothing is clicked, no terms are accepted, nobody signs in.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; W="$HOME/lab"; mkdir -p "$W" shots; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }

app() {
  limit 600 brew install --cask capcut 2>&1 | tail -3; A=/Applications/CapCut.app; [ -e $A ] || return
  du -sh $A; defaults read $A/Contents/Info CFBundleShortVersionString; defaults read $A/Contents/Info CFBundleIdentifier; ls -la ~/Library/Caches/Homebrew/downloads 2>/dev/null | grep -i capcut
  codesign -dv $A 2>&1 | grep -i "authority\|team"; echo "sandbox: $(codesign -d --entitlements - $A 2>/dev/null | grep -A2 -i "app-sandbox" | tr '\n' ' ')"
  du -sk $A/Contents/* | sort -rn | head -6; }

names() { # the folder names in the program itself
  find /Applications/CapCut.app -type f \( -name "*.dylib" -o -perm +111 \) -size +200k 2>/dev/null | head -400 | while IFS= read -r f; do strings -a - "$f" 2>/dev/null | grep -E "CapCut/|User Data/|com\.lveditor|draft_content\.json|draft_info\.json|Movies/|clear.{0,6}cache|cache.{0,12}days" | grep -v -E "ic_builder|\.cpp|\.h$|^_+Z|Contents/" | awk 'length($0)<140' | sort -u | sed "s|^|$(basename "$f"): |"; done | sort -t: -k2 -u | head -220; }

start() { # what is there after opening it
  touch "$W/mark"; sleep 1; open /Applications/CapCut.app; sleep 25; screencapture -x shots/1.png; sleep 35; screencapture -x shots/2.png
  pgrep -fl CapCut | cut -c1-160 | head -5
  echo "--- new folders"; find ~/Movies ~/Library ~/Documents ~/Downloads /Users/Shared -newer "$W/mark" -maxdepth 7 2>/dev/null | grep -i "capcut\|lemon\|lveditor\|bytedance\|22MMUN2RN5" | head -120
  for d in ~/Movies/CapCut ~/Library/Containers/com.lemon.lvoverseas ~/Library/Group\ Containers/22MMUN2RN5.lv ~/Library/Caches/*apcut* ~/Library/Caches/*apCut* ~/Library/Caches/*lemon* ~/Library/Application\ Support/*apCut* ~/Library/Preferences/com.lemon* ~/Library/Preferences/com.capcut*; do [ -e "$d" ] && echo "$(du -sh "$d" 2>/dev/null | cut -f1)  $d"; done
  echo "--- User Data"; find ~/Movies/CapCut -maxdepth 4 2>/dev/null | head -80; du -hd 3 ~/Movies/CapCut 2>/dev/null | sort -rh | head -25
  osascript -e 'quit app "CapCut"'; sleep 4; pkill CapCut; true; }

echo "# Lab results, CapCut, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
step() { echo "== $1 $(date +%T)"; { echo; echo "## $*"; echo; "$@" 2>&1; } | tee -a "$OUT"; cd "$SRC"; }
step app; step start; step names
