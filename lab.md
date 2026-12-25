# Lab results, other accounts in Storage settings, macOS 27.0.1 (26A434), arm64, 2026-12-24 f184b4f

## first
accessibility: true
27.0.1
2026-12-24 23:51:25.238 sysadminctl[1453:7832] Creating home directory at /Users/anna
creating home directories for (iad20-fj925-654271e1-3a61-4c04-b452-084ebd07f56a-8249D0D18B80.local)
2.0G	/Users/anna
3.9G	/Users/oldhome
 29G	/Users/runner
1.5G	/Users/Shared
-- 1 Shared 1000, anna 2000, old home folder 4000, closed folder in Shared 500, 23:57:22, after 265 s, free 36071579648
165.49 GB of 203.49 GB used | Available  |  38 GB | AXButton Software Update Available  |  1 | Applications | 18.4 GB | Developer | 24.49 GB | Documents | 14.27 GB | Other Users & Shared | 3.15 GB | macOS | 26.95 GB | System Data | 77.96 GB | 78.23 GB

## minus
-- 2 without the closed folder in Shared, 23:58:36, after 63 s, free 36589936640
164.93 GB of 203.49 GB used | Available  |  38.56 GB | AXButton Software Update Available  |  1 | Applications | 18.4 GB | Developer | 24.49 GB | Documents | 14.27 GB | Other Users & Shared | 3.15 GB | macOS | 26.95 GB | System Data | 77.68 GB | 77.67 GB
-- 3 without the old home folder, 23:59:41, after 54 s, free 40779751424
160.74 GB of 203.49 GB used | Available  |  42.75 GB | AXButton Software Update Available  |  1 | Applications | 18.4 GB | Developer | 24.49 GB | Documents | 14.27 GB | Other Users & Shared | 3.15 GB | macOS | 26.95 GB | System Data | 73.48 GB

## gone
2026-12-24 23:59:42.672 sysadminctl[16622:46952] Deleting record for anna
anna
runner
Shared
-- 4 anna's account deleted, her folder kept, 00:00:53, after 60 s, free 40782196736
160.72 GB of 203.49 GB used | Available  |  42.77 GB | AXButton Software Update Available  |  1 | Applications | 18.4 GB | Developer | 24.49 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 26.95 GB | System Data | 75.58 GB | 75.56 GB
storage services:
230 storagekitd
1711 StorageSettings
1998 amsondevicestor
after:
-- 5 the same, storage services started anew, 00:02:08, after 59 s, free 40784216064
160.73 GB of 203.49 GB used | Available  |  42.76 GB | AXButton Software Update Available  |  1 | Applications | 18.4 GB | Developer | 24.49 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 26.95 GB | System Data | 75.57 GB
-- 6 anna's folder deleted, 00:02:38, after 19 s, free 42881671168
158.63 GB of 203.49 GB used | Available  |  44.85 GB | AXButton Software Update Available  |  1 | Applications | 18.07 GB | Developer | 24.49 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 26.95 GB | System Data | 73.8 GB

## later
2026-12-25 00:02:41.090 sysadminctl[22178:61098] Creating home directory at /Users/bert
creating home directories for (iad20-fj925-654271e1-3a61-4c04-b452-084ebd07f56a-8249D0D18B80.local)
-- 7 new account bert with 3000, made after the first look, 00:04:17, after 57 s, free 39697993728
161.81 GB of 203.49 GB used | Available  |  41.68 GB | AXButton Software Update Available  |  1 | Applications | 18.07 GB | Developer | 24.49 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 26.95 GB | System Data | 76.94 GB | 76.98 GB
storage services:
19197 storagekitd
after:
25662 storagekitd
-- 8 the same, storage services started anew, 00:04:52, after 18 s, free 39695409152
161.81 GB of 203.49 GB used | Available  |  41.68 GB | AXButton Software Update Available  |  1 | Applications | 18.07 GB | Developer | 24.49 GB | Documents | 14.27 GB | Other Users & Shared | 1.05 GB | macOS | 26.95 GB | System Data | 76.98 GB
