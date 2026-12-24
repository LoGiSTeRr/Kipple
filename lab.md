# Lab results, how big is another account, macOS 15.8.3 (24H241), arm64, 2026-12-24 e1b9a2c

## prepare
accessibility: true
ProductName:		macOS
ProductVersion:		15.8.3
BuildVersion:		24H241
2026-12-24 22:49:56.835 sysadminctl[1360:7036] Creating home directory at /Users/anna
creating home directories for (sjc22-bm209-a6b823bd-5437-4d20-82a0-b089fd0ed70c-D648E952F947.local)
/Users:
total 0
drwxr-xr-x   6 root    admin   192 Dec 24 22:49 .
drwxr-xr-x  22 root    wheel   704 Nov  5 07:31 ..
-rw-r--r--   1 root    wheel     0 Nov  5 07:31 .localized
drwxr-x---+ 11 anna    staff   352 Dec 24 22:49 anna
drwxr-x---+ 40 runner  staff  1280 Dec 24 22:49 runner
drwxrwxrwt   6 root    wheel   192 Dec 24 22:49 Shared

/Users/anna:
total 0
drwxr-x---+ 11 anna  staff  352 Dec 24 22:49 .
drwxr-xr-x   6 root  admin  192 Dec 24 22:49 ..
-rw-------   1 anna  staff    3 Dec 24 22:49 .CFUserTextEncoding
drwx------+  3 anna  staff   96 Dec 24 22:49 Desktop
drwx------+  3 anna  staff   96 Dec 24 22:49 Documents
drwx------+  3 anna  staff   96 Dec 24 22:49 Downloads
drwx------+ 26 anna  staff  832 Dec 24 22:50 Library
drwx------   4 anna  staff  128 Dec 24 22:50 Movies
drwx------+  3 anna  staff   96 Dec 24 22:49 Music
drwx------+  3 anna  staff   96 Dec 24 22:49 Pictures
drwxr-xr-x+  4 anna  staff  128 Dec 24 22:49 Public

/Users/Shared:
total 0
drwxrwxrwt  6 root          wheel         192 Dec 24 22:49 .
drwxr-xr-x  6 root          admin         192 Dec 24 22:49 ..
-rw-r--r--  1 _mbsetupuser  _mbsetupuser    0 Dec 14 04:07 .betamigrated
-rw-r--r--  1 root          wheel           0 Nov  5 07:31 .localized
drwxr-xr-x  3 runner        wheel          96 Dec 24 22:49 Games
drwxr-xr-x  4 root          wheel         128 Dec 14 04:24 Relocated Items
-- base, 22:51:46, settled after 80 s, free 44128227328
297.66 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 3.49 GB | macOS | 18.75 GB | System Data | iCloud

## terminal
-- in Terminal: cat "/Library/Application Support/com.apple.TCC/TCC.db" | wc -c; ls ~/Library/Safari | head -3
   65536
IgnoredSiriSuggestedSites.db
IgnoredSiriSuggestedSites.db-shm
IgnoredSiriSuggestedSites.db-wal
finished
-- in Terminal: du -sh /Users/*
du: /Users/anna/Music: Permission denied
du: /Users/anna/Pictures: Permission denied
du: /Users/anna/Desktop: Permission denied
du: /Users/anna/Library: Permission denied
du: /Users/anna/Public/Drop Box: Permission denied
du: /Users/anna/Movies: Permission denied
du: /Users/anna/Documents: Permission denied
du: /Users/anna/Downloads: Permission denied
  0B	/Users/anna
 30G	/Users/runner
1.0G	/Users/Shared
finished
-- in Terminal: sudo du -sh /Users/*
2.2G	/Users/anna
 30G	/Users/runner
1.0G	/Users/Shared
finished
-- in Terminal: sudo du -hd 1 /Users/anna | sort -rh
2.2G	/Users/anna
2.0G	/Users/anna/Movies
300M	/Users/anna/Library
  0B	/Users/anna/Public
  0B	/Users/anna/Pictures
  0B	/Users/anna/Music
  0B	/Users/anna/Downloads
  0B	/Users/anna/Documents
  0B	/Users/anna/Desktop
finished

## info
information window of folder anna of folder Users of startup disk
-- Get Info anna
  71,221 3 bytes
  189,23 Size:
  189,81 3 bytes (Zero bytes on disk) for 10 items
information window of folder Shared of folder Users of startup disk
-- Get Info Shared
  71,219 1.05 GB
  189,23 Size:
  189,81 1,049,130,621 bytes (1.05 GB on disk) for 19 items
100:105: execution error: Can’t make file "Macintosh HD:Users:Deleted Users" into type alias. (-1700)
-- Get Info Deleted Users

## shared
total 16
drwxrwxrwt  8 root          wheel          256 Dec 24 22:52 .
drwxr-xr-x  6 root          admin          192 Dec 24 22:49 ..
-rw-r--r--  1 _mbsetupuser  _mbsetupuser     0 Dec 14 04:07 .betamigrated
-rw-r--r--@ 1 runner        wheel         6148 Dec 24 22:52 .DS_Store
-rw-r--r--  1 root          wheel            0 Nov  5 07:31 .localized
drwxr-xr-x  3 anna          wheel           96 Dec 24 22:52 fromanna
drwxr-xr-x  3 runner        wheel           96 Dec 24 22:49 Games
drwxr-xr-x  4 root          wheel          128 Dec 14 04:24 Relocated Items
-- another 700 MiB in Shared, from anna, readable, 22:53:44, settled after 37 s, free 43252584448
298.54 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 4.22 GB | macOS | 18.75 GB | System Data | iCloud
total 3081616
drwxr-xr-x  3 root  admin          96 Dec 24 22:53 .
drwxr-xr-x  7 root  admin         224 Dec 24 22:53 ..
-rw------T  1 root  admin  1572864000 Dec 24 22:54 old.dmg
-- 1500 MiB in Deleted Users, 22:54:51, settled after 39 s, free 41675898880
300.11 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 5.79 GB | macOS | 18.75 GB | System Data | iCloud
