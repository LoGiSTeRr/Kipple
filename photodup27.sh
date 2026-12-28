#!/bin/bash
# Duplicate photos on macOS 27: does an imported photo take its space twice, how long until Photos shows Duplicates,
# what "Merge" keeps (size, title, keywords, favorite, album) and when the space comes back.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; UI=~/lab/ui; L="$HOME/Pictures/Photos Library.photoslibrary"; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x /tmp/s.png 2>/dev/null; sips -Z 1500 /tmp/s.png --out "shots/$1.png" >/dev/null 2>&1; rm -f /tmp/s.png; }; say() { echo "$*" >> "$OUT"; }
say "# Duplicate photos, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(date -u +%F) ${GITHUB_SHA::7}"
swiftc -O -o "$UI" ui.swift 2>&1 | grep error
cat > ~/lab/own.c <<'C'
#include <stdio.h>
#include <string.h>
#include <sys/attr.h>
#include <unistd.h>
#include <stdint.h>
struct __attribute__((packed, aligned(4))) R { uint32_t len; int64_t priv; uint64_t clone; };
int main(int c, char **v) { for (int i = 1; i < c; i++) { struct attrlist a; memset(&a, 0, sizeof a); a.bitmapcount = ATTR_BIT_MAP_COUNT; a.forkattr = ATTR_CMNEXT_PRIVATESIZE | ATTR_CMNEXT_CLONEID; struct R r;
  if (getattrlist(v[i], &a, &r, sizeof r, FSOPT_ATTR_CMN_EXTENDED)) { perror(v[i]); continue; } printf("own %.2f MB, clone id %llu, %s\n", r.priv / 1e6, r.clone, strrchr(v[i], '/') + 1); } }
C
clang -O -o ~/lab/own ~/lab/own.c 2>&1 | grep error
P=~/Pictures/Trip; mkdir -p "$P"; n=0
find "/System/Library/Desktop Pictures" -maxdepth 1 \( -name '*.heic' -o -name '*.jpg' -o -name '*.madesktop' \) | head -30 > ~/lab/list; while read -r f; do [ $n -ge 8 ] && break; sips -s format jpeg -Z 4000 "$f" --out "$P/IMG_$((100+n)).jpg" >/dev/null 2>&1 && n=$((n+1)); done < ~/lab/list
[ $n -lt 4 ] && for f in $(find /System/Library /Library -name '*.heic' -size +800k 2>/dev/null | head -12 | tr ' ' '?'); do sips -s format jpeg -Z 4000 $f --out "$P/IMG_$((100+n)).jpg" >/dev/null 2>&1 && n=$((n+1)); done
say "$n pictures made"; cd "$P"; for i in 100 101 102 103; do touch -t 20250${i:2:1}101200 IMG_$i.jpg 2>/dev/null; done
cp IMG_100.jpg "IMG_100 copy.jpg"; sips -Z 1600 IMG_101.jpg --out IMG_101-small.jpg >/dev/null; sips -s format heic IMG_102.jpg --out IMG_102.heic >/dev/null; cp IMG_103.jpg "IMG_103 download.jpg"; cd - >/dev/null
ls -l "$P" >> "$OUT"; F0=$(df -k "$HOME" | awk 'NR==2{print $4}')
open -a Photos; sleep 14; for b in "Get Started" "Continue" "Not Now" "Skip"; do "$UI" press Photos "^$b" >/dev/null; sleep 2; done; shot 1-start
limit 180 osascript -e 'on run a' -e 'set f to {}' -e 'repeat with p in a' -e 'set end of f to POSIX file p' -e 'end repeat' -e 'tell application "Photos" to import f skip check duplicates yes' -e 'end run' "$P"/* 2>&1 | tail -1 | cut -c1-200 >> "$OUT"; sleep 8
say "## does the import take the space twice?"; say "free space went down by $(( (F0 - $(df -k "$HOME" | awk 'NR==2{print $4}')) / 1024 )) MB for $(du -sm "$P" | cut -f1) MB of pictures; library $(du -sm "$L" | cut -f1) MB by du"
~/lab/own "$P"/*.* >> "$OUT" 2>&1; say "in the library:"; find "$L/originals" -type f -print0 | xargs -0 ~/lab/own >> "$OUT" 2>&1
list() { limit 60 osascript -e 'tell application "Photos"' -e 'set o to ""' -e 'repeat with m in media items' -e 'set k to keywords of m' -e 'if k is missing value then set k to {}' -e "set AppleScript's text item delimiters to \",\"" -e 'set o to o & (filename of m) & " | title " & (name of m as text) & " | " & (width of m) & "x" & (height of m) & " | keywords " & (k as text) & " | favorite " & (favorite of m) & linefeed' -e 'end repeat' -e 'return o' -e 'end tell' >> "$OUT" 2>&1; }
limit 60 osascript >> "$OUT" 2>&1 <<'A'
tell application "Photos"
  set al to make new album named "Holiday"
  repeat with m in media items
    if filename of m is "IMG_100 copy.jpg" then
      set name of m to "Title on the copy"
      set keywords of m to {"beach"}
      add {m} to al
    end if
    if filename of m is "IMG_101-small.jpg" then
      set keywords of m to {"small"}
      set favorite of m to true
      add {m} to al
    end if
    if filename of m is "IMG_101.jpg" then set keywords of m to {"big"}
  end repeat
end tell
A
say "## before merging"; list; shot 2-imported; limit 20 osascript -e 'quit app "Photos"' >/dev/null 2>&1; sleep 5
DB="$L/database/Photos.sqlite"; q() { sqlite3 "file:$DB?mode=ro" "$1" 2>&1 | head -5; }; say "tables: $(q "select group_concat(name) from sqlite_master where name like '%DUPL%'")"
say "## waiting for Duplicates"; T0=$(date +%s); found=0; caffeinate -dimsu -t 2600 & for k in $(seq 1 14); do sleep 110; say "- minute $(( ($(date +%s)-T0)/60 )): processes $(ps -axo comm,%cpu | grep -E 'photoanalysisd|photolibraryd|mediaanalysisd' | awk -F/ '{print $NF}' | tr '\n' ';') sets $(q "select count(*) from ZDUPLICATEALBUM" | tr '\n' ' ')"
  if [ $((k % 3)) = 0 ]; then open -a Photos; sleep 8; "$UI" dump Photos 260 > /tmp/d.txt 2>/dev/null; if grep -q "Duplicates" /tmp/d.txt; then found=1; say "Duplicates is in the sidebar after $(( ($(date +%s)-T0)/60 )) minutes"; shot 3-sidebar; break; fi; grep -iE "Utilities|Recently Deleted" /tmp/d.txt | head -3 >> "$OUT"; shot "wait-$k"; limit 20 osascript -e 'quit app "Photos"' >/dev/null 2>&1; fi; done
if [ $found = 1 ]; then "$UI" press Photos "^Duplicates" >> "$OUT"; sleep 5; shot 4-duplicates; "$UI" texts Photos | head -40 >> "$OUT"; F1=$(df -k "$HOME" | awk 'NR==2{print $4}'); "$UI" key 0 c; sleep 2; "$UI" press Photos "^Merge" >> "$OUT"; sleep 4; shot 5-question; "$UI" texts Photos | grep -i -E "merge|resolution|recently|relevant|exact" | head >> "$OUT"
  "$UI" press Photos "^Merge [0-9]+ (Exact|Item|Photo|Dupl)" >> "$OUT"; sleep 3; "$UI" press Photos "^Merge" >> "$OUT"; sleep 10; shot 6-merged; say "## after merging"; list; say "albums: $(limit 20 osascript -e 'tell application "Photos" to get filename of media items of album "Holiday"' 2>&1)"; say "free space changed by $(( ($(df -k "$HOME" | awk 'NR==2{print $4}') - F1) / 1024 )) MB right after merging"; find "$L/originals" -type f | wc -l >> "$OUT"
  "$UI" press Photos "^Recently Deleted" >> "$OUT"; sleep 5; shot 7-recently; "$UI" texts Photos | grep -iE "days|recover|delete" | head -8 >> "$OUT"; else say "Photos showed no Duplicates within $(( ($(date +%s)-T0)/60 )) minutes"; fi
echo done >> "$OUT"
