#!/bin/bash
# Measures things for the guides on kippleclean.app. It fills disks to the last byte to see what still works,
# so it only ever runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }

OUT="$PWD/lab.md"; WORK="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$WORK" "$SHOTS"
export WORK OUT SHOTS

# A small tool built while there's room: delete at once, move to Trash, or reserve space quickly.
cat > "$WORK/tool.swift" <<'S'
import Foundation
let a = CommandLine.arguments, u = URL(fileURLWithPath: a[2])
func say(_ e: Error) { let n = e as NSError; let p = n.userInfo[NSUnderlyingErrorKey] as? NSError
  print("FAILED: \(n.localizedDescription) [\(n.domain) \(n.code)\(p.map { ", \($0.domain) \($0.code)" } ?? "")]") }
switch a[1] {
case "remove": do { try FileManager.default.removeItem(at: u); print("removed") } catch { say(error) }
case "trash": do { var r: NSURL?; try FileManager.default.trashItem(at: u, resultingItemURL: &r); print("in the Trash: \(r?.path ?? "?")") } catch { say(error) }
case "reserve":
  let fd = open(a[2], O_CREAT | O_RDWR, 0o644), want = off_t(a[3])!
  var f = fstore_t(fst_flags: UInt32(F_ALLOCATEALL), fst_posmode: Int32(F_PEOFPOSMODE), fst_offset: 0, fst_length: want, fst_bytesalloc: 0)
  let r = fcntl(fd, F_PREALLOCATE, &f); print("reserve \(want): \(r == 0 ? "ok" : String(cString: strerror(errno))) got \(f.fst_bytesalloc), resize \(ftruncate(fd, want) == 0 ? "ok" : String(cString: strerror(errno)))"); close(fd)
case "free":
  let v = try! u.resourceValues(forKeys: [.volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
  print("free \(v.volumeAvailableCapacity ?? -1) bytes, available incl. purgeable \(v.volumeAvailableCapacityForImportantUsage ?? -1)")
default: break }
S
swiftc -O -o "$WORK/tool" "$WORK/tool.swift" 2>&1 | grep error

fill() { # fills the disk that folder $1 is on, down to the last byte it gives out
  local d="$1" i=0; mkdir -p "$d/fill"
  for bs in 1048576 65536 4096 512; do dd if=/dev/zero of="$d/fill/z$bs" bs=$bs 2>/dev/null; done
  while [ $i -lt 400 ] && echo x > "$d/fill/s$i" 2>/dev/null && [ -s "$d/fill/s$i" ]; do i=$((i+1)); done; sync; sleep 2
  dd if=/dev/zero of="$d/fill/y" bs=4096 2>/dev/null; sync; echo "- filled: $("$WORK/tool" free "$d"); $i one-line files fitted in at the end; df: $(df -k "$d" | awk 'NR==2{print $4" KB free of "$2}')"; }
try() { local w="$1"; shift; printf -- "- %s: " "$w"; local o; o=$("$@" 2>&1); local r=$?; echo "${o:-no message} (exit $r)"; }
finder() { perl -e 'alarm 60; exec @ARGV' osascript -e "with timeout of 40 seconds" -e "tell application \"Finder\" to $1" -e "end timeout"; }
empty_file() { : > "$1"; }
export -f fill try finder empty_file

image() { # $1 name: a 2 GB APFS disk with 5 x 100 MB, 50 small files and one file shared by a Finder-style copy
  hdiutil detach -force "/Volumes/$1" >/dev/null 2>&1; rm -f "$WORK/$1.sparseimage" "$WORK/$1.dmg"
  hdiutil create -quiet -size 2g -fs APFS -volname "$1" "$WORK/$1.dmg" && hdiutil attach -quiet "$WORK/$1.dmg"
  for i in 1 2 3 4 5; do dd if=/dev/urandom of="/Volumes/$1/big$i.bin" bs=1m count=100 2>/dev/null; done
  mkdir -p "/Volumes/$1/small"; for i in $(seq 1 50); do head -c 20000 /dev/urandom > "/Volumes/$1/small/f$i"; done
  cp -c "/Volumes/$1/big5.bin" "/Volumes/$1/big5 copy.bin"; }
export -f image

external() {
  for way in rm-small rm-big empty-small empty-big truncate-big remove trash finder-trash finder-empty clone folder; do
    image Full; V=/Volumes/Full; echo; echo "### $way"; fill $V
    try "writing a new file" bash -c "echo hello > $V/new.txt"
    case $way in
      rm-small) try "rm of a 20 KB file" rm "$V/small/f1"; try "again, another" rm "$V/small/f2";;
      rm-big) try "rm of a 100 MB file" rm "$V/big1.bin";;
      empty-small) try "emptying a 20 KB file (: >)" empty_file "$V/small/f1";;
      empty-big) try "emptying a 100 MB file (: >)" empty_file "$V/big1.bin"; try "then rm" rm "$V/big1.bin";;
      truncate-big) try "truncate -s 0 on a 100 MB file" truncate -s 0 "$V/big1.bin"; ls -l "$V/big1.bin";;
      remove) try "an app deleting it at once" "$WORK/tool" remove "$V/big1.bin";;
      trash) try "an app moving it to the Trash" "$WORK/tool" trash "$V/big1.bin"; ls -laR "$V/.Trashes" 2>&1 | head;;
      finder-trash) try "Finder, Move to Trash" finder "delete (POSIX file \"$V/big1.bin\" as alias)";;
      finder-empty) try "Finder, Move to Trash" finder "delete (POSIX file \"$V/big1.bin\" as alias)"; try "Finder, Empty Trash" finder "empty trash";;
      clone) try "rm of a copy that shares its data" rm "$V/big5 copy.bin";;
      folder) try "rm -r of a folder with 50 files" rm -r "$V/small";;
    esac
    sync; sleep 3; echo "- after: $("$WORK/tool" free $V)"; try "writing a new file" bash -c "echo hello > $V/new2.txt"
    hdiutil detach -force $V >/dev/null 2>&1
  done
}

startup() { # the same on the startup disk; notes go to a RAM disk, and a watchdog removes the filling after 6 minutes
  local dev; dev=$(hdiutil attach -nomount ram://131072 | tr -d ' \t'); diskutil quiet erasevolume HFS+ Notes "$dev"; local N=/Volumes/Notes/n.md; : > $N
  mkdir -p "$WORK/own"; for i in 1 2 3 4 5 6; do dd if=/dev/urandom of="$WORK/own/big$i.bin" bs=1m count=200 2>/dev/null; done
  for i in $(seq 1 20); do head -c 20000 /dev/urandom > "$WORK/own/f$i"; done
  ( sleep 360; rm -rf "$WORK/fill" "$WORK"/reserve*; sleep 5; : > "$WORK/reserve1" ) & local dog=$!
  {
    echo "- before: $("$WORK/tool" free "$HOME")"; echo "- swap: $(sysctl -n vm.swapusage)"
    local free want n=1; free=$(df -k "$HOME" | awk 'NR==2{print $4}'); want=$(( (free - 1500000) * 1024 ))
    "$WORK/tool" reserve "$WORK/reserve1" $want; sync; sleep 3; echo "- with most of it reserved: $("$WORK/tool" free "$HOME")"
    # What Finder says when a file doesn't fit: a file that claims 40 GB, on another disk
    hdiutil create -quiet -size 100m -fs APFS -volname Src /tmp/src.dmg && hdiutil attach -quiet /tmp/src.dmg && truncate -s 40g /Volumes/Src/film.mov
    mkdir -p "$WORK/to"; try "Finder, copying a 40 GB file with about 1.5 GB free" finder "duplicate (POSIX file \"/Volumes/Src/film.mov\" as alias) to (POSIX file \"$WORK/to\" as alias)"
    ls -l "$WORK/to"; try "cp of a 40 GB file (stopped after 20 s)" perl -e 'alarm 20; exec @ARGV' cp /Volumes/Src/film.mov "$WORK/to/cp.mov"; rm -rf "$WORK/to"
    fill "$WORK"; screencapture -x /Volumes/Notes/full-1.png
    try "writing a new file" bash -c "echo hello > $WORK/new.txt"
    try "Finder, Move to Trash, 200 MB" finder "delete (POSIX file \"$WORK/own/big1.bin\" as alias)"; screencapture -x /Volumes/Notes/full-2.png
    echo "- after: $("$WORK/tool" free "$HOME")"
    try "Finder, Empty Trash" finder "empty trash"; sync; sleep 4; screencapture -x /Volumes/Notes/full-3.png
    echo "- after: $("$WORK/tool" free "$HOME")"; echo "- in the Trash: $(ls -A ~/.Trash | wc -l | tr -d ' ')"
    fill "$WORK"; try "an app moving 200 MB to the Trash" "$WORK/tool" trash "$WORK/own/big2.bin"; echo "- after: $("$WORK/tool" free "$HOME")"
    fill "$WORK"; try "an app deleting 200 MB at once" "$WORK/tool" remove "$WORK/own/big3.bin"; sync; sleep 4; echo "- after: $("$WORK/tool" free "$HOME")"
    fill "$WORK"; try "rm of a 20 KB file" rm "$WORK/own/f1"; try "rm of 200 MB" rm "$WORK/own/big4.bin"; sync; sleep 4; echo "- after: $("$WORK/tool" free "$HOME")"
    fill "$WORK"; try "emptying 200 MB (: >)" empty_file "$WORK/own/big5.bin"; sync; sleep 4; echo "- after: $("$WORK/tool" free "$HOME")"
    fill "$WORK"; try "local snapshot with a full disk" tmutil localsnapshot; tmutil listlocalsnapshots / | tail -3; try "thinning" tmutil thinlocalsnapshots / 50000000000 4
    screencapture -x /Volumes/Notes/full-4.png; echo "- after: $("$WORK/tool" free "$HOME")"
  } >> $N 2>&1
  kill $dog 2>/dev/null; try "removing the filling" rm -rf "$WORK/fill" "$WORK/reserve1"; sync; sleep 5
  cat $N; cp /Volumes/Notes/*.png "$SHOTS/"; echo "- at the end: $("$WORK/tool" free "$HOME")"
}
export -f external startup

echo "# Lab results, a disk that is completely full, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d)" > "$OUT"
for e in external:900 startup:660; do
  n=${e%%:*}; t=${e##*:}; echo "== $n"
  { echo; echo "## $n"; echo; perl -e 'alarm shift; exec @ARGV' "$t" bash -c "$n" 2>&1 || echo "(stopped or failed: $?)"; } > /tmp/part.txt
  rm -rf "$WORK/fill" "$WORK"/reserve*; cat /tmp/part.txt | tee -a "$OUT"
  cd "$HOME"
done
