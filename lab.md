# Lab results, a completely full disk, second round, a 3 GB disk image, macOS 26.7.3 (25G342), arm64, 2026-12-24
accessibility: true
- before: free 1192214528 bytes, available incl. purgeable 1192214528
- Finder, Move to Trash, with room: document file film1.mov of item 501 of item .Trashes of disk Small (exit 0)
- in the Trash: film1.mov 

### 2. Move to Trash in Finder, then Continue
- filled: free 33665024 bytes, available incl. purgeable 33665024
/Users/runner/work/Kipple/Kipple/full.sh: line 15: /Volumes/Small/new-11480.txt: No space left on device
- a new file: No space left
AXWindow [514,235] Trash
  AXImage [346,232] trash
  AXImage [354,242] alert
  AXStaticText [539,230] The item “film2.mov” will be deleted immediately. Are you sure you want to continue?
  AXButton [567,266] Stop
  AXButton [661,266] Continue
 AXButton [328,198] 
 AXButton [374,198] 
 AXButton [351,198] 
AXScrollArea [512,384] desktop
 AXGroup [512,384] desktop
  AXImage [958,71] Notes | Notes
  AXImage [958,183] Small | Small
- pressing Continue: pressed Continue: ok (exit 0)
exit 0
ls: /Volumes/Small/film2.mov: No such file or directory
- in the Trash: film1.mov 
- after: free 333672448 bytes, available incl. purgeable 333672448
- a new file: can be written

### 3. Option-Command-Delete in Finder
- filled: free 33640448 bytes, available incl. purgeable 33640448
/Users/runner/work/Kipple/Kipple/full.sh: line 15: /Volumes/Small/new-22743.txt: No space left on device
- a new file: No space left
- keys: no message (exit 0)
 AXStaticText [512,253] Are you sure you want to delete “film3.mov”?
 AXStaticText [512,303] This item will be deleted immediately. You can’t undo this action.
 AXButton [453,357] Cancel
 AXButton [571,357] Delete
 AXButton [68,107] 
 AXButton [114,107] this button also has an action to zoom the window
 AXButton [91,107] 
- pressing Delete: pressed Delete: ok (exit 0)
ls: /Volumes/Small/film3.mov: No such file or directory
- in the Trash: film1.mov 
- after: free 333647872 bytes, available incl. purgeable 333647872
- a new file: can be written

### 4. Copying a file off the full disk
- filled: free 33685504 bytes, available incl. purgeable 33685504
hello
- a new file: No space left
- cp to another disk: no message (exit 0)
-rw-r--r--  1 runner  staff  300000000 Dec 24 01:21 /Users/runner/lab/film4.mov
- Finder to another disk: document file film5.mov of folder own of folder lab of folder runner of folder Users of startup disk (exit 0)
total 585944
-rw-r--r--  1 runner  staff  300000000 Dec 24 01:20 film5.mov

### 6. An app moving to the Trash, the message
- app: FAILED: “film6.mov” couldn’t be moved to the trash because there isn’t enough space. [NSCocoaErrorDomain 640, NSOSStatusErrorDomain -34] (exit 0)
-rw-r--r--  1 runner  staff  300000000 Dec 24 01:20 /Volumes/Small/film6.mov
- in the Trash: film1.mov 
/Users/runner/work/Kipple/Kipple/full.sh: line 15: /Volumes/Small/new-14431.txt: No space left on device
- a new file: No space left

### 1. Emptying a Trash that already holds 300 MB
- filled: free 33685504 bytes, available incl. purgeable 33685504
hello
- a new file: No space left
- Finder menu, Empty Trash: menu Empty Trash…: ok (exit 0)
AXWindow [512,258] alert
 AXImage [434,193] full trash alert
 AXStaticText [512,265] Are you sure you want to permanently erase the items in the Trash?
 AXStaticText [512,307] You can’t undo this action.
 AXButton [453,345] Cancel
 AXButton [571,345] Empty Trash
AXWindow [512,309] Small
    AXList [512,325] icon view
       AXImage [147,160] fill | fill
       AXImage [317,160] new-28036.txt | new-28036.txt
       AXImage [487,160] film4.mov | film4.mov
       AXImage [657,160] film5.mov | film5.mov
       AXImage [827,160] film6.mov | film6.mov
       AXImage [147,254] new-29397.txt | new-29397.txt
       AXImage [317,254] new-5586.txt | new-5586.txt
       AXImage [487,254] new-8790.txt | new-8790.txt
    AXStaticText [506,541] 8 items, 33.7 MB available
    AXSlider [917,541] resize icon | 16
     AXValueIndicator [895,541] 16
 AXButton [68,107] 
 AXButton [114,107] this button also has an action to zoom the window
 AXButton [91,107] 
 AXImage [142,106] Macintosh HD
 AXStaticText [172,107] Small
AXScrollArea [512,384] desktop
 AXGroup [512,384] desktop
  AXImage [958,71] Notes | Notes
  AXImage [958,183] Small | Small
- pressing Empty Trash: pressed Empty Trash: ok (exit 0)
- in the Trash: 
- after: free 340701184 bytes, available incl. purgeable 340701184
- a new file: can be written
