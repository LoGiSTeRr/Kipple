# Lab results, the almost full message, part 2, macOS 26.7.3, arm64, 2026-12-29 adf14fe
ProductName:		macOS ProductVersion:		26.7.3 BuildVersion:		25G342
program: /System/Library/PrivateFrameworks/StorageManagement.framework/Versions/A/Resources/diskspaced

## what it says about itself
2026-12-29 02:12:06.632 diskspaced[1416:7563] Domain: com.apple.diskspaced
Supported keys:
2026-12-29 02:12:06.633 diskspaced[1416:7563] debugLog (BOOL) - log additional debug information. Default: NO
2026-12-29 02:12:06.633 diskspaced[1416:7563] ---
2026-12-29 02:12:06.633 diskspaced[1416:7563] Commands:
removeAllNotifications - Removes all scheduled and delivered user notificiations.
almostb26.sh: line 5:  1419 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"

## words in it
@(#)PROGRAM:diskspaced  PROJECT:StorageManagement-1
debugLog
debugLog (BOOL) - log additional debug information. Default: NO
Interval since last user notification :%f
Interval since system update :%f
removeAllNotifications
removeAllNotifications - Removes all scheduled and delivered user notificiations.
STORAGE_CRITICALLY_LOW
STORAGE_CRITICALLY_LOW_INFO
timeIntervalSinceDate:
x-apple.systempreferences:com.apple.settings.Storage

## its job
com.apple.diskspaced.plist
{
  "EnablePressuredExit" => true
  "EnableTransactions" => true
  "Label" => "com.apple.diskspaced"
  "LimitLoadToSessionType" => [
    0 => "Aqua"
  ]
  "MachServices" => {
    "com.apple.diskspaced" => true
  }
  "Program" => "/System/Library/PrivateFrameworks/StorageManagement.framework/Resources/diskspaced"
}
gui/501/com.apple.diskspaced = {
	active count = 0
	path = /System/Library/LaunchAgents/com.apple.diskspaced.plist
	type = LaunchAgent
	state = not running

	program = /System/Library/PrivateFrameworks/StorageManagement.framework/Resources/diskspaced
	inherited environment = {
		SSH_AUTH_SOCK => /var/run/com.apple.launchd.GoBzTGQe53/Listeners
	}

	default environment = {
		PATH => /usr/bin:/bin:/usr/sbin:/sbin
	}

	environment = {
		OSLogRateLimit => 64
		MallocSpaceEfficient => 1
		XPC_SERVICE_NAME => com.apple.diskspaced
	}

	domain = gui/501 [100002]
	asid = 100002
	minimum runtime = 10
	base minimum runtime = 10
	exit timeout = 5
	runs = 0
	last exit code = (never exited)

	endpoints = {

## texts of the message
/System/Library/PrivateFrameworks/StorageManagement.framework/Versions/A/Resources/STMUIHelper.app/Contents/Resources/Localizable.loctable
/System/Library/PrivateFrameworks/StorageManagement.framework/Versions/A/Resources/STMUIHelper.app/Contents/Resources/InfoPlist.loctable
/System/Library/PrivateFrameworks/StorageManagement.framework/Versions/A/Resources/Localizable.loctable
/System/Library/PrivateFrameworks/StorageManagement.framework/Versions/A/XPCServices/CloudStorageHelper.xpc/Contents/Resources/InfoPlist.loctable
/System/Library/PrivateFrameworks/StorageManagement.framework/Versions/A/XPCServices/MessagesHelper.xpc/Contents/Resources/InfoPlist.loctable
    RECOMMENDATION_OPTIMIZE_ICLOUD_PHOTO_LIBRARY_MESSAGE_ALT = All full-resolution photos and videos will be stored in iCloud Photo Library and optimized versions will be kept on this Mac.
    RECOMMENDATION_CONFIRM_OPTIMIZE_ICLOUD_PHOTO_LIBRARY_TITLE = Do you want to optimize all photos and videos in iCloud?
    STORAGE_CRITICALLY_LOW = Your disk is almost full
    OperationTypeInstall_info = Additional %@ of disk space is required to install this file. You can manage disk space by removing items from the Storage section of About This Mac.
    RECOMMENDATION_ENABLE_ICLOUD_PHOTO_LIBRARY_MESSAGE = Store all photos and videos in iCloud Photo Library and save space by keeping optimized versions on this Mac when storage space is needed.
    RECOMMENDATION_OPTIMIZE_STORAGE_ACTION = Optimize…
    STORAGE_CRITICALLY_LOW_INFO = Save space by optimizing storage.
    ERROR_PREFLIGHT_MAY_NOT_FIT_MESSAGE = You can free up space by enabling other optimizations, or by removing files you no longer need.
    RECOMMENDATION_OPTIMIZE_ICLOUD_PHOTO_LIBRARY_MESSAGE = Store all photos and videos in iCloud Photo Library and save space by keeping optimized versions on this Mac when storage space is needed.
    OPEN_STMUI = Manage…
    RECOMMENDATION_ENABLE_ICLOUD_PHOTO_LIBRARY_MESSAGE_ALT = All full-resolution photos and videos will be stored in iCloud Photo Library and optimized versions will be kept on this Mac.
    RECOMMENDATION_OPTIMIZE_STORAGE_TITLE = Optimize Storage
    OperationTypeDownload_info = Additional %@ of disk space is required to download this file. You can manage disk space by removing items from the Storage section of About This Mac.
    RECOMMENDATION_CONFIRM_OPTIMIZE_STORAGE_CONFIRM = Optimize
    RECOMMENDATION_CONFIRM_ENABLE_ICLOUD_PHOTO_LIBRARY_MESSAGE = All full-resolution photos and videos will be stored in iCloud Photo Library. When storage space is low, only optimized photos and videos will be kept on this Mac. You can download the originals at an
    OperationTypeExport_info = Additional %@ of disk space is required to export this file. You can manage disk space by removing items from the Storage section of About This Mac.
    RECOMMENDATION_CONFIRM_OPTIMIZE_ICLOUD_PHOTO_LIBRARY_MESSAGE = All full-resolution photos and videos will be stored in iCloud Photo Library. When storage space is needed, only optimized photos and videos will be kept on this Mac. You can download the originals at
    RECOMMENDATION_CONFIRM_OPTIMIZE_STORAGE_TITLE = Do you want to optimize storage?
    RECOMMENDATION_STORE_IN_ICLOUD_MESSAGE = Store all files, photos, and messages in iCloud and save space by keeping only recent files and optimized photos on this Mac when storage space is needed.
    RECOMMENDATION_CONFIRM_OPTIMIZE_ICLOUD_DESKTOP_DOCUMENTS_TITLE = Do you want to optimize storage of files from iCloud?
    RECOMMENDATION_UPGRADE_STORAGE_TITLE = iCloud Storage is almost full.
    OperationTypeCopy_info = Additional %@ of disk space is required to copy this file. You can manage disk space by removing items from the Storage section of About This Mac.

## what is saved for it
2026-12-29 02:12:12.517 defaults[1464:7854] 
Domain com.apple.diskspaced does not exist
2026-12-29 02:12:12.530 defaults[1466:7858] 
Domain com.apple.diskspaced does not exist

## is anything silencing messages here
not running: Notification Center
not running: NotificationCenter
not running: UserNotificationCenter
/dev/disk2s5    327180 208237     98255    68% 1921151 1006138240    0%   /System/Volumes/Data

## try: level
almostb26.sh: line 5:  1583 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
not running: Notification Center
not running: NotificationCenter
not running: UserNotificationCenter
Timestamp               Ty Process[PID:TID]
2026-12-29 02:12:20.461 A  diskspaced[1583:20fe] (libsystem_secinit.dylib) AppSandbox
2026-12-29 02:12:20.485 Df diskspaced[1583:20fe] [com.apple.xpc:connection] [0x101549ee0] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 02:12:20.485 Df diskspaced[1583:20fe] [com.apple.xpc:connection] [0x101549ee0] listener failed to activate: xpc_error=[1: Operation not permitted]
2026-12-29 02:12:20.485 Df diskspaced[1583:20fe] [com.apple.xpc:connection] [0x101549ee0] invalidated after a failed init
2026-12-29 02:12:20.485 E  diskspaced[1583:20ff] [com.apple.diskspaced:] connection error: Connection invalid
2026-12-29 02:12:20.487 A  diskspaced[1583:20fe] (libsystem_info.dylib) Retrieve User by ID
2026-12-29 02:12:20.488 Df diskspaced[1583:20fe] [com.apple.xpc:connection] [0x10154cb90] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 02:12:20.488 Df diskspaced[1583:20ff] [com.apple.xpc:connection] [0x10154d0d0] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent

## try: interval
No matching processes belonging to you were found
almostb26.sh: line 5:  2782 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
not running: Notification Center
not running: NotificationCenter
not running: UserNotificationCenter
Timestamp               Ty Process[PID:TID]
2026-12-29 02:13:35.688 A  diskspaced[2778:32cc] (libsystem_secinit.dylib) AppSandbox
2026-12-29 02:13:35.714 A  diskspaced[2778:32cc] (libsystem_info.dylib) Retrieve User by ID
2026-12-29 02:13:35.731 Df diskspaced[2778:32cc] [com.apple.xpc:connection] [0x10106caf0] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 02:13:35.732 Df diskspaced[2778:32cc] [com.apple.xpc:connection] [0x10106df20] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 02:13:35.732 Df diskspaced[2778:32d4] [com.apple.xpc:connection] [0x10106e460] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent
2026-12-29 02:13:35.778 Df diskspaced[2782:32d7] [com.apple.xpc:connection] [0x10485dee0] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 02:13:35.778 Df diskspaced[2782:32d7] [com.apple.xpc:connection] [0x10485dee0] listener failed to activate: xpc_error=[1: Operation not permitted]
2026-12-29 02:13:35.778 Df diskspaced[2782:32d7] [com.apple.xpc:connection] [0x10485dee0] invalidated after a failed init
2026-12-29 02:13:35.779 E  diskspaced[2782:32d8] [com.apple.diskspaced:] connection error: Connection invalid
2026-12-29 02:13:35.780 Df diskspaced[2782:32d7] [com.apple.xpc:connection] [0x104860b90] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 02:13:35.781 Df diskspaced[2782:32d8] [com.apple.xpc:connection] [0x1048610d0] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent

## try: min
No matching processes belonging to you were found
almostb26.sh: line 5:  4514 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
not running: Notification Center
not running: NotificationCenter
not running: UserNotificationCenter
Timestamp               Ty Process[PID:TID]
2026-12-29 02:14:50.872 A  diskspaced[4510:4729] (libsystem_secinit.dylib) AppSandbox
2026-12-29 02:14:50.898 A  diskspaced[4510:4729] (libsystem_info.dylib) Retrieve User by ID
2026-12-29 02:14:50.900 Df diskspaced[4510:4729] [com.apple.xpc:connection] [0x100700af0] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 02:14:50.902 Df diskspaced[4510:4729] [com.apple.xpc:connection] [0x100701f20] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 02:14:50.902 Df diskspaced[4510:4731] [com.apple.xpc:connection] [0x100702460] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent
2026-12-29 02:14:50.909 Df diskspaced[4514:472f] [com.apple.xpc:connection] [0x1007a1ee0] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 02:14:50.912 Df diskspaced[4514:472f] [com.apple.xpc:connection] [0x1007a1ee0] listener failed to activate: xpc_error=[1: Operation not permitted]
2026-12-29 02:14:50.912 Df diskspaced[4514:472f] [com.apple.xpc:connection] [0x1007a1ee0] invalidated after a failed init
2026-12-29 02:14:50.913 E  diskspaced[4514:4734] [com.apple.diskspaced:] connection error: Connection invalid
2026-12-29 02:14:50.916 Df diskspaced[4514:472f] [com.apple.xpc:connection] [0x1007a4b90] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 02:14:50.917 Df diskspaced[4514:4734] [com.apple.xpc:connection] [0x1007a50d0] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent

## with little space
/dev/disk2s5    327180 303816      2677   100% 1873698 27416360    6%   /System/Volumes/Data
almostb26.sh: line 5: 19694 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
not running: Notification Center
not running: NotificationCenter
not running: UserNotificationCenter
Filtering the log data using "process == "diskspaced""
Timestamp               Ty Process[PID:TID]
2026-12-29 02:25:31.957 A  diskspaced[19691:d524] (libsystem_secinit.dylib) AppSandbox
2026-12-29 02:25:31.969 A  diskspaced[19694:d525] (libsystem_secinit.dylib) AppSandbox
2026-12-29 02:25:31.970 A  diskspaced[19691:d524] (libsystem_info.dylib) Retrieve User by ID
2026-12-29 02:25:31.973 Df diskspaced[19691:d524] [com.apple.xpc:connection] [0x104f60bf0] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 02:25:31.973 Df diskspaced[19691:d524] [com.apple.xpc:connection] [0x104f62020] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 02:25:31.974 Df diskspaced[19691:d526] [com.apple.xpc:connection] [0x104f62560] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent
2026-12-29 02:25:31.978 Df diskspaced[19694:d525] [com.apple.xpc:connection] [0x102d99fb0] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 02:25:31.978 Df diskspaced[19694:d525] [com.apple.xpc:connection] [0x102d99fb0] listener failed to activate: xpc_error=[1: Operation not permitted]
2026-12-29 02:25:31.978 Df diskspaced[19694:d525] [com.apple.xpc:connection] [0x102d99fb0] invalidated after a failed init
2026-12-29 02:25:31.978 E  diskspaced[19694:d528] [com.apple.diskspaced:] connection error: Connection invalid
2026-12-29 02:25:31.979 A  diskspaced[19694:d525] (libsystem_info.dylib) Retrieve User by ID
2026-12-29 02:25:31.979 Df diskspaced[19694:d525] [com.apple.xpc:connection] [0x102d9cc50] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 02:25:31.979 Df diskspaced[19694:d528] [com.apple.xpc:connection] [0x102d9d190] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent
2026-12-29 02:25:33.647 Df diskspaced[19691:d526] [com.apple.xpc:connection] [0x104f635f0] activating connection: mach=false listener=false peer=true name=com.apple.diskspaced.peer[405].0x104f635f0
2026-12-29 02:25:33.647 A  diskspaced[19691:d526] (CoreFoundation) Loading Preferences From System CFPrefsD
2026-12-29 02:25:33.655 Df diskspaced[19691:d526] [com.apple.xpc:connection] [0x8c6c5c280] activating connection: mach=true listener=true peer=false name=com.apple.usernotificationcenter.matching
2026-12-29 02:25:33.657 Df diskspaced[19691:d526] [com.apple.xpc:connection] [0x8c6c5c3c0] activating connection: mach=true listener=false peer=false name=com.apple.lsd.mapdb
2026-12-29 02:25:33.661 Df diskspaced[19691:d526] [com.apple.xpc:connection] [0x8c6c5c500] activating connection: mach=true listener=false peer=false name=com.apple.iconservices
2026-12-29 02:25:33.664 Df diskspaced[19691:d526] [com.apple.xpc:connection] [0x8c6c5c640] activating connection: mach=true listener=false peer=false name=com.apple.iconservices.store
2026-12-29 02:25:33.667 A  diskspaced[19691:d526] (TCC) TCCAccessRequest() IPC
2026-12-29 02:25:33.667 Df diskspaced[19691:d526] [com.apple.xpc:connection] [0x8c6c5c8c0] activating connection: mach=true listener=false peer=false name=com.apple.tccd.system
2026-12-29 02:25:33.677 Df diskspaced[19691:d526] [com.apple.xpc:connection] [0x8c6c5c8c0] invalidated after the last release of the connection object
2026-12-29 02:25:33.678 Df diskspaced[19691:d526] [com.apple.SkyLight:default] server port 0x0000390b, session port 0x0000390b
2026-12-29 02:25:33.687 Df diskspaced[19691:d526] [com.apple.xpc:connection] [0x8c6c5c8c0] activating connection: mach=true listener=false peer=false name=com.apple.coreservices.launchservicesd
2026-12-29 02:25:33.699 Df diskspaced[19691:d526] [com.apple.SkyLight:default] New connection 0x2f4a3 main
2026-12-29 02:25:33.700 Df diskspaced[19691:d526] [com.apple.AppKit:Appearance] Current system appearance, (HLTB: 1), (SLS: 0)
2026-12-29 02:25:33.702 Df diskspaced[19691:d526] [com.apple.xpc:connection] [0x8c6c5ca00] activating connection: mach=true listener=false peer=false name=com.apple.distributed_notifications@Uv3
2026-12-29 02:25:33.706 Df diskspaced[19691:d526] (libMobileGestalt.dylib) No persisted cache on this platform.
not running: Notification Center
not running: System Settings
AXWindow [511,368] Storage
     AXOutline [265,413] Sidebar
        AXStaticText [235,181] Sign in, with your Apple Account
        AXStaticText [257,241] Software Update Available, 1 new item | 1
        AXStaticText [203,290] Wi‑Fi
        AXStaticText [216,322] Bluetooth
        AXStaticText [212,354] Network
        AXStaticText [208,386] Energy
        AXStaticText [211,431] General
        AXStaticText [225,463] Accessibility
        AXStaticText [223,495] Appearance
        AXStaticText [236,527] Desktop & Dock
        AXStaticText [212,559] Displays
        AXStaticText [216,591] Menu Bar
        AXStaticText [197,623] Siri
        AXStaticText [214,655] Spotlight
        AXStaticText [217,687] Wallpaper
        AXStaticText [0,768] Notifications
        AXStaticText [0,768] Sound
        AXStaticText [0,768] Focus
        AXStaticText [0,768] Screen Time
        AXStaticText [0,768] Lock Screen
        AXStaticText [0,768] Privacy & Security
        AXStaticText [0,768] Login Password
        AXStaticText [0,768] Users & Groups
        AXStaticText [0,768] Internet Accounts
        AXStaticText [0,768] Game Center
        AXStaticText [0,768] iCloud
        AXStaticText [0,768] Wallet & Apple Pay
        AXStaticText [0,768] Keyboard
        AXStaticText [0,768] Mouse
        AXStaticText [0,768] Printers & Scanners
     AXScrollBar [364,408] 0
      AXValueIndicator [364,280] 0
      AXButton [356,154] 
      AXButton [356,154] 
      AXButton [364,532] 
      AXButton [364,157] 
     AXButton [183,131] Search
   AXSplitter [373,394] 223
       AXStaticText [446,128] Macintosh HD | Macintosh HD
       AXStaticText [753,128] 340.12 GB of 343.07 GB used
       AXUnknown [607,158] Calculating…
       AXUnknown [825,158] macOS
       AXUnknown [841,158] Available
      AXHeading [462,234] Recommendations
       AXStaticText [487,270] Store in iCloud
       AXStaticText [576,308] Store all files, photos, and messages in iCloud and save space by keeping only recent files and optimized photos on this Mac when storage space is needed.
       AXButton [781,271] Store in iCloud…
       AXStaticText [496,367] Optimize Storage

## Notifications settings: is there an entry for it
       AXButton [623,900] Tips, Desktop
/dev/disk2s5    327180 207022     99470    68% 1874954 1018581040    0%   /System/Volumes/Data
