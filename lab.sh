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




# Presses a button with one of these names (separated by |) wherever it is in an app's windows, and prints what it saw.
press() { osascript - "$1" "$2" <<'A' 2>&1 | head -3
on run argv
  set AppleScript's text item delimiters to "|"
  set names to text items of (item 2 of argv)
  tell application "System Events"
    if not (exists process (item 1 of argv)) then return "no process " & item 1 of argv
    tell process (item 1 of argv)
      set frontmost to true
      repeat with w in windows
        repeat with e in (entire contents of w)
          try
            if role of e is "AXButton" then
              set t to ""
              try
                set t to name of e as text
              end try
              if t is "missing value" or t is "" then set t to description of e as text
              repeat with n in names
                if t is (n as text) then
                  click e
                  return "pressed " & t
                end if
              end repeat
            end if
          end try
        end repeat
      end repeat
    end tell
  end tell
  return "nothing to press"
end run
A
}
buttons() { osascript - "$1" <<'A' 2>&1 | head -30
on run argv
  set out to ""
  tell application "System Events"
    if not (exists process (item 1 of argv)) then return "no process"
    tell process (item 1 of argv)
      repeat with w in windows
        set out to out & "window: " & (name of w as text) & linefeed
        repeat with e in (entire contents of w)
          try
            if role of e is in {"AXButton", "AXStaticText", "AXCheckBox"} then set out to out & (role of e as text) & " | " & (name of e as text) & " | " & (description of e as text) & " | " & (value of e as text) & linefeed
          end try
        end repeat
      end repeat
    end tell
  end tell
  return out
end run
A
}
shot() { screencapture -x "$SHOTS/$1.png" 2>/dev/null; }
export SHOTS="$PWD/shots"; mkdir -p "$SHOTS"
export -f press buttons shot

# The real names of the actions, filters and switches the Downloads guide mentions.
actions() {
  sw_vers; P=$(sudo find /System/Library/PrivateFrameworks/WorkflowKit.framework -name "WFActions.plist" 2>/dev/null | head -1); echo "$P"
  python3 - "$P" <<'P'
import plistlib, sys, json
d = plistlib.load(open(sys.argv[1], "rb"))
for k in ["is.workflow.actions.adjustdate", "is.workflow.actions.file.getfoldercontents", "is.workflow.actions.filter.files", "is.workflow.actions.file.move", "is.workflow.actions.showresult", "is.workflow.actions.previewdocument"]:
    a = d.get(k)
    print("\n###", k); print(json.dumps(a, default=str, indent=0)[:3500] if a else "not in the list")
print("\nAll file actions:", [k for k in d if "file" in k.lower()])
P
  sudo find /System/Library/PrivateFrameworks/ContentKit.framework /System/Library/PrivateFrameworks/WorkflowKit.framework -name "Localizable.strings" -o -name "*.loctable" 2>/dev/null | head
  for t in $(sudo find /System/Library/PrivateFrameworks/ContentKit.framework /System/Library/PrivateFrameworks/WorkflowKit.framework -name "*.loctable" 2>/dev/null); do
    python3 - "$t" <<'P'
import plistlib, sys, re
d = plistlib.load(open(sys.argv[1], "rb")); en = d.get("en") or d.get("en_US") or {}
for k, v in en.items():
    if isinstance(v, str) and re.search(r"is before|is after|Creation Date|in the last|Date Added|Replace Existing|already exists|Recursive|Run Immediately|When Locked|Adjusted Date|Move File|Show Content|Quick Look$|Filter Files", v): print(sys.argv[1].split("/")[-1], "|", k[:80], "|", v[:160])
P
  done
}

# Builds the guide's shortcut, imports it like a person would, runs it on a Downloads folder with old and new files.
shortcut() {
  mkdir -p "$HOME/Old Downloads"; cd "$HOME/Downloads"
  for n in old1.pdf old2.zip new1.pdf; do echo "$n" > "$n"; done; mkdir -p oldfolder newfolder; echo x > oldfolder/inside.txt
  SetFile -d "10/01/2026 10:00:00" -m "10/01/2026 10:00:00" old1.pdf old2.zip oldfolder; SetFile -d "01/02/2024 10:00:00" -m "01/02/2024 10:00:00" old1.pdf
  echo "an earlier file" > "$HOME/Old Downloads/old2.zip"
  date; for f in *; do echo "$f created $(stat -f %SB "$f"), changed $(stat -f %Sm "$f")"; done
  python3 - "$WORK" <<'P'
import plistlib, sys, uuid
w = sys.argv[1]
def ref(u, name): return {"Value": {"OutputUUID": u, "Type": "ActionOutput", "OutputName": name}, "WFSerializationType": "WFTextTokenAttachment"}
def make(path, last):
    a, b, c = (str(uuid.uuid4()).upper() for _ in range(3))
    acts = [
     {"WFWorkflowActionIdentifier": "is.workflow.actions.adjustdate", "WFWorkflowActionParameters": {"UUID": a, "WFAdjustOperation": "Subtract",
        "WFDuration": {"Value": {"Unit": "days", "Magnitude": "30"}, "WFSerializationType": "WFQuantityFieldValue"},
        "WFDate": {"Value": {"string": "\ufffc", "attachmentsByRange": {"{0, 1}": {"Type": "CurrentDate"}}}, "WFSerializationType": "WFTextTokenString"}}},
     {"WFWorkflowActionIdentifier": "is.workflow.actions.file.getfoldercontents", "WFWorkflowActionParameters": {"UUID": b,
        "WFFolder": {"fileLocation": {"relativeSubpath": "Downloads", "WFFileLocationType": "Home"}, "filename": "Downloads", "displayName": "Downloads"}}},
     {"WFWorkflowActionIdentifier": "is.workflow.actions.filter.files", "WFWorkflowActionParameters": {"UUID": c, "WFContentItemInputParameter": ref(b, "Contents of Folder"),
        "WFContentItemFilter": {"Value": {"WFActionParameterFilterPrefix": 1, "WFContentPredicateBoundedDate": False,
            "WFActionParameterFilterTemplates": [{"Operator": 0, "Property": "Creation Date", "Removable": True, "Values": {"Unit": 4, "Date": {"Value": {"OutputUUID": a, "Type": "ActionOutput", "OutputName": "Adjusted Date"}, "WFSerializationType": "WFTextTokenAttachment"}}}]},
          "WFSerializationType": "WFContentPredicateTableTemplate"}}}]
    acts += last(c)
    plistlib.dump({"WFWorkflowActions": acts, "WFWorkflowClientVersion": "2700.0.4", "WFWorkflowMinimumClientVersion": 900, "WFWorkflowMinimumClientVersionString": "900",
      "WFWorkflowIcon": {"WFWorkflowIconStartColor": 463140863, "WFWorkflowIconGlyphNumber": 59511}, "WFWorkflowTypes": [], "WFWorkflowInputContentItemClasses": [], "WFWorkflowImportQuestions": [],
      "WFWorkflowOutputContentItemClasses": [], "WFWorkflowHasOutputFallback": False}, open(path, "wb"), fmt=plistlib.FMT_BINARY)
make(f"{w}/Dry.plist", lambda c: [{"WFWorkflowActionIdentifier": "is.workflow.actions.output", "WFWorkflowActionParameters": {"WFOutput": {"Value": {"string": "\ufffc", "attachmentsByRange": {"{0, 1}": {"OutputUUID": c, "Type": "ActionOutput", "OutputName": "Files"}}}, "WFSerializationType": "WFTextTokenString"}}}])
make(f"{w}/Move.plist", lambda c: [{"WFWorkflowActionIdentifier": "is.workflow.actions.file.move", "WFWorkflowActionParameters": {"WFFile": ref(c, "Files"),
   "WFFolder": {"fileLocation": {"relativeSubpath": "Old Downloads", "WFFileLocationType": "Home"}, "filename": "Old Downloads", "displayName": "Old Downloads"}}}])
P
  for n in Dry Move; do cp "$WORK/$n.plist" "$WORK/$n-unsigned.shortcut"; shortcuts sign --mode anyone --input "$WORK/$n-unsigned.shortcut" --output "$WORK/$n.shortcut" 2>&1 | grep -v "Unrecognized attribute" | head -5; ls -la "$WORK/$n.shortcut"
    open "$WORK/$n.shortcut"; sleep 20; shot "import-$n-1"; buttons Shortcuts; press Shortcuts "Add Shortcut|Continue|Get Started"; sleep 6; press Shortcuts "Add Shortcut"; sleep 5; shot "import-$n-2"; done
  echo "Shortcuts now:"; shortcuts list
  for n in Dry Move; do echo; echo "== run $n"; ( perl -e 'alarm shift; exec @ARGV' 90 shortcuts run "$n" > "$WORK/$n.out" 2>&1; echo "exit $?" >> "$WORK/$n.out" ) &
    for i in 1 2 3 4; do sleep 8; shot "run-$n-$i"; for p in UserNotificationCenter "SiriNCService" "ShortcutsMacHelper" Shortcuts BackgroundShortcutRunner; do r=$(press "$p" "Always Allow|Allow|OK"); case "$r" in pressed*) echo "$p: $r";; esac; done; done; wait
    cat "$WORK/$n.out"; echo "Downloads:"; ls "$HOME/Downloads"; echo "Old Downloads:"; ls "$HOME/Old Downloads"; done
  echo "old2.zip in Old Downloads says: $(cat "$HOME/Old Downloads/old2.zip")"; ls -la "$HOME/Old Downloads" "$HOME/Downloads"
}

# Do files from a zip keep an old creation date?
zipdates() {
  mkdir -p "$WORK/z" && cd "$WORK/z"; echo hi > report.pdf; SetFile -d "03/05/2021 10:00:00" -m "03/05/2021 10:00:00" report.pdf; ditto -c -k report.pdf a.zip; zip -q b.zip report.pdf; rm report.pdf
  for z in a b; do open -a "Archive Utility" "$PWD/$z.zip"; sleep 8; ls -la; echo "$z.zip: created $(stat -f %SB "$z.zip"); unpacked: $(stat -f '%SN created %SB, changed %Sm' report.pdf)"; echo "added: $(mdls -name kMDItemDateAdded -raw report.pdf)"; rm -f report.pdf; done
}

own_src() { cat > "$WORK/own.c" <<'C'
#include <stdio.h>
#include <string.h>
#include <stdint.h>
#include <sys/attr.h>
#include <unistd.h>
#include <sys/stat.h>
int main(int n, char **v) { for (int i = 1; i < n; i++) { struct attrlist a; memset(&a, 0, sizeof a); a.bitmapcount = ATTR_BIT_MAP_COUNT; a.forkattr = 0x8 | 0x100 | 0x1000;
  struct { uint32_t len; int64_t priv; uint64_t cid; uint32_t refs; } __attribute__((packed, aligned(4))) b; memset(&b, 0, sizeof b);
  struct stat s; if (lstat(v[i], &s)) { perror(v[i]); continue; } int r = getattrlist(v[i], &a, &b, sizeof b, 0x20);
  printf("%10.1f MB on disk, %10.1f MB its own, clone id %llu, clones %u%s: %s\n", s.st_blocks * 512 / 1e6, b.priv / 1e6, (unsigned long long)b.cid, b.refs, r ? " (error)" : "", v[i]); } }
C
  clang -o "$WORK/own" "$WORK/own.c"; }
export -f own_src

# Photos and Music: does an import share its data with the file it came from?
imports() {
  own_src; mkdir -p "$WORK/pics" && cd "$WORK/pics"
  python3 - <<'P'
import os, struct, zlib
def png(p, w, h):
    raw = b"".join(b"\0" + os.urandom(w * 3) for _ in range(h))
    c = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    open(p, "wb").write(b"\x89PNG\r\n\x1a\n" + c(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + c(b"IDAT", zlib.compress(raw, 0)) + c(b"IEND", b""))
for i in (1, 2): png(f"photo{i}.png", 6000, 4000)
import wave
w = wave.open("song.wav", "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100); w.writeframes(os.urandom(120_000_000)); w.close()
P
  "$WORK/own" *.png song.wav; sync; echo "Free: $(free_mb) MB"
  open -a Photos; sleep 25; shot photos-1; buttons Photos; press Photos "Get Started|Continue|Not Now"; sleep 5; press Photos "Get Started|Continue|Not Now|Skip"; sleep 5; shot photos-2
  open -a Photos photo1.png photo2.png; sleep 20; shot photos-3; buttons Photos; press Photos "Import All New Items|Import 2 New Items|Import All New Photos|Import All"; sleep 40; shot photos-4
  local lib="$HOME/Pictures/Photos Library.photoslibrary"; echo "Library: $(size "$lib")"; find "$lib/originals" -type f -size +10M -print0 | xargs -0 "$WORK/own"; "$WORK/own" *.png; sync; echo "Free after Photos: $(free_mb) MB"
  open -a Music; sleep 20; shot music-1; buttons Music; press Music "Start Listening|Continue|Get Started|Agree"; sleep 5; press Music "Start Listening|Continue|Not Now|Agree"; sleep 5; shot music-2
  open -a Music song.wav; sleep 25; shot music-3
  find "$HOME/Music" -type f -size +10M -print0 | xargs -0 "$WORK/own"; "$WORK/own" song.wav; sync; echo "Free after Music: $(free_mb) MB"
}
export -f actions shortcut zipdates imports

echo "# Lab results, shortcuts and imports, macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m), $(date -u +%Y-%m-%d)" > "$OUT"
for e in actions:120 shortcut:480 zipdates:90 imports:480; do
  n=${e%%:*}; t=${e##*:}; echo "== $n"
  { echo; echo "## $n"; echo; LINES_MAX=200 perl -e 'alarm shift; exec @ARGV' "$t" bash -c "$n" 2>&1 || echo "(stopped or failed: $?)"; } | tee -a "$OUT"
  cd "$HOME"
done
