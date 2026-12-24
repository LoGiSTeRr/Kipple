#!/bin/bash
# For the guide about freeing space without deleting anything: what Finder's Compress really saves for each kind of file, what
# macOS's own hidden compression does to an app and to code, and what HEIC and HEVC make of a photo and a video.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; SRC="$PWD"; W="$HOME/lab"; mkdir -p "$W" shots; export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
kb() { du -sk "$1" | cut -f1; }
line() { awk -v n="$1" -v a="$2" -v b="$3" 'BEGIN { printf "| %s | %.1f MB | %.1f MB | %.0f%% saved |\n", n, a*1024/1e6, b*1024/1e6, a ? (1-b/a)*100 : 0 }'; }
zipit() { ditto -c -k --sequesterRsrc --keepParent "$2" "$W/z.zip"; line "$1" "$(kb "$2")" "$(kb "$W/z.zip")"; rm -f "$W/z.zip"; }   # what Finder's Compress does
files() {
  sw_vers; mkdir -p "$W"/{jpg,heic,pdf,text,csv,wav,docx,png,mov}; local n=0
  find /System/Library/Desktop\ Pictures /System/Library/CoreServices "/System/Library/Screen Savers" \( -name "*.heic" -o -name "*.jpg" \) -size +500k 2>/dev/null | head -15 | while IFS= read -r f; do n=$((n+1)); sips -s format jpeg -s formatOptions 85 -Z 4032 "$f" --out "$W/jpg/$n.jpg" >/dev/null 2>&1; sips -s format heic -s formatOptions 60 "$W/jpg/$n.jpg" --out "$W/heic/$n.heic" >/dev/null 2>&1; sips -s format png -Z 1600 "$f" --out "$W/png/$n.png" >/dev/null 2>&1; done
  find /System/Library /Library -name "*.pdf" -size +100k 2>/dev/null | head -25 | while IFS= read -r f; do cp "$f" "$W/pdf/" 2>/dev/null; done
  cp -R /usr/share/man "$W/text/man" 2>/dev/null; log show --last 5m --style syslog > "$W/text/log.txt" 2>/dev/null
  python3 - "$W/csv/table.csv" <<'E'
import random, sys; random.seed(1)
with open(sys.argv[1], 'w') as f:
    for i in range(400000): f.write(f"{i},{random.randint(2015,2026)}-{random.randint(1,12):02}-{random.randint(1,28):02},{random.choice(['Berlin','Paris','London','Madrid','Rome'])},{random.random()*1000:.2f},{random.choice(['paid','open','late'])}\n")
E
  for i in 1 2 3 4; do say -o "$W/wav/speech$i.wav" --data-format=LEI16@44100 "This is a test recording number $i. It has a voice and some silence in it, like a lecture or an interview. $(head -c 1500 /usr/share/dict/words | tr '\n' ' ')"; done
  for i in 1 2 3; do head -c 60000 "$W/text/log.txt" > "$W/t.txt"; textutil -convert docx "$W/t.txt" -output "$W/docx/$i.docx"; done
  du -sh "$W"/*; }
compress() { echo "| Kind | Before | Zipped | |"; echo "|---|---|---|---|"
  zipit "Photos (JPEG)" "$W/jpg"; zipit "Photos (HEIC)" "$W/heic"; zipit "Pictures (PNG)" "$W/png"; zipit "PDFs that come with macOS" "$W/pdf"; zipit "Word files" "$W/docx"; zipit "Plain text and logs" "$W/text"; zipit "A table (CSV)" "$W/csv"; zipit "Sound without compression (WAV, speech)" "$W/wav"
  ls "$W/mov" | head -2; [ -n "$(ls "$W/mov")" ] && zipit "Video (H.264)" "$W/mov"; zipit "Safari's language files and code of one app (Xcode's git)" "$(xcode-select -p)/usr/libexec/git-core"; }
video() { # a short film with movement, made with ffmpeg, then Apple's own converter to HEVC
  limit 400 brew install ffmpeg >/dev/null 2>&1; limit 200 ffmpeg -v error -y -loop 1 -i "$W/jpg/1.jpg" -f lavfi -i "mandelbrot=size=1920x1080:rate=30" -filter_complex "[0]scale=1920:1080,setsar=1[a];[a][1]blend=all_mode=average,noise=alls=12:allf=t[v]" -map "[v]" -t 20 -c:v libx264 -crf 18 -preset fast -pix_fmt yuv420p "$W/mov/film.mp4"; ls -la "$W/mov"
  zipit "Video (H.264)" "$W/mov"; limit 300 avconvert --source "$W/mov/film.mp4" --preset PresetHEVC1920x1080 --output "$W/hevc.mov" 2>&1 | tail -1; line "The same video as HEVC, by macOS" "$(kb "$W/mov/film.mp4")" "$(kb "$W/hevc.mov")"; line "The same photos as HEIC, by macOS" "$(kb "$W/jpg")" "$(kb "$W/heic")"; }
hidden() { # the compression macOS uses for its own apps: files stay normal files
  limit 300 brew install --cask vlc firefox >/dev/null 2>&1; for a in "/Applications/VLC.app" "/Applications/Firefox.app"; do [ -e "$a" ] || continue; ditto --hfsCompression "$a" "$W/$(basename "$a")"; line "$(basename "$a"), hidden compression" "$(kb "$a")" "$(kb "$W/$(basename "$a")")"; codesign -v "$W/$(basename "$a")" 2>&1 | tail -1; done
  mkdir -p "$W/np" && cd "$W/np" && npm init -y >/dev/null 2>&1 && npm i next react react-dom typescript >/dev/null 2>&1; ditto --hfsCompression "$W/np/node_modules" "$W/nm"; line "node_modules, hidden compression" "$(kb "$W/np/node_modules")" "$(kb "$W/nm")"; cd "$SRC"; line "Text and logs, hidden compression" "$(kb "$W/text")" "$(ditto --hfsCompression "$W/text" "$W/text2"; kb "$W/text2")"; }
finder() { # does Compress keep the original, and how much more room does it need while it works
  mkdir -p ~/Desktop/F; cp "$W"/jpg/* ~/Desktop/F/; ls ~/Desktop; limit 60 osascript -e 'tell application "Finder" to activate' ; ditto -c -k --sequesterRsrc --keepParent ~/Desktop/F ~/Desktop/F.zip; ls -la ~/Desktop; }
echo "# Lab results, space without deleting, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d) ${GITHUB_SHA::7}" > "$OUT"
step() { echo "== $1 $(date +%T)"; { echo; echo "## $*"; echo; "$@" 2>&1; } | tee -a "$OUT"; cd "$SRC"; }
step files; step compress; step video; step hidden; step finder
