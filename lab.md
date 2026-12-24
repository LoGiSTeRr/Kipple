# Lab results, Other Users & Shared, macOS 26.7.3 (25G342), arm64, 2026-12-24 3aa715c

## prepare
accessibility: true
ProductName:		macOS
ProductVersion:		26.7.3
BuildVersion:		25G342
/Users:
total 0
drwxr-xr-x   5 root    admin   160 Dec 14 04:17 .
drwxr-xr-x  22 root    wheel   704 Nov  6 05:12 ..
-rw-r--r--   1 root    wheel     0 Nov  6 05:12 .localized
drwxr-x---+ 40 runner  staff  1280 Dec 24 22:25 runner
drwxrwxrwt   5 root    wheel   160 Dec 14 04:17 Shared

/Users/Shared:
total 0
drwxrwxrwt  5 root    wheel  160 Dec 14 04:17 .
drwxr-xr-x  5 root    admin  160 Dec 14 04:17 ..
-rw-r--r--  1 runner  staff    0 Dec 14 04:07 .betamigrated
-rw-r--r--  1 root    wheel    0 Nov  6 05:12 .localized
drwxr-xr-x  5 root    wheel  160 Dec 14 04:17 Relocated Items
 56K	/Users/Shared
 29G	/Users/runner
 56K	/Users/Shared
-- base, 22:29:24, settled after 189 s, free 102697279488
239.02 GB of 343.07 GB used | Available  |  104.06 GB | Software Update Available, 1 new item  |  1 | Applications | 36.29 GB | Developer | 2.07 GB | Documents | 14.27 GB | macOS | 21.54 GB | System Data | 164.85 GB | iCloud

## fill
2026-12-24 22:29:27.988 sysadminctl[5168:18025] Creating home directory at /Users/anna
creating home directories for (sjc20-bb661-3356944f-9d75-401c-be61-47f9295a7115-36065E1E34C3.local)
-- shared 1000 MiB, 22:30:43, settled after 56 s, free 101611171840
240.11 GB of 343.07 GB used | Available  |  102.96 GB | Software Update Available, 1 new item  |  1 | Applications | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.54 GB | System Data | iCloud
-- anna 2000 MiB, 22:31:40, settled after 23 s, free 99510226944
242.22 GB of 343.07 GB used | Available  |  100.85 GB | Software Update Available, 1 new item  |  1 | Applications | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.54 GB | System Data | iCloud
-- old home folder 4000 MiB, 22:32:56, settled after 27 s, free 95292071936
246.43 GB of 343.07 GB used | Available  |  96.64 GB | Software Update Available, 1 new item  |  1 | Applications | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.54 GB | System Data | iCloud
-- in Shared, but only anna may open it, 500 MiB, 22:36:01, settled after 170 s, free 94617604096
247.08 GB of 343.07 GB used | Available  |  95.99 GB | Software Update Available, 1 new item  |  1 | Applications | 36.29 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.54 GB | System Data | 171.86 GB | iCloud

## later
-- 6 minutes later, 22:42:43, settled after 31 s, free 94704541696
246.97 GB of 343.07 GB used | Available  |  96.1 GB | Software Update Available, 1 new item  |  1 | Applications | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.54 GB | System Data | iCloud
-- 12 minutes later, 22:48:44, settled after 19 s, free 94701764608
246.98 GB of 343.07 GB used | Available  |  96.1 GB | Software Update Available, 1 new item  |  1 | Applications | 36.29 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.54 GB | System Data | 171.76 GB | iCloud

## click
pressed Other Users & Shared: ok
pressed System Data: ok
du: /Users/anna/Movies: Permission denied
du: /Users/anna/Documents: Permission denied
du: /Users/anna/Downloads: Permission denied
du: /Users/Shared/annas: Permission denied
  0B	/Users/anna
3.9G	/Users/oldhome
 29G	/Users/runner
1.0G	/Users/Shared

## gone
2026-12-24 22:49:14.570 sysadminctl[42103:105054] Deleting record for anna
-- account deleted, home folder kept, 22:49:44, settled after 19 s, free 94731042816
246.95 GB of 343.07 GB used | Available  |  96.13 GB | Software Update Available, 1 new item  |  1 | Applications | 36.29 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.54 GB | System Data | 171.72 GB | iCloud
-- home folder deleted, 22:50:15, settled after 20 s, free 96830242816
244.85 GB of 343.07 GB used | Available  |  98.23 GB | Software Update Available, 1 new item  |  1 | Applications | 36.29 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.54 GB | System Data | 169.62 GB | iCloud
-- all gone, 22:50:45, settled after 19 s, free 102596694016
239.07 GB of 343.07 GB used | Available  |  104 GB | Software Update Available, 1 new item  |  1 | Applications | 36.29 GB | Developer | 2.07 GB | Documents | 14.27 GB | macOS | 21.54 GB | System Data | 164.9 GB | iCloud
