#!/bin/bash
# Checks every culprit path and helper command from Culprits.json on THIS Mac.
# Read-only: it never deletes or changes anything.
#
#   ./scripts/verify-culprits.sh            # prints a Markdown report
#   ./scripts/verify-culprits.sh > report.md
#
# Run it on a few real Macs (with and without Full Disk Access for Terminal)
# before changing Culprits.json. CI runs it on GitHub's macOS runners.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
JSON="$ROOT/KippleCore/Sources/KippleCore/Resources/Culprits.json"

# macOS has no `timeout`; perl does the same.
tmo() { local s="$1"; shift; perl -e 'alarm shift; exec @ARGV' "$s" "$@"; }

echo "# Culprit verification"
echo
echo "- macOS: $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m)"
echo "- User: $(id -un), admin: $(id -Gn | tr ' ' '\n' | grep -qx admin && echo yes || echo no)"
if [ -r "$HOME/Library/Application Support/com.apple.TCC/TCC.db" ] && head -c1 "$HOME/Library/Application Support/com.apple.TCC/TCC.db" >/dev/null 2>&1; then
  FDA=yes
else
  FDA=no
fi
echo "- Full Disk Access for this shell: **$FDA**"
echo "- Date: $(date -u +%Y-%m-%dT%H:%MZ)"
echo

# Extract "id<TAB>needsFDA<TAB>needsAdmin<TAB>path" lines with JavaScript for Automation (always present on macOS).
LINES=$(osascript -l JavaScript - "$JSON" <<'JXA'
function run(argv) {
  ObjC.import('Foundation');
  const s = $.NSString.stringWithContentsOfFileEncodingError(argv[0], $.NSUTF8StringEncoding, null).js;
  const out = [];
  for (const c of JSON.parse(s).culprits) {
    for (const p of (c.paths || [])) out.push([c.id, !!c.needsFullDiskAccess, !!c.needsAdmin, p].join('\t'));
    // Searching detectors: their paths are where they look; projectBuildFiles has none (it searches the home folder).
    if (c.detector === 'projectBuildFiles') out.push([c.id, !!c.needsFullDiskAccess, !!c.needsAdmin, '(search)'].join('\t'));
    else if (!(c.paths || []).length) out.push([c.id, !!c.needsFullDiskAccess, !!c.needsAdmin, '(command)'].join('\t'));
  }
  return out.join('\n');
}
JXA
)

echo "## Paths"
echo
echo "| Culprit | Path | Status | Owner | Trashable by user | Size | JSON says FDA / admin |"
echo "|---|---|---|---|---|---|---|"

check_one() {
  local id="$1" fda="$2" admin="$3" p="$4"
  local status owner writable size
  if [ -L "$p" ]; then
    status="symlink"
  elif [ -e "$p" ]; then
    if ls "$p" >/dev/null 2>&1; then status="exists"; else status="exists, **not readable**"; fi
  else
    # Distinguish "missing" from "parent exists but macOS won't let us look" (privacy protection).
    local parent; parent="$(dirname "$p")"
    if [ -e "$parent" ] && ! ls "$parent" >/dev/null 2>&1; then status="**parent not readable**"; else status="missing"; fi
  fi
  owner=$( [ -e "$p" ] && stat -f '%Su' "$p" 2>/dev/null || echo "–")
  # Moving to the Trash needs write permission on the parent folder.
  if [ -e "$p" ]; then
    writable=$( [ -w "$(dirname "$p")" ] && echo yes || echo "**no (needs admin)**")
  else
    writable="–"
  fi
  if [ "$status" = "exists" ]; then
    size=$(tmo 60 du -sh "$p" 2>/dev/null | cut -f1 || true)
    size=${size:-"?"}
  else
    size="–"
  fi
  echo "| $id | \`${p/#$HOME/~}\` | $status | $owner | $writable | $size | $fda / $admin |"
}

while IFS=$'\t' read -r id fda admin pattern; do
  [ -z "$id" ] && continue
  if [ "$pattern" = "(command)" ]; then
    echo "| $id | (uses a command, see below) | | | | | $fda / $admin |"
    continue
  fi
  if [ "$pattern" = "(search)" ]; then
    echo "| $id | (searches the home folder, see below) | | | | | $fda / $admin |"
    continue
  fi
  expanded="${pattern/#\~/$HOME}"
  if [[ "$expanded" == *"*"* ]]; then
    matched=0
    shopt -s nullglob
    # Paths contain spaces: split only on newlines, but still glob.
    OLDIFS="$IFS"; IFS=$'\n'
    matches=( $expanded )
    IFS="$OLDIFS"
    for match in "${matches[@]}"; do matched=1; check_one "$id" "$fda" "$admin" "$match"; done
    shopt -u nullglob
    if [ $matched -eq 0 ]; then
      parent="$(dirname "$expanded")"
      if [ -e "$parent" ] && ! ls "$parent" >/dev/null 2>&1; then st="**parent not readable**"; else st="no matches"; fi
      echo "| $id | \`${pattern}\` | $st | – | – | – | $fda / $admin |"
    fi
  else
    check_one "$id" "$fda" "$admin" "$expanded"
  fi
done <<< "$LINES"

echo
echo "## Commands"
echo
run() {
  echo "### \`$*\`"
  echo '```'
  tmo 60 "$@" 2>&1 | head -c 1500
  echo
  echo "exit: ${PIPESTATUS[0]}"
  echo '```'
}

run /usr/bin/xcode-select -p
DEV=$(/usr/bin/xcode-select -p 2>/dev/null || true)
if [[ "$DEV" == *".app/Contents/Developer"* ]] && [ -x "$DEV/usr/bin/simctl" ]; then
  run "$DEV/usr/bin/simctl" list devices unavailable -j
  run "$DEV/usr/bin/simctl" runtime list -j
  echo "simctl subcommands present:"
  echo '```'
  "$DEV/usr/bin/simctl" help 2>&1 | grep -E '^\s+(delete|runtime)\b' || echo "(not listed)"
  echo '```'
else
  echo "Full Xcode not selected: simulator culprits are skipped (expected on Macs without Xcode)."
fi

run /usr/bin/tmutil listlocalsnapshots /
echo "Does deleting a snapshot need admin? Trying a date that can't exist, WITHOUT sudo (harmless):"
run /usr/bin/tmutil deletelocalsnapshots 1970-01-01-000000

for d in /usr/local/bin/docker /opt/homebrew/bin/docker /Applications/Docker.app/Contents/Resources/bin/docker "$HOME/.docker/bin/docker"; do
  [ -x "$d" ] && echo "Docker CLI: $d"
done

echo
echo "## Aerial videos folder details"
echo '```'
ls -la "/Library/Application Support/com.apple.idleassetsd/Customer" 2>&1 | head -20
echo '```'
echo
echo "## Apple Intelligence assets (names vary by macOS version)"
echo '```'
ls /System/Library/AssetsV2 2>&1 | grep -iE 'UAF|Generative|Intelligence' | head -20 || echo "(none)"
echo '```'

# Detectors that search (code in KippleCore). Read-only listings of what they would look at on this Mac.
echo
echo "## Searching detectors"
echo
echo "### app-support-caches: Chromium/Electron cache folders in Application Support (first 40)"
echo "Kipple also requires other Chromium profile files beside each cache; this listing doesn't check that."
echo '```'
for d in "$HOME/Library/Application Support"/*/; do
  case "$d" in */Google/|*/Chromium/|*/BraveSoftware/|*"/Microsoft Edge"*|*/Arc/|*/Firefox/|*/Vivaldi/|*/Kipple/|*/com.apple.*) continue;; esac
  for c in "Cache" "Code Cache" "GPUCache" "DawnCache" "CachedData" "CachedExtensionVSIXs" "Service Worker/CacheStorage" "Crashpad/completed"; do
    if [ -d "$d$c" ] && [ ! -L "$d$c" ]; then
      printf '%s\t%s\n' "$(tmo 30 du -sh "$d$c" 2>/dev/null | cut -f1)" "${d/#$HOME/~}$c"
    fi
  done
done 2>/dev/null | head -40
echo '```'
echo
echo "### unused-apps: Spotlight's last-used date per app (first 40; Kipple never lists Apple's apps)"
echo '```'
for app in /Applications/*.app "$HOME/Applications"/*.app; do
  [ -d "$app" ] || continue
  printf '%s\t%s\n' "$(mdls -raw -name kMDItemLastUsedDate "$app" 2>/dev/null)" "${app/#$HOME/~}"
done | head -40
echo '```'
echo
echo "### project-build-files: candidate build folders (first 40)"
echo "Up to 7 folders deep, never ~/Library or hidden folders in the home folder; Desktop, Documents and Downloads only with"
echo "Full Disk Access. Kipple also checks the project files beside each one (package.json, Cargo.toml, pyvenv.cfg…); this doesn't."
echo '```'
PRUNE=( -path "$HOME/Library" -o -path "$HOME/Applications" -o -path "$HOME/.*" )
if [ "$FDA" != yes ]; then PRUNE+=( -o -path "$HOME/Desktop" -o -path "$HOME/Documents" -o -path "$HOME/Downloads" ); fi
tmo 60 find "$HOME" -maxdepth 7 -type d \( "${PRUNE[@]}" \) -prune -o -type d \( -name node_modules -o -name .next -o -name target -o -name .venv -o -name Pods -o -name .dart_tool \) -print -prune 2>/dev/null | head -40
echo '```'
