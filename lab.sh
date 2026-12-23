#!/bin/bash
# Measures things for the guides on kippleclean.app. It deletes caches, simulators and snapshots to see what happens,
# so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }

# Each experiment is a function; its output goes to lab.md under a heading. One failing never stops the rest.
OUT="$PWD/lab.md"; WORK="$HOME/lab"; mkdir -p "$WORK"
export WORK OUT
size() { local k; k=$(sudo du -sk "$1" 2>/dev/null | cut -f1); [ -n "$k" ] && awk -v k="$k" 'BEGIN{b=k*1024; if(b>=1e9)printf "%.2f GB",b/1e9; else printf "%.1f MB",b/1e6}' || printf "not there"; }
free_mb() { df -k /System/Volumes/Data | awk 'NR==2{printf "%d", $4*1024/1e6}'; }
run() { echo; echo "\$ $*"; "$@" 2>&1 | head -${LINES_MAX:-40}; }
sh_() { echo; echo "\$ $1"; bash -c "$1" 2>&1 | head -${LINES_MAX:-40}; }
secs() { local s=$(date +%s); "$@" >/tmp/secs.log 2>&1; local r=$?; echo "$(( $(date +%s) - s )) s (exit $r)"; }
export -f size free_mb run sh_ secs

system_() {
  run sw_vers; run uname -m; run df -h /System/Volumes/Data; run diskutil apfs list
  sh_ "xcode-select -p; xcodebuild -version; ls -d /Applications/Xcode*"
  sh_ "sysctl vm.swapusage; pmset -g | grep -i hibernate"
}

folders() {
  for p in "$HOME/Library/Caches" "$HOME/Library/Logs" "$HOME/Library/Developer" "$HOME/Library/Application Support" "$HOME/Library/Containers" "$HOME/Library/Group Containers" \
    /Library/Developer /Library/Caches /Library/Logs /private/var/folders /private/var/vm /private/var/log /private/var/db /private/tmp /System/Volumes/VM /System/Volumes/Preboot /System/Volumes/Update \
    /System/Library/AssetsV2 /System/Volumes/Data/.Spotlight-V100 /System/Volumes/Data/.fseventsd /System/Volumes/Data/.DocumentRevisions-V100 "/Library/Application Support/com.apple.idleassetsd" \
    /opt/homebrew /usr/local "$HOME/.npm" "$HOME/.cache" "$HOME/.cargo" "$HOME/.gradle" "$HOME/go" "$HOME/Library/Android/sdk"; do echo "- \`$p\`: $(size "$p")"; done
  sh_ "getconf DARWIN_USER_TEMP_DIR; getconf DARWIN_USER_CACHE_DIR; getconf DARWIN_USER_DIR"
  sh_ "sudo du -sk /private/var/folders/*/*/* 2>/dev/null | sort -rn | head -12"
  sh_ "sudo du -sk /System/Library/AssetsV2/* 2>/dev/null | sort -rn | head -12"
  sh_ "du -sk ~/Library/Caches/* 2>/dev/null | sort -rn | head -15"
  sh_ "ls -la /System/Volumes/VM /private/var/vm"
}

snapshots() {
  run tmutil listlocalsnapshots /
  run tmutil localsnapshot
  run tmutil listlocalsnapshots /
  sh_ "tmutil listlocalsnapshotdates /"
  # Does deleting a file free space while a snapshot still holds it?
  echo; echo "Free before making a 3 GB file: $(free_mb) MB"
  dd if=/dev/urandom of="$WORK/big.bin" bs=1m count=3000 2>/dev/null; sync; sleep 5
  echo "Free with the 3 GB file on disk: $(free_mb) MB"
  tmutil localsnapshot; sleep 5
  rm "${WORK:?}/big.bin"; sync; sleep 20
  echo "Free after a snapshot, then deleting the file: $(free_mb) MB"
  sh_ "diskutil info / | grep -iE 'free|purge|used'"
  cat > /tmp/avail.js <<'JS'
ObjC.import("Foundation");
const u = $.NSURL.fileURLWithPath("/"), o = Ref();
u.getResourceValueForKeyError(o, "NSURLVolumeAvailableCapacityForImportantUsageKey", null); const a = o[0].js;
u.getResourceValueForKeyError(o, "NSURLVolumeAvailableCapacityKey", null);
"available for important usage (what Finder counts): " + Math.round(a / 1e6) + " MB, plain free: " + Math.round(o[0].js / 1e6) + " MB";
JS
  run osascript -l JavaScript /tmp/avail.js
  for d in $(tmutil listlocalsnapshotdates / | grep -E '^[0-9]'); do run tmutil deletelocalsnapshots "$d"; done
  sync; sleep 20
  echo "Free after deleting the snapshots: $(free_mb) MB"
  tmutil localsnapshot >/dev/null
  run tmutil thinlocalsnapshots / 20000000000 4
  run tmutil listlocalsnapshots /
}

clones() {
  # Finder's Duplicate and cp -c make APFS clones: two files, one copy of the data.
  dd if=/dev/urandom of="$WORK/a.bin" bs=1m count=2000 2>/dev/null; sync; sleep 3
  echo "Free with one 2 GB file: $(free_mb) MB"
  cp -c "$WORK/a.bin" "$WORK/clone.bin"; sync; sleep 3
  echo "Free after cp -c (a clone): $(free_mb) MB; du says the folder holds $(size "$WORK")"
  cp "$WORK/a.bin" "$WORK/plain.bin"; sync; sleep 3
  echo "Free after a plain cp: $(free_mb) MB"
  osascript -e "tell application \"Finder\" to duplicate (POSIX file \"$WORK/a.bin\" as alias)" 2>&1 | head -2; sync; sleep 3
  ls "$WORK"; echo "Free after Finder's Duplicate: $(free_mb) MB"
  rm "${WORK:?}/clone.bin"; sync; sleep 5; echo "Free after deleting the clone: $(free_mb) MB"
  rm -f "${WORK:?}"/*.bin; sync; sleep 5; echo "Free after deleting everything: $(free_mb) MB"
}

simulators() {
  LINES_MAX=60 run xcrun simctl runtime list
  sh_ "xcrun simctl list devices | grep -c '(Shutdown)'; xcrun simctl list devices unavailable | head -20"
  echo "- ~/Library/Developer/CoreSimulator: $(size "$HOME/Library/Developer/CoreSimulator")"
  echo "- /Library/Developer/CoreSimulator: $(size /Library/Developer/CoreSimulator)"
  sh_ "sudo du -sk /Library/Developer/CoreSimulator/* 2>/dev/null | sort -rn"
  local rt type id
  rt=$(xcrun simctl list runtimes | grep -E '^iOS' | tail -1 | grep -oE 'com\.apple\.[^ ]+')
  type=$(xcrun simctl list devicetypes | grep -E 'iPhone 1[5-7]' | tail -1 | grep -oE 'com\.apple\.[^)]+')
  id=$(xcrun simctl create Lab "$type" "$rt"); echo "Created $type on $rt: $id"
  local dir="$HOME/Library/Developer/CoreSimulator/Devices/$id"
  echo "- New simulator, never started: $(size "$dir")"
  echo "- First start: $(secs xcrun simctl bootstatus "$id" -b)"; sleep 60
  echo "- After its first start: $(size "$dir")"
  xcrun simctl shutdown "$id"; run xcrun simctl erase "$id"; echo "- After Erase All Content: $(size "$dir")"
  run xcrun simctl delete "$id"; ls -d "$dir" 2>&1 | head -1
  run xcrun simctl delete unavailable
  local before old; before=$(free_mb)
  old=$(xcrun simctl runtime list -j | python3 -c 'import json,sys
r=sorted((x for x in json.load(sys.stdin).values() if x.get("deletable")), key=lambda x: x.get("sizeBytes", 0))
if r: x=r[-1]; print(x["identifier"], x.get("version"), x.get("platformIdentifier"), round(x.get("sizeBytes", 0)/1e9, 2), "GB")')
  echo "Deleting the biggest runtime: $old. Free before: $before MB"
  [ -n "$old" ] && run xcrun simctl runtime delete "${old%% *}"
  for i in 5 30 60 120; do sleep $i; echo "Free, $i s later: $(free_mb) MB"; done
  sh_ "xcrun simctl runtime list | tail -15"
}

B() { xcodebuild -project Kipple.xcodeproj -scheme Kipple -configuration Debug -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build; }
export -f B
xcode() {
  cd "$WORK" && git clone -q --depth 1 https://github.com/LoGiSTeRr/Kipple.git app && cd app || return
  brew list xcodegen >/dev/null 2>&1 || brew install -q xcodegen >/dev/null 2>&1; xcodegen generate -q
  local DD="$HOME/Library/Developer/Xcode/DerivedData"; echo "DerivedData before: $(size "$DD")"
  echo "A small Mac app ($(find Kipple KippleCore/Sources -name '*.swift' | wc -l | tr -d ' ') Swift files, $(find Kipple KippleCore/Sources -name '*.swift' -print0 | xargs -0 cat | wc -l | tr -d ' ') lines, one package)"
  echo "- First build: $(secs B)"; echo "- DerivedData after: $(size "$DD")"
  sh_ "ls ~/Library/Developer/Xcode/DerivedData; du -sk ~/Library/Developer/Xcode/DerivedData/*/* | sort -rn | head"
  echo "- Build again, nothing changed: $(secs B)"
  rm -rf "$HOME/Library/Developer/Xcode/DerivedData"; echo "- DerivedData deleted. Build again: $(secs B)"; echo "- DerivedData after: $(size "$DD")"
  for p in Archives "iOS DeviceSupport" UserData/Previews DocumentationCache Products; do echo "- ~/Library/Developer/Xcode/$p: $(size "$HOME/Library/Developer/Xcode/$p")"; done
  echo "- ~/Library/Developer/XCTestDevices: $(size "$HOME/Library/Developer/XCTestDevices"); ~/Library/Caches/org.swift.swiftpm: $(size "$HOME/Library/Caches/org.swift.swiftpm"); ~/Library/Caches/com.apple.dt.Xcode: $(size "$HOME/Library/Caches/com.apple.dt.Xcode")"
  for x in /Applications/Xcode*.app; do [ -L "$x" ] || echo "- $x: $(size "$x")"; done | head -4
}

homebrew() {
  run brew --version; sh_ "brew --cache; brew --prefix; brew --cellar"
  echo "- Cache now: $(size "$(brew --cache)")"; echo "- Cellar: $(size "$(brew --cellar)")"
  echo "- brew install ffmpeg: $(secs brew install -q ffmpeg)"; echo "- Cache after: $(size "$(brew --cache)")"
  LINES_MAX=15 run brew cleanup -n; sh_ "brew cleanup --prune=all -n | tail -4"; sh_ "brew cleanup -s -n | tail -4"
  sh_ "brew cleanup | tail -4"; echo "- Cache after brew cleanup: $(size "$(brew --cache)")"
  sh_ "brew cleanup -s --prune=all | tail -4"; echo "- Cache after brew cleanup -s --prune=all: $(size "$(brew --cache)")"
  sh_ "brew autoremove -n | head"; sh_ "du -sk \$(brew --cellar)/* | sort -rn | head -8"
}

node_() {
  run node --version; run npm --version; sh_ "npm config get cache"; npm cache clean --force >/dev/null 2>&1; echo "- npm cache, emptied: $(size "$HOME/.npm")"
  cd "$WORK" || return; echo "- create-next-app (defaults): $(secs npx --yes create-next-app@latest web --yes)"
  cd "$WORK/web" || return
  sh_ "cat package.json"
  echo "- node_modules: $(size node_modules), $(find node_modules -type f | wc -l | tr -d ' ') files"
  echo "- npm cache after: $(size "$HOME/.npm")"; sh_ "du -sk ~/.npm/*"
  echo "- next build: $(secs npm run build)"; echo "- .next after a build: $(size .next)"; sh_ "du -sk .next/* | sort -rn | head -5"
  (npm run dev >/tmp/dev.log 2>&1 &); sleep 15; curl -s localhost:3000 >/dev/null; sleep 5; pkill -f next; echo "- .next after next dev: $(size .next)"
  rm -rf "$HOME/lab/web/node_modules"; echo "- npm ci with a warm cache: $(secs npm ci)"
  rm -rf "$HOME/lab/web/node_modules"; npm cache clean --force >/dev/null 2>&1; echo "- npm ci with an empty cache: $(secs npm ci)"
  run npm cache verify
  sh_ "cd ~/lab && find . -name node_modules -type d -prune -print0 | xargs -0 du -sk | sort -rn"
  npm i -g pnpm >/dev/null 2>&1; sh_ "pnpm --version; pnpm store path"
  rm -rf "$HOME/lab/web/node_modules" "$HOME/lab/web/package-lock.json"; echo "- pnpm install: $(secs pnpm install)"; echo "- pnpm store: $(size "$(pnpm store path)")"; run pnpm store prune
}

python_() {
  run python3 --version; sh_ "python3 -m pip cache dir; python3 -m pip cache info"
  python3 -m venv "$WORK/v" && . "$WORK/v/bin/activate" && pip install -q -U pip >/dev/null 2>&1
  echo "- pip install numpy pandas jupyterlab: $(secs pip install numpy pandas jupyterlab)"; echo "- the .venv: $(size "$WORK/v")"; run pip cache info
  echo "- pip install torch: $(secs pip install torch)"; echo "- the .venv with torch: $(size "$WORK/v")"; sh_ "pip cache dir; pip cache info | head -8; pip cache purge"
  deactivate; brew install -q uv >/dev/null 2>&1; run uv --version; run uv cache dir
  cd "$WORK" && uv venv u >/dev/null 2>&1; export VIRTUAL_ENV="$WORK/u"
  echo "- uv pip install (the same three): $(secs uv pip install numpy pandas jupyterlab)"; echo "- uv cache: $(size "$(uv cache dir)"), venv: $(size u)"; run uv cache prune; run uv cache clean
}

ai_models() {
  brew install -q ollama >/dev/null 2>&1; run ollama --version; (ollama serve >/tmp/ollama.log 2>&1 &); sleep 8
  run ollama pull smollm2:135m; run ollama list; echo "- ~/.ollama/models: $(size "$HOME/.ollama/models")"; sh_ "ls ~/.ollama/models; ls ~/.ollama/models/blobs | head -4"
  run ollama rm smollm2:135m; echo "- after ollama rm: $(size "$HOME/.ollama/models")"; pkill ollama
  python3 -m venv "$WORK/hf" && . "$WORK/hf/bin/activate" && pip install -q -U huggingface_hub >/dev/null 2>&1
  run hf version; sh_ "hf download sshleifer/tiny-gpt2 | tail -1"; run hf cache --help; run hf cache ls; sh_ "ls ~/.cache/huggingface ~/.cache/huggingface/hub"; deactivate
}

other_dev() {
  sh_ "go version; go env GOMODCACHE GOCACHE; du -sh \$(go env GOMODCACHE) \$(go env GOCACHE)"; sh_ "ls -ld \$(go env GOMODCACHE)/*/* 2>/dev/null | head -4"
  sh_ "cargo --version; ls ~/.cargo; du -sh ~/.cargo ~/.rustup"; sh_ "pod --version; ls ~/Library/Caches/CocoaPods"; sh_ "du -sh ~/.gradle/* ~/.m2 2>/dev/null"
  sh_ "du -sk ~/Library/Android/sdk/* | sort -rn | head -8"
}

finding() {
  run mdutil -s /; sh_ "time find ~ -type f -size +1G -not -path '*/.Trash/*' 2>/dev/null | head"
  sh_ "mdfind -onlyin ~ 'kMDItemFSSize > 1000000000' | head -5"
  sh_ "du -xhd 1 ~ 2>/dev/null | sort -rh | head -12"; sh_ "du -hd 1 ~/Library 2>/dev/null | sort -rh | head -12"
  sh_ "defaults read com.apple.screencapture 2>&1; mkdir -p ~/Pictures/Screenshots; defaults write com.apple.screencapture location ~/Pictures/Screenshots; killall SystemUIServer; sleep 2; defaults read com.apple.screencapture location"
  sh_ "defaults read com.apple.finder FXRemoveOldTrashItems 2>&1"
  sh_ "system_profiler SPStorageDataType | head -30"
}

echo "# Lab results, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d)" > "$OUT"
export -f system_ folders snapshots clones simulators xcode homebrew node_ python_ ai_models other_dev finding
for e in system_:120 folders:300 snapshots:420 clones:240 finding:300 xcode:900 simulators:900 homebrew:600 node_:720 python_:600 ai_models:300 other_dev:180; do
  n=${e%%:*}; t=${e##*:}; echo "== $n"
  { echo; echo "## $n"; echo; perl -e 'alarm shift; exec @ARGV' "$t" bash -c "$n" 2>&1 || echo "(stopped or failed: $?)"; } | tee -a "$OUT"
  cd "$HOME"
done
