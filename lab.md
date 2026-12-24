# Lab results, Other Users & Shared, macOS 15.8.3 (24H241), arm64, 2026-12-24 3aa715c

## prepare
accessibility: true
ProductName:		macOS
ProductVersion:		15.8.3
BuildVersion:		24H241
/Users:
total 0
drwxr-xr-x   5 root    admin   160 Dec 14 04:24 .
drwxr-xr-x  22 root    wheel   704 Nov  5 07:31 ..
-rw-r--r--   1 root    wheel     0 Nov  5 07:31 .localized
drwxr-x---+ 40 runner  staff  1280 Dec 24 22:19 runner
drwxrwxrwt   5 root    wheel   160 Dec 14 04:24 Shared

/Users/Shared:
total 0
drwxrwxrwt  5 root          wheel         160 Dec 14 04:24 .
drwxr-xr-x  5 root          admin         160 Dec 14 04:24 ..
-rw-r--r--  1 _mbsetupuser  _mbsetupuser    0 Dec 14 04:07 .betamigrated
-rw-r--r--  1 root          wheel           0 Nov  5 07:31 .localized
drwxr-xr-x  4 root          wheel         128 Dec 14 04:24 Relocated Items
 56K	/Users/Shared
 30G	/Users/runner
 56K	/Users/Shared
-- base, 22:21:04, settled after 45 s, free 47574999040
294.21 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | Developer | 1.97 GB | Documents | 14.27 GB | macOS | 18.75 GB | System Data | iCloud

## fill
2026-12-24 22:21:08.543 sysadminctl[2046:9269] Creating home directory at /Users/anna
creating home directories for (iad20-eo1214-8e4086d6-c4b0-440c-a832-139962e8675a-FE2B4A3616BF.local)
-- shared 1000 MiB, 22:22:02, settled after 31 s, free 46455197696
295.34 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.06 GB | macOS | 18.75 GB | System Data | iCloud
-- anna 2000 MiB, 22:22:52, settled after 21 s, free 44363104256
297.43 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | iCloud
-- old home folder 4000 MiB, 22:24:04, settled after 31 s, free 40171573248
301.62 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | iCloud
-- in Shared, but only anna may open it, 500 MiB, 22:24:40, settled after 20 s, free 39641772032
302.15 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | iCloud

## later
-- 6 minutes later, 22:31:09, settled after 18 s, free 39982723072
301.81 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.56 GB | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | 220.21 GB | iCloud
-- 12 minutes later, 22:37:14, settled after 24 s, free 39982022656
301.81 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | iCloud

## click
pressed Other Users & Shared: ok
pressed System Data: ok
du: /Users/anna/Movies: Permission denied
du: /Users/anna/Documents: Permission denied
du: /Users/anna/Downloads: Permission denied
du: /Users/Shared/annas: Permission denied
  0B	/Users/anna
3.9G	/Users/oldhome
 30G	/Users/runner
1.0G	/Users/Shared

## gone
2026-12-24 22:37:41.753 sysadminctl[29481:75995] AOSKit INFO: Disabling BTMM for user, no zone found for uid=502, usersToZones: (null)
-- account deleted, home folder kept, 22:38:15, settled after 23 s, free 40006070272
301.79 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.56 GB | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | 220.19 GB | iCloud
-- home folder deleted, 22:38:44, settled after 18 s, free 42103902208
299.69 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.56 GB | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | 218.09 GB | iCloud
-- all gone, 22:39:12, settled after 17 s, free 47869390848
293.91 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.56 GB | Developer | 1.97 GB | Documents | 14.27 GB | macOS | 18.75 GB | System Data | 213.36 GB | iCloud
