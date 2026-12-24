#!/bin/bash
# For the guide about updating macOS on a full disk: what Apple's own tool says each update and installer weighs, how much room a download
# really takes, on which volume, and what comes back when it's deleted. GitHub's throwaway Macs only. Nothing gets installed.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
free() { diskutil info /System/Volumes/Data | awk -F'[()]' '/Container Free Space/{print $2}' | awk '{printf "%.2f GB free\n", $1/1e9}'; }
vols() { diskutil apfs list | awk -F'[()]' '/Role\)/{r=$4} /Capacity Consumed/{split($1,a,":"); printf "  %-10s %.2f GB\n", r, a[2]/1e9}'; }
places() { for p in /System/Volumes/Update /Library/Updates "/System/Volumes/Data/macOS Install Data" /private/var/folders/zz /System/Library/AssetsV2/com_apple_MobileAsset_MacSoftwareUpdate /System/Volumes/Preboot; do [ -e "$p" ] && sudo du -skx "$p" 2>/dev/null | awk '{printf "  %8.2f GB ", $1*1024/1e9; $1=""; print}'; done; ls -d /Applications/Install* 2>/dev/null | while IFS= read -r p; do du -sk "$p" | awk '{printf "  %8.2f GB ", $1*1024/1e9; $1=""; print}'; done; tmutil listlocalsnapshots / ; diskutil apfs listSnapshots /System/Volumes/Data 2>/dev/null | grep -E "Name|size" | head; }
{
echo "# Lab results, macOS updates, $(sw_vers -productName) $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date +%F) ${GITHUB_SHA::7}"
echo; echo "## what Apple offers"; limit 120 softwareupdate -l 2>&1 | head -60; echo; limit 120 softwareupdate --list-full-installers 2>&1 | awk '{print}' | head -40
echo; echo "## Software Update in System Settings"; swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; open "x-apple.systempreferences:com.apple.Software-Update-Settings.extension"; sleep 30; screencapture -x "$SHOTS/software-update.png"; limit 30 "$UI" texts "System Settings" 2>&1 | head -60
[ "$(basename "$0")" = "update27.sh" ] && [ "$ONLYLIST" != 1 ] && {
  echo; echo "## the full installer"; free; vols; V=$(softwareupdate --list-full-installers 2>/dev/null | awk -F'Version: ' '/Version: 2[67]/{split($2,a,","); print a[1]; exit}'); echo "newest: $V"
  s=$(date +%s); limit 1100 sudo softwareupdate --fetch-full-installer --full-installer-version "$V" 2>&1 | tr '\r' '\n' | tail -2; echo "took $(( $(date +%s) - s )) s"; free; vols; places
  echo "### moved to the Trash and emptied"; I=$(ls -d /Applications/Install* | head -1); [ -n "$I" ] && sudo rm -rf "$I"; sleep 20; free; vols; places
  echo; echo "## the normal update, downloaded only"; L=$(softwareupdate -l 2>/dev/null | awk -F'Label: ' '/Label: macOS/{print $2; exit}'); echo "label: $L"; s=$(date +%s); limit 900 sudo softwareupdate -d "$L" 2>&1 | tr '\r' '\n' | tail -4; echo "took $(( $(date +%s) - s )) s"; free; vols; places; sudo log show --last 20m --predicate 'process == "softwareupdated"' 2>/dev/null | grep -i -E "space|bytes" | cut -c1-260 | sort -u | head -30
  echo "### after a minute"; sleep 60; free; places; open "x-apple.systempreferences:com.apple.Software-Update-Settings.extension"; sleep 20; screencapture -x "$SHOTS/software-update-after.png"; limit 30 "$UI" texts "System Settings" 2>&1 | head -50
}
} > "$OUT" 2>&1
cat "$OUT"
