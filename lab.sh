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


# How much of a file belongs to it alone: what deleting only this file gives back. From APFS itself.
helper() {
  cat > "$WORK/own.c" <<'C'
#include <stdio.h>
#include <string.h>
#include <sys/attr.h>
#include <sys/stat.h>
#include <unistd.h>
int main(int c, char **v) {
  for (int i = 1; i < c; i++) {
    struct attrlist a; memset(&a, 0, sizeof a);
    a.bitmapcount = ATTR_BIT_MAP_COUNT; a.forkattr = ATTR_CMNEXT_PRIVATESIZE | ATTR_CMNEXT_CLONEID | ATTR_CMNEXT_CLONE_REFCNT;
    struct { unsigned int len; long long size; unsigned long long clone; unsigned int refs; char pad[64]; } __attribute__((packed)) r; struct stat st;
    if (stat(v[i], &st)) { perror(v[i]); continue; }
    if (getattrlist(v[i], &a, &r, sizeof r, FSOPT_NOFOLLOW | FSOPT_ATTR_CMN_EXTENDED)) { perror(v[i]); continue; }
    printf("%9.1f MB on disk, %9.1f MB its own, links %d, inode %llu, clone id %llu, shared by %u, len %u: %s\n", st.st_blocks * 512 / 1e6, r.size / 1e6, (int)st.st_nlink, (unsigned long long)st.st_ino, r.clone, r.refs, r.len, v[i]);
  }
}
C
  clang -o "$WORK/own" "$WORK/own.c" 2>&1 | head -5
}
own() { sync; sleep 2; "$WORK/own" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
allow() { # the runner is a throwaway test Mac: let the script talk to Photos and Music
  local db="$HOME/Library/Application Support/com.apple.TCC/TCC.db" c t
  sqlite3 "$db" ".schema access" | head -3
  for c in /bin/bash /usr/bin/osascript; do for t in com.apple.Photos com.apple.Music; do
    sqlite3 "$db" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier_type,indirect_object_identifier) VALUES('kTCCServiceAppleEvents','$c',1,2,0,1,0,'$t');" 2>&1 | head -2
  done; done
}
export SHOTS="$PWD/shots"; mkdir -p "$SHOTS"
export -f own shot

copies() {
  mkdir -p "$WORK/from" "$WORK/to"; dd if=/dev/urandom of="$WORK/from/a.bin" bs=1m count=1000 2>/dev/null
  echo "- One file:"; own "$WORK/from/a.bin"
  local f="$WORK/from/a.bin"
  echo "- Finder, Duplicate:"; osascript -e "tell application \"Finder\" to duplicate (POSIX file \"$f\" as alias)" >/dev/null 2>&1; ls "$WORK/from"; own "$WORK/from/a copy.bin" "$f"; rm -f "$WORK/from/a copy.bin"
  echo "- Finder, copied to another folder:"; osascript -e "tell application \"Finder\" to duplicate (POSIX file \"$f\" as alias) to (POSIX file \"$WORK/to\" as alias)" >/dev/null 2>&1; own "$WORK/to/a.bin" "$f"; rm -f "$WORK/to/a.bin"
  echo "- Finder, the whole folder duplicated:"; osascript -e "tell application \"Finder\" to duplicate (POSIX file \"$WORK/from\" as alias)" >/dev/null 2>&1; ls "$WORK"; own "$WORK/from copy/a.bin" "$f"
  echo "- That copy, after 100 MB in the middle is changed:"; dd if=/dev/urandom of="$WORK/from copy/a.bin" bs=1m count=100 seek=300 conv=notrunc 2>/dev/null; own "$WORK/from copy/a.bin" "$f"; rm -rf "${WORK:?}/from copy"
  echo "- cp:"; cp "$f" "$WORK/to/cp.bin"; own "$WORK/to/cp.bin"; echo "- cp -R of the folder:"; cp -R "$WORK/from" "$WORK/to/r"; own "$WORK/to/r/a.bin"; rm -rf "${WORK:?}/to/r" "$WORK/to/cp.bin"
  echo "- ditto:"; ditto "$f" "$WORK/to/ditto.bin"; own "$WORK/to/ditto.bin"; echo "- rsync:"; rsync "$f" "$WORK/to/rsync.bin"; own "$WORK/to/rsync.bin"; rm -f "$WORK/to/ditto.bin" "$WORK/to/rsync.bin"
  echo "- Compressed in Finder's way, unpacked twice:"; ditto -c -k "$f" "$WORK/a.zip"; for i in 1 2; do ditto -x -k "$WORK/a.zip" "$WORK/to/z$i"; done; own "$WORK/to/z1/a.bin" "$WORK/to/z2/a.bin"; rm -rf "${WORK:?}/to/z1" "${WORK:?}/to/z2" "$WORK/a.zip"
  echo "- Two files that share their data, copied by Finder to another disk:"; cp -c "$f" "$WORK/from/b.bin"; own "$f" "$WORK/from/b.bin"
  hdiutil create -size 6g -fs APFS -volname Other -type SPARSE "$WORK/other" >/dev/null 2>&1; hdiutil attach "$WORK/other.sparseimage" >/dev/null 2>&1
  osascript -e "tell application \"Finder\" to duplicate (POSIX file \"$WORK/from\" as alias) to disk \"Other\"" 2>&1 | head -2; own /Volumes/Other/from/*.bin; df -m /Volumes/Other | tail -1
  echo "- And copied back:"; osascript -e "tell application \"Finder\" to duplicate (POSIX file \"/Volumes/Other/from\" as alias) to (POSIX file \"$WORK/to\" as alias)" 2>&1 | head -2; own "$WORK"/to/from/*.bin
  hdiutil detach /Volumes/Other >/dev/null 2>&1; rm -rf "${WORK:?}/other.sparseimage" "${WORK:?}/to" "${WORK:?}/from"
}

photos() {
  mkdir -p "$WORK/pics"; python3 - "$WORK/pics" <<'P'
import os, struct, sys, zlib
def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
w = h = 9000
for n in (1, 2, 3):
    c = zlib.compressobj(0); body = b"".join(c.compress(b"\0" + os.urandom(w * 3)) for _ in range(h)) + c.flush()
    with open(f"{sys.argv[1]}/photo{n}.png", "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", body) + chunk(b"IEND", b""))
P
  own "$WORK"/pics/*.png; echo "Free: $(free_mb) MB"
  open -a Photos; sleep 25; shot photos-1
  for i in 1 2 3; do osascript -e 'tell application "System Events" to key code 36' 2>&1 | head -2; sleep 4; done; shot photos-2
  local before=$(free_mb)
  perl -e 'alarm shift; exec @ARGV' 240 osascript -e "with timeout of 230 seconds
tell application \"Photos\" to import {POSIX file \"$WORK/pics/photo1.png\" as alias, POSIX file \"$WORK/pics/photo2.png\" as alias, POSIX file \"$WORK/pics/photo3.png\" as alias} skip check duplicates yes
end timeout" 2>&1 | head -5
  sleep 20; shot photos-3; echo "Free before the import: $before MB, after: $(free_mb) MB"
  local lib="$HOME/Pictures/Photos Library.photoslibrary"; echo "Library: $(size "$lib")"
  find "$lib/originals" -type f -size +10M -print0 | xargs -0 "$WORK/own"; echo "The files that were imported:"; own "$WORK"/pics/*.png
  before=$(free_mb); rm -f "$WORK"/pics/*.png; sync; sleep 8; echo "Free before deleting the imported files: $before MB, after: $(free_mb) MB"
  find "$lib/originals" -type f -size +10M -print0 | xargs -0 "$WORK/own"
}

music() {
  python3 - "$WORK/song.wav" <<'P'
import os, struct, sys
n = 600_000_000
with open(sys.argv[1], "wb") as f:
    f.write(b"RIFF" + struct.pack("<I", 36 + n) + b"WAVEfmt " + struct.pack("<IHHIIHH", 16, 1, 2, 44100, 176400, 4, 16) + b"data" + struct.pack("<I", n))
    for _ in range(600): f.write(os.urandom(1_000_000))
P
  own "$WORK/song.wav"; open -a Music; sleep 25; shot music-1
  for i in 1 2 3; do osascript -e 'tell application "System Events" to key code 36' 2>&1 | head -2; sleep 4; done; shot music-2
  local before=$(free_mb)
  perl -e 'alarm shift; exec @ARGV' 150 osascript -e "tell application \"Music\" to add (POSIX file \"$WORK/song.wav\" as alias)" 2>&1 | head -5; sleep 15; shot music-3
  echo "Free before adding: $before MB, after: $(free_mb) MB"
  find "$HOME/Music" -type f -size +10M -print0 | xargs -0 "$WORK/own"; own "$WORK/song.wav"
}

echo "# Lab results, copies, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d)" > "$OUT"
helper 2>&1 | tee -a "$OUT"; allow 2>&1 | tee -a "$OUT"
export -f copies photos music
for e in copies:600 photos:600 music:420; do
  n=${e%%:*}; t=${e##*:}; echo "== $n"
  { echo; echo "## $n"; echo; perl -e 'alarm shift; exec @ARGV' "$t" bash -c "$n" 2>&1 || echo "(stopped or failed: $?)"; } | tee -a "$OUT"
  cd "$HOME"
done
