# Lab results, the almost full message, part 2, macOS 27.0.1, arm64, 2026-12-29 adf14fe
ProductName:		macOS ProductVersion:		27.0.1 BuildVersion:		26A434
program: /System/Library/PrivateFrameworks/StorageManagement.framework/Versions/A/Resources/diskspaced

## what it says about itself
2026-12-29 01:08:02.265 diskspaced[1567:8070] Domain: com.apple.diskspaced
Supported keys:
2026-12-29 01:08:02.266 diskspaced[1567:8070] debugLog (BOOL) - log additional debug information. Default: NO
2026-12-29 01:08:02.266 diskspaced[1567:8070] ---
2026-12-29 01:08:02.266 diskspaced[1567:8070] Commands:
removeAllNotifications - Removes all scheduled and delivered user notificiations.
almostb27.sh: line 5:  1570 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"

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
		SSH_AUTH_SOCK => /var/run/com.apple.launchd.bllDVtLYLA/Listeners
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
Error: Domain 'com.apple.diskspaced' not found.
Error: Domain 'com.apple.diskspaced' not found.

## is anything silencing messages here
not running: Notification Center
not running: NotificationCenter
not running: UserNotificationCenter
/dev/disk2s5    194060 125999     43252    75% 1558587 442907920    0%   /System/Volumes/Data

## try: level
almostb27.sh: line 5:  1768 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
not running: Notification Center
not running: NotificationCenter
not running: UserNotificationCenter
Timestamp               Ty Process[PID:TID]
2026-12-29 01:08:16.228 A  diskspaced[1768:2333] (libsystem_secinit.dylib) AppSandbox
2026-12-29 01:08:16.246 Df diskspaced[1768:2333] [com.apple.xpc:connection] [0x1011b8f60] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 01:08:16.247 Df diskspaced[1768:2333] [com.apple.xpc:connection] [0x1011b8f60] listener failed to activate: xpc_error=[1: Operation not permitted]
2026-12-29 01:08:16.247 Df diskspaced[1768:2333] [com.apple.xpc:connection] [0x1011b8f60] invalidated after a failed init
2026-12-29 01:08:16.247 E  diskspaced[1768:2334] [com.apple.diskspaced:] connection error: Connection invalid
2026-12-29 01:08:16.248 A  diskspaced[1768:2333] (libsystem_info.dylib) Retrieve User by ID
2026-12-29 01:08:16.248 Df diskspaced[1768:2333] [com.apple.xpc:connection] [0x1011bc160] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 01:08:16.249 Df diskspaced[1768:2334] [com.apple.xpc:connection] [0x1011bc6a0] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent

## try: interval
almostb27.sh: line 5:  3361 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
not running: Notification Center
not running: NotificationCenter
not running: UserNotificationCenter
Timestamp               Ty Process[PID:TID]
2026-12-29 01:09:31.450 A  diskspaced[3361:37b0] (libsystem_secinit.dylib) AppSandbox
2026-12-29 01:09:31.471 Df diskspaced[3361:37b0] [com.apple.xpc:connection] [0x102b10f60] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 01:09:31.471 Df diskspaced[3361:37b0] [com.apple.xpc:connection] [0x102b10f60] listener failed to activate: xpc_error=[1: Operation not permitted]
2026-12-29 01:09:31.471 Df diskspaced[3361:37b0] [com.apple.xpc:connection] [0x102b10f60] invalidated after a failed init
2026-12-29 01:09:31.472 E  diskspaced[3361:37b1] [com.apple.diskspaced:] connection error: Connection invalid
2026-12-29 01:09:31.473 A  diskspaced[3361:37b0] (libsystem_info.dylib) Retrieve User by ID
2026-12-29 01:09:31.474 Df diskspaced[3361:37b0] [com.apple.xpc:connection] [0x102b126a0] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 01:09:31.474 Df diskspaced[3361:37b1] [com.apple.xpc:connection] [0x102b127e0] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent

## try: min
almostb27.sh: line 5:  5431 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
not running: Notification Center
not running: NotificationCenter
not running: UserNotificationCenter
Timestamp               Ty Process[PID:TID]
2026-12-29 01:10:46.602 A  diskspaced[5431:4d80] (libsystem_secinit.dylib) AppSandbox
2026-12-29 01:10:46.617 Df diskspaced[5431:4d80] [com.apple.xpc:connection] [0x10234cf60] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 01:10:46.617 Df diskspaced[5431:4d80] [com.apple.xpc:connection] [0x10234cf60] listener failed to activate: xpc_error=[1: Operation not permitted]
2026-12-29 01:10:46.618 Df diskspaced[5431:4d80] [com.apple.xpc:connection] [0x10234cf60] invalidated after a failed init
2026-12-29 01:10:46.618 E  diskspaced[5431:4d82] [com.apple.diskspaced:] connection error: Connection invalid
2026-12-29 01:10:46.619 A  diskspaced[5431:4d80] (libsystem_info.dylib) Retrieve User by ID
2026-12-29 01:10:46.619 Df diskspaced[5431:4d80] [com.apple.xpc:connection] [0x1023500c0] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 01:10:46.619 Df diskspaced[5431:4d82] [com.apple.xpc:connection] [0x102350600] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent

## with little space
/dev/disk2s5    194060 166019      3232    99% 1511429 33103400    4%   /System/Volumes/Data
almostb27.sh: line 5: 16297 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
not running: Notification Center
not running: NotificationCenter
not running: UserNotificationCenter
Filtering the log data using "process == "diskspaced""
Timestamp               Ty Process[PID:TID]
2026-12-29 01:17:25.626 A  diskspaced[16294:b7a6] (libsystem_secinit.dylib) AppSandbox
2026-12-29 01:17:25.653 A  diskspaced[16294:b7a6] (libsystem_info.dylib) Retrieve User by ID
2026-12-29 01:17:25.672 Df diskspaced[16294:b7a6] [com.apple.xpc:connection] [0x1052bbf80] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 01:17:25.673 Df diskspaced[16294:b7a6] [com.apple.xpc:connection] [0x1052bd150] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 01:17:25.674 Df diskspaced[16294:b7a8] [com.apple.xpc:connection] [0x1052be010] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent
2026-12-29 01:17:25.695 A  diskspaced[16297:b7ab] (libsystem_secinit.dylib) AppSandbox
2026-12-29 01:17:25.704 Df diskspaced[16297:b7ab] [com.apple.xpc:connection] [0x103480f60] activating connection: mach=true listener=true peer=false name=com.apple.diskspaced
2026-12-29 01:17:25.704 Df diskspaced[16297:b7ab] [com.apple.xpc:connection] [0x103480f60] listener failed to activate: xpc_error=[1: Operation not permitted]
2026-12-29 01:17:25.704 Df diskspaced[16297:b7ab] [com.apple.xpc:connection] [0x103480f60] invalidated after a failed init
2026-12-29 01:17:25.705 E  diskspaced[16297:b7ac] [com.apple.diskspaced:] connection error: Connection invalid
2026-12-29 01:17:25.705 A  diskspaced[16297:b7ab] (libsystem_info.dylib) Retrieve User by ID
2026-12-29 01:17:25.706 Df diskspaced[16297:b7ab] [com.apple.xpc:connection] [0x103484410] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.daemon
2026-12-29 01:17:25.706 Df diskspaced[16297:b7ac] [com.apple.xpc:connection] [0x103484950] activating connection: mach=true listener=false peer=false name=com.apple.cfprefsd.agent
not running: Notification Center
not running: System Settings
AXWindow [512,368] Storage
     AXOutline [258,417] Sidebar
        AXButton [219,177] Sign in, Apple Account
        AXButton [249,233] Software Update Available | 1
        AXButton [190,282] Wi-Fi
        AXButton [203,314] Bluetooth
        AXButton [199,346] Network
        AXButton [187,378] VPN
        AXButton [195,410] Energy
        AXButton [198,455] General
        AXButton [211,487] Accessibility
        AXButton [210,519] Appearance
        AXButton [222,551] Desktop & Dock
        AXButton [199,583] Displays
        AXButton [202,615] Menu Bar
        AXButton [183,647] Siri
        AXButton [201,679] Spotlight
        AXButton [0,768] Wallpaper
        AXButton [0,768] Notifications
        AXButton [0,768] Sound
        AXButton [0,768] Focus
        AXButton [0,768] Screen Time
        AXButton [0,768] Lock Screen
        AXButton [0,768] Privacy & Security
        AXButton [0,768] Touch ID & Password
        AXButton [0,768] Users & Groups
        AXButton [0,768] Game Center
        AXButton [0,768] iCloud
        AXButton [0,768] Internet Accounts
        AXButton [0,768] Wallet & Apple Pay
        AXButton [0,768] Keyboard
        AXButton [0,768] Mouse
        AXButton [0,768] Printers & Scanners
     AXScrollBar [365,417] 0
      AXValueIndicator [365,283] 0
      AXButton [357,154] 
      AXButton [357,154] 
      AXButton [365,544] 
      AXButton [365,157] 
     AXButton [167,131] Search
   AXSplitter [374,394] 232
       AXStaticText [447,140] Macintosh HD | Macintosh HD
       AXStaticText [762,140] 199.97 GB of 203.49 GB used
       AXUnknown [595,170] Calculating…
       AXUnknown [815,170] macOS
       AXUnknown [848,170] Available
      AXHeading [463,246] Recommendations
       AXStaticText [488,282] Store in iCloud
       AXStaticText [578,320] Store all files, photos, and messages in iCloud and save space by keeping only recent files and optimized photos on this Mac when storage space is needed.
       AXButton [790,283] Store in iCloud…

## Notifications settings: is there an entry for it
       AXButton [628,912] Tips, Desktop
/dev/disk2s5    194060 124324     44928    74% 1513116 460062880    0%   /System/Volumes/Data
