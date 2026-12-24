#!/bin/bash
# For the guide about renaming many photos at once: what Finder does to files that belong together (IMG_0001.HEIC with IMG_0001.MOV, a photo
# with its raw file), which order the numbers follow, and what exiftool does with the same folder. Only runs on GitHub's throwaway Macs.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; W="$HOME/lab"; SHOTS="$PWD/shots"; mkdir -p "$W" "$SHOTS"; UI="$W/ui"; P=~/Desktop/Photos; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
fin() { limit 25 osascript -e "tell application \"Finder\" to $1" 2>&1 | tail -1; }

prepare() { swiftc -O -o "$UI" "$SRC/ui.swift" 2>&1 | grep error; "$UI" trusted; sw_vers; brew install exiftool 2>&1 | tail -1; fin "activate"
  sips -s format jpeg -Z 800 "$(find /System/Library/Desktop\ Pictures /System/Library/CoreServices -name "*.heic" -o -name "*.jpg" 2>/dev/null | head -1)" --out "$W/base.jpg" >/dev/null 2>&1; [ -f "$W/base.jpg" ] || screencapture -x -t jpg "$W/base.jpg"; ls -la "$W/base.jpg"; }

one() { # name, date taken (EXIF), Finder's modified date
  cp "$W/base.jpg" "$W/x.jpg"; exiftool -q -overwrite_original "-DateTimeOriginal=$2" "-CreateDate=$2" "$W/x.jpg"
  case "$1" in *.HEIC) sips -s format heic "$W/x.jpg" --out "$P/$1" >/dev/null 2>&1;; *) cp "$W/x.jpg" "$P/$1";; esac; touch -t "$3" "$P/$1"; }
fresh() { rm -rf "$P"; mkdir -p "$P"
  one IMG_0001.HEIC "2023:07:14 10:22:31" 202606010801; echo movie1 > "$P/IMG_0001.MOV"
  one IMG_0002.HEIC "2024:12:25 09:05:00" 202606010805
  one IMG_0003.HEIC "2022:01:02 18:40:12" 202606010803; echo movie3 > "$P/IMG_0003.MOV"
  one DSC_0004.JPG "2025:03:02 07:00:00" 202606010802; echo raw4 > "$P/DSC_0004.NEF"; echo note > "$P/DSC_0004.xmp"
  # what's inside tells afterwards which file is which
  (cd "$P" && for f in *; do echo "$f $(md5 -q "$f")"; done) > "$W/was.txt"; }
now() { (cd "$P" && for f in *; do m=$(md5 -q "$f"); echo "  $(grep " $m$" "$W/was.txt" | cut -d' ' -f1)  ->  $f"; done | sort); }
ren() { fin "close windows" >/dev/null; open "$P"; sleep 3; [ -n "$1" ] && { fin "set current view of front Finder window to list view"; sleep 1; fin "set sort column of list view options of front Finder window to column id $1 column of list view options of front Finder window"; sleep 2; }; "$UI" key 0 c; sleep 1; "$UI" menu Finder "^Rename" >/dev/null; sleep 2; }
pick() { "$UI" popup Finder "^(Replace Text|Add Text|Format)" "$1" | tail -1; sleep 1; }
go() { shot "$1"; "$UI" press Finder "^Rename$"; sleep 3; now; shot "$1-after"; }

index() { fresh; ren; pick "Format"; "$UI" popup Finder "^Name and (Index|Counter|Date)" "Name and Index" | tail -1; sleep 1; go index; "$UI" key 6 c; sleep 3; echo "after Command-Z:"; ls -1 "$P"; }
counter() { fresh; ren; pick "Format"; "$UI" popup Finder "^Name and (Index|Counter|Date)" "Name and Counter" | tail -1; sleep 1; go counter; }
order() { # sorted by date, newest first or oldest first: which photo becomes number 1?
  fresh; touch -t 202606010801 "$P/IMG_0001.MOV"; touch -t 202606010803 "$P/IMG_0003.MOV"; touch -t 202606010802 "$P/DSC_0004.NEF" "$P/DSC_0004.xmp"
  for t in 1 2; do rm -rf "$W/keep"; cp -Rp "$P" "$W/keep"; fin "close windows" >/dev/null; open "$P"; sleep 3; fin "set current view of front Finder window to list view"; sleep 1; for k in $(seq 1 $t); do "$UI" press Finder "^Date Modified"; sleep 2; done
    "$UI" key 0 c; sleep 1; shot "order-list-$t"; "$UI" menu Finder "^Rename" >/dev/null; sleep 2; pick "Format"; "$UI" popup Finder "^Name and (Index|Counter|Date)" "Name and Index" | tail -1; sleep 1; echo "sorted by date, header clicked $t times"; go "order-$t"; rm -rf "$P"; cp -Rp "$W/keep" "$P"; done; }
words2() { "$UI" key 48; sleep 1; "$UI" type "$1"; sleep 1; }
replace() { fresh; ren; pick "Replace Text"; "$UI" type " "; words2 "Rome 2023 "; words2 "IMG_"; go replace; }
add() { fresh; ren; pick "Add Text"; "$UI" type " "; words2 " Rome"; go add; }
clash() { # one name is taken already
  fresh; ren; pick "Replace Text"; "$UI" type " "; words2 "IMG_0002"; words2 "IMG_0001"; go clash; "$UI" texts Finder | grep -i -E "already|taken|choose|in use|AXButton" | head -12; "$UI" key 53; }
exif() { fresh; cd "$P" || return; exiftool '-FileName<DateTimeOriginal' -d '%Y-%m-%d %H.%M.%S%%-c.%%e' . 2>&1; now
  fresh; cd "$P" || return; echo "--- with the file that belongs to it"; exiftool -ext heic -ext jpg '-FileName<DateTimeOriginal' -d '%Y-%m-%d %H.%M.%S%%-c.%%e' . 2>&1; now; }
photos_names() { mdls -name kMDItemContentCreationDate -name kMDItemFSContentChangeDate -name kMDItemFSCreationDate "$P/IMG_0001.HEIC" 2>/dev/null; }
same() { # two photos taken in the same second
  fresh; one IMG_0005.HEIC "2023:07:14 10:22:31" 202606010809; one IMG_0006.HEIC "2023:07:14 10:22:31" 202606010810; cd "$P" || return; exiftool -ext heic '-FileName<DateTimeOriginal' -d '%Y-%m-%d %H.%M.%S%%-c.%%e' . 2>&1; ls -1; }

echo "# Lab results, renaming many files on macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
for n in prepare order replace add clash; do echo "== $n $(date +%T)"; { echo; echo "## $n"; $n 2>&1; } | tee -a "$OUT"; cd "$SRC"; done
for f in "$SHOTS"/*.png; do sips -Z 1500 "$f" >/dev/null 2>&1; done
