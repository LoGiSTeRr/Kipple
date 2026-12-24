# Lab results, how big is another account, macOS 27.0.1 (26A434), arm64, 2026-12-24 e1b9a2c

## prepare
accessibility: true
ProductName:		macOS
ProductVersion:		27.0.1
BuildVersion:		26A434
2026-12-24 22:50:04.100 sysadminctl[1443:7604] Creating home directory at /Users/anna
creating home directories for (sat12-dp148-a7c527b2-782d-49f4-9c69-3e7756b82e23-FA4613CA5D7F.local)
/Users:
total 0
drwxr-xr-x   6 root    admin   192 Dec 24 22:50 .
drwxr-xr-x  23 root    wheel   736 Sep 24 07:10 ..
-rw-r--r--   1 root    wheel     0 Sep 24 07:10 .localized
drwxr-x---+ 11 anna    staff   352 Dec 24 22:50 anna
drwxr-x---+ 40 runner  staff  1280 Dec 24 22:49 runner
drwxrwxrwt   5 root    wheel   160 Dec 24 22:50 Shared

/Users/anna:
total 0
drwxr-x---+ 11 anna  staff  352 Dec 24 22:50 .
drwxr-xr-x   6 root  admin  192 Dec 24 22:50 ..
-rw-------   1 anna  staff    3 Dec 24 22:50 .CFUserTextEncoding
drwx------+  3 anna  staff   96 Dec 24 22:50 Desktop
drwx------+  3 anna  staff   96 Dec 24 22:50 Documents
drwx------+  3 anna  staff   96 Dec 24 22:50 Downloads
drwx------+  9 anna  staff  288 Dec 24 22:50 Library
drwx------   4 anna  staff  128 Dec 24 22:50 Movies
drwx------+  3 anna  staff   96 Dec 24 22:50 Music
drwx------+  3 anna  staff   96 Dec 24 22:50 Pictures
drwxr-xr-x+  4 anna  staff  128 Dec 24 22:50 Public

/Users/Shared:
total 0
drwxrwxrwt  5 root    wheel  160 Dec 24 22:50 .
drwxr-xr-x  6 root    admin  192 Dec 24 22:50 ..
-rw-r--r--  1 runner  staff    0 Oct  5 04:19 .betamigrated
-rw-r--r--  1 root    wheel    0 Sep 24 07:10 .localized
drwxr-xr-x  3 runner  wheel   96 Dec 24 22:50 Games
-- base, 22:51:56, settled after 71 s, free 40867753984
160.69 GB of 203.49 GB used | Available  |  42.8 GB | Applications | Developer | 24.49 GB | Documents | 14.27 GB | Other Users & Shared | 3.49 GB | macOS | 26.95 GB | System Data

## terminal
-- in Terminal: cat "/Library/Application Support/com.apple.TCC/TCC.db" | wc -c; ls ~/Library/Safari | head -3
   81920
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
 29G	/Users/runner
1.0G	/Users/Shared
finished
-- in Terminal: sudo du -sh /Users/*
2.2G	/Users/anna
 29G	/Users/runner
1.0G	/Users/Shared
finished
-- in Terminal: sudo du -hd 1 /Users/anna | sort -rh
2.2G	/Users/anna
2.0G	/Users/anna/Movies
301M	/Users/anna/Library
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
  81,221 3 bytes
  199,23 Size:
  199,81 3 bytes (Zero bytes on disk) for 10 items
information window of folder Shared of folder Users of startup disk
-- Get Info Shared
  81,219 1.05 GB
  199,23 Size:
  199,81 1,048,576,000 bytes (1.05 GB on disk) for 3 items
100:105: execution error: Can’t make file "Macintosh HD:Users:Deleted Users" into type alias. (-1700)
-- Get Info Deleted Users

## shared
total 0
drwxrwxrwt  6 root    wheel  192 Dec 24 22:53 .
drwxr-xr-x  6 root    admin  192 Dec 24 22:50 ..
-rw-r--r--  1 runner  staff    0 Oct  5 04:19 .betamigrated
-rw-r--r--  1 root    wheel    0 Sep 24 07:10 .localized
drwxr-xr-x  3 anna    wheel   96 Dec 24 22:53 fromanna
drwxr-xr-x  3 runner  wheel   96 Dec 24 22:50 Games
-- another 700 MiB in Shared, from anna, readable, 22:57:08, settled after 210 s, free 39755882496
161.76 GB of 203.49 GB used | Available  |  41.73 GB | AXButton Software Update Available  |  1 | Applications | 18.07 GB | Developer | 24.49 GB | Documents | 14.27 GB | Other Users & Shared | 4.2 GB | macOS | 26.95 GB | System Data | 73.63 GB | 73.78 GB
total 3080568
drwxr-xr-x  3 root  admin          96 Dec 24 22:57 .
drwxr-xr-x  7 root  admin         224 Dec 24 22:57 ..
-rw------T  1 root  admin  1572864000 Dec 24 22:57 old.dmg
-- 1500 MiB in Deleted Users, 22:58:13, settled after 39 s, free 38154915840
163.35 GB of 203.49 GB used | Available  |  40.13 GB | AXButton Software Update Available  |  1 | Applications | 18.4 GB | Developer | 24.49 GB | Documents | 14.27 GB | Other Users & Shared | 5.77 GB | macOS | 26.95 GB | System Data | 73.45 GB | 73.47 GB
