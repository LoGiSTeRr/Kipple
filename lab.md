# Lab results, other accounts in Storage settings, macOS 15.8.3 (24H241), arm64, 2026-12-24 0f3f722

## first
accessibility: true
15.8.3
2026-12-24 23:30:14.476 sysadminctl[1222:6542] Creating home directory at /Users/anna
creating home directories for (iad20-gt1026-c484412e-950b-4a69-8a9c-06b01a72cd14-AA1196426D52.local)
2.0G	/Users/anna
3.9G	/Users/oldhome
 30G	/Users/runner
1.5G	/Users/Shared
-- 1 Shared 1000, anna 2000, old home folder 4000, closed folder in Shared 500, 23:33:21, after 128 s, free 39594049536
302.19 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.55 GB | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 3.15 GB | macOS | 18.75 GB | System Data | 218.5 GB | iCloud

## minus
-- 2 without the closed folder in Shared, 23:35:18, after 106 s, free 39897628672
301.88 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.84 GB | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 3.15 GB | macOS | 18.75 GB | System Data | 217.91 GB | iCloud
-- 3 without the old home folder, 23:37:54, after 145 s, free 44054630400
297.73 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.84 GB | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 3.15 GB | macOS | 18.75 GB | System Data | 213.76 GB | iCloud

## gone
2026-12-24 23:37:55.055 sysadminctl[11866:34780] AOSKit INFO: Disabling BTMM for user, no zone found for uid=502, usersToZones: (null)
anna
runner
Shared
-- 4 anna's account deleted, her folder kept, 23:40:38, after 153 s, free 42897129472
298.86 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.84 GB | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | 216.98 GB | iCloud
storage services:
193 storagekitd
1769 amsondevicestor
after:
-- 5 the same, storage services started anew, 23:41:20, after 26 s, free 44703875072
297.05 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.56 GB | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | 215.45 GB | iCloud
-- 6 anna's folder deleted, 23:41:47, after 16 s, free 46800322560
294.95 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.56 GB | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | 213.36 GB | iCloud

## later
2026-12-24 23:41:50.789 sysadminctl[18469:51251] Creating home directory at /Users/bert
creating home directories for (iad20-gt1026-c484412e-950b-4a69-8a9c-06b01a72cd14-AA1196426D52.local)
-- 7 new account bert with 3000, made after the first look, 23:42:50, after 31 s, free 43623669760
298.13 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.56 GB | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | 216.53 GB | iCloud
storage services:
16731 storagekitd
after:
-- 8 the same, storage services started anew, 23:43:22, after 16 s, free 43620069376
298.13 GB of 343.07 GB used | Software Update Available, 1 new item  |  1 | Applications | 45.56 GB | Developer | 1.97 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 18.75 GB | System Data | 216.54 GB | iCloud
