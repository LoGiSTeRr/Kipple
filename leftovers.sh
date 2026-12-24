#!/bin/bash
# What popular Mac apps leave behind when you put them in the Trash, and which tools find it afterwards.
# Deletes apps, so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1; OUT="$PWD/lab.md"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; REPO="$PWD"; mkdir -p "$WORK" "$SHOTS" "$WORK/left"
export WORK OUT SHOTS REPO HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
APPS="slack discord spotify zoom whatsapp telegram notion vlc steam figma signal dropbox visual-studio-code"

places() { # everything two levels down in the places apps write to; one path per line
  { find "$HOME/Library" -mindepth 1 -maxdepth 2 ! -path "$HOME/Library/Caches/com.apple*" 2>/dev/null
    find "$HOME/Library/Application Support" "$HOME/Library/Preferences/ByHost" "$HOME/Library/HTTPStorages" "$HOME/Library/WebKit" "$HOME/Library/Saved Application State" -mindepth 1 -maxdepth 2 2>/dev/null
    find "$HOME" -mindepth 1 -maxdepth 1 -name '.*' 2>/dev/null
    find "$HOME/Documents" "$HOME/Desktop" "$HOME/Downloads" "$HOME/Movies" "$HOME/Music" "$HOME/Pictures" "$HOME/Applications" /Users/Shared -mindepth 1 -maxdepth 2 2>/dev/null
    sudo find /Library -mindepth 1 -maxdepth 2 2>/dev/null; sudo find /private/var/db/receipts -maxdepth 1 2>/dev/null; } | sort -u; }
kb() { sudo du -sk "$1" 2>/dev/null | cut -f1; }

one() { # $1 cask
  local c="$1" app; echo; echo "### $c"
  brew list --cask "$c" >/dev/null 2>&1 && { echo "(already on this Mac, skipped)"; return; }
  brew info --cask --json=v2 "$c" > "$WORK/$c.json" 2>/dev/null; places > "$WORK/before"; ls /Applications > "$WORK/apps0"
  perl -e 'alarm 240; exec @ARGV' brew install --cask "$c" > "$WORK/$c.log" 2>&1 || { echo "(did not install: $(tail -1 "$WORK/$c.log"))"; return; }
  app=$(comm -13 "$WORK/apps0" <(ls /Applications) | grep '\.app$' | head -1); [ -z "$app" ] && { echo "(no app found)"; return; }
  echo "- $app $(defaults read "/Applications/$app/Contents/Info" CFBundleShortVersionString 2>/dev/null), $(defaults read "/Applications/$app/Contents/Info" CFBundleIdentifier 2>/dev/null), app $(kb "/Applications/$app") KB, sandboxed: $(codesign -d --entitlements - --xml "/Applications/$app" 2>/dev/null | grep -c 'com.apple.security.app-sandbox</key><true/>')"
  xattr -dr com.apple.quarantine "/Applications/$app" 2>/dev/null; sudo xattr -dr com.apple.quarantine "/Applications/$app" 2>/dev/null
  open -a "/Applications/$app"; sleep 40; screencapture -x "$WORK/s.png"; cp "$WORK/s.png" "$SHOTS/run-$c.png"; sips -Z 700 "$SHOTS/run-$c.png" >/dev/null 2>&1
  local n="${app%.app}"; perl -e 'alarm 15; exec @ARGV' osascript -e "quit app \"$n\"" >/dev/null 2>&1; sleep 4; pkill -f "/Applications/$app/" ; sleep 3; pkill -9 -f "/Applications/$app/"; pkill -f "$HOME/Library/Application Support/$n"; sleep 2
  # The way people do it: Finder, Move to Trash, empty it
  perl -e 'alarm 40; exec @ARGV' osascript -e "tell application \"Finder\" to delete (POSIX file \"/Applications/$app\" as alias)" >/dev/null 2>&1 || echo "(Finder didn't move it: moved by hand)"
  [ -e "/Applications/$app" ] && sudo mv "/Applications/$app" "$HOME/.Trash/"; sudo rm -rf "$HOME/.Trash/"*; sleep 15
  places > "$WORK/after"; comm -13 "$WORK/before" "$WORK/after" > "$WORK/new"
  # only the top of each new branch, without macOS's own housekeeping
  awk '{for(p in seen) if(index($0, p "/")==1) next; seen[$0]=1; print}' "$WORK/new" | grep -v -i -E "/homebrew|/\.Trash|Caskroom|/Library/(Biome|DuetExpertCenter|Metadata|Trial|IntelligencePlatform|Suggestions|DataDeliveryServices|Assistant|Logs/DiagnosticReports|Application Support/(com\.apple|Knowledge|CrashReporter))|Caches/(GeoServices|com\.apple)|/lab" > "$WORK/left/$c.txt"
  local total=0 k; while IFS= read -r p; do k=$(kb "$p"); total=$((total + ${k:-0})); printf '  %8s KB  %s\n' "${k:-?}" "${p/#$HOME/~}"; done < "$WORK/left/$c.txt"
  echo "- left behind: $(wc -l < "$WORK/left/$c.txt" | tr -d ' ') places, $((total/1024)) MB"
  python3 - "$WORK/$c.json" "$WORK/left/$c.txt" "$n" <<'P'
import json, sys, fnmatch, os, re
d = json.load(open(sys.argv[1]))["casks"][0]; left = [l.rstrip("\n") for l in open(sys.argv[2])]; name = sys.argv[3].lower().split()[0]
pats = []
for a in d["artifacts"]:
    for key in ("zap", "uninstall"):
        for y in a.get(key) or []:
            if isinstance(y, dict):
                for k in ("trash", "delete", "rmdir"):
                    v = y.get(k) or []; pats += v if isinstance(v, list) else [v]
pats = [os.path.expanduser(p) for p in pats]
hit = lambda f: any(fnmatch.fnmatch(f, p) or p.startswith(f + "/") or f.startswith(p.rstrip("*") if p.endswith("*") else p + "/") for p in pats)
miss = [f for f in left if not hit(f)]
print(f"- Homebrew's own list has {len(pats)} paths and covers {len(left)-len(miss)} of {len(left)}; not on it:", [m.replace(os.environ["HOME"], "~") for m in miss])
no = [f for f in left if name not in os.path.basename(f).lower()]
print(f"- a search for \"{name}\" would find {len(left)-len(no)} of {len(left)} by name; not:", [m.replace(os.environ["HOME"], "~") for m in no])
P
}

apps() { for c in $APPS; do one "$c"; done; }

later() { # what macOS cleaned up by itself some minutes later, and what still wants to start
  echo; echo "Still there at the end, per app:"; for f in "$WORK"/left/*.txt; do n=0; g=0; while IFS= read -r p; do if sudo test -e "$p"; then n=$((n+1)); else g=$((g+1)); echo "  gone by itself: ${p/#$HOME/~}"; fi; done < "$f"; echo "- $(basename "$f" .txt): $n still there, $g gone"; done
  echo; echo "Agents and daemons that stayed:"; ls -la "$HOME/Library/LaunchAgents" /Library/LaunchAgents /Library/LaunchDaemons /Library/PrivilegedHelperTools 2>&1 | grep -v -i "^total" | tail -40
  echo; echo "Login items macOS still lists (sfltool dumpbtm):"; sudo sfltool dumpbtm 2>/dev/null | grep -E "^ *(Name|Identifier|URL|Disposition):" | grep -i -E -A2 "slack|discord|spotify|zoom|whatsapp|telegram|notion|steam|figma|signal|dropbox|microsoft" | head -60
  # Finder's view of the Containers folder after the apps are gone
  osascript -e 'tell application "Finder"' -e 'activate' -e 'set w to make new Finder window to (POSIX file (POSIX path of (path to library folder from user domain) & "Containers") as alias)' -e 'set bounds of w to {60, 60, 960, 700}' -e 'set current view of w to list view' -e 'end tell' >/dev/null 2>&1; sleep 4; screencapture -x "$SHOTS/finder-containers.png"
  osascript -e 'tell application "Finder"' -e 'set w to front window' -e 'set target of w to (POSIX file (POSIX path of (path to library folder from user domain) & "Application Support") as alias)' -e 'end tell' >/dev/null 2>&1; sleep 4; screencapture -x "$SHOTS/finder-support.png"
}

tools() { # which tools find the leftovers now: as they are, then after making them look six months old
  perl -e 'alarm 200; exec @ARGV' brew install --cask pearcleaner >/dev/null 2>&1; P="/Applications/Pearcleaner.app/Contents/MacOS/Pearcleaner"; [ -x "$P" ] && defaults read /Applications/Pearcleaner.app/Contents/Info CFBundleShortVersionString; xattr -dr com.apple.quarantine /Applications/Pearcleaner.app 2>/dev/null
  perl -e 'alarm 200; exec @ARGV' brew install mole >/dev/null 2>&1; mo --version 2>&1 | head -3
  cat "$WORK"/left/*.txt | sort -u > "$WORK/all-left"; echo "$(wc -l < "$WORK/all-left") places left by our apps"
  mkdir -p "$WORK/kt/Sources/kt"; git clone -q --depth 1 -b main https://github.com/LoGiSTeRr/Kipple.git "$WORK/kapp"
  printf '// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(name: "kt", platforms: [.macOS(.v14)], dependencies: [.package(path: "%s/kapp/KippleCore")],\n targets: [.executableTarget(name: "kt", dependencies: [.product(name: "KippleCore", package: "KippleCore")])])\n' "$WORK" > "$WORK/kt/Package.swift"
  cat > "$WORK/kt/Sources/kt/main.swift" <<'S'
import Foundation
import KippleCore
let c = try CulpritCatalog.loadDefault().catalog
let r = try await DiskScanner(catalog: c, environment: ScanEnvironment(fullDiskAccess: true, measureContext: false)).scan()
for x in r.results where x.culprit.id == "leftovers" { print("status \(x.status), \(x.items.count) items"); for i in x.items { print(i.url?.path ?? i.id, i.bytes) } }
S
  (cd "$WORK/kt" && swift build -c release 2>&1 | grep -E "error|Compiling|Build" | tail -5)
  for age in fresh old; do
    echo; echo "#### $age"
    [ $age = old ] && while IFS= read -r p; do sudo find "$p" -exec touch -h -t 202606010000 {} + 2>/dev/null; done < "$WORK/all-left"
    if [ -x "$P" ]; then perl -e 'alarm 150; exec @ARGV' "$P" list-orphaned > "$WORK/pear-$age" 2>&1; echo "Pearcleaner list-orphaned: $(wc -l < "$WORK/pear-$age") lines"; judge "$WORK/pear-$age" Pearcleaner; fi
    perl -e 'alarm 240; exec @ARGV' mo clean --dry-run --debug > "$WORK/mole-$age" 2>&1; echo "Mole dry run: $(wc -l < "$WORK/mole-$age") lines"; grep -n -i -A12 "orphan\|uninstalled\|leftover" "$WORK/mole-$age" | head -60; judge "$WORK/mole-$age" Mole
    (cd "$WORK/kt" && perl -e 'alarm 240; exec @ARGV' .build/release/kt) > "$WORK/kipple-$age" 2>&1; head -40 "$WORK/kipple-$age"; judge "$WORK/kipple-$age" Kipple
  done
  cp "$WORK"/pear-* "$WORK"/mole-* "$WORK"/kipple-* "$REPO/" 2>/dev/null
}
judge() { python3 - "$1" "$2" "$WORK/all-left" <<'P'
import sys, re, os
t = open(sys.argv[1], errors="replace").read(); home = os.environ["HOME"]; t = re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", t).replace("~/", home + "/")
left = [l.rstrip("\n") for l in open(sys.argv[3])]
found = [p for p in left if p in t]
paths = set(re.findall(r"(?:%s|/Library|/private|/Users/Shared)/[^\n\t,]*" % re.escape(home), t))
other = sorted(p for p in paths if not any(p.startswith(l) or l.startswith(p.rstrip("/") + "/") for l in left))
print(f"-> {sys.argv[2]}: names {len(found)} of {len(left)} places our deleted apps left; {len(other)} other paths, for example:"); [print("     ", p[:150]) for p in other[:25]]
P
}

if [ "$1" = part ]; then "$2"; exit $?; fi

echo "# Lab results, what deleted apps leave behind, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d)" > "$OUT"
for e in apps:2000 later:120 tools:1100; do
  n=${e%%:*}; t=${e##*:}; echo "== $n"
  { echo; echo "## $n"; echo; perl -e 'alarm shift; exec @ARGV' "$t" bash "$REPO/leftovers.sh" part "$n" 2>&1 || echo "(stopped or failed: $?)"; } | tee -a "$OUT"
  cd "$REPO"
done
