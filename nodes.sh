#!/bin/bash
# Measures node_modules for the guides on kippleclean.app: finding them, deleting them, getting them back.
# It deletes files, so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
OUT="$PWD/lab.md"; SRC="$PWD"; WORK="$HOME/lab"; mkdir -p "$WORK"; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1 CI=1
top() { awk '$1>0' | sort -rn | head -"${1:-40}" | awk '{s=$1; $1=""; printf "%10.1f MB %s\n", s*1024/1e6, $0}'; }

projects() {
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
echo "# Lab results, node_modules, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in projects; do echo "== $n $(date +%T)"; { echo; echo "## $n"; echo; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
