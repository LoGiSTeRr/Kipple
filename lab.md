# Lab results, a disk that is completely full, macOS 26.7.3 (25G342), arm64, 2026-12-23

## external


### rm-small
bash: line 6: /Volumes/Full/fill/s0: No space left on device
- filled: free 33640448 bytes, available incl. purgeable 33640448; 0 one-line files fitted in at the end; df: 32852 KB free of 2097112
- writing a new file: bash: /Volumes/Full/new.txt: No space left on device (exit 1)
- rm of a 20 KB file: no message (exit 0)
- again, another: no message (exit 0)
- after: free 33685504 bytes, available incl. purgeable 33685504
- writing a new file: bash: line 0: echo: write error: No space left on device
hello (exit 1)

### rm-big
bash: line 6: /Volumes/Full/fill/s0: No space left on device
- filled: free 31338496 bytes, available incl. purgeable 31338496; 0 one-line files fitted in at the end; df: 30604 KB free of 2097112
- writing a new file: bash: /Volumes/Full/new.txt: No space left on device (exit 1)
- rm of a 100 MB file: no message (exit 0)
- after: free 136196096 bytes, available incl. purgeable 136196096
- writing a new file: no message (exit 0)

### empty-small
bash: line 6: /Volumes/Full/fill/s0: No space left on device
- filled: free 27144192 bytes, available incl. purgeable 27127808; 0 one-line files fitted in at the end; df: 26492 KB free of 2097112
- writing a new file: bash: /Volumes/Full/new.txt: No space left on device (exit 1)
- emptying a 20 KB file (: >): bash: /Volumes/Full/small/f1: No space left on device (exit 1)
- after: free 27144192 bytes, available incl. purgeable 27144192
- writing a new file: bash: /Volumes/Full/new2.txt: No space left on device (exit 1)

### empty-big
bash: line 6: /Volumes/Full/fill/s0: No space left on device
- filled: free 31346688 bytes, available incl. purgeable 31346688; 0 one-line files fitted in at the end; df: 30612 KB free of 2097112
- writing a new file: bash: /Volumes/Full/new.txt: No space left on device (exit 1)
- emptying a 100 MB file (: >): bash: /Volumes/Full/big1.bin: No space left on device (exit 1)
- then rm: no message (exit 0)
- after: free 136204288 bytes, available incl. purgeable 136204288
- writing a new file: no message (exit 0)

### truncate-big
bash: line 6: /Volumes/Full/fill/s0: No space left on device
- filled: free 33435648 bytes, available incl. purgeable 33419264; 0 one-line files fitted in at the end; df: 32636 KB free of 2097112
- writing a new file: bash: /Volumes/Full/new.txt: No space left on device (exit 1)
- truncate -s 0 on a 100 MB file: truncate: /Volumes/Full/big1.bin: No space left on device (exit 1)
-rw-r--r--  1 runner  staff  104857600 Dec 23 23:48 /Volumes/Full/big1.bin
- after: free 33435648 bytes, available incl. purgeable 33435648
- writing a new file: bash: /Volumes/Full/new2.txt: No space left on device (exit 1)

### remove
bash: line 6: /Volumes/Full/fill/s0: No space left on device
- filled: free 33443840 bytes, available incl. purgeable 33443840; 0 one-line files fitted in at the end; df: 32660 KB free of 2097112
- writing a new file: bash: /Volumes/Full/new.txt: No space left on device (exit 1)
- an app deleting it at once: removed (exit 0)
- after: free 138301440 bytes, available incl. purgeable 138301440
- writing a new file: no message (exit 0)

### trash
bash: line 6: /Volumes/Full/fill/s0: No space left on device
- filled: free 33640448 bytes, available incl. purgeable 33640448; 0 one-line files fitted in at the end; df: 32852 KB free of 2097112
- writing a new file: bash: /Volumes/Full/new.txt: No space left on device (exit 1)
- an app moving it to the Trash: FAILED: “big1.bin” couldn’t be moved to the trash because there isn’t enough space. [NSCocoaErrorDomain 640, NSOSStatusErrorDomain -34] (exit 0)
ls: /Volumes/Full/.Trashes: Permission denied
total 0
- after: free 33644544 bytes, available incl. purgeable 33644544
- writing a new file: bash: /Volumes/Full/new2.txt: No space left on device (exit 1)

### finder-trash
bash: line 6: /Volumes/Full/fill/s0: No space left on device
- filled: free 33640448 bytes, available incl. purgeable 33640448; 0 one-line files fitted in at the end; df: 32852 KB free of 2097112
- writing a new file: bash: /Volumes/Full/new.txt: No space left on device (exit 1)
- Finder, Move to Trash: 56:109: execution error: Finder got an error: AppleEvent timed out. (-1712) (exit 1)
- after: free 33644544 bytes, available incl. purgeable 33644544
- writing a new file: bash: /Volumes/Full/new2.txt: No space left on device (exit 1)

### finder-empty
bash: line 6: /Volumes/Full/fill/s0: No space left on device
- filled: free 31346688 bytes, available incl. purgeable 31330304; 0 one-line files fitted in at the end; df: 30596 KB free of 2097112
- writing a new file: bash: /Volumes/Full/new.txt: No space left on device (exit 1)
- Finder, Move to Trash: 56:109: execution error: Finder got an error: AppleEvent timed out. (-1712) (exit 1)
- Finder, Empty Trash: 56:67: execution error: Finder got an error: The operation can’t be completed. (-128) (exit 1)
- after: free 31346688 bytes, available incl. purgeable 31346688
- writing a new file: bash: /Volumes/Full/new2.txt: No space left on device (exit 1)

### clone
bash: line 6: /Volumes/Full/fill/s0: No space left on device
- filled: free 33640448 bytes, available incl. purgeable 33640448; 0 one-line files fitted in at the end; df: 32852 KB free of 2097112
- writing a new file: bash: /Volumes/Full/new.txt: No space left on device (exit 1)
- rm of a copy that shares its data: no message (exit 0)
- after: free 33644544 bytes, available incl. purgeable 33644544
- writing a new file: bash: /Volumes/Full/new2.txt: No space left on device (exit 1)

### folder
bash: line 6: /Volumes/Full/fill/s0: No space left on device
- filled: free 28192768 bytes, available incl. purgeable 28176384; 0 one-line files fitted in at the end; df: 27516 KB free of 2097112
- writing a new file: bash: /Volumes/Full/new.txt: No space left on device (exit 1)
- rm -r of a folder with 50 files: no message (exit 0)
- after: free 29233152 bytes, available incl. purgeable 29233152
- writing a new file: bash: /Volumes/Full/new2.txt: No space left on device (exit 1)

## startup

- removing the filling: no message (exit 0)
- before: free 99506507776 bytes, available incl. purgeable 100713595269
- swap: total = 0.00M  used = 0.00M  free = 0.00M  (encrypted)
reserve 97970507776: No space left on device got 0, resize ok
- with most of it reserved: free 99510665216 bytes, available incl. purgeable 100716855685
- Finder, copying a 40 GB file with about 1.5 GB free: document file film.mov of folder to of folder lab of folder runner of folder Users of startup disk (exit 0)
total 0
-rw-r--r--  1 runner  staff  42949672960 Dec 23 23:52 film.mov
- cp of a 40 GB file (stopped after 20 s): no message (exit 0)
bash: line 6: /Users/runner/lab/fill/s0: No space left on device
- filled: free 122114048 bytes, available incl. purgeable 850375045; 0 one-line files fitted in at the end; df: 119244 KB free of 335032320
- writing a new file: bash: /Users/runner/lab/new.txt: No space left on device (exit 1)
- Finder, Move to Trash, 200 MB: 56:117: execution error: Finder got an error: AppleEvent timed out. (-1712) (exit 1)
- after: free 849645568 bytes, available incl. purgeable 852533248
- Finder, Empty Trash: 56:67: execution error: Finder got an error: The operation can’t be completed. (-128) (exit 1)
- after: free 849776640 bytes, available incl. purgeable 852684800
- in the Trash: 0
bash: line 6: /Users/runner/lab/fill/s0: No space left on device
- filled: free 116584448 bytes, available incl. purgeable 119472128; 0 one-line files fitted in at the end; df: 113852 KB free of 335032320
- an app moving 200 MB to the Trash: FAILED: “big2.bin” couldn’t be moved to the trash because there isn’t enough space. [NSCocoaErrorDomain 640, NSOSStatusErrorDomain -34] (exit 0)
- after: free 116559872 bytes, available incl. purgeable 119447552
bash: line 6: /Users/runner/lab/fill/s0: No space left on device
- filled: free 122118144 bytes, available incl. purgeable 125005824; 0 one-line files fitted in at the end; df: 119256 KB free of 335032320
- an app deleting 200 MB at once: removed (exit 0)
- after: free 331321344 bytes, available incl. purgeable 334209024
bash: line 6: /Users/runner/lab/fill/s0: No such file or directory
- filled: free 99137282048 bytes, available incl. purgeable 99140096000; 0 one-line files fitted in at the end; df: 96813552 KB free of 335032320
- rm of a 20 KB file: no message (exit 0)
- rm of 200 MB: no message (exit 0)
- after: free 99348000768 bytes, available incl. purgeable 99350892544
bash: line 6: /Users/runner/lab/fill/s0: No space left on device
- filled: free 122122240 bytes, available incl. purgeable 125009920; 0 one-line files fitted in at the end; df: 119260 KB free of 335032320
- emptying 200 MB (: >): bash: /Users/runner/lab/own/big5.bin: No space left on device (exit 1)
- after: free 122089472 bytes, available incl. purgeable 124977152
bash: line 6: /Users/runner/lab/fill/s0: No space left on device
- filled: free 122138624 bytes, available incl. purgeable 125014016; 0 one-line files fitted in at the end; df: 119244 KB free of 335032320
- local snapshot with a full disk: Failed to create local snapshot
NOTE: local snapshots are considered purgeable and may be removed at any time by deleted(8).
POSIXError(_nsError: Error Domain=NSPOSIXErrorDomain Code=73 "RPC version wrong") (exit 73)
Snapshots for disk /:
- thinning: Failed to thin local snapshots!
POSIXError(_nsError: Error Domain=NSPOSIXErrorDomain Code=70 "Stale NFS file handle") (exit 70)
- after: free 122122240 bytes, available incl. purgeable 125005824
- at the end: free 98127077376 bytes, available incl. purgeable 98129952768
