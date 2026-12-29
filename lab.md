# The almost full message, macOS 27.0.1 (26A434), 2026-12-29 d320f18
/dev/disk2s5       189  123        42    75% 1558290 442959040    0%   /System/Volumes/Data
Snapshots for disk /:
free MB wanted | free MB | time | what the notification says
30000 | 28858 | 00:24:55 | ;
20000 | 19817 | 00:26:58 | ;
15000 | 14884 | 00:28:31 | ;
12000 | 11985 | 00:29:46 | ;
10000 | 9899 | 00:31:15 | ;
8000 | 8000 | 00:32:26 | ;
6000 | 6000 | 00:33:38 | ;
5000 | 5000 | 00:34:39 | ;
4000 | 3999 | 00:35:39 | ;
3000 | 3000 | 00:36:46 | ;
2500 | 2496 | 00:37:41 | ;
2000 | 1985 | 00:38:36 | ;
1700 | 1700 | 00:39:31 | ;
1500 | 1500 | 00:40:23 | ;
1300 | 1300 | 00:41:16 | ;
1100 | 1110 | 00:42:09 | ;
1000 | 999 | 00:43:01 | ;
900 | 899 | 00:43:53 | ;
800 | 800 | 00:44:44 | ;
700 | 700 | 00:45:36 | ;
600 | 600 | 00:46:27 | ;
500 | 500 | 00:47:19 | ;
400 | 398 | 00:48:11 | ;
300 | 300 | 00:49:03 | ;
## trying to save something
a small file can still be saved
free again: 43706 MB
after making room: 
## what the log says
Filtering the log data using "(composedMessage CONTAINS[c] "disk space" OR composedMessage CONTAINS[c] "almost full" OR composedMessage CONTAINS[c] "low disk" OR process == "diskspaced" OR process == "deleted") AND (NOT composedMessage CONTAINS "XPC")"
2026-12-29 00:26:42.297 Df deleted[528:63b3] [com.apple.cache_delete:daemon] 139 PurgeableOperation _startOperation query path: SLOW for volume: <private>, info: {
    "CACHE_DELETE_QUERY_PATH" = SLOW;
2026-12-29 00:26:42.374 Df spotlightknowledged.updater[488:61eb] [com.apple.spotlightknowledge:FeatureMigrator] [HDBCutover] Disk space check: available=22621MB, total=203GB, threshold=1000MB, triggered=false
2026-12-29 00:26:43.470 Df deleted[528:63b3] [com.apple.cache_delete:daemon] <<<PurgeableOperation Result (spotlightknowledged.updater, query path: SLOW, u: 3, ET: 1.172765):
2026-12-29 00:26:43.479 Df deleted[528:63b3] [com.apple.cache_delete:daemon] CACHE_DELETE_QUERY_PATH : SLOW
2026-12-29 00:26:43.486 Df deleted[528:63b3] [com.apple.cache_delete:daemon] 	CACHE_DELETE_QUERY_PATH : SLOW
2026-12-29 00:26:48.473 Df deleted[528:1c2c] [com.apple.cache_delete:daemon]  processLowDiskVolume: CD_DESIRED_EVENT
2026-12-29 00:26:48.473 Df deleted[528:1c2c] [com.apple.cache_delete:daemon] skipping lowMediumPriority purge for volume: "<private>", freespace: 20807680000
2026-12-29 00:26:48.474 Df deleted[528:1c2c] [com.apple.cache_delete:daemon] Clearing delayed critical low disk activity for volume <private>
2026-12-29 00:26:48.475 Df deleted[528:1c2c] [com.apple.cache_delete:daemon] Clearing delayed comfort low disk activity for volume <private>
2026-12-29 00:26:48.476 Df deleted[528:1c2c] [com.apple.cache_delete:daemon] Broadcasting LowDisk Notification: (previous)1 -> (current)1
2026-12-29 00:26:48.502 E  deleted[528:1c2c] [com.apple.cache_delete:daemon] thresholds: cdVolume of CDDaemonRecentVolumeInfo is not of class CacheDeleteDaemonVolume
2026-12-29 00:26:48.749 Df deleted[528:645a] [com.apple.cache_delete:daemon] Sending notification: CACHE_DELETE_PURGEABLE_UPDATED
2026-12-29 00:26:55.044 Df deleted[528:63b3] [com.apple.cache_delete:daemon] <private> desiredNotifications: <private>
2026-12-29 00:27:34.690 Df deleted[528:742b] [com.apple.cache_delete:daemon] <<<PurgeableOperation Result (spotlightknowledged, query path: SLOW, u: 3, ET: 0.104001):
2026-12-29 00:27:40.473 Df deleted[528:742f] [com.apple.cache_delete:daemon] <<<PurgeableOperation Result (Finder, query path: SLOW, u: 3, ET: 0.018571):
2026-12-29 00:28:40.806 Df deleted[528:8855] [com.apple.xpc.activity:Client] _xpc_activity_dispatch: lower half, activity name com.apple.CacheDelete.daily (0x7af90d8fa0), seqno from top half was 0
2026-12-29 00:29:51.652 Df deleted[528:886f] [com.apple.cache_delete:daemon] caught VQ_NEARLOWDISK on "/System/Volumes/Data"
2026-12-29 00:29:51.656 Df deleted[528:886f] [com.apple.cache_delete:daemon]  processLowDiskVolume: CD_NEAR_LOW_DISK_EVENT
2026-12-29 00:29:52.504 Df deleted[528:886f] [com.apple.cache_delete:daemon] <private> CACHE_DELETE_EVENT_KEY : CD_NEAR_LOW_DISK_EVENT
2026-12-29 00:29:52.504 Df deleted[528:886f] [com.apple.cache_delete:daemon] <private> CACHE_DELETE_FS_PURGE_NOTIFY : {
2026-12-29 00:29:52.504 Df deleted[528:886f] [com.apple.cache_delete:daemon] CD_NEAR_LOW_DISK_EVENT Desirable purge callback: <private>
2026-12-29 00:29:52.504 Df deleted[528:886f] [com.apple.cache_delete:daemon] CACHE_DELETE_EVENT_KEY : CD_NEAR_LOW_DISK_EVENT
2026-12-29 00:29:52.504 Df deleted[528:886f] [com.apple.cache_delete:daemon] CACHE_DELETE_FS_PURGE_NOTIFY : {
2026-12-29 00:29:52.508 Df deleted[528:9d33] [com.apple.cache_delete:daemon] <private> fsPurgeNotify mountPoint: <private>
2026-12-29 00:29:52.536 Df deleted[528:9d33] [com.apple.cache_delete:daemon] <private> Notifying recipients with 41 directories
2026-12-29 00:29:52.536 Df deleted[528:9d33] [com.apple.cache_delete:daemon] Notifying services for "CACHE_DELETE_PURGE_NOTIFICATION", value: <private>
2026-12-29 00:29:52.729 Df deleted[528:9d33] [com.apple.cache_delete:daemon] <private> Notifying recipients with 42 directories
2026-12-29 00:29:58.162 Df deleted[528:9d31] [com.apple.runningboard:assertion] Notify termination observers of process exit
2026-12-29 00:30:00.801 Df deleted[528:9d4d] [com.apple.cache_delete:daemon] <private> No FS purge notification data in result
2026-12-29 00:30:00.801 Df deleted[528:9d4d] [com.apple.cache_delete:daemon] 2615 notifyRecipients
2026-12-29 00:30:00.801 Df deleted[528:9d4d] [com.apple.cache_delete:daemon] 2543 processPurgeNotification affected: <private>, service: <private>, notificationInfo: <private>, service.notificationOptions: (null)
2026-12-29 00:30:00.802 Df deleted[528:9d4d] [com.apple.cache_delete:daemon] 2583 processPurgeNotification affected volUUIDs: <private> service volUUIDs: <private>
2026-12-29 00:30:00.802 Df deleted[528:9d4d] [com.apple.cache_delete:daemon] 2586 processPurgeNotification notifying <private> with: <private>
2026-12-29 00:30:00.803 Df deleted[528:9d4d] [com.apple.cache_delete:daemon] 2596 processPurgeNotification notifying <private> with: <private>
2026-12-29 00:30:06.817 Df deleted[528:a0e3] [com.apple.cache_delete:daemon] 2599 notifyRecipients(unfiltered): notified serviceID: <private>, notifications: <private>
2026-12-29 00:30:10.412 Df deleted[528:a1b7] [com.apple.cache_delete:daemon] <private> Notifying recipients with 3 directories
2026-12-29 00:30:13.067 Df deleted[528:a04b] [com.apple.cache_delete:daemon] Begin delayed comfort low disk activity for volume <private>
2026-12-29 00:30:13.068 Df deleted[528:a04b] [com.apple.cache_delete:daemon] Broadcasting LowDisk Notification: (previous)1 -> (current)3
2026-12-29 00:30:13.069 Df deleted[528:a04b] [com.apple.xpc.activity:Client] xpc_activity_set_criteria, lower half: com.apple.cache_delete.ComfortPurge (0x7af91dd040), dict
2026-12-29 00:30:17.815 Df deleted[528:a04b] [com.apple.cache_delete:daemon] 2589 notifyRecipients(filtered by volume): notified serviceID: <private>, notifications: <private>
2026-12-29 00:30:19.452 Df deleted[528:9d4c] [com.apple.cache_delete:daemon] caught VQ_LOWDISK on "/System/Volumes/Data"
2026-12-29 00:30:19.455 Df deleted[528:9d4c] [com.apple.cache_delete:daemon]  processLowDiskVolume: CD_LOWDISK_EVENT
2026-12-29 00:30:19.495 Df deleted[528:9d4c] [com.apple.cache_delete:daemon] <private> CACHE_DELETE_EVENT_KEY : CD_LOWDISK_EVENT
2026-12-29 00:30:19.496 Df deleted[528:9d4c] [com.apple.cache_delete:daemon] CD_LOWDISK_EVENT Desirable purge callback: <private>
2026-12-29 00:30:19.497 Df deleted[528:9d4c] [com.apple.cache_delete:daemon] CACHE_DELETE_EVENT_KEY : CD_LOWDISK_EVENT
2026-12-29 00:30:23.337 Df deleted[528:9d4c] [com.apple.cache_delete:daemon] Purging /System/Volumes/Data to get above LOW_DISK (4464705536 bytes)
2026-12-29 00:30:23.559 Df deleted[528:9d4c] [com.apple.cache_delete:daemon] CD_LOWDISK_EVENT LOW_DISK purge callback: <private>
2026-12-29 00:30:23.569 Df deleted[528:a5b3] [com.apple.cache_delete:daemon] <private> Notifying recipients with 2 directories
2026-12-29 00:30:24.480 Df deleted[528:9d4c] [com.apple.cache_delete:daemon] Registering delayed critical low disk activity for volume <private>
2026-12-29 00:35:49.674 Df mds[123:ffef] [com.apple.spotlightserver:Volume] LOW DISK SPACE notification received (step 1)
2026-12-29 00:35:49.721 Df deleted[528:bc9d] [com.apple.cache_delete:daemon] caught VQ_VERYLOWDISK on "/System/Volumes/Data"
2026-12-29 00:35:49.724 Df deleted[528:102f8] [com.apple.cache_delete:daemon] caught VQ_LOWDISK on "/System/Volumes/Data"
2026-12-29 00:35:49.776 Df mds[123:1030c] [com.apple.spotlightserver:Volume] LOW DISK SPACE notification received (step 1)
2026-12-29 00:35:49.776 Df deleted[528:bc9d] [com.apple.cache_delete:daemon]  processLowDiskVolume: CD_VERYLOWDISK_EVENT
2026-12-29 00:35:49.812 Df deleted[528:10300] [com.apple.cache_delete:daemon] caught VQ_VERYLOWDISK on "/System/Volumes/Data"
2026-12-29 00:35:50.206 Df deleted[528:bc9d] [com.apple.cache_delete:daemon] <private> [Purge VERY_LOWDISK]: asking snapshot holders for 11508069171 bytes from <CacheDeleteDaemonVolume> at: /System/Volumes/Data [/dev/disk2s5 : apfs] freespace: 3309568000 (3.31
2026-12-29 00:35:50.303 Df deleted[528:bc9d] [com.apple.cache_delete:daemon] <private> CACHE_DELETE_EVENT_KEY : CD_VERYLOWDISK_EVENT
2026-12-29 00:35:50.303 Df deleted[528:bc9d] [com.apple.cache_delete:daemon] CD_VERYLOWDISK_EVENT Desirable purge callback: <private>
/System/Library/PrivateFrameworks/CacheDelete.framework/deleted
/System/Library/PrivateFrameworks/StorageManagement.framework/Resources/diskspaced
done
