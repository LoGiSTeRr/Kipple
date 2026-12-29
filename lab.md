# Moving files to another disk, macOS 26.7.3 (25G342), 2026-12-29 9d828b2
accessibility: true
periodic: no such command; /etc/periodic: ls: /etc/periodic: No such file or directory 
/dev/disk8s1 on /Volumes/ExtAPFS (apfs, local, nodev, nosuid, journaled, noowners, mounted by runner)
/dev/disk9s1 on /Volumes/ExtFAT (exfat, local, nodev, nosuid, noowners, noatime, fskit, mounted by runner)
/dev/disk11s1 on /Volumes/Small (apfs, local, nodev, nosuid, journaled, noowners, mounted by runner)
## the folder: du 606 MB by du; free before 91199
- /Users/runner/Documents/Trip/photo.jpg: made Jun 15 10:00:00 2018, changed Jun 15 12:00:00 2019, tag (null), extras com.apple.metadata:_kMDItemUserTags com.apple.metadata:kMDItemFinderComment , size 5242880
after copy-fat: on ExtFAT: link to video;My.app;notes: draft.txt;photo.jpg;video copy.mov;video.mov;; original: 6 things
total 1239552
drwx------  1 runner  staff      32768 Dec 29 01:40 .
-rwx------  1 runner  staff       4096 Dec 29 01:41 ._.DS_Store
-rwx------  1 runner  staff       4096 Dec 29 01:41 ._photo.jpg
drwx------  1 runner  staff      32768 Jan  1  1970 ..
-rwx------@ 1 runner  staff       6148 Dec 29 01:40 .DS_Store
	com.apple.FinderInfo	       32 
lrwx------  1 runner  staff          9 Dec 29 01:40 link to video -> video.mov
drwx------  1 runner  staff      32768 Dec 29 01:40 My.app
-rwx------  1 runner  staff          3 Dec 29 01:40 notes: draft.txt
-rwx------@ 1 runner  staff    5242880 Jun 15  2019 photo.jpg
	com.apple.metadata:_kMDItemUserTags	      189 
	com.apple.metadata:kMDItemFinderComment	       47 
-rwx------  1 runner  staff  314572800 Dec 29 01:40 video copy.mov
-rwx------  1 runner  staff  314572800 Dec 29 01:40 video.mov
- /Volumes/ExtFAT/Trip/photo.jpg: made Jun 15 10:00:00 2018, changed Jun 15 12:00:00 2019, tag (null), extras com.apple.metadata:_kMDItemUserTags com.apple.metadata:kMDItemFinderComment , size 5242880
used on exFAT: 606 MB; hidden ._ files: 2
total 64
-rwx------  1 runner  staff  2 Dec 29 01:40 run
Finder's menu on Edit with Option:
   Paste Item
   Move Item Here
   Paste Item Exactly
after move-apfs: on ExtAPFS: link to video;My.app;notes: draft.txt;photo.jpg;video copy.mov;video.mov;; original: 1 things
- /Volumes/ExtAPFS/Trip/photo.jpg: made Jun 15 10:00:00 2018, changed Jun 15 12:00:00 2019, tag (null), extras com.apple.metadata:_kMDItemUserTags com.apple.metadata:kMDItemFinderComment , size 5242880
used on APFS: 606 MB; disk images: free on ExtAPFS 2255
free at home: 91178 before the move, 91426 after; in the Trash: 
after Command-Z: original: link to video;My.app;notes: draft.txt;photo.jpg;video copy.mov;video.mov; | on ExtAPFS: ls: /Volumes/ExtAPFS/Trip: No such file or directory;
## moving 1314 MB to a disk with 597 MB free
after small: on Small: ; original: 8 things
window Copy
  215,373 The item “Trip” can’t be copied because there isn’t enough free space.
  255,617 AXButton OK
window Small
  128,135 AXButton this button also has an action to zoom the window
  128,181 Small
  562,461 1 item, 626.1 MB available
window Documents
  91,322 Documents
  91,793 AXButton Share | Share the selected items
  91,834 AXButton Add Tags | Edit Tags
  98,926 AXButton Search
originals still there: link to video;My.app;notes: draft.txt;photo.jpg;second.mov;third.mov;video copy.mov;video.mov;
## deleting on the external disk
free on ExtFAT: 2465 before, 2465 after moving to the Trash; -rwx------  1 runner  staff   4096 Dec 29 01:43 ._501;drwx------  1 runner  staff  32768 Jan  1  1970 ..;drwx------@ 1 runner  staff  32768 Dec 29 01:43 501;
after emptying: 3070
done
