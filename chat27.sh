#!/bin/bash
# Two things for the guides on kippleclean.app, on macOS 27: where Slack, Teams, Discord and Spotify keep their caches and what happens
# when those go, and every Terminal command our guides print. Deletes things: GitHub's throwaway Macs only.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"; UI="$WORK/ui"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; sw_vers; for c in slack discord spotify microsoft-teams; do (brew fetch --cask $c >/dev/null 2>&1) & done; wait; for c in slack discord spotify microsoft-teams; do limit 240 brew install --cask $c 2>&1 | tail -1; done; ls /Applications | grep -i -E "slack|discord|spotify|teams"; for a in Slack Discord Spotify "Microsoft Teams"; do sudo xattr -dr com.apple.quarantine "/Applications/$a.app"; done; }
where() { # every folder in the Library with the app's name or identifier, with sizes; then the biggest folders inside
  local re="$1"; find ~/Library -maxdepth 3 \( -iname "*$re*" \) 2>/dev/null | grep -v "/Biome" | awk '{for(p in s) if(index($0,p"/")==1) next; s[$0]=1; print}' | while IFS= read -r p; do du -sk "$p" 2>/dev/null; done | sort -rn | awk '{printf "%8.1f MB ", $1*1024/1e6; $1=""; print}' | sed "s|$HOME|~|" | head -14; }
inside() { du -k -d "${2:-3}" "$1" 2>/dev/null | sort -rn | head -14 | awk '{printf "%8.1f MB ", $1*1024/1e6; $1=""; print}' | sed "s|$HOME|~|"; }
caches() {
  for a in Slack Discord Spotify "Microsoft Teams"; do open -a "$a"; done; sleep 75; shot apps-first
  echo "### Slack"; where slack; for d in ~/Library/Containers/com.tinyspeck.slackmacgap/Data/Library/Application\ Support/Slack ~/Library/Application\ Support/Slack; do [ -d "$d" ] && inside "$d" 2; done
  echo "### Discord"; where discord; inside ~/Library/Application\ Support/discord 2
  echo "### Spotify"; where spotify; inside ~/Library/Application\ Support/Spotify 2; inside ~/Library/Caches/com.spotify.client 2
  echo "### Teams"; where teams; for d in ~/Library/Containers/com.microsoft.teams2 ~/Library/Group\ Containers/UBF8T346G9.com.microsoft.teams; do [ -d "$d" ] && inside "$d" 6; done
  echo "### menus that mention a cache"; for a in Slack Discord Spotify "Microsoft Teams"; do echo "$a:"; limit 20 "$UI" menus "$a" | grep -i -E "cache|troubleshoot|reset|clear|storage" | head -12; done
  for a in Slack Discord Spotify "Microsoft Teams"; do limit 10 osascript -e "quit app \"$a\"" >/dev/null 2>&1; done; sleep 5; pkill -f "/Applications/(Slack|Discord|Spotify|Microsoft Teams).app"; sleep 2
  echo "### after deleting only the cache folders inside, do they start again and what comes back"
  local C; for d in ~/Library/Application\ Support/Slack ~/Library/Containers/com.tinyspeck.slackmacgap/Data/Library/Application\ Support/Slack ~/Library/Application\ Support/discord; do for c in Cache "Code Cache" GPUCache "Service Worker/CacheStorage"; do [ -d "$d/$c" ] && { echo "trash $d/$c" | sed "s|$HOME|~|"; /usr/bin/trash "$d/$c" 2>&1 || rm -rf "$d/$c"; }; done; done
  /usr/bin/trash ~/Library/Caches/com.spotify.client ~/Library/Application\ Support/Spotify/PersistentCache 2>&1; for d in ~/Library/Containers/com.microsoft.teams2 ~/Library/Group\ Containers/UBF8T346G9.com.microsoft.teams; do /usr/bin/trash "$d" 2>&1 | head -2; ls -d "$d" 2>&1 | sed "s|$HOME|~|"; done
  for a in Slack Discord Spotify "Microsoft Teams"; do open -a "$a"; done; sleep 40; shot apps-again; ps -axo comm | grep -E "/Applications/(Slack|Discord|Spotify|Microsoft Teams).app/Contents/MacOS/" | sort -u | head; for w in slack discord spotify teams; do echo "$w:"; where $w | head -4; done
}
r() { # $1 seconds, $2 the command as the guide prints it
  local f; f=$(mktemp); ( perl -e 'alarm shift; exec @ARGV' "$1" bash -c "$2" > "$f" 2>&1; local s=$?; { printf '\n$ %s\n' "$2"; head -${3:-14} "$f" | cut -c1-200; echo "[exit $s, $(wc -l < "$f" | tr -d ' ') lines]"; } > "$f.out"; cat "$f.out" >> "$WORK/cmds" ) & }
commands() {
  : > "$WORK/cmds"; mkdir -p ~/Projects/demo && (cd ~/Projects/demo && git init -q && echo '{"name":"demo","version":"1.0.0","dependencies":{"is-odd":"3.0.1"}}' > package.json && printf 'node_modules\n' > .gitignore && npm install --silent && git add . && git -c user.name=a -c user.email=a@b.c commit -qm x); mkdir -p ~/.cache/demo ~/.m2/repository
  r 60 'du -hd 1 ~/.cache | sort -rh'; r 60 'for app in /Applications/*.app; do codesign -dv "$app" 2>&1 | grep -q "=UBF8T346G9" && echo "$app"; done'; r 40 'xcodebuild -help | grep -A3 -i devicesupport'; r 60 'cd "$(getconf DARWIN_USER_TEMP_DIR)/.." && du -hd 2 . | sort -rh | head -15'
  r 90 'du -sh ~/.npm ~/Library/pnpm/store ~/Library/Caches/Yarn ~/.yarn/berry ~/.bun/install/cache ~/Library/Caches/deno ~/Library/Caches/pip ~/.cache/uv ~/Library/Caches/pypoetry ~/Library/Caches/Homebrew ~/Library/Caches/CocoaPods ~/.gradle ~/.m2/repository ~/.pub-cache ~/.cargo/registry ~/.cargo/git ~/go/pkg/mod ~/Library/Caches/go-build ~/.nuget/packages ~/Library/Caches/ms-playwright ~/Library/Caches/Cypress ~/.cache/puppeteer 2>/dev/null | sort -rh'
  r 30 'find ~/.m2/repository -name maven-metadata-local.xml'; r 60 'find ~/Projects -type d \( -name node_modules -o -name .venv -o -name target \) -prune -exec du -sh {} + | sort -rh'; r 30 'tmutil listlocalsnapshots /'; r 30 'tmutil deletelocalsnapshots 2026-12-24-101530'; r 60 'tmutil deletelocalsnapshots /'
  r 60 'find ~/Library /Library -maxdepth 2 -iname "*slack*" 2>/dev/null'; r 60 'xcrun simctl runtime list -v' 30; r 60 'xcrun simctl list devices' 20; r 60 'xcrun simctl runtime delete --notUsedSinceDays 90 --dry-run'; r 60 'xcrun simctl list devices unavailable'; r 90 'du -shx /System/Library/AssetsV2/*SimulatorRuntime'; r 60 'xcrun simctl --set previews list devices | head -5; xcrun simctl --set testing list devices | head -5'
  r 90 'du -hd 1 ~/Library 2>/dev/null | sort -rh | head -20' 22; r 90 'du -sh ~/Library/Developer/Xcode ~/Library/Developer/CoreSimulator ~/Library/Android/sdk ~/.android/avd ~/Library/Caches ~/.cache ~/Library/Containers/com.docker.docker ~/.ollama ~/.lmstudio ~/Library/Application\ Support/Claude ~/.npm ~/Library/pnpm ~/.gradle ~/.m2 ~/.cargo ~/go ~/.nvm ~/.pyenv ~/.rbenv /opt/homebrew 2>/dev/null | sort -rh'
  r 90 'du -shx /System/Library/AssetsV2/* 2>/dev/null | sort -h | tail' 12; r 30 "mdfind \"kMDItemCFBundleIdentifier == 'com.spotify.client'\""; r 30 'codesign -dv /Applications/Spotify.app'; r 30 'cd ~/Projects/demo && git status --short --ignored; git stash list; git log --branches --not --remotes --oneline'; r 60 'find ~/Projects -name node_modules -type d -prune -exec du -sh {} +'; r 60 'cd ~/Projects/demo && trash node_modules && ls ~/.Trash && npm ci'
  r 30 'pmset -g'; r 30 'ls -lO /private/var/vm /System/Volumes/VM; sysctl vm.swapusage; sysctl hw.memsize'; r 60 'brew cleanup -n | tail -3; brew --cache; du -sh "$(brew --cache)"'; r 90 'find ~ -type f -size +1G 2>/dev/null | head'; r 60 'mdfind "kMDItemFSSize > 1000000000" | head -20'; r 30 'ls ~/Library/Application\ Support/com.apple.wallpaper/aerials 2>&1; ls /Library/Application\ Support/com.apple.idleassetsd 2>&1'; r 30 'sudo xcode-select -p; xcode-select -p'; r 30 'diskutil apfs list | grep -E "Role|Capacity Consumed|Name"' 40
  r 60 'defaults read com.apple.screencapture; which trash; man -w trash; ls /Library/Application\ Support/GarageBand /Library/Application\ Support/Logic /Library/Audio/Apple\ Loops 2>&1'; r 60 'cp -Rv ~/Projects/demo/package.json /tmp/ ; cd /tmp && ls -lhrS | tail -3; echo y | rm -i /tmp/package.json'
  wait; cat "$WORK/cmds"
}
mole() { limit 200 brew install mole 2>&1 | tail -1; limit 20 mo --version 2>&1 | head -3; limit 240 mo clean --dry-run 2>&1 | sed 's/\x1b\[[0-9;]*[A-Za-z]//g' | tail -60; }

echo "# Lab results, app caches and guide commands, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in prepare commands caches mole; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
for f in "$SHOTS"/*.png; do sips -Z 1300 "$f" >/dev/null 2>&1; done
