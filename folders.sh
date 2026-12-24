#!/bin/bash
# Measures folders for the guides on kippleclean.app: AssetsV2, /private/var/folders, hidden folders, the volumes in the container, node_modules.
# It deletes files, so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; mkdir -p "$WORK"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1 CI=1
top() { awk '$1>0' | sort -rn | head -"${1:-40}" | awk '{s=$1; $1=""; printf "%10.1f MB %s\n", s*1024/1e6, $0}'; }

assets() {
  csrutil status; ls -lOd /System/Library/AssetsV2; echo "all of it:"; sudo du -sk /System/Library/AssetsV2 | top
  sudo du -sk /System/Library/AssetsV2/* 2>/dev/null | top 70
  echo "other places:"; ls -ld /System/Library/Assets /Library/Apple/System/Library/AssetsV2 2>&1
  echo "can it be changed:"; touch /System/Library/AssetsV2/kipple-test 2>&1; sudo touch /System/Library/AssetsV2/kipple-test 2>&1; ls -la /System/Library/AssetsV2/kipple-test 2>&1
  echo "fonts:"; sudo find /System/Library/AssetsV2/com_apple_MobileAsset_Font* -maxdepth 1 -name "*.asset" 2>/dev/null | wc -l
  mount | head -12
}
vars() {
  local T C; T=$(getconf DARWIN_USER_TEMP_DIR); C=$(getconf DARWIN_USER_CACHE_DIR); echo "T $T"; echo "C $C"
  ls -la /private/var/folders; ls -la /private/var/folders/zz | head -8; echo "folders in zz: $(ls /private/var/folders/zz | wc -l)"
  sudo du -sk /private/var/folders /private/var/folders/* | top; echo "mine:"; du -sk "$(dirname "$T")"/* 2>/dev/null | top
  echo "biggest in C:"; du -sk "$C"/* 2>/dev/null | top 25; echo "biggest in T:"; du -sk "$T"/* 2>/dev/null | top 25; echo "biggest in 0:"; du -sk "$(dirname "$T")"/0/* 2>/dev/null | top 12; echo "X:"; ls -la "$(dirname "$T")/X" 2>&1 | head
  echo "--- man dirhelper"; man dirhelper 2>&1 | col -b | head -60; plutil -p /System/Library/LaunchDaemons/com.apple.bsd.dirhelper.plist; strings /usr/libexec/dirhelper | grep -iE "day|clean|tmp|temp|age|boot" | head -40
  echo "--- old test files"; mkdir -p "$T/kipple-old"; echo x > "$T/kipple-old/a.txt"; echo x > "$T/kipple-old.txt"; echo x > /private/tmp/kipple-old.txt; touch -t 202612100101 "$T/kipple-old/a.txt" "$T/kipple-old" "$T/kipple-old.txt" /private/tmp/kipple-old.txt
  sudo launchctl kickstart -kp system/com.apple.bsd.dirhelper; sleep 8; ls -lau "$T" | grep kipple; ls -l /private/tmp/kipple-old.txt
  for a in -clean -cleanTemporaryItems; do echo "dirhelper $a"; sudo /usr/libexec/dirhelper $a 2>&1 | head -3; sleep 4; ls "$T" | grep kipple; done
  ls /etc/periodic 2>&1; ls /System/Library/LaunchDaemons | grep -iE "tmp|clean|periodic"; plutil -p /System/Library/LaunchDaemons/com.apple.tmp_cleaner.plist 2>&1; head -60 /usr/libexec/tmp_cleaner 2>&1
}
hidden() {
  echo "hidden things in this home folder"; (cd ~ && for x in .[!.]*; do du -sk "$x" 2>/dev/null; done) | top 80; echo "also there, with their kind:"; (cd ~ && ls -ld .[!.]* | awk '{print $1, $5, $NF}')
  echo ".cache:"; du -sk ~/.cache/* 2>/dev/null | top 20
  echo "--- a brand-new account"; sudo sysadminctl -addUser fresh -password "Lab-$RANDOM-x" 2>&1 | tail -1; sudo createhomedir -c -u fresh 2>&1 | tail -1; sudo ls -la /Users/fresh /Users/fresh/Library 2>&1 | head -60
}
volumes() {
  diskutil apfs list; df -k | grep -E "Filesystem|disk"; echo; diskutil list
  for v in Preboot Recovery VM Update xarts iSCPreboot Hardware; do echo "== $v"; sudo du -sk /System/Volumes/$v 2>/dev/null | top; sudo du -sk /System/Volumes/$v/* 2>/dev/null | top 8; done
  sudo du -xk -d 4 /System/Volumes/Preboot 2>/dev/null | top 30
}
node() {
  mkdir -p ~/Projects && cd ~/Projects; node -v; npm -v
  npx --yes create-next-app@latest shop --yes >/dev/null 2>&1; npm create vite@latest blog -- --template react-ts --no-interactive >/dev/null 2>&1; (cd blog && npm install >/dev/null 2>&1); (cd shop && npm run build >/dev/null 2>&1)
  mkdir -p old/api && cd old/api && npm init -y >/dev/null && npm i express typescript jest eslint >/dev/null 2>&1; touch -t 202501010101 ~/Projects/old/api/package.json ~/Projects/old/api ~/Projects/old/api/node_modules; cd ~/Projects
  echo '$ find ~/Projects -name node_modules -type d -prune -exec du -sh {} +'; time find ~/Projects -name node_modules -type d -prune -exec du -sh {} +
  echo "without -prune: $(find ~/Projects -name node_modules -type d | wc -l) folders, with: $(find ~/Projects -name node_modules -type d -prune | wc -l)"
  du -sk shop/.next blog/dist 2>/dev/null | top
  brew install --cask visual-studio-code 2>&1 | tail -1; code --install-extension dbaeumer.vscode-eslint 2>&1 | tail -1; code --install-extension ms-python.python 2>&1 | tail -1
  echo "every node_modules on this Mac:"; echo "npm root -g: $(npm root -g)"
  sudo find / -xdev -name node_modules -type d -prune 2>/dev/null | grep -v "^/System/Volumes/Data" | while read -r p; do sudo du -sk "$p"; done | top 50
  find ~/.vscode -name node_modules -type d -prune -exec du -sh {} + 2>/dev/null
  echo "--- the trash command"; which trash; man trash 2>&1 | col -b | head -30
  (cd shop && git status --porcelain | head -3; echo "git sees nothing above this line"; echo "files: $(find node_modules -type f | wc -l)"; time trash node_modules; ls -d node_modules; ls -A ~/.Trash; git status --porcelain | head; time npm ci 2>&1 | tail -3; npm run build 2>&1 | tail -3)
  (cd blog && echo "blog without node_modules:"; trash node_modules; npm run build 2>&1 | tail -4; time npm ci 2>&1 | tail -2; npm run build 2>&1 | tail -3)
  (cd blog && mv package-lock.json lock && trash node_modules && echo "no lock file:" && npm ci 2>&1 | head -4; mv lock package-lock.json)
  echo "--- node_modules opened by a running server"; (cd shop && (npx next dev >/tmp/dev.log 2>&1 &) ; sleep 12; curl -s -o /dev/null -w "before %{http_code}\n" localhost:3000; mv node_modules /tmp/gone-nm; sleep 3; curl -s -m 20 -o /dev/null -w "after %{http_code}\n" localhost:3000; tail -4 /tmp/dev.log)
}
empty_vars() { # last: may break things
  local T C; T=$(getconf DARWIN_USER_TEMP_DIR); C=$(getconf DARWIN_USER_CACHE_DIR); pkill -f "next dev"
  open -a TextEdit; open -a Safari; sleep 6; du -sk "$C" "$T" | top; echo "programs with files open in T:"; lsof +D "$T" 2>/dev/null | awk 'NR>1{print $1}' | sort | uniq -c | head -20; echo "programs with files open in C:"; lsof +D "$C" 2>/dev/null | awk 'NR>1{print $1}' | sort | uniq -c | sort -rn | head -30
  echo "deleting what's in C and T, as a normal user"; rm -rf "${C:?}"/* 2>&1 | head -8; rm -rf "${T:?}"/* 2>&1 | head -8; du -sk "$C" "$T" | top; ls "$C" | head -20
  sleep 20; for a in TextEdit Safari Finder Dock; do pgrep -x $a >/dev/null && echo "$a still runs" || echo "$a gone"; done
  open -a Calculator; open -a Preview; sleep 6; pgrep -x Calculator >/dev/null && echo "Calculator opens"; pgrep -x Preview >/dev/null && echo "Preview opens"; echo 'print("hi")' > /tmp/h.swift; swiftc -o /tmp/h /tmp/h.swift 2>&1 | head -3; /tmp/h
  mktemp; sleep 150; echo "three minutes later:"; du -sk "$C" "$T" | top; du -sk "$C"/* | top 10
}
echo "# Lab results, folders, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in assets vars hidden volumes node empty_vars; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
