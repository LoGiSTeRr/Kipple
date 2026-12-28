#!/bin/bash
# A desktop with 3,000 files: which way of tidying gives Finder's memory back? Stacks, hiding the items, one folder. And a folder made from a stack.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; UI=~/lab/ui; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
shot() { screencapture -x "shots/$1.png" 2>/dev/null; sips -Z 1300 "shots/$1.png" >/dev/null 2>&1; }
echo "# A full desktop, part 2, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(sysctl -n machdep.cpu.brand_string), $(($(sysctl -n hw.memsize)/1073741824)) GB, $(date -u +%F) ${GITHUB_SHA::7}" > "$OUT"
swiftc -O -o "$UI" ui.swift 2>&1 | grep error; mkdir -p ~/lab/pile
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
m() { killall Finder; sleep 25; local F; F=$(pgrep -x Finder); echo "$1 | files on the desktop: $(find ~/Desktop -mindepth 1 -maxdepth 1 ! -name '.*' | wc -l | tr -d ' ') | Finder $(footprint $F 2>/dev/null | grep -m1 -oE 'Footprint: [0-9.]+ [KMG]B'), $(secs $F) s of work in 25 s" >> "$OUT"; shot "$2"; }
stacks() { osascript -e 'tell application "Finder" to activate' -e 'tell application "Finder" to close windows'; sleep 1; "$UI" menu Finder '^Use Stacks' >> "$OUT"; sleep 6; }
fill 0; sleep 10; m "empty" empty
fill 100; sleep 10; m "100 files" files-100
fill 1000; sleep 10; m "1,000 files" files-1000
fill 3000; sleep 15; m "3,000 files" files-3000
stacks; m "3,000 files, Stacks on" stacks-3000
stacks; m "3,000 files, Stacks off again" stacks-off
defaults write com.apple.WindowManager StandardHideDesktopIcons -bool true; sleep 3; m "3,000 files, hidden in Settings" hidden-3000
defaults delete com.apple.WindowManager StandardHideDesktopIcons; sleep 3; m "3,000 files, shown again" shown-3000
mkdir ~/Desktop/Old; find ~/Desktop -mindepth 1 -maxdepth 1 -type f ! -name '.*' -print0 | xargs -0 -n 400 -J % mv % ~/Desktop/Old/; sleep 5; m "3,000 files in one folder on the desktop" folder-3000
echo "## a folder from a stack" >> "$OUT"; rm -rf ~/Desktop/Old; fill 60; sleep 8; stacks; shot stack-60; "$UI" dump Finder 80 | head -40 >> "$OUT"
W=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' | awk -F', ' '{print $3}'); X=$((W-50)); "$UI" rclick $X 150; sleep 3; shot stack-menu; "$UI" type "New Folder"; sleep 1; "$UI" key 36; sleep 5; shot stack-folder; ls ~/Desktop | head -5 >> "$OUT"; echo "things on the desktop: $(ls ~/Desktop | wc -l)" >> "$OUT"; ls ~/Desktop/New* | head -4 >> "$OUT"; "$UI" key 6 c; sleep 5; echo "after undo: $(ls ~/Desktop | wc -l)" >> "$OUT"
echo done >> "$OUT"
