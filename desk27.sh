#!/bin/bash
# Does a desktop full of files slow a Mac down? And what do Stacks, New Folder with Selection and hiding the items do with 300 of them?
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; UI=~/lab/ui; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "shots/$1.png" 2>/dev/null; sips -Z 1200 "shots/$1.png" >/dev/null 2>&1; }
echo "# A full desktop, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(sysctl -n machdep.cpu.brand_string), $(sysctl -n hw.ncpu) cores, $(($(sysctl -n hw.memsize)/1073741824)) GB, $(date -u +%F) ${GITHUB_SHA::7}" > "$OUT"
swiftc -O -o ~/lab/launch launch.swift; swiftc -O -o "$UI" ui.swift 2>&1 | grep error; mkdir -p ~/lab/pile; ls -la ~/Desktop | tee -a "$OUT"
cat > ~/lab/pile.py <<'P'
import os,zlib,struct,random
R=random.Random(5); d=os.path.expanduser('~/lab/pile/')
def png(i):
    w,h=900,600; c=[R.randrange(256) for _ in range(3)]; rows=b''.join(b'\0'+bytes((c[k]+(x*(k+1)+y*2)//5)%256 for x in range(w) for k in range(3)) for y in range(0,h,60)); full=b''.join(rows[j*(w*3+1):(j+1)*(w*3+1)]*60 for j in range(10))
    f=lambda t,b:struct.pack('>I',len(b))+t+b+struct.pack('>I',zlib.crc32(t+b)); return b'\x89PNG\r\n\x1a\n'+f(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+f(b'IDAT',zlib.compress(full,1))+f(b'IEND',b'')
def pdf(i):
    s=b'BT /F1 30 Tf 60 700 Td (Page %d) Tj ET'%i; o=[b'<</Type/Catalog/Pages 2 0 R>>',b'<</Type/Pages/Kids[3 0 R]/Count 1>>',b'<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>',b'<</Length %d>>stream\n'%len(s)+s+b'\nendstream',b'<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>']
    b=b'%PDF-1.4\n'; at=[]
    for n,x in enumerate(o): at.append(len(b)); b+=b'%d 0 obj'%(n+1)+x+b'endobj\n'
    p=len(b); return b+b'xref\n0 6\n0000000000 65535 f \n'+b''.join(b'%010d 00000 n \n'%a for a in at)+b'trailer<</Size 6/Root 1 0 R>>\nstartxref\n%d\n%%%%EOF'%p
for i in range(3000):
    k=i%5; n,b=(f'Screenshot 2026-{i%12+1:02}-{i%28+1:02} at 10.{i%60:02}.{i//60:02}.png',png(i)) if k<3 else (f'document ({i}).pdf',pdf(i)) if k==3 else (f'notes {i}.txt',b'Buy bread.\n'*9)
    open(d+f'{i:04} '+n,'wb').write(b)
P
python3 ~/lab/pile.py; du -sh ~/lab/pile >> "$OUT"
fill() { find ~/Desktop -mindepth 1 -maxdepth 1 ! -name '.*' -exec rm -rf {} +; [ "$1" -gt 0 ] && ls ~/lab/pile | head -"$1" | while read -r f; do echo "$HOME/lab/pile/$f"; done | tr '\n' '\0' | xargs -0 -n 200 -J % cp % ~/Desktop/; }
secs() { ps -o time= -p "$1" | awk -F'[:.]' '{print $1*60+$2+$3/100}'; }
APPS=(/System/Applications/TextEdit.app /Applications/Safari.app /System/Applications/Notes.app /System/Applications/Calendar.app)
limit 100 ~/lab/launch "${APPS[@]}" >/dev/null
echo "round: files | Finder after a restart: CPU seconds in the first 20 s, memory | WindowServer CPU seconds in the same time, memory | a Downloads window opens" >> "$OUT"
n=0; for c in 0 3000 300 0 300 3000 0; do n=$((n+1)); fill $c; sleep 15; W=$(pgrep -x WindowServer); w0=$(secs $W); killall Finder; sleep 20; F=$(pgrep -x Finder); w1=$(secs $W)
  echo "$n: $c | $(secs $F) s, $(footprint $F 2>/dev/null | grep -m1 -oE 'Footprint: [0-9.]+ [KMG]B') | $(echo "$w1 - $w0" | bc) s, $(sudo footprint $W 2>/dev/null | grep -m1 -oE 'Footprint: [0-9.]+ [KMG]B') | $(memory_pressure -Q 2>/dev/null | tail -1)" >> "$OUT"
  [ $n -le 3 ] && shot "round-$n-$c"; limit 90 ~/lab/launch "${APPS[@]}" | sed "s/^/$n: $c	/" >> "$OUT"; echo "round $n $(date +%T)"; done
echo "## Stacks" >> "$OUT"; fill 300; for f in ~/Desktop/*; do g="${f##*/}"; mv "$f" ~/Desktop/"${g#* }" 2>/dev/null; done; ls ~/Desktop | wc -l >> "$OUT"; sleep 6; shot desk-300
osascript -e 'tell application "Finder" to activate' -e 'tell application "Finder" to close windows'; sleep 2; "$UI" menus Finder > ~/lab/menus.txt; sed -n '/View/,/Go/p' ~/lab/menus.txt >> "$OUT"; sed -n '/^ *File/,/^ *Edit/p' ~/lab/menus.txt >> "$OUT"
"$UI" menu Finder '^Use Stacks' >> "$OUT"; sleep 6; shot stacks-kind; "$UI" menu Finder '^Date Added$' >> "$OUT"; sleep 6; shot stacks-date; "$UI" menu Finder '^Use Stacks' >> "$OUT"; sleep 4; shot stacks-off
echo "## Everything into one folder" >> "$OUT"; osascript -e 'tell application "Finder" to activate' -e 'tell application "Finder" to select every item of desktop' 2>&1 | tail -c 100 >> "$OUT"; sleep 2; "$UI" menus Finder | grep -i "with selection" >> "$OUT"; "$UI" menu Finder 'New Folder with Selection' >> "$OUT"; sleep 8; ls ~/Desktop | head >> "$OUT"; shot one-folder
"$UI" menus Finder | grep -i "^ *undo" >> "$OUT"; "$UI" key 6 c; sleep 8; echo "after undo: $(ls ~/Desktop | wc -l)" >> "$OUT"; shot undo
echo "## Hide the items" >> "$OUT"; open "x-apple.systempreferences:com.apple.Desktop-Settings.extension"; sleep 8; "$UI" dump "System Settings" 260 | grep -iE "item|desktop|widget|stage|wallpaper" >> "$OUT"; shot settings
defaults read com.apple.WindowManager >> "$OUT" 2>&1; defaults write com.apple.WindowManager StandardHideDesktopIcons -bool true; osascript -e 'tell application "System Settings" to quit'; sleep 4; shot hidden; ls ~/Desktop | wc -l >> "$OUT"
