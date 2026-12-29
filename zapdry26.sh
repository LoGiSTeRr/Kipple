#!/bin/bash
# Homebrew's --zap for kippleclean.app: does a dry run name the folders that would go, what does the list look like, which apps on it keep the person's own work there,
# and what does Finder offer to bring them back. GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"; swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error
export HOMEBREW_NO_ENV_HINTS=1 HOMEBREW_NO_INSTALL_CLEANUP=1
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; sips -Z 1100 "$SHOTS/$1.png" >/dev/null 2>&1; }
say() { echo; echo "### $1"; }
trash() { echo "Trash:"; ls -A ~/.Trash 2>&1 | grep -v DS_Store | sed 's/^/    /' | head -30; }
main() { brew update >/dev/null 2>&1; brew --version | head -1; sw_vers | paste -sd' ' -
  say "zoom: the list, before anything"; limit 300 brew install --cask zoom 2>&1 | tail -1; brew cat --cask zoom | sed -n '/zap/,$p' | head -45
  M="$HOME/Documents/Zoom/2026-12-28 10.00.00 Team meeting"; mkdir -p "$M"; mkfile 300m "$M/video1.mp4"; echo hello > "$M/chat.txt"; open -a zoom.us; sleep 20; pkill -9 -f zoom.us; sleep 2
  say "zoom: dry run with --zap"; limit 60 brew uninstall --zap --dry-run --cask zoom 2>&1 | cut -c1-200; ls "$M"
  say "zoom: dry run without"; limit 60 brew uninstall --dry-run --cask zoom 2>&1 | cut -c1-200
  say "zoom: plain uninstall"; A=$(df -k / | awk 'NR==2{print $4}'); limit 100 brew uninstall --cask zoom 2>&1 | cut -c1-200; ls "$M"; trash; echo "left:"; find ~/Library /Library -maxdepth 3 -iname '*zoom*' 2>/dev/null | sed "s|$HOME|~|;s/^/    /"
  say "zoom: zap after the app is already gone"; limit 100 brew uninstall --zap --force --cask zoom 2>&1 | cut -c1-200; ls "$M" 2>&1; trash
  say "Finder: Put Back"; open ~/.Trash; sleep 5; osascript -e 'tell application "Finder" to activate' -e 'tell application "Finder" to select (first item of trash whose name starts with "Zoom")' 2>&1; sleep 2; shot zap-1; "$UI" menus Finder | grep -i -E "put back|trash" | head; "$UI" menu Finder "^Put Back$"; sleep 5; shot zap-2; ls "$M" 2>&1; trash
  say "the same with the app installed"; rm -rf ~/.Trash/* ; limit 300 brew install --cask zoom 2>&1 | tail -1; mkdir -p "$M"; echo hello > "$M/chat.txt"; limit 100 brew uninstall --zap --cask zoom 2>&1 | cut -c1-200; ls "$M" 2>&1; trash
  for c in openttd scummvm-app actual mixxx shutter-encoder bruno; do say "$c"; rm -rf ~/.Trash/*; limit 300 brew install --cask $c 2>&1 | tail -1; a=$(ls -t /Applications | grep '\.app$' | head -1); echo "app: $a"; for d in Documents Music Movies Desktop Pictures; do find ~/$d -maxdepth 2 2>/dev/null; done | sort > "$WORK/b"
    sudo xattr -dr com.apple.quarantine "/Applications/$a"; open -a "/Applications/$a"; sleep 25; shot "app-$c"; pkill -9 -f "/Applications/$a/"; sleep 2; echo "made by the app itself:"; for d in Documents Music Movies Desktop Pictures; do find ~/$d -maxdepth 2 2>/dev/null; done | sort | comm -13 "$WORK/b" - | sed "s|$HOME|~|;s/^/    /" | head -12
    case $c in openttd) d=~/Documents/OpenTTD/save;; scummvm-app) d=~/Documents/"ScummVM Savegames";; actual) d=~/Documents/Actual;; mixxx) d=~/Music/Mixxx/Recordings;; shutter-encoder) d=~/Documents/"Shutter Encoder";; bruno) d=~/Documents/bruno;; esac
    mkdir -p "$d"; echo mine > "$d/mine.txt"; limit 60 brew uninstall --zap --dry-run --cask $c 2>&1 | grep -E "Documents|Music|Movies|Pictures|Desktop" | cut -c1-160; limit 100 brew uninstall --zap --cask $c 2>&1 | grep -v "Library" | cut -c1-170 | tail -14; [ -e "$d/mine.txt" ] && echo "STILL THERE: ${d/#$HOME/~}/mine.txt" || echo "GONE: ${d/#$HOME/~}/mine.txt"; trash; done; }
echo "# Lab results, Homebrew --zap, macOS $(sw_vers -productVersion), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"; main 2>&1 | tee -a "$OUT"
