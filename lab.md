# Lab results, other accounts in Storage settings, macOS 26.7.3 (25G342), arm64, 2026-12-24 b66dd79

## first
accessibility: true
26.7.3
2026-12-24 22:58:38.417 sysadminctl[1302:7359] Creating home directory at /Users/anna
creating home directories for (iad20-eo1210-b424f536-5d87-4ed4-872d-ba5ef5607a63-AAED34B72EB5.local)
2.0G	/Users/anna
3.9G	/Users/oldhome
 29G	/Users/runner
1.5G	/Users/Shared
-- 1 Shared 1000, anna 2000, old home folder 4000, closed folder in Shared 500, 23:01:33, after 114 s, free 94817898496
246.91 GB of 343.07 GB used | Available  |  96.17 GB | Software Update Available, 1 new item  |  1 | Applications | 36.62 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 3.15 GB | macOS | 21.54 GB | System Data | 169.26 GB | iCloud

## minus
-- 2 without the closed folder in Shared, 23:03:11, after 87 s, free 95287238656
246.64 GB of 343.07 GB used | Available  |  96.43 GB | Software Update Available, 1 new item  |  1 | Applications | 36.62 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 3.15 GB | macOS | 21.54 GB | System Data | 168.99 GB | iCloud
-- 3 without the old home folder, 23:06:25, after 183 s, free 99474374656
242.46 GB of 343.07 GB used | Available  |  100.61 GB | Software Update Available, 1 new item  |  1 | Applications | 36.62 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 3.15 GB | macOS | 21.54 GB | System Data | 164.81 GB | iCloud

## gone
2026-12-24 23:06:25.829 sysadminctl[12607:37504] Deleting record for anna
anna
runner
Shared
-- 4 anna's account deleted, her folder kept, 23:07:40, after 64 s, free 99435257856
242.18 GB of 343.07 GB used | Available  |  100.89 GB | Software Update Available, 1 new item  |  1 | Applications | 36.62 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.54 GB | System Data | 166.63 GB | iCloud
storage services:
196 storagekitd
1788 amsondevicestor
after:
-- 5 the same, storage services started anew, 23:08:53, after 57 s, free 99466072064
242.22 GB of 343.07 GB used | Available  |  100.86 GB | Software Update Available, 1 new item  |  1 | Applications | 36.62 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.54 GB | System Data | 166.66 GB | iCloud
-- 6 anna's folder deleted, 23:10:08, after 65 s, free 101565263872
240.12 GB of 343.07 GB used | Available  |  102.96 GB | Software Update Available, 1 new item  |  1 | Applications | 36.62 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.54 GB | System Data | 164.56 GB | iCloud

## later
2026-12-24 23:10:11.444 sysadminctl[18808:52733] Creating home directory at /Users/bert
creating home directories for (iad20-eo1210-b424f536-5d87-4ed4-872d-ba5ef5607a63-AAED34B72EB5.local)
-- 7 new account bert with 3000, made after the first look, 23:12:36, after 119 s, free 98371751936
243.3 GB of 343.07 GB used | Available  |  99.77 GB | Software Update Available, 1 new item  |  1 | Applications | 36.62 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.55 GB | System Data | 167.75 GB | iCloud
storage services:
14967 storagekitd
after:
-- 8 the same, storage services started anew, 23:14:10, after 78 s, free 98382680064
243.29 GB of 343.07 GB used | Available  |  99.78 GB | Software Update Available, 1 new item  |  1 | Applications | 36.63 GB | Developer | 2.07 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 21.55 GB | System Data | 167.73 GB | iCloud
