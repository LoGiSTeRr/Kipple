#!/bin/bash
# For the guide on old iOS simulators: does `xcrun simctl runtime delete <ID> --dry-run` really only say what it would delete?
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
{ echo "# Lab results, simctl runtime delete --dry-run, macOS $(sw_vers -productVersion), $(xcodebuild -version | tr '\n' ' '), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}"; echo
echo "## help"; xcrun simctl runtime delete 2>&1 | head -30; xcrun simctl help runtime 2>&1 | grep -i -A3 "dry" | head -20
echo "## before"; xcrun simctl runtime list 2>&1 | head -30; ID=$(xcrun simctl runtime list 2>/dev/null | grep -oE '[0-9A-F]{8}-[0-9A-F-]{27}' | tail -1); N=$(xcrun simctl runtime list | grep -cE '[0-9A-F]{8}-[0-9A-F-]{27}'); echo "ID $ID of $N"
echo "## dry run with the ID"; xcrun simctl runtime delete "$ID" --dry-run 2>&1; echo "exit $?"
sleep 60; echo "## a minute later"; xcrun simctl runtime list 2>&1 | grep -E "$ID|Deleting"; echo "now $(xcrun simctl runtime list | grep -cE '[0-9A-F]{8}-[0-9A-F-]{27}') of $N"
echo "## the same without it"; df -k /System/Volumes/Data | tail -1; xcrun simctl runtime delete "$ID" 2>&1; echo "exit $?"; for i in 1 2 3 4 5 6 7 8; do sleep 15; xcrun simctl runtime list | grep "$ID" || { echo "gone after $((i*15)) s"; break; }; done; df -k /System/Volumes/Data | tail -1; } 2>&1 | tee lab.md
