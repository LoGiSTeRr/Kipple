# Lab results, uninstallers, second round, macOS 26.7.3 (25G342), arm64, 2026-12-29 2079af7

## prepare

accessibility: true
ProductName:		macOS
ProductVersion:		26.7.3
BuildVersion:		25G342
System Integrity Protection status: disabled.
/dev/disk2s1s1   320Gi    12Gi    96Gi    11%    459k  1.0G    0%   /
🍺  appcleaner was successfully installed!
🍺  pearcleaner was successfully installed!
🍺  puremac was successfully installed!
::error::app-cleaner: Download failed for app-cleaner.
  /opt/homebrew/etc/bash_completion.d

Mole version 1.77.0
macOS: 26.7.3
AppCleaner 3.7.0 net.freemacsoft.AppCleaner
Pearcleaner 5.4.3 com.alienator88.Pearcleaner
PureMac 3.4.0 com.puremac.app
tcc columns 17 sample True

## zaps

### zoom, plain uninstall
🍺  zoom was successfully installed!
[32m==>[0m [1mUninstalling Cask [32mzoom[39m[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.updater[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.updater.login.check[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.ZoomDaemon[0m
[34m==>[0m [1mUninstalling packages with `sudo` (which may request your password)...[0m
us.zoom.pkg.videomeeting
[34m==>[0m [1mRemoving files:[0m
/Library/PrivilegedHelperTools/us.zoom.ZoomDaemon
[34m==>[0m [1mPurging files for version 7.2.5.90525 of Cask zoom[0m
      in the Trash now:
      left with zoom in the name:
        ~/Library/Application Support/zoom.us
        ~/Library/Preferences/ZoomChat.plist
        ~/Library/Preferences/us.zoom.updater.config.plist
        ~/Library/Preferences/us.zoom.ZoomMeeting.plist
        ~/Library/Preferences/us.zoom.xos.Hotkey.plist
        ~/Library/Preferences/us.zoom.xos.plist
        ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
        ~/Library/Logs/zoom.us
        ~/Library/Logs/zoom.us/zoom_feedback
        ~/Library/Logs/ZoomPhone
        ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
        ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd/s.zoomclient
        /Library/Logs/zoomusinstall.log
### zoom, with --zap
🍺  zoom was successfully installed!
01:12:25
[32m==>[0m [1mZapping Cask [32mzoom[39m[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.updater[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.updater.login.check[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.ZoomDaemon[0m
[34m==>[0m [1mUninstalling packages with `sudo` (which may request your password)...[0m
us.zoom.pkg.videomeeting
[34m==>[0m [1mRemoving files:[0m
/Library/PrivilegedHelperTools/us.zoom.ZoomDaemon
[34m==>[0m [1mRemoving files:[0m
/Library/Logs/zoomusinstall.log
[34m==>[0m [1mTrashing files:[0m
~/.zoomus
~/Desktop/Zoom
~/Documents/Zoom
~/Library/Application Scripts/*.ZoomClient3rd
~/Library/Application Support/CloudDocs/session/containers/iCloud.us.zoom.videomeetings
~/Library/Application Support/CloudDocs/session/containers/iCloud.us.zoom.videomeetings.plist
~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/us.zoom*.sfl*
~/Library/Application Support/CrashReporter/zoom.us*
~/Library/Application Support/zoom.us
~/Library/Application Support/ZoomUpdater
~/Library/Caches/us.zoom.xos
~/Library/Cookies/us.zoom.xos.binarycookies
~/Library/Group Containers/*.ZoomClient3rd
~/Library/HTTPStorages/us.zoom.xos
~/Library/HTTPStorages/us.zoom.xos.binarycookies
~/Library/Internet Plug-Ins/ZoomUsPlugIn.plugin
~/Library/Logs/zoom.us
~/Library/Logs/zoominstall.log
~/Library/Logs/ZoomPhone
~/Library/Preferences/us.zoom.*.plist
~/Library/Preferences/ZoomChat.plist
~/Library/Saved Application State/us.zoom.xos.savedState
~/Library/WebKit/us.zoom.xos
[34m==>[0m [1mRemoving all staged versions of Cask 'zoom'[0m
01:12:32
    OWN FOLDER GONE: ~/Documents/Zoom
      in the Trash now:
        BJ4HAAB9B3.ZoomClient3rd
        BJ4HAAB9B3.ZoomClient3rd 01-12-32-681.ZoomClient3rd
        us.zoom.updater.config.plist
        us.zoom.xos.Hotkey.plist
        us.zoom.xos.plist
        us.zoom.ZoomMeeting.plist
        Zoom
        zoom.us
        zoom.us 01-12-32-683.us
        ZoomChat.plist
        ZoomPhone
        ~/.Trash/BJ4HAAB9B3.ZoomClient3rd 01-12-32-681.ZoomClient3rd
        ~/.Trash/BJ4HAAB9B3.ZoomClient3rd 01-12-32-681.ZoomClient3rd/s.zoomclient
        ~/.Trash/BJ4HAAB9B3.ZoomClient3rd 01-12-32-681.ZoomClient3rd/Library
        ~/.Trash/BJ4HAAB9B3.ZoomClient3rd 01-12-32-681.ZoomClient3rd/Library/Application Support
        ~/.Trash/BJ4HAAB9B3.ZoomClient3rd 01-12-32-681.ZoomClient3rd/Library/Preferences
        ~/.Trash/BJ4HAAB9B3.ZoomClient3rd 01-12-32-681.ZoomClient3rd/Library/Application Scripts
        ~/.Trash/BJ4HAAB9B3.ZoomClient3rd 01-12-32-681.ZoomClient3rd/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
        ~/.Trash/BJ4HAAB9B3.ZoomClient3rd 01-12-32-681.ZoomClient3rd/Library/Caches
        ~/.Trash/BJ4HAAB9B3.ZoomClient3rd 01-12-32-681.ZoomClient3rd/.com.apple.containermanagerd.metadata.plist
        ~/.Trash/BJ4HAAB9B3.ZoomClient3rd 01-12-32-681.ZoomClient3rd/s.zzhost
        ~/.Trash/ZoomChat.plist
        ~/.Trash/zoom.us/data/ZoomAppIcon
        ~/.Trash/BJ4HAAB9B3.ZoomClient3rd
        ~/.Trash/us.zoom.ZoomMeeting.plist
        ~/.Trash/ZoomPhone
        ~/.Trash/ZoomPhone/ProcessInfo.plist
        ~/.Trash/Zoom
        ~/.Trash/Zoom/mine.txt
        ~/.Trash/Zoom/2026-12-28 10.00.00 Team meeting
        ~/.Trash/Zoom/2026-12-28 10.00.00 Team meeting/video1.mp4
folder Zoom of item .Trash of folder runner of folder Users of startup disk
New Finder Window, New Folder, New Folder with Selection, New Smart Folder, New Tab, Open, Open in New Tab, Open in New Window and Close, Open With, Always Open With, Close Window, Close All, missing value, Get Info, Show Inspector, Get Summary Info, Rename, Compress, Compress, Duplicate, Duplicate Exactly, Make Alias, Quick Look “Zoom”, Slideshow “Zoom”, Print, missing value, Share…, Manage Shared Folder…, missing value, Show Original, Add to Sidebar, Add to Dock, missing value, Put Back, Delete Immediately…, Eject, Eject, Eject, missing value, missing value, missing value, Find, Find by Name…, true, false, false, true, true, true, true, true, false, false, true, true, false, true, true, true, true, false, false, false, false, false, true, true, false, false, false, false, false, false, true, true, false, true, true, false, false, false, false, true, false, true, true
menu Put Back: ok
total 8
drwxr-xr-x   4 runner  staff  128 Dec 29 01:11 .
drwx------+ 11 runner  staff  352 Dec 29 01:12 ..
drwxr-xr-x   3 runner  staff   96 Dec 29 01:11 2026-12-28 10.00.00 Team meeting
-rw-r--r--   1 runner  staff    5 Dec 29 01:11 mine.txt
### bruno
🍺  bruno was successfully installed!
[32m==>[0m [1mZapping Cask [32mbruno[39m[0m
[34m==>[0m [1mBacking up App 'Bruno.app' to '/opt/homebrew/Caskroom/bruno/4.4.0/Bruno.app'[0m
[34m==>[0m [1mRemoving App '/Applications/Bruno.app'[0m
[34m==>[0m [1mTrashing files:[0m
~/Library/Application Support/bruno
~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.usebruno.app.sfl*
~/Library/Logs/bruno
~/Library/Preferences/com.usebruno.app.plist
~/Library/Saved Application State/com.usebruno.app.savedState
[34m==>[0m [1mRemoving directories if empty:[0m
~/Documents/bruno
[34m==>[0m [1mRemoving all staged versions of Cask 'bruno'[0m
    STILL THERE: ~/Documents/bruno/mine.txt
      in the Trash now:
### scummvm-app
🍺  scummvm-app was successfully installed!
[32m==>[0m [1mZapping Cask [32mscummvm-app[39m[0m
[34m==>[0m [1mBacking up App 'ScummVM.app' to '/opt/homebrew/Caskroom/scummvm-app/2026.4.0/ScummVM.app'[0m
[34m==>[0m [1mRemoving App '/Applications/ScummVM.app'[0m
[34m==>[0m [1mTrashing files:[0m
~/Documents/ScummVM Savegames
~/Library/Caches/org.scummvm.scummvm
~/Library/Logs/scummvm.log
~/Library/Preferences/org.scummvm.scummvm.plist
~/Library/Preferences/ScummVM Preferences
~/Library/Saved Application State/org.scummvm.scummvm.savedState
[34m==>[0m [1mRemoving all staged versions of Cask 'scummvm-app'[0m
    OWN FOLDER GONE: ~/Documents/ScummVM Savegames
      in the Trash now:
        ScummVM Savegames
### openttd
🍺  openttd was successfully installed!
[32m==>[0m [1mZapping Cask [32mopenttd[39m[0m
[34m==>[0m [1mBacking up App 'OpenTTD.app' to '/opt/homebrew/Caskroom/openttd/15.3/OpenTTD.app'[0m
[34m==>[0m [1mRemoving App '/Applications/OpenTTD.app'[0m
[34m==>[0m [1mTrashing files:[0m
~/Documents/OpenTTD
~/Library/Application Support/CrashReporter/openttd_*.plist
~/Library/Logs/DiagnosticReports/openttd_*.crash
~/Library/Saved Application State/org.openttd.openttd.savedState
[34m==>[0m [1mRemoving all staged versions of Cask 'openttd'[0m
    OWN FOLDER GONE: ~/Documents/OpenTTD
      in the Trash now:
        OpenTTD
### actual
🍺  actual was successfully installed!
[32m==>[0m [1mZapping Cask [32mactual[39m[0m
[34m==>[0m [1mBacking up App 'Actual.app' to '/opt/homebrew/Caskroom/actual/26.12.0/Actual.app'[0m
[34m==>[0m [1mRemoving App '/Applications/Actual.app'[0m
[34m==>[0m [1mTrashing files:[0m
~/Documents/Actual
~/Library/Application Support/Actual
~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.actualbudget.actual.sfl*
~/Library/Logs/Actual
~/Library/Preferences/com.actualbudget.actual.plist
~/Library/Saved Application State/com.actualbudget.actual.savedState
[34m==>[0m [1mRemoving all staged versions of Cask 'actual'[0m
    OWN FOLDER GONE: ~/Documents/Actual
      in the Trash now:
        Actual
### bruno, folder empty
🍺  bruno was successfully installed!
~/Library/Saved Application State/com.usebruno.app.savedState
[34m==>[0m [1mRemoving directories if empty:[0m
~/Documents/bruno
[34m==>[0m [1mRemoving all staged versions of Cask 'bruno'[0m
empty folder gone

## installs

Slack.app 4.53.304: 2 places
        9888 KB  ~/Library/Application Support/Slack
           4 KB  ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
Figma.app 126.13.7: 8 places
       22312 KB  ~/Library/Application Support/Figma
         124 KB  ~/Library/Caches/com.figma.agent
         124 KB  ~/Library/Caches/com.figma.Desktop
           8 KB  ~/Library/Caches/com.figma.Desktop.ShipIt
          60 KB  ~/Library/HTTPStorages/com.figma.agent
          56 KB  ~/Library/HTTPStorages/com.figma.Desktop
           4 KB  ~/Library/Preferences/ByHost/com.figma.Desktop.ShipIt.F7AA4825-2366-5C1F-A3A2-7EA98888C66E.plist
           4 KB  ~/Library/Preferences/com.figma.Desktop.plist
Spotify.app 1.3.14.3042: 7 places
           8 KB  ~/Library/Application Support/io.branch
          48 KB  ~/Library/Application Support/Spotify
       87640 KB  ~/Library/Caches/com.spotify.client
         180 KB  ~/Library/Caches/io.branch.network.cache
          56 KB  ~/Library/HTTPStorages/com.spotify.client
           4 KB  ~/Library/Preferences/com.spotify.client.plist
         520 KB  ~/Library/WebKit/com.spotify.client
Visual Studio Code.app 1.150.0: 5 places
          20 KB  ~/.copilot
           8 KB  ~/.vscode
          24 KB  ~/.vscode-shared
       32516 KB  ~/Library/Application Support/Code
           4 KB  ~/Library/Preferences/com.microsoft.VSCode.plist
OBS.app 33.0.3: 1 places
           8 KB  ~/Library/Application Support/obs-studio
zoom.us.app 7.2.5 (90525): 12 places
           4 KB  /Library/LaunchAgents/us.zoom.updater.login.check.plist
           4 KB  /Library/LaunchAgents/us.zoom.updater.plist
           4 KB  /Library/LaunchDaemons/us.zoom.ZoomDaemon.plist
           4 KB  /Library/Logs/zoomusinstall.log
         280 KB  /Library/PrivilegedHelperTools/us.zoom.ZoomDaemon
        2636 KB  /private/var/db/receipts/us.zoom.pkg.videomeeting.bom
           4 KB  /private/var/db/receipts/us.zoom.pkg.videomeeting.plist
           0 KB  ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
        2336 KB  ~/Library/Application Support/zoom.us
           4 KB  ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
         132 KB  ~/Library/Logs/zoom.us
           0 KB  ~/Library/Logs/ZoomPhone
493 /System/Applications/Weather.app/Contents/PlugIns/WeatherWidget.appex/Contents/MacOS/WeatherWidget -LaunchArguments eyJzZXJ2aWNlTmFtZSI6
533 /System/Applications/Calendar.app/Contents/PlugIns/CalendarWidgetExtension.appex/Contents/MacOS/CalendarWidgetExtension -LaunchArguments
544 /System/Applications/Photos.app/Contents/PlugIns/PhotosReliveWidget.appex/Contents/MacOS/PhotosReliveWidget -LaunchArguments eyJ0eXBlIjo
546 /System/Applications/Utilities/Screenshot.app/Contents/PlugIns/ScreenshotControls.appex/Contents/MacOS/ScreenshotControls -LaunchArgumen
1182 /System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app/Contents/Extensions/SafariLinkExtension.appex/Contents/MacOS/Safar
1186 /System/Applications/Messages.app/Contents/Extensions/MessagesActionExtension.appex/Contents/MacOS/MessagesActionExtension -LaunchArgum
1187 /System/Applications/Calendar.app/Contents/Extensions/CalendarIntentsExtension.appex/Contents/MacOS/CalendarIntentsExtension -LaunchArg

## lists

### AppCleaner, zoom.us.app
AXWindow [512,420] AppCleaner
  AXOutline [503,560] Related files
     AXStaticText [492,375] Zoom
     AXImage [359,385] File icon
     AXStaticText [492,393] File path | /Applications/zoom.us.app | /Applications/zoom.us.app
     AXStaticText [641,385] File size | 525.3 MB
     AXCheckBox [325,385] 1
     AXButton [688,385] reveal
     AXStaticText [492,420] us.zoom.updater.login.check.plist
     AXImage [359,430] File icon
     AXStaticText [492,438] File path | /Library/LaunchAgents/us.zoom.updater.login.check.plist | /Library/LaunchAgents/us.zoom.updater.login.check.plist
     AXStaticText [641,430] File size | 4 KB
     AXCheckBox [325,430] 1
     AXButton [688,430] reveal
     AXStaticText [492,465] us.zoom.updater.plist
     AXImage [359,475] File icon
     AXStaticText [492,483] File path | /Library/LaunchAgents/us.zoom.updater.plist | /Library/LaunchAgents/us.zoom.updater.plist
     AXStaticText [641,475] File size | 4 KB
     AXCheckBox [325,475] 1
     AXButton [688,475] reveal
     AXStaticText [492,510] us.zoom.ZoomDaemon.plist
     AXImage [359,520] File icon
     AXStaticText [492,528] File path | /Library/LaunchDaemons/us.zoom.ZoomDaemon.plist | /Library/LaunchDaemons/us.zoom.ZoomDaemon.plist
     AXStaticText [641,520] File size | 4 KB
     AXCheckBox [325,520] 1
     AXButton [688,520] reveal
     AXStaticText [492,555] us.zoom.ZoomDaemon
     AXImage [359,565] File icon
     AXStaticText [492,573] File path | /Library/PrivilegedHelperTools/us.zoom.ZoomDaemon | /Library/PrivilegedHelperTools/us.zoom.ZoomDaemon
     AXStaticText [641,565] File size | 287 KB
     AXCheckBox [325,565] 1
     AXButton [688,565] reveal
     AXStaticText [492,600] BJ4HAAB9B3.ZoomClient3rd
     AXImage [359,610] File icon
     AXStaticText [492,618] File path | ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd | ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
     AXStaticText [641,610] File size | Zero KB
     AXCheckBox [325,610] 1
     AXButton [688,610] reveal
     AXStaticText [492,645] zoom.us
     AXImage [359,655] File icon
     AXStaticText [492,663] File path | ~/Library/Application Support/zoom.us | ~/Library/Application Support/zoom.us
     AXStaticText [641,655] File size | 2.4 MB
     AXCheckBox [325,655] 1
     AXButton [688,655] reveal
     AXStaticText [492,690] BJ4HAAB9B3.ZoomClient3rd
     AXImage [359,700] File icon
     AXStaticText [492,708] File path | ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd | ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
     AXStaticText [641,700] File size | 4 KB
     AXCheckBox [325,700] 0
     AXButton [688,700] reveal
     AXStaticText [492,735] zoom.us
     AXImage [359,745] File icon
     AXStaticText [492,753] File path | ~/Library/Logs/zoom.us | ~/Library/Logs/zoom.us
     AXStaticText [641,745] File size | 135 KB
     AXCheckBox [325,745] 1
     AXButton [688,745] reveal
  AXScrollBar [728,446] 0
   AXValueIndicator [728,396] 0
   AXButton [720,353] 
   AXButton [720,353] 
   AXButton [728,486] 
   AXButton [728,356] 
 AXButton [705,327] Help
 AXStaticText [496,329] 9 files were found  •  528.1 MB
 AXButton [673,561] Remove
 AXButton [581,561] Cancel
   AXStaticText [512,278] AppCleaner
   AXRadioGroup [692,279] Mode
    AXRadioButton [674,279] Drop view | 0
    AXRadioButton [711,279] App list view | 0
 AXButton [313,279] 
 AXButton [359,279] 
 AXButton [336,279] 
### AppCleaner, Figma.app
AXWindow [512,420] AppCleaner
  AXOutline [503,560] Related files
     AXStaticText [492,375] Figma
     AXImage [359,385] File icon
     AXStaticText [492,393] File path | /Applications/Figma.app | /Applications/Figma.app
     AXStaticText [641,385] File size | 294 MB
     AXCheckBox [325,385] 1
     AXButton [688,385] reveal
     AXStaticText [492,420] Figma
     AXImage [359,430] File icon
     AXStaticText [492,438] File path | ~/Library/Application Support/Figma | ~/Library/Application Support/Figma
     AXStaticText [641,430] File size | 21.9 MB
     AXCheckBox [325,430] 1
     AXButton [688,430] reveal
     AXStaticText [492,465] com.figma.desktop.sfl4
     AXImage [359,475] File icon
     AXStaticText [492,483] File path | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.figma.desktop.sfl
     AXStaticText [641,475] File size | 4 KB
     AXCheckBox [325,475] 1
     AXButton [688,475] reveal
     AXStaticText [492,510] com.figma.Desktop
     AXImage [359,520] File icon
     AXStaticText [492,528] File path | ~/Library/Caches/com.figma.Desktop | ~/Library/Caches/com.figma.Desktop
     AXStaticText [641,520] File size | 127 KB
     AXCheckBox [325,520] 1
     AXButton [688,520] reveal
     AXStaticText [492,555] com.figma.Desktop.ShipIt
     AXImage [359,565] File icon
     AXStaticText [492,573] File path | ~/Library/Caches/com.figma.Desktop.ShipIt | ~/Library/Caches/com.figma.Desktop.ShipIt
     AXStaticText [641,565] File size | 8 KB
     AXCheckBox [325,565] 1
     AXButton [688,565] reveal
     AXStaticText [492,600] com.figma.agent
     AXImage [359,610] File icon
     AXStaticText [492,618] File path | ~/Library/Caches/com.figma.agent | ~/Library/Caches/com.figma.agent
     AXStaticText [641,610] File size | 127 KB
     AXCheckBox [325,610] 1
     AXButton [688,610] reveal
     AXStaticText [492,645] com.figma.Desktop
     AXImage [359,655] File icon
     AXStaticText [492,663] File path | ~/Library/HTTPStorages/com.figma.Desktop | ~/Library/HTTPStorages/com.figma.Desktop
     AXStaticText [641,655] File size | 57 KB
     AXCheckBox [325,655] 1
     AXButton [688,655] reveal
     AXStaticText [492,690] com.figma.Desktop.ShipIt.F7AA4825-2366-5C1F-A3A2-7EA98888C66E.plist
     AXImage [359,700] File icon
     AXStaticText [492,708] File path | ~/Library/Preferences/ByHost/com.figma.Desktop.ShipIt.F7AA4825-2366-5C1F-A3A2-7EA98888C66E.plist | ~/Library/Preferences/ByHost/co
     AXStaticText [641,700] File size | 4 KB
     AXCheckBox [325,700] 1
     AXButton [688,700] reveal
     AXStaticText [492,735] com.figma.Desktop.plist
     AXImage [359,745] File icon
     AXStaticText [492,753] File path | ~/Library/Preferences/com.figma.Desktop.plist | ~/Library/Preferences/com.figma.Desktop.plist
     AXStaticText [641,745] File size | 4 KB
     AXCheckBox [325,745] 1
     AXButton [688,745] reveal
  AXScrollBar [728,446] 0
   AXValueIndicator [728,396] 0
   AXButton [720,353] 
   AXButton [720,353] 
   AXButton [728,486] 
   AXButton [728,356] 
 AXButton [705,327] Help
 AXStaticText [496,329] 9 files were found  •  316.3 MB
 AXButton [673,561] Remove
 AXButton [581,561] Cancel
   AXStaticText [512,278] AppCleaner
   AXRadioGroup [692,279] Mode
    AXRadioButton [674,279] Drop view | 0
    AXRadioButton [711,279] App list view | 0
 AXButton [313,279] 
 AXButton [359,279] 
 AXButton [336,279] 
### AppCleaner, OBS.app
AXWindow [512,420] AppCleaner
  AXOutline [512,446] Related files
     AXStaticText [501,375] OBS
     AXImage [359,385] File icon
     AXStaticText [501,393] File path | /Applications/OBS.app | /Applications/OBS.app
     AXStaticText [658,385] File size | 510.9 MB
     AXCheckBox [325,385] 1
     AXButton [705,385] reveal
 AXButton [705,327] Help
 AXStaticText [496,329] One file has been found  •  510.9 MB
 AXButton [673,561] Remove
 AXButton [581,561] Cancel
   AXStaticText [512,278] AppCleaner
   AXRadioGroup [692,279] Mode
    AXRadioButton [674,279] Drop view | 0
    AXRadioButton [711,279] App list view | 0
 AXButton [313,279] 
 AXButton [359,279] 
 AXButton [336,279] 

## rounds


### Figma.app
  pearcleaner 01:20:47
pressed Close: ok
      AXWindow [512,382] Pearcleaner
        AXMenuButton [297,93] Drag
         AXStaticText [107,142] System
         AXStaticText [152,142] 30
         AXButton [207,179] AppCleaner, 7.6 MB
         AXImage [313,225] Close
         AXButton [207,224] Figma
         AXButton [207,269] Firefox, 555.3 MB
         AXButton [207,314] Google Chrome, 790.7 MB
         AXButton [207,359] Google Chrome for Testing, 394.7 MB
         AXButton [207,404] IDLE, 188 KB
         AXButton [207,449] IDLE, 187 KB
         AXButton [207,494] IDLE, 187 KB
         AXButton [207,539] IDLE, 187 KB
         AXButton [207,584] IDLE, 188 KB
         AXButton [207,629] Microsoft Edge, 1 GB
         AXButton [207,674] OBS, 504.1 MB
         AXButton [207,719] PowerShell, 275 KB
         AXButton [207,764] PureMac, 12 MB
         AXButton [207,809] Python Launcher, 400 KB
         AXButton [207,854] Python Launcher, 397 KB
         AXButton [207,899] Python Launcher, 397 KB
         AXButton [207,944] Python Launcher, 397 KB
         AXButton [207,989] Python Launcher, 402 KB
         AXButton [207,1034] Slack, 285.2 MB
         AXButton [207,1079] Spotify, 458.2 MB
         AXButton [207,1124] Visual Studio Code, 968.1 MB
         AXButton [207,1169] Xcode_26.0.1, 11.39 GB
         AXButton [207,1214] Xcode_26.1.1, 11.46 GB
         AXButton [207,1259] Xcode_26.2, 11.53 GB
         AXButton [207,1304] Xcode_26.3, 11.57 GB
         AXButton [207,1349] Xcode_26.4.1, 11.84 GB
         AXButton [207,1394] Xcode_26.5, 11.88 GB
         AXButton [207,1439] Xcode_26.6, 11.9 GB
         AXButton [207,1484] Zoom, 509.2 MB
        AXUnknown [335,382] Right click to reset size
        AXImage [374,104] Search
        AXStaticText [378,142] 11/11 files
        AXStaticText [900,142] Updated 13s ago
          AXButton [363,191] Selected
          AXStaticText [453,182] Figma | Figma.app
          AXStaticText [462,203] Applications | /Applications/Figma.app
          AXImage [500,203] Forward | /Applications/Figma.app
          AXStaticText [533,203] Figma.app | /Applications/Figma.app
          AXStaticText [918,191] 293 MB
          AXButton [363,245] Selected
          AXStaticText [457,236] ByHost | ByHost
          AXStaticText [446,257] Users | ~/Library/Preferences/ByHost
          AXImage [468,257] Forward | ~/Library/Preferences/ByHost
          AXStaticText [492,257] runner | ~/Library/Preferences/ByHost
          AXImage [516,257] Forward | ~/Library/Preferences/ByHost
          AXStaticText [541,257] Library | ~/Library/Preferences/ByHost
          AXImage [566,257] Forward | ~/Library/Preferences/ByHost
          AXStaticText [603,257] Preferences | ~/Library/Preferences/ByHost
          AXImage [640,257] Forward | ~/Library/Preferences/ByHost
          AXStaticText [665,257] ByHost | ~/Library/Preferences/ByHost
          AXStaticText [923,245] 45 KB
          AXButton [363,299] Selected
          AXStaticText [499,290] com.figma.Desktop | com.figma.Desktop
          AXStaticText [439,311] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
          AXImage [455,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
          AXStaticText [480,311] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
          AXImage [505,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
          AXStaticText [518,311] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
          AXImage [531,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
          AXStaticText [628,311] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
          AXImage [725,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
          AXStaticText [737,311] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
          AXImage [749,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
          AXStaticText [804,311] com.figma.Desktop | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
          AXStaticText [917,299] Zero KB
          AXButton [363,353] Selected
          AXStaticText [499,344] com.figma.Desktop | com.figma.Desktop
          AXStaticText [446,365] Users | ~/Library/HTTPStorages/com.figma.Desktop
          AXImage [468,365] Forward | ~/Library/HTTPStorages/com.figma.Desktop
          AXStaticText [492,365] runner | ~/Library/HTTPStorages/com.figma.Desktop
          AXImage [516,365] Forward | ~/Library/HTTPStorages/com.figma.Desktop
          AXStaticText [541,365] Library | ~/Library/HTTPStorages/com.figma.Desktop
          AXImage [566,365] Forward | ~/Library/HTTPStorages/com.figma.Desktop
          AXStaticText [609,365] HTTPStorages | ~/Library/HTTPStorages/com.figma.Desktop
          AXImage [653,365] Forward | ~/Library/HTTPStorages/com.figma.Desktop
          AXStaticText [708,365] com.figma.Desktop | ~/Library/HTTPStorages/com.figma.Desktop
          AXStaticText [923,353] 53 KB
          AXButton [363,407] Selected
          AXStaticText [499,398] com.figma.Desktop | com.figma.Desktop
          AXStaticText [446,419] Users | ~/Library/Caches/com.figma.Desktop
          AXImage [468,419] Forward | ~/Library/Caches/com.figma.Desktop
          AXStaticText [492,419] runner | ~/Library/Caches/com.figma.Desktop
          AXImage [516,419] Forward | ~/Library/Caches/com.figma.Desktop
          AXStaticText [541,419] Library | ~/Library/Caches/com.figma.Desktop
          AXImage [566,419] Forward | ~/Library/Caches/com.figma.Desktop
          AXStaticText [592,419] Caches | ~/Library/Caches/com.figma.Desktop
          AXImage [618,419] Forward | ~/Library/Caches/com.figma.Desktop
          AXStaticText [673,419] com.figma.Desktop | ~/Library/Caches/com.figma.Desktop
          AXStaticText [920,407] 123 KB
          AXButton [363,461] Selected
          AXStaticText [522,452] com.figma.Desktop.helper | com.figma.Desktop.helper
          AXStaticText [439,473] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop.helper
          AXImage [455,473] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop.helper
          AXStaticText [480,473] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop.helper
          AXImage [505,473] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop.helper
          AXStaticText [518,473] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop.helper
          AXImage [531,473] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop.helper
          AXStaticText [616,473] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop.helper
          AXImage [702,473] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop.helper
          AXStaticText [714,473] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop.helper
          AXImage [726,473] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop.helper
          AXStaticText [797,473] com.figma.Desktop.helper | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop.helper
          AXStaticText [921,461] 131 KB
          AXButton [363,515] Selected
          AXStaticText [515,506] com.figma.Desktop.plist | com.figma.Desktop.plist
          AXImage [612,506] doc.badge.gearshape.fill | Plist File
          AXStaticText [446,527] Users | ~/Library/Preferences/com.figma.Desktop.plist
          AXImage [468,527] Forward | ~/Library/Preferences/com.figma.Desktop.plist
          AXStaticText [492,527] runner | ~/Library/Preferences/com.figma.Desktop.plist
          AXImage [516,527] Forward | ~/Library/Preferences/com.figma.Desktop.plist
          AXStaticText [541,527] Library | ~/Library/Preferences/com.figma.Desktop.plist
          AXImage [566,527] Forward | ~/Library/Preferences/com.figma.Desktop.plist
          AXStaticText [603,527] Preferences | ~/Library/Preferences/com.figma.Desktop.plist
          AXImage [640,527] Forward | ~/Library/Preferences/com.figma.Desktop.plist
          AXStaticText [706,527] com.figma.Desktop.plist | ~/Library/Preferences/com.figma.Desktop.plist
          AXStaticText [912,515] 149 bytes
          AXButton [363,569] Selected
          AXStaticText [513,560] com.figma.desktop.sfl4 | com.figma.desktop.sfl4
          AXStaticText [446,581] Users | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.figma.desk
          AXImage [468,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.figma.desktop
          AXStaticText [492,581] runner | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.figma.des
          AXImage [516,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.figma.desktop
          AXStaticText [541,581] Library | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.figma.de
          AXImage [566,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.figma.desktop
          AXStaticText [599,581] Application Support | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/
          AXImage [633,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.figma.desktop
          AXStaticText [670,581] com.apple.sharedfilelist | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocum
          AXImage [708,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.figma.desktop
          AXStaticText [745,581] com.apple.LSSharedFileList.ApplicationRecentDocuments | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFi
          AXImage [783,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.figma.desktop
          AXStaticText [817,581] com.figma.desktop.sfl4 | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocumen
          AXStaticText [912,569] 740 bytes
          AXButton [363,623] Selected
          AXStaticText [520,614] com.figma.Desktop.ShipIt | com.figma.Desktop.ShipIt
          AXStaticText [446,635] Users | ~/Library/Caches/com.figma.Desktop.ShipIt
          AXImage [468,635] Forward | ~/Library/Caches/com.figma.Desktop.ShipIt
          AXStaticText [492,635] runner | ~/Library/Caches/com.figma.Desktop.ShipIt
          AXImage [516,635] Forward | ~/Library/Caches/com.figma.Desktop.ShipIt
          AXStaticText [541,635] Library | ~/Library/Caches/com.figma.Desktop.ShipIt
          AXImage [566,635] Forward | ~/Library/Caches/com.figma.Desktop.ShipIt
          AXStaticText [592,635] Caches | ~/Library/Caches/com.figma.Desktop.ShipIt
          AXImage [618,635] Forward | ~/Library/Caches/com.figma.Desktop.ShipIt
          AXStaticText [688,635] com.figma.Desktop.ShipIt | ~/Library/Caches/com.figma.Desktop.ShipIt
          AXStaticText [927,623] 2 KB
          AXButton [363,677] Selected
          AXStaticText [453,668] Figma | Figma
          AXStaticText [446,689] Users | ~/Library/Application Support/Figma
          AXImage [468,689] Forward | ~/Library/Application Support/Figma
          AXStaticText [492,689] runner | ~/Library/Application Support/Figma
          AXImage [516,689] Forward | ~/Library/Application Support/Figma
          AXStaticText [541,689] Library | ~/Library/Application Support/Figma
          AXImage [566,689] Forward | ~/Library/Application Support/Figma
          AXStaticText [622,689] Application Support | ~/Library/Application Support/Figma
          AXImage [678,689] Forward | ~/Library/Application Support/Figma
          AXStaticText [701,689] Figma | ~/Library/Application Support/Figma
          AXStaticText [918,677] 21.7 MB
          AXButton [363,731] Selected
          AXStaticText [453,722] Figma | Figma
          AXStaticText [446,743] Users | ~/Documents/Figma
          AXImage [468,743] Forward | ~/Documents/Figma
          AXStaticText [492,743] runner | ~/Documents/Figma
          AXImage [516,743] Forward | ~/Documents/Figma
          AXStaticText [551,743] Documents | ~/Documents/Figma
          AXImage [587,743] Forward | ~/Documents/Figma
          AXStaticText [610,743] Figma | ~/Documents/Figma
          AXStaticText [919,731] 5 bytes
        AXImage [551,641] Warning
        AXButton [571,655] Deselect All
        AXStaticText [669,641] Privileged Helper Not Installed!
        AXButton [705,655] Delete 315.1 MB
        AXButton [923,641] Close
        AXButton [609,689] Enable Helper | Open Settings to enable the Privileged Helper
        AXButton [901,689] See more
         AXLink [367,710] Figma
         AXButton [394,710] Remove
         AXMenuButton [178,57] Window
         AXImage [220,56] arrowshape.left.fill
         AXStaticText [271,56] Switch Utilities
        AXButton [341,57] Settings
        AXButton [749,57] Console
        AXButton [795,57] View
        AXButton [842,57] Name
        AXButton [888,57] Refresh
        AXButton [934,57] Info
       AXButton [88,57] 
       AXButton [134,57] 
       AXButton [111,57] 
         AXStaticText [512,280] Important
         AXStaticText [512,380] Always confirm the files marked for removal. In rare cases, unrelated files may be found when app names are too similar.
         AXButton [512,477] Close | Dismiss, Dismiss
pressed Delete 315.1 MB: ok
nothing called ^(Yes|OK|Uninstall|Remove|Delete|Confirm)
      in the Trash now:
- pearcleaner | Figma.app | THE APP IS STILL THERE
- pearcleaner | Figma.app | 8 of 8 places stay, 21812 KB: ~/Library/Application Support/Figma (21432 KB);~/Library/Caches/com.figma.agent (124 KB);~/Library/Caches/com.figma.Desktop (124 KB);~/Library/Caches/com.figma.Desktop.ShipIt (8 KB);~/Library/HTTPStorages/com.figma.agent (60 KB);~/Library/HTTPStorages/com.figma.Desktop (56 KB);~/Library/Preferences/ByHost/com.figma.Desktop.ShipIt.F7AA4825-2366-5C1F-A3A2-7EA98888C66E.plist (4 KB);~/Library/Preferences/com.figma.Desktop.plist (4 KB)
  mole 01:21:30
      spawn mo uninstall figma
      ]7501;state=working:app=mole\
      ⠦ Building uninstall index...
      ◎ Matched 1 app(s):
      1. Figma             294.0MB  |  Last: 1w ago
      Files to be removed:
      ◎ Figma [Brew] · 294.2MB
        ✓ /Applications/Figma.app · 294.0MB
        ✓ ~/Library/Caches/com.figma.Desktop · 127KB
        ✓ ~/Library/Caches/com.figma.Desktop.ShipIt · 8KB
      Personal data to remove, press D to choose:
        ✓ ~/Library/HTTPStorages/com.figma.Desktop · 57KB
        ✓ /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.figma.Desktop
        ✓ ~/Library/Preferences/com.figma.Desktop.plist · 4KB
      Personal data kept:
        ⊙ ~/Library/Application Support/Figma
        ⊙ ~/Library/Preferences/ByHost/com.figma.Desktop.ShipIt.F7AA4825-2366-5C1F-A3A2-7EA98888C66E.plist
      ➤ Remove 1 app, 294.2MB, including personal data  Enter confirm, ESC cancel: /tmp/uninst-parts.sh: line 8: 26259 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
      in the Trash now:
- mole | Figma.app | THE APP IS STILL THERE
- mole | Figma.app | 8 of 8 places stay, 21812 KB: ~/Library/Application Support/Figma (21432 KB);~/Library/Caches/com.figma.agent (124 KB);~/Library/Caches/com.figma.Desktop (124 KB);~/Library/Caches/com.figma.Desktop.ShipIt (8 KB);~/Library/HTTPStorages/com.figma.agent (60 KB);~/Library/HTTPStorages/com.figma.Desktop (56 KB);~/Library/Preferences/ByHost/com.figma.Desktop.ShipIt.F7AA4825-2366-5C1F-A3A2-7EA98888C66E.plist (4 KB);~/Library/Preferences/com.figma.Desktop.plist (4 KB)
  puremac 01:25:14
pressed Uninstaller: ok
nothing called ^Figma
      window Uninstaller
        31,87 AXButton Hide Sidebar
        31,237 Uninstaller
        31,567 AXButton Find a Tool
        31,606 AXButton Refresh
        31,641 AXButton Review Removal
        47,688 AXButton Search
        50,60 AXButton this button also has an action to zoom the window
        86,14 AXButton Care | Expanded
        91,245 AXHeading Installed Apps
        92,603 0
        108,25 AXButton Overview
        136,25 AXButton Protection
        164,25 AXButton Performance
        192,25 AXButton Apple Features
        230,14 AXButton Applications | Expanded
        252,25 AXButton Uninstaller
        280,25 AXButton App Updates
        308,25 AXButton Leftovers
        346,14 AXButton Tools | Expanded
        368,25 AXButton Space Explorer
        395,25 AXButton Duplicate Finder
        396,780 Select an App
        424,25 AXButton Similar Photos
        424,679 Select an app from the list to see all its related files across your system.
        451,25 AXHeading Cleanup
        479,25 AXHeading Developer Cleanup
        695,18 AXButton Settings
nothing called ^(Uninstall|Remove|Move to Trash|Delete)( |$|…)
nothing called ^(Uninstall|Remove|Move to Trash|Delete|Confirm|OK)( |$|…)
      in the Trash now:
- puremac | Figma.app | THE APP IS STILL THERE
- puremac | Figma.app | 8 of 8 places stay, 21812 KB: ~/Library/Application Support/Figma (21432 KB);~/Library/Caches/com.figma.agent (124 KB);~/Library/Caches/com.figma.Desktop (124 KB);~/Library/Caches/com.figma.Desktop.ShipIt (8 KB);~/Library/HTTPStorages/com.figma.agent (60 KB);~/Library/HTTPStorages/com.figma.Desktop (56 KB);~/Library/Preferences/ByHost/com.figma.Desktop.ShipIt.F7AA4825-2366-5C1F-A3A2-7EA98888C66E.plist (4 KB);~/Library/Preferences/com.figma.Desktop.plist (4 KB)

### OBS.app
  pearcleaner 01:26:01
pressed Close: ok
      AXWindow [512,382] Pearcleaner
        AXMenuButton [297,93] Drag
         AXStaticText [107,142] System
         AXStaticText [152,142] 30
         AXButton [207,179] AppCleaner, 7.6 MB
         AXButton [207,224] Figma, 293 MB
         AXButton [207,269] Firefox, 555.3 MB
         AXButton [207,314] Google Chrome, 790.7 MB
         AXButton [207,359] Google Chrome for Testing, 394.7 MB
         AXButton [207,404] IDLE, 188 KB
         AXButton [207,449] IDLE, 187 KB
         AXButton [207,494] IDLE, 187 KB
         AXButton [207,539] IDLE, 187 KB
         AXButton [207,584] IDLE, 188 KB
         AXButton [207,629] Microsoft Edge, 1 GB
         AXImage [313,675] Close
         AXButton [207,674] OBS
         AXButton [207,719] PowerShell, 275 KB
         AXButton [207,764] PureMac, 12 MB
         AXButton [207,809] Python Launcher, 400 KB
         AXButton [207,854] Python Launcher, 397 KB
         AXButton [207,899] Python Launcher, 397 KB
         AXButton [207,944] Python Launcher, 397 KB
         AXButton [207,989] Python Launcher, 402 KB
         AXButton [207,1034] Slack, 285.2 MB
         AXButton [207,1079] Spotify, 458.2 MB
         AXButton [207,1124] Visual Studio Code, 968.1 MB
         AXButton [207,1169] Xcode_26.0.1, 11.39 GB
         AXButton [207,1214] Xcode_26.1.1, 11.46 GB
         AXButton [207,1259] Xcode_26.2, 11.53 GB
         AXButton [207,1304] Xcode_26.3, 11.57 GB
         AXButton [207,1349] Xcode_26.4.1, 11.84 GB
         AXButton [207,1394] Xcode_26.5, 11.88 GB
         AXButton [207,1439] Xcode_26.6, 11.9 GB
         AXButton [207,1484] Zoom, 509.2 MB
        AXUnknown [335,382] Right click to reset size
        AXImage [374,104] Search
        AXStaticText [375,142] 4/4 files
        AXStaticText [900,142] Updated 13s ago
          AXButton [363,191] Selected
          AXStaticText [447,182] OBS | OBS.app
          AXStaticText [462,203] Applications | /Applications/OBS.app
          AXImage [500,203] Forward | /Applications/OBS.app
          AXStaticText [529,203] OBS.app | /Applications/OBS.app
          AXStaticText [913,191] 504.1 MB
          AXButton [363,245] Selected
          AXStaticText [525,236] com.obsproject.obs-studio | com.obsproject.obs-studio
          AXStaticText [439,257] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
          AXImage [455,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
          AXStaticText [480,257] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
          AXImage [505,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
          AXStaticText [518,257] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
          AXImage [531,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
          AXStaticText [610,257] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
          AXImage [690,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
          AXStaticText [702,257] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
          AXImage [714,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
          AXStaticText [787,257] com.obsproject.obs-studio | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
          AXStaticText [917,245] Zero KB
          AXButton [363,299] Selected
          AXStaticText [541,290] com.obsproject.obs-studio.plist | com.obsproject.obs-studio.plist
          AXImage [665,290] doc.badge.gearshape.fill | Plist File
          AXStaticText [446,311] Users | ~/Library/Preferences/com.obsproject.obs-studio.plist
          AXImage [468,311] Forward | ~/Library/Preferences/com.obsproject.obs-studio.plist
          AXStaticText [492,311] runner | ~/Library/Preferences/com.obsproject.obs-studio.plist
          AXImage [516,311] Forward | ~/Library/Preferences/com.obsproject.obs-studio.plist
          AXStaticText [541,311] Library | ~/Library/Preferences/com.obsproject.obs-studio.plist
          AXImage [566,311] Forward | ~/Library/Preferences/com.obsproject.obs-studio.plist
          AXStaticText [603,311] Preferences | ~/Library/Preferences/com.obsproject.obs-studio.plist
          AXImage [640,311] Forward | ~/Library/Preferences/com.obsproject.obs-studio.plist
          AXStaticText [725,311] com.obsproject.obs-studio.plist | ~/Library/Preferences/com.obsproject.obs-studio.plist
          AXStaticText [915,299] 73 bytes
          AXButton [363,353] Selected
          AXStaticText [447,344] OBS | OBS
          AXStaticText [446,365] Users | ~/Movies/OBS
          AXImage [468,365] Forward | ~/Movies/OBS
          AXStaticText [492,365] runner | ~/Movies/OBS
          AXImage [516,365] Forward | ~/Movies/OBS
          AXStaticText [541,365] Movies | ~/Movies/OBS
          AXImage [566,365] Forward | ~/Movies/OBS
          AXStaticText [585,365] OBS | ~/Movies/OBS
          AXStaticText [919,353] 5 bytes
        AXImage [551,641] Warning
        AXButton [570,655] Deselect All
        AXStaticText [669,641] Privileged Helper Not Installed!
        AXButton [705,655] Delete 504.1 MB
        AXButton [923,641] Close
        AXButton [609,689] Enable Helper | Open Settings to enable the Privileged Helper
        AXButton [901,689] See more
         AXLink [362,710] OBS
         AXButton [385,710] Remove
         AXMenuButton [178,57] Window
         AXImage [220,56] arrowshape.left.fill
         AXStaticText [271,56] Switch Utilities
        AXButton [341,57] Settings
        AXButton [749,57] Console
        AXButton [795,57] View
        AXButton [842,57] Name
        AXButton [888,57] Refresh
        AXButton [934,57] Info
       AXButton [88,57] 
       AXButton [134,57] 
       AXButton [111,57] 
         AXStaticText [512,280] Important
         AXStaticText [512,380] Always confirm the files marked for removal. In rare cases, unrelated files may be found when app names are too similar.
         AXButton [512,477] Close | Dismiss, Dismiss
pressed Delete 504.1 MB: ok
nothing called ^(Yes|OK|Uninstall|Remove|Delete|Confirm)
      in the Trash now:
- pearcleaner | OBS.app | THE APP IS STILL THERE
- pearcleaner | OBS.app | 1 of 1 places stay, 8 KB: ~/Library/Application Support/obs-studio (8 KB)
  mole 01:26:43
      spawn mo uninstall OBS
      ]7501;state=working:app=mole\
      ◎ Matched 1 app(s):
      1. OBS Studio        510.9MB  |  Last: Today
      Files to be removed:
      ◎ OBS Studio [Brew] · 510.9MB
        ✓ /Applications/OBS.app · 510.9MB
      Personal data to remove, press D to choose:
        ✓ /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.obsproject.obs-studio
        ✓ ~/Library/Preferences/com.obsproject.obs-studio.plist · 4KB
      ➤ Remove 1 app, 510.9MB, including personal data  Enter confirm, ESC cancel: /tmp/uninst-parts.sh: line 8: 39967 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
      in the Trash now:
- mole | OBS.app | THE APP IS STILL THERE
- mole | OBS.app | 1 of 1 places stay, 8 KB: ~/Library/Application Support/obs-studio (8 KB)
  puremac 01:30:27
pressed Uninstaller: ok
nothing called ^OBS
      window Uninstaller
        31,87 AXButton Hide Sidebar
        31,237 Uninstaller
        31,567 AXButton Find a Tool
        31,606 AXButton Refresh
        31,641 AXButton Review Removal
        47,688 AXButton Search
        50,60 AXButton this button also has an action to zoom the window
        86,14 AXButton Care | Expanded
        91,245 AXHeading Installed Apps
        92,603 0
        108,25 AXButton Overview
        136,25 AXButton Protection
        164,25 AXButton Performance
        192,25 AXButton Apple Features
        230,14 AXButton Applications | Expanded
        252,25 AXButton Uninstaller
        280,25 AXButton App Updates
        308,25 AXButton Leftovers
        346,14 AXButton Tools | Expanded
        368,25 AXButton Space Explorer
        395,25 AXButton Duplicate Finder
        396,780 Select an App
        424,25 AXButton Similar Photos
        424,679 Select an app from the list to see all its related files across your system.
        451,25 AXHeading Cleanup
        479,25 AXHeading Developer Cleanup
        695,18 AXButton Settings
nothing called ^(Uninstall|Remove|Move to Trash|Delete)( |$|…)
nothing called ^(Uninstall|Remove|Move to Trash|Delete|Confirm|OK)( |$|…)
      in the Trash now:
- puremac | OBS.app | THE APP IS STILL THERE
- puremac | OBS.app | 1 of 1 places stay, 8 KB: ~/Library/Application Support/obs-studio (8 KB)

### Slack.app
  pearcleaner 01:31:14
pressed Close: ok
      AXWindow [512,382] Pearcleaner
        AXMenuButton [297,93] Drag
         AXStaticText [107,142] System
         AXStaticText [152,142] 30
         AXButton [207,179] AppCleaner, 7.6 MB
         AXButton [207,224] Figma, 293 MB
         AXButton [207,269] Firefox, 555.3 MB
         AXButton [207,314] Google Chrome, 790.7 MB
         AXButton [207,359] Google Chrome for Testing, 394.7 MB
         AXButton [207,404] IDLE, 188 KB
         AXButton [207,449] IDLE, 187 KB
         AXButton [207,494] IDLE, 187 KB
         AXButton [207,539] IDLE, 188 KB
         AXButton [207,584] IDLE, 187 KB
         AXButton [207,629] Microsoft Edge, 1 GB
         AXButton [207,674] OBS, 504.1 MB
         AXButton [207,719] PowerShell, 275 KB
         AXButton [207,764] PureMac, 12 MB
         AXButton [207,809] Python Launcher, 400 KB
         AXButton [207,854] Python Launcher, 397 KB
         AXButton [207,899] Python Launcher, 397 KB
         AXButton [207,944] Python Launcher, 402 KB
         AXButton [207,989] Python Launcher, 397 KB
         AXImage [313,1035] Close
         AXButton [207,1034] Slack
         AXButton [207,1079] Spotify, 458.2 MB
         AXButton [207,1124] Visual Studio Code, 968.1 MB
         AXButton [207,1169] Xcode_26.0.1, 11.39 GB
         AXButton [207,1214] Xcode_26.1.1, 11.46 GB
         AXButton [207,1259] Xcode_26.2, 11.53 GB
         AXButton [207,1304] Xcode_26.3, 11.57 GB
         AXButton [207,1349] Xcode_26.4.1, 11.84 GB
         AXButton [207,1394] Xcode_26.5, 11.88 GB
         AXButton [207,1439] Xcode_26.6, 11.9 GB
         AXButton [207,1484] Zoom, 509.2 MB
        AXUnknown [335,382] Right click to reset size
        AXImage [374,104] Search
        AXStaticText [374,142] 7/7 files
        AXStaticText [900,142] Updated 15s ago
          AXButton [363,191] Selected
          AXStaticText [450,182] Slack | Slack.app
          AXStaticText [462,203] Applications | /Applications/Slack.app
          AXImage [500,203] Forward | /Applications/Slack.app
          AXStaticText [532,203] Slack.app | /Applications/Slack.app
          AXStaticText [912,191] 285.2 MB
          AXButton [363,245] Selected
          AXStaticText [529,236] com.tinyspeck.slackmacgap | com.tinyspeck.slackmacgap
          AXStaticText [439,257] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
          AXImage [455,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
          AXStaticText [480,257] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
          AXImage [505,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
          AXStaticText [518,257] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
          AXImage [531,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
          AXStaticText [607,257] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
          AXImage [683,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
          AXStaticText [695,257] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
          AXImage [707,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
          AXStaticText [783,257] com.tinyspeck.slackmacgap | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
          AXStaticText [917,245] Zero KB
          AXButton [363,299] Selected
          AXStaticText [552,290] com.tinyspeck.slackmacgap.helper | com.tinyspeck.slackmacgap.helper
          AXStaticText [439,311] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap.helper
          AXImage [455,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap.helper
          AXStaticText [480,311] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap.helper
          AXImage [505,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap.helper
          AXStaticText [518,311] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap.helper
          AXImage [531,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap.helper
          AXStaticText [610,311] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap.helper
          AXImage [690,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap.helper
          AXStaticText [702,311] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap.helper
          AXImage [714,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap.helper
          AXStaticText [791,311] com.tinyspeck.slackmacgap.helper | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap.helper
          AXStaticText [920,299] 726 KB
          AXButton [363,353] Selected
          AXStaticText [545,344] com.tinyspeck.slackmacgap.plist | com.tinyspeck.slackmacgap.plist
          AXImage [673,344] doc.badge.gearshape.fill | Plist File
          AXStaticText [446,365] Users | ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
          AXImage [468,365] Forward | ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
          AXStaticText [492,365] runner | ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
          AXImage [516,365] Forward | ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
          AXStaticText [541,365] Library | ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
          AXImage [566,365] Forward | ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
          AXStaticText [603,365] Preferences | ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
          AXImage [640,365] Forward | ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
          AXStaticText [728,365] com.tinyspeck.slackmacgap.plist | ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
          AXStaticText [912,353] 149 bytes
          AXButton [363,407] Selected
          AXStaticText [544,398] com.tinyspeck.slackmacgap.sfl4 | com.tinyspeck.slackmacgap.sfl4
          AXStaticText [446,419] Users | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.tinyspeck.
          AXImage [468,419] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.tinyspeck.sla
          AXStaticText [492,419] runner | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.tinyspeck
          AXImage [516,419] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.tinyspeck.sla
          AXStaticText [541,419] Library | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.tinyspec
          AXImage [566,419] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.tinyspeck.sla
          AXStaticText [599,419] Application Support | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/
          AXImage [633,419] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.tinyspeck.sla
          AXStaticText [667,419] com.apple.sharedfilelist | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocum
          AXImage [702,419] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.tinyspeck.sla
          AXStaticText [741,419] com.apple.LSSharedFileList.ApplicationRecentDocuments | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFi
          AXImage [780,419] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.tinyspeck.sla
          AXStaticText [815,419] com.tinyspeck.slackmacgap.sfl4 | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecen
          AXStaticText [911,407] 796 bytes
          AXButton [363,461] Selected
          AXStaticText [450,452] Slack | Slack
          AXStaticText [446,473] Users | ~/Documents/Slack
          AXImage [468,473] Forward | ~/Documents/Slack
          AXStaticText [492,473] runner | ~/Documents/Slack
          AXImage [516,473] Forward | ~/Documents/Slack
          AXStaticText [551,473] Documents | ~/Documents/Slack
          AXImage [587,473] Forward | ~/Documents/Slack
          AXStaticText [608,473] Slack | ~/Documents/Slack
          AXStaticText [919,461] 5 bytes
          AXButton [363,515] Selected
          AXStaticText [450,506] Slack | Slack
          AXStaticText [446,527] Users | ~/Library/Application Support/Slack
          AXImage [468,527] Forward | ~/Library/Application Support/Slack
          AXStaticText [492,527] runner | ~/Library/Application Support/Slack
          AXImage [516,527] Forward | ~/Library/Application Support/Slack
          AXStaticText [541,527] Library | ~/Library/Application Support/Slack
          AXImage [566,527] Forward | ~/Library/Application Support/Slack
          AXStaticText [622,527] Application Support | ~/Library/Application Support/Slack
          AXImage [678,527] Forward | ~/Library/Application Support/Slack
          AXStaticText [699,527] Slack | ~/Library/Application Support/Slack
          AXStaticText [920,515] 9.9 MB
        AXImage [551,641] Warning
        AXButton [569,655] Deselect All
        AXStaticText [669,641] Privileged Helper Not Installed!
        AXButton [705,655] Delete 295.9 MB
        AXButton [923,641] Close
        AXButton [609,689] Enable Helper | Open Settings to enable the Privileged Helper
        AXButton [901,689] See more
         AXLink [365,710] Slack
         AXButton [391,710] Remove
         AXMenuButton [178,57] Window
         AXImage [220,56] arrowshape.left.fill
         AXStaticText [271,56] Switch Utilities
        AXButton [341,57] Settings
        AXButton [749,57] Console
        AXButton [795,57] View
        AXButton [842,57] Name
        AXButton [888,57] Refresh
        AXButton [934,57] Info
       AXButton [88,57] 
       AXButton [134,57] 
       AXButton [111,57] 
         AXStaticText [512,280] Important
         AXStaticText [512,380] Always confirm the files marked for removal. In rare cases, unrelated files may be found when app names are too similar.
         AXButton [512,477] Close | Dismiss, Dismiss
pressed Delete 295.9 MB: ok
nothing called ^(Yes|OK|Uninstall|Remove|Delete|Confirm)
      in the Trash now:
- pearcleaner | Slack.app | THE APP IS STILL THERE
- pearcleaner | Slack.app | 2 of 2 places stay, 9892 KB: ~/Library/Application Support/Slack (9888 KB);~/Library/Preferences/com.tinyspeck.slackmacgap.plist (4 KB)
  mole 01:31:57
      spawn mo uninstall slack
      ]7501;state=working:app=mole\
      ⠲ Collecting metadata...
      ◎ Matched 1 app(s):
      1. Slack             297.5MB  |  Last: Today
      Files to be removed:
      ◎ Slack [Brew] · 297.5MB
        ✓ /Applications/Slack.app · 297.5MB
      Personal data to remove, press D to choose:
        ✓ /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.tinyspeck.slackmacgap
        ✓ ~/Library/Preferences/com.tinyspeck.slackmacgap.plist · 4KB
      Personal data kept:
        ⊙ ~/Library/Application Support/Slack
        ⊙ ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.tinyspeck.slackmacgap.sfl4
      ➤ Remove 1 app, 297.5MB, including personal data  Enter confirm, ESC cancel: /tmp/uninst-parts.sh: line 8: 52074 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
      in the Trash now:
- mole | Slack.app | THE APP IS STILL THERE
- mole | Slack.app | 2 of 2 places stay, 9892 KB: ~/Library/Application Support/Slack (9888 KB);~/Library/Preferences/com.tinyspeck.slackmacgap.plist (4 KB)
  puremac 01:35:41
pressed Uninstaller: ok
      AXWindow [512,377] Uninstaller
           AXOutline [114,378] Sidebar
               AXButton [120,93] Care | Expanded
              AXButton [118,116] Overview
              AXButton [118,144] Protection
              AXButton [118,172] Performance
              AXButton [118,200] Apple Features
               AXButton [120,237] Applications | Expanded
              AXButton [118,260] Uninstaller
              AXButton [118,288] App Updates
              AXButton [118,316] Leftovers
               AXButton [120,353] Tools | Expanded
              AXButton [118,376] Space Explorer
              AXButton [118,404] Duplicate Finder
              AXButton [118,432] Similar Photos
              AXHeading [118,460] Cleanup
              AXDisclosureTriangle [18,460] 0
              AXHeading [118,488] Developer Cleanup
              AXDisclosureTriangle [18,488] 0
          AXButton [114,703] Settings
         AXSplitter [228,403] 228
            AXHeading [291,99] Installed Apps
            AXStaticText [606,99] 0
            AXBusyIndicator [427,419] Loading installed apps... | 0
           AXSplitter [626,403] 397
            AXStaticText [825,404] Select an App
            AXStaticText [825,439] Select an app from the list to see all its related files across your system.
        AXButton [108,57] Hide Sidebar
        AXButton [586,57] Find a Tool
        AXButton [623,57] Refresh
        AXButton [662,57] Review Removal
          AXButton [700,58] Search
       AXButton [26,57] 
       AXButton [66,57] this button also has an action to zoom the window
       AXButton [46,57] 
       AXStaticText [402,57] Uninstaller
nothing called ^Slack
      window Uninstaller
        31,87 AXButton Hide Sidebar
        31,237 Uninstaller
        31,567 AXButton Find a Tool
        31,606 AXButton Refresh
        31,641 AXButton Review Removal
        47,688 AXButton Search
        50,60 AXButton this button also has an action to zoom the window
        86,14 AXButton Care | Expanded
        91,245 AXHeading Installed Apps
        92,603 0
        108,25 AXButton Overview
        136,25 AXButton Protection
        164,25 AXButton Performance
        192,25 AXButton Apple Features
        230,14 AXButton Applications | Expanded
        252,25 AXButton Uninstaller
        280,25 AXButton App Updates
        308,25 AXButton Leftovers
        346,14 AXButton Tools | Expanded
        368,25 AXButton Space Explorer
        395,25 AXButton Duplicate Finder
        396,780 Select an App
        424,25 AXButton Similar Photos
        424,679 Select an app from the list to see all its related files across your system.
        451,25 AXHeading Cleanup
        479,25 AXHeading Developer Cleanup
        695,18 AXButton Settings
nothing called ^(Uninstall|Remove|Move to Trash|Delete)( |$|…)
nothing called ^(Uninstall|Remove|Move to Trash|Delete|Confirm|OK)( |$|…)
      in the Trash now:
- puremac | Slack.app | THE APP IS STILL THERE
- puremac | Slack.app | 2 of 2 places stay, 9892 KB: ~/Library/Application Support/Slack (9888 KB);~/Library/Preferences/com.tinyspeck.slackmacgap.plist (4 KB)

### Spotify.app
  pearcleaner 01:36:30
pressed Close: ok
      AXWindow [512,382] Pearcleaner
        AXMenuButton [297,93] Drag
         AXStaticText [107,142] System
         AXStaticText [152,142] 30
         AXButton [207,179] AppCleaner, 7.6 MB
         AXButton [207,224] Figma, 293 MB
         AXButton [207,269] Firefox, 555.3 MB
         AXButton [207,314] Google Chrome, 790.7 MB
         AXButton [207,359] Google Chrome for Testing, 394.7 MB
         AXButton [207,404] IDLE, 188 KB
         AXButton [207,449] IDLE, 187 KB
         AXButton [207,494] IDLE, 187 KB
         AXButton [207,539] IDLE, 187 KB
         AXButton [207,584] IDLE, 188 KB
         AXButton [207,629] Microsoft Edge, 1 GB
         AXButton [207,674] OBS, 504.1 MB
         AXButton [207,719] PowerShell, 275 KB
         AXButton [207,764] PureMac, 12 MB
         AXButton [207,809] Python Launcher, 400 KB
         AXButton [207,854] Python Launcher, 397 KB
         AXButton [207,899] Python Launcher, 397 KB
         AXButton [207,944] Python Launcher, 397 KB
         AXButton [207,989] Python Launcher, 402 KB
         AXButton [207,1034] Slack, 285.2 MB
         AXImage [313,1080] Close
         AXButton [207,1079] Spotify
         AXButton [207,1124] Visual Studio Code, 968.1 MB
         AXButton [207,1169] Xcode_26.0.1, 11.39 GB
         AXButton [207,1214] Xcode_26.1.1, 11.46 GB
         AXButton [207,1259] Xcode_26.2, 11.53 GB
         AXButton [207,1304] Xcode_26.3, 11.57 GB
         AXButton [207,1349] Xcode_26.4.1, 11.84 GB
         AXButton [207,1394] Xcode_26.5, 11.88 GB
         AXButton [207,1439] Xcode_26.6, 11.9 GB
         AXButton [207,1484] Zoom, 509.2 MB
        AXUnknown [335,382] Right click to reset size
        AXImage [374,104] Search
        AXStaticText [379,142] 16/16 files
        AXStaticText [900,142] Updated 14s ago
          AXButton [363,191] Selected
          AXStaticText [456,182] Spotify | Spotify.app
          AXStaticText [462,203] Applications | /Applications/Spotify.app
          AXImage [500,203] Forward | /Applications/Spotify.app
          AXStaticText [535,203] Spotify.app | /Applications/Spotify.app
          AXStaticText [912,191] 458.2 MB
          AXButton [363,245] Selected
          AXStaticText [600,236] com.apple.WebKit.Networking+com.spotify.client | com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [439,257] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.Networking+com.spotify.client
          AXImage [455,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [480,257] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.Networking+com.spotify.client
          AXImage [505,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [518,257] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.Networking+com.spotify.client
          AXImage [531,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [607,257] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.Networking+com.spotify.client
          AXImage [683,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [695,257] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.Networking+com.spotify.client
          AXImage [707,257] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [784,257] com.apple.WebKit.Networking+com.spotify.client | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.Networking+com.spotify.clien
          AXStaticText [917,245] Zero KB
          AXButton [363,299] Selected
          AXStaticText [600,290] com.apple.WebKit.Networking+com.spotify.client | com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [439,311] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.Networking+com.spotify.client
          AXImage [455,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [480,311] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.Networking+com.spotify.client
          AXImage [505,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [518,311] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.Networking+com.spotify.client
          AXImage [531,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [607,311] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.Networking+com.spotify.client
          AXImage [683,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [694,311] T | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.Networking+com.spotify.client
          AXImage [706,311] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.Networking+com.spotify.client
          AXStaticText [784,311] com.apple.WebKit.Networking+com.spotify.client | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.Networking+com.spotify.clien
          AXStaticText [917,299] Zero KB
          AXButton [363,353] Selected
          AXStaticText [603,344] com.apple.WebKit.WebContent+com.spotify.client | com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [439,365] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.WebContent+com.spotify.client
          AXImage [455,365] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [480,365] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.WebContent+com.spotify.client
          AXImage [505,365] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [518,365] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.WebContent+com.spotify.client
          AXImage [531,365] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [607,365] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.WebContent+com.spotify.client
          AXImage [683,365] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [694,365] T | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.WebContent+com.spotify.client
          AXImage [706,365] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [783,365] com.apple.WebKit.WebContent+com.spotify.client | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.apple.WebKit.WebContent+com.spotify.clien
          AXStaticText [917,353] Zero KB
          AXButton [363,407] Selected
          AXStaticText [603,398] com.apple.WebKit.WebContent+com.spotify.client | com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [439,419] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.WebContent+com.spotify.client
          AXImage [455,419] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [480,419] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.WebContent+com.spotify.client
          AXImage [505,419] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [518,419] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.WebContent+com.spotify.client
          AXImage [531,419] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [607,419] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.WebContent+com.spotify.client
          AXImage [683,419] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [695,419] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.WebContent+com.spotify.client
          AXImage [707,419] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.WebContent+com.spotify.client
          AXStaticText [784,419] com.apple.WebKit.WebContent+com.spotify.client | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.apple.WebKit.WebContent+com.spotify.clien
          AXStaticText [917,407] Zero KB
          AXButton [363,461] Selected
          AXStaticText [492,452] com.spotify.client | com.spotify.client
          AXStaticText [446,473] Users | ~/Library/HTTPStorages/com.spotify.client
          AXImage [468,473] Forward | ~/Library/HTTPStorages/com.spotify.client
          AXStaticText [492,473] runner | ~/Library/HTTPStorages/com.spotify.client
          AXImage [516,473] Forward | ~/Library/HTTPStorages/com.spotify.client
          AXStaticText [541,473] Library | ~/Library/HTTPStorages/com.spotify.client
          AXImage [566,473] Forward | ~/Library/HTTPStorages/com.spotify.client
          AXStaticText [609,473] HTTPStorages | ~/Library/HTTPStorages/com.spotify.client
          AXImage [653,473] Forward | ~/Library/HTTPStorages/com.spotify.client
          AXStaticText [704,473] com.spotify.client | ~/Library/HTTPStorages/com.spotify.client
          AXStaticText [923,461] 53 KB
          AXButton [363,515] Selected
          AXStaticText [492,506] com.spotify.client | com.spotify.client
          AXStaticText [439,527] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.spotify.client
          AXImage [455,527] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.spotify.client
          AXStaticText [480,527] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.spotify.client
          AXImage [505,527] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.spotify.client
          AXStaticText [518,527] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.spotify.client
          AXImage [531,527] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.spotify.client
          AXStaticText [628,527] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.spotify.client
          AXImage [725,527] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.spotify.client
          AXStaticText [736,527] T | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.spotify.client
          AXImage [748,527] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.spotify.client
          AXStaticText [799,527] com.spotify.client | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/com.spotify.client
          AXStaticText [917,515] Zero KB
          AXButton [363,569] Selected
          AXStaticText [492,560] com.spotify.client | com.spotify.client
          AXStaticText [446,581] Users | ~/Library/Caches/com.spotify.client
          AXImage [468,581] Forward | ~/Library/Caches/com.spotify.client
          AXStaticText [492,581] runner | ~/Library/Caches/com.spotify.client
          AXImage [516,581] Forward | ~/Library/Caches/com.spotify.client
          AXStaticText [541,581] Library | ~/Library/Caches/com.spotify.client
          AXImage [566,581] Forward | ~/Library/Caches/com.spotify.client
          AXStaticText [592,581] Caches | ~/Library/Caches/com.spotify.client
          AXImage [618,581] Forward | ~/Library/Caches/com.spotify.client
          AXStaticText [669,581] com.spotify.client | ~/Library/Caches/com.spotify.client
          AXStaticText [917,569] 89.1 MB
          AXButton [363,623] Selected
          AXStaticText [492,614] com.spotify.client | com.spotify.client
          AXStaticText [446,635] Users | ~/Library/WebKit/com.spotify.client
          AXImage [468,635] Forward | ~/Library/WebKit/com.spotify.client
          AXStaticText [492,635] runner | ~/Library/WebKit/com.spotify.client
          AXImage [516,635] Forward | ~/Library/WebKit/com.spotify.client
          AXStaticText [541,635] Library | ~/Library/WebKit/com.spotify.client
          AXImage [566,635] Forward | ~/Library/WebKit/com.spotify.client
          AXStaticText [591,635] WebKit | ~/Library/WebKit/com.spotify.client
          AXImage [617,635] Forward | ~/Library/WebKit/com.spotify.client
          AXStaticText [668,635] com.spotify.client | ~/Library/WebKit/com.spotify.client
          AXStaticText [920,623] 519 KB
          AXButton [363,677] Selected
          AXStaticText [492,668] com.spotify.client | com.spotify.client
          AXStaticText [439,689] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
          AXImage [455,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
          AXStaticText [480,689] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
          AXImage [505,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
          AXStaticText [518,689] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
          AXImage [531,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
          AXStaticText [628,689] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
          AXImage [725,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
          AXStaticText [737,689] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
          AXImage [749,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
          AXStaticText [800,689] com.spotify.client | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
          AXStaticText [917,677] Zero KB
          AXButton [363,731] Selected
          AXStaticText [516,722] com.spotify.client.helper | com.spotify.client.helper
          AXStaticText [439,743] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client.helper
          AXImage [455,743] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client.helper
          AXStaticText [480,743] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client.helper
          AXImage [505,743] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client.helper
          AXStaticText [518,743] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client.helper
          AXImage [531,743] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client.helper
          AXStaticText [616,743] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client.helper
          AXImage [702,743] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client.helper
          AXStaticText [714,743] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client.helper
          AXImage [726,743] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client.helper
          AXStaticText [794,743] com.spotify.client.helper | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client.helper
          AXStaticText [919,731] 462 KB
          AXButton [363,785] Selected
          AXStaticText [509,776] com.spotify.client.plist | com.spotify.client.plist
          AXImage [600,776] doc.badge.gearshape.fill | Plist File
          AXStaticText [446,797] Users | ~/Library/Preferences/com.spotify.client.plist
          AXImage [468,797] Forward | ~/Library/Preferences/com.spotify.client.plist
          AXStaticText [492,797] runner | ~/Library/Preferences/com.spotify.client.plist
          AXImage [516,797] Forward | ~/Library/Preferences/com.spotify.client.plist
          AXStaticText [541,797] Library | ~/Library/Preferences/com.spotify.client.plist
          AXImage [566,797] Forward | ~/Library/Preferences/com.spotify.client.plist
          AXStaticText [603,797] Preferences | ~/Library/Preferences/com.spotify.client.plist
          AXImage [640,797] Forward | ~/Library/Preferences/com.spotify.client.plist
          AXStaticText [703,797] com.spotify.client.plist | ~/Library/Preferences/com.spotify.client.plist
          AXStaticText [911,785] 252 bytes
          AXButton [363,839] Selected
          AXStaticText [555,830] com.spotify.client.startuphelper.sfl4 | com.spotify.client.startuphelper.sfl4
          AXStaticText [446,851] Users | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.spotify.cl
          AXImage [468,851] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.spotify.clien
          AXStaticText [492,851] runner | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.spotify.c
          AXImage [516,851] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.spotify.clien
          AXStaticText [541,851] Library | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.spotify.
          AXImage [566,851] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.spotify.clien
          AXStaticText [599,851] Application Support | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/
          AXImage [633,851] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.spotify.clien
          AXStaticText [667,851] com.apple.sharedfilelist | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocum
          AXImage [702,851] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.spotify.clien
          AXStaticText [741,851] com.apple.LSSharedFileList.ApplicationRecentDocuments | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFi
          AXImage [780,851] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.spotify.clien
          AXStaticText [816,851] com.spotify.client.startuphelper.sfl4 | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.Applicati
          AXStaticText [912,839] 767 bytes
          AXButton [363,893] Selected
          AXStaticText [464,884] io.branch | io.branch
          AXStaticText [446,905] Users | ~/Library/Application Support/io.branch
          AXImage [468,905] Forward | ~/Library/Application Support/io.branch
          AXStaticText [492,905] runner | ~/Library/Application Support/io.branch
          AXImage [516,905] Forward | ~/Library/Application Support/io.branch
          AXStaticText [541,905] Library | ~/Library/Application Support/io.branch
          AXImage [566,905] Forward | ~/Library/Application Support/io.branch
          AXStaticText [622,905] Application Support | ~/Library/Application Support/io.branch
          AXImage [678,905] Forward | ~/Library/Application Support/io.branch
          AXStaticText [709,905] io.branch | ~/Library/Application Support/io.branch
          AXStaticText [927,893] 2 KB
          AXButton [363,947] Selected
          AXStaticText [456,938] Spotify | Spotify
          AXStaticText [446,959] Users | ~/Music/Spotify
          AXImage [468,959] Forward | ~/Music/Spotify
          AXStaticText [492,959] runner | ~/Music/Spotify
          AXImage [516,959] Forward | ~/Music/Spotify
          AXStaticText [538,959] Music | ~/Music/Spotify
          AXImage [561,959] Forward | ~/Music/Spotify
          AXStaticText [586,959] Spotify | ~/Music/Spotify
          AXStaticText [919,947] 5 bytes
          AXButton [363,1001] Selected
          AXStaticText [456,992] Spotify | Spotify
          AXStaticText [446,1013] Users | ~/Library/Application Support/Spotify
          AXImage [468,1013] Forward | ~/Library/Application Support/Spotify
          AXStaticText [492,1013] runner | ~/Library/Application Support/Spotify
          AXImage [516,1013] Forward | ~/Library/Application Support/Spotify
          AXStaticText [541,1013] Library | ~/Library/Application Support/Spotify
          AXImage [566,1013] Forward | ~/Library/Application Support/Spotify
          AXStaticText [622,1013] Application Support | ~/Library/Application Support/Spotify
          AXImage [678,1013] Forward | ~/Library/Application Support/Spotify
          AXStaticText [703,1013] Spotify | ~/Library/Application Support/Spotify
          AXStaticText [923,1001] 22 KB
        AXImage [551,641] Warning
        AXButton [569,655] Deselect All
        AXStaticText [669,641] Privileged Helper Not Installed!
        AXButton [705,655] Delete 548.3 MB
        AXButton [923,641] Close
        AXButton [609,689] Enable Helper | Open Settings to enable the Privileged Helper
        AXButton [901,689] See more
         AXLink [370,710] Spotify
         AXButton [400,710] Remove
         AXMenuButton [178,57] Window
         AXImage [220,56] arrowshape.left.fill
         AXStaticText [271,56] Switch Utilities
        AXButton [341,57] Settings
        AXButton [749,57] Console
        AXButton [795,57] View
        AXButton [842,57] Name
        AXButton [888,57] Refresh
        AXButton [934,57] Info
       AXButton [88,57] 
pressed Delete 548.3 MB: ok
nothing called ^(Yes|OK|Uninstall|Remove|Delete|Confirm)
      in the Trash now:
- pearcleaner | Spotify.app | THE APP IS STILL THERE
- pearcleaner | Spotify.app | 7 of 7 places stay, 88456 KB: ~/Library/Application Support/io.branch (8 KB);~/Library/Application Support/Spotify (48 KB);~/Library/Caches/com.spotify.client (87640 KB);~/Library/Caches/io.branch.network.cache (180 KB);~/Library/HTTPStorages/com.spotify.client (56 KB);~/Library/Preferences/com.spotify.client.plist (4 KB);~/Library/WebKit/com.spotify.client (520 KB)
  mole 01:37:14
      spawn mo uninstall spotify
      ]7501;state=working:app=mole\
      ◎ Matched 1 app(s):
      1. Spotify           467.8MB  |  Last: Today
      Files to be removed:
      ◎ Spotify [Brew] · 468.4MB
        ✓ /Applications/Spotify.app · 467.8MB
        ✓ ~/Library/Caches/com.apple.nsurlsessiond/Downloads/com.spotify.client
      Personal data to remove, press D to choose:
        ✓ ~/Library/WebKit/com.spotify.client · 532KB
        ✓ ~/Library/HTTPStorages/com.spotify.client · 57KB
        ✓ /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.spotify.client
        ✓ ~/Library/Preferences/com.spotify.client.plist · 4KB
      Personal data kept:
        ⊙ ~/Library/Application Support/Spotify
        ⊙ ~/Library/Caches/com.spotify.client
      ➤ Remove 1 app, 468.4MB, including personal data  Enter confirm, ESC cancel: /tmp/uninst-parts.sh: line 8: 64996 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
      in the Trash now:
- mole | Spotify.app | THE APP IS STILL THERE
- mole | Spotify.app | 7 of 7 places stay, 88456 KB: ~/Library/Application Support/io.branch (8 KB);~/Library/Application Support/Spotify (48 KB);~/Library/Caches/com.spotify.client (87640 KB);~/Library/Caches/io.branch.network.cache (180 KB);~/Library/HTTPStorages/com.spotify.client (56 KB);~/Library/Preferences/com.spotify.client.plist (4 KB);~/Library/WebKit/com.spotify.client (520 KB)
  puremac 01:40:59
pressed Uninstaller: ok
nothing called ^Spotify
      window Uninstaller
        31,87 AXButton Hide Sidebar
        31,237 Uninstaller
        31,567 AXButton Find a Tool
        31,606 AXButton Refresh
        31,641 AXButton Review Removal
        47,688 AXButton Search
        50,60 AXButton this button also has an action to zoom the window
        86,14 AXButton Care | Expanded
        91,245 AXHeading Installed Apps
        92,603 0
        108,25 AXButton Overview
        136,25 AXButton Protection
        164,25 AXButton Performance
        192,25 AXButton Apple Features
        230,14 AXButton Applications | Expanded
        252,25 AXButton Uninstaller
        280,25 AXButton App Updates
        308,25 AXButton Leftovers
        346,14 AXButton Tools | Expanded
        368,25 AXButton Space Explorer
        395,25 AXButton Duplicate Finder
        396,780 Select an App
        424,25 AXButton Similar Photos
        424,679 Select an app from the list to see all its related files across your system.
        451,25 AXHeading Cleanup
        479,25 AXHeading Developer Cleanup
        695,18 AXButton Settings
nothing called ^(Uninstall|Remove|Move to Trash|Delete)( |$|…)
nothing called ^(Uninstall|Remove|Move to Trash|Delete|Confirm|OK)( |$|…)
      in the Trash now:
- puremac | Spotify.app | THE APP IS STILL THERE
- puremac | Spotify.app | 7 of 7 places stay, 88456 KB: ~/Library/Application Support/io.branch (8 KB);~/Library/Application Support/Spotify (48 KB);~/Library/Caches/com.spotify.client (87640 KB);~/Library/Caches/io.branch.network.cache (180 KB);~/Library/HTTPStorages/com.spotify.client (56 KB);~/Library/Preferences/com.spotify.client.plist (4 KB);~/Library/WebKit/com.spotify.client (520 KB)

### Visual Studio Code.app
  pearcleaner 01:41:47
pressed Close: ok
      AXWindow [512,382] Pearcleaner
        AXMenuButton [297,93] Drag
         AXStaticText [107,142] System
         AXStaticText [152,142] 30
         AXButton [207,179] AppCleaner, 7.6 MB
         AXButton [207,224] Figma, 293 MB
         AXButton [207,269] Firefox, 555.3 MB
         AXButton [207,314] Google Chrome, 790.7 MB
         AXButton [207,359] Google Chrome for Testing, 394.7 MB
         AXButton [207,404] IDLE, 188 KB
         AXButton [207,449] IDLE, 187 KB
         AXButton [207,494] IDLE, 187 KB
         AXButton [207,539] IDLE, 187 KB
         AXButton [207,584] IDLE, 188 KB
         AXButton [207,629] Microsoft Edge, 1 GB
         AXButton [207,674] OBS, 504.1 MB
         AXButton [207,719] PowerShell, 275 KB
         AXButton [207,764] PureMac, 12 MB
         AXButton [207,809] Python Launcher, 400 KB
         AXButton [207,854] Python Launcher, 397 KB
         AXButton [207,899] Python Launcher, 397 KB
         AXButton [207,944] Python Launcher, 397 KB
         AXButton [207,989] Python Launcher, 402 KB
         AXButton [207,1034] Slack, 285.2 MB
         AXButton [207,1079] Spotify, 458.2 MB
         AXImage [313,1125] Close
         AXButton [207,1124] Visual Studio Code
         AXButton [207,1169] Xcode_26.0.1, 11.39 GB
         AXButton [207,1214] Xcode_26.1.1, 11.46 GB
         AXButton [207,1259] Xcode_26.2, 11.53 GB
         AXButton [207,1304] Xcode_26.3, 11.57 GB
         AXButton [207,1349] Xcode_26.4.1, 11.84 GB
         AXButton [207,1394] Xcode_26.5, 11.88 GB
         AXButton [207,1439] Xcode_26.6, 11.9 GB
         AXButton [207,1484] Zoom, 509.2 MB
        AXUnknown [335,382] Right click to reset size
        AXImage [374,104] Search
        AXStaticText [379,142] 10/10 files
        AXStaticText [900,142] Updated 15s ago
          AXButton [363,191] Selected
          AXStaticText [497,182] Visual Studio Code | Visual Studio Code.app
          AXStaticText [462,203] Applications | /Applications/Visual Studio Code.app
          AXImage [500,203] Forward | /Applications/Visual Studio Code.app
          AXStaticText [564,203] Visual Studio Code.app | /Applications/Visual Studio Code.app
          AXStaticText [913,191] 968.1 MB
          AXButton [363,245] Selected
          AXStaticText [458,236] .vscode | .vscode
          AXStaticText [446,257] Users | ~/.vscode
          AXImage [468,257] Forward | ~/.vscode
          AXStaticText [492,257] runner | ~/.vscode
          AXImage [516,257] Forward | ~/.vscode
          AXStaticText [542,257] .vscode | ~/.vscode
          AXStaticText [911,245] 800 bytes
          AXButton [363,299] Selected
          AXStaticText [485,290] .vscode-shared | .vscode-shared
          AXStaticText [446,311] Users | ~/.vscode-shared
          AXImage [468,311] Forward | ~/.vscode-shared
          AXStaticText [492,311] runner | ~/.vscode-shared
          AXImage [516,311] Forward | ~/.vscode-shared
          AXStaticText [561,311] .vscode-shared | ~/.vscode-shared
          AXStaticText [923,299] 25 KB
          AXButton [363,353] Selected
          AXStaticText [450,344] Code | Code
          AXStaticText [446,365] Users | ~/Library/Application Support/Code
          AXImage [468,365] Forward | ~/Library/Application Support/Code
          AXStaticText [492,365] runner | ~/Library/Application Support/Code
          AXImage [516,365] Forward | ~/Library/Application Support/Code
          AXStaticText [541,365] Library | ~/Library/Application Support/Code
          AXImage [566,365] Forward | ~/Library/Application Support/Code
          AXStaticText [622,365] Application Support | ~/Library/Application Support/Code
          AXImage [678,365] Forward | ~/Library/Application Support/Code
          AXStaticText [699,365] Code | ~/Library/Application Support/Code
          AXStaticText [916,353] 32.3 MB
          AXButton [363,407] Selected
          AXStaticText [511,398] com.microsoft.VSCode | com.microsoft.VSCode
          AXStaticText [439,419] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
          AXImage [455,419] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
          AXStaticText [480,419] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
          AXImage [505,419] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
          AXStaticText [518,419] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
          AXImage [531,419] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
          AXStaticText [619,419] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
          AXImage [708,419] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
          AXStaticText [720,419] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
          AXImage [732,419] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
          AXStaticText [795,419] com.microsoft.VSCode | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
          AXStaticText [917,407] Zero KB
          AXButton [363,461] Selected
          AXStaticText [534,452] com.microsoft.VSCode.helper | com.microsoft.VSCode.helper
          AXStaticText [439,473] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode.helper
          AXImage [455,473] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode.helper
          AXStaticText [480,473] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode.helper
          AXImage [505,473] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode.helper
          AXStaticText [518,473] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode.helper
          AXImage [531,473] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode.helper
          AXStaticText [610,473] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode.helper
          AXImage [690,473] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode.helper
          AXStaticText [702,473] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode.helper
          AXImage [714,473] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode.helper
          AXStaticText [790,473] com.microsoft.VSCode.helper | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode.helper
          AXStaticText [921,461] 1.8 MB
          AXButton [363,515] Selected
          AXStaticText [527,506] com.microsoft.VSCode.plist | com.microsoft.VSCode.plist
          AXImage [636,506] doc.badge.gearshape.fill | Plist File
          AXStaticText [446,527] Users | ~/Library/Preferences/com.microsoft.VSCode.plist
          AXImage [468,527] Forward | ~/Library/Preferences/com.microsoft.VSCode.plist
          AXStaticText [492,527] runner | ~/Library/Preferences/com.microsoft.VSCode.plist
          AXImage [516,527] Forward | ~/Library/Preferences/com.microsoft.VSCode.plist
          AXStaticText [541,527] Library | ~/Library/Preferences/com.microsoft.VSCode.plist
          AXImage [566,527] Forward | ~/Library/Preferences/com.microsoft.VSCode.plist
          AXStaticText [603,527] Preferences | ~/Library/Preferences/com.microsoft.VSCode.plist
          AXImage [640,527] Forward | ~/Library/Preferences/com.microsoft.VSCode.plist
          AXStaticText [715,527] com.microsoft.VSCode.plist | ~/Library/Preferences/com.microsoft.VSCode.plist
          AXStaticText [912,515] 199 bytes
          AXButton [363,569] Selected
          AXStaticText [523,560] com.microsoft.vscode.sfl4 | com.microsoft.vscode.sfl4
          AXStaticText [446,581] Users | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.microsoft.
          AXImage [468,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.microsoft.vsc
          AXStaticText [492,581] runner | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.microsoft
          AXImage [516,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.microsoft.vsc
          AXStaticText [541,581] Library | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.microsof
          AXImage [566,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.microsoft.vsc
          AXStaticText [599,581] Application Support | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/
          AXImage [633,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.microsoft.vsc
          AXStaticText [667,581] com.apple.sharedfilelist | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocum
          AXImage [702,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.microsoft.vsc
          AXStaticText [739,581] com.apple.LSSharedFileList.ApplicationRecentDocuments | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFi
          AXImage [777,581] Forward | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.microsoft.vsc
          AXStaticText [814,581] com.microsoft.vscode.sfl4 | ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocu
          AXStaticText [912,569] 743 bytes
          AXButton [363,623] Selected
          AXStaticText [522,614] vscode-ah-e4a230df7180 | vscode-ah-e4a230df7180
          AXStaticText [439,635] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-ah-e4a230df7180
          AXImage [455,635] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-ah-e4a230df7180
          AXStaticText [480,635] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-ah-e4a230df7180
          AXImage [505,635] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-ah-e4a230df7180
          AXStaticText [518,635] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-ah-e4a230df7180
          AXImage [531,635] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-ah-e4a230df7180
          AXStaticText [613,635] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-ah-e4a230df7180
          AXImage [696,635] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-ah-e4a230df7180
          AXStaticText [707,635] T | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-ah-e4a230df7180
          AXImage [719,635] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-ah-e4a230df7180
          AXStaticText [790,635] vscode-ah-e4a230df7180 | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-ah-e4a230df7180
          AXStaticText [917,623] Zero KB
          AXButton [363,677] Selected
          AXStaticText [534,668] vscode-git-0c0e73ca64.sock | vscode-git-0c0e73ca64.sock
          AXStaticText [439,689] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-git-0c0e73ca64.sock
          AXImage [455,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-git-0c0e73ca64.sock
          AXStaticText [480,689] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-git-0c0e73ca64.sock
          AXImage [505,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-git-0c0e73ca64.sock
          AXStaticText [518,689] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-git-0c0e73ca64.sock
          AXImage [531,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-git-0c0e73ca64.sock
          AXStaticText [610,689] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-git-0c0e73ca64.sock
          AXImage [690,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-git-0c0e73ca64.sock
          AXStaticText [701,689] T | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-git-0c0e73ca64.sock
          AXImage [713,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-git-0c0e73ca64.sock
          AXStaticText [788,689] vscode-git-0c0e73ca64.sock | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/vscode-git-0c0e73ca64.sock
          AXStaticText [917,677] Zero KB
        AXImage [551,641] Warning
        AXButton [583,655] Deselect All
        AXStaticText [669,641] Privileged Helper Not Installed!
        AXButton [705,655] Delete 1 GB
        AXButton [923,641] Close
        AXButton [609,689] Enable Helper | Open Settings to enable the Privileged Helper
        AXButton [901,689] See more
         AXLink [401,710] Visual Studio Code
         AXButton [462,710] Remove
         AXMenuButton [178,57] Window
         AXImage [220,56] arrowshape.left.fill
         AXStaticText [271,56] Switch Utilities
        AXButton [341,57] Settings
        AXButton [749,57] Console
        AXButton [795,57] View
        AXButton [842,57] Name
        AXButton [888,57] Refresh
        AXButton [934,57] Info
       AXButton [88,57] 
       AXButton [134,57] 
       AXButton [111,57] 
         AXStaticText [512,280] Important
         AXStaticText [512,380] Always confirm the files marked for removal. In rare cases, unrelated files may be found when app names are too similar.
         AXButton [512,477] Close | Dismiss, Dismiss
pressed Delete 1 GB: ok
nothing called ^(Yes|OK|Uninstall|Remove|Delete|Confirm)
      in the Trash now:
- pearcleaner | Visual Studio Code.app | THE APP IS STILL THERE
- pearcleaner | Visual Studio Code.app | 5 of 5 places stay, 31880 KB: ~/.copilot (20 KB);~/.vscode (8 KB);~/.vscode-shared (24 KB);~/Library/Application Support/Code (31824 KB);~/Library/Preferences/com.microsoft.VSCode.plist (4 KB)
  mole 01:42:29
      spawn mo uninstall Visual Studio Code
      ]7501;state=working:app=mole\
      ⠲ Merging cache data...
      ◎ Matched 1 app(s):
      1. Code              1.00GB  |  Last: Today
      Files to be removed:
      ◎ Code [Brew] · 1.00GB
        ✓ /Applications/Visual Studio Code.app · 1.00GB
      Personal data to remove, press D to choose:
        ✓ /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/com.microsoft.VSCode
        ✓ ~/Library/Preferences/com.microsoft.VSCode.plist · 4KB
      Personal data kept:
        ⊙ ~/.vscode
        ⊙ ~/Library/Application Support/Code
      ➤ Remove 1 app, 1.00GB, including personal data  Enter confirm, ESC cancel: /tmp/uninst-parts.sh: line 8: 78228 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
      in the Trash now:
- mole | Visual Studio Code.app | THE APP IS STILL THERE
- mole | Visual Studio Code.app | 5 of 5 places stay, 31880 KB: ~/.copilot (20 KB);~/.vscode (8 KB);~/.vscode-shared (24 KB);~/Library/Application Support/Code (31824 KB);~/Library/Preferences/com.microsoft.VSCode.plist (4 KB)
  puremac 01:46:14
pressed Uninstaller: ok
nothing called ^Visual Studio Code
      window Uninstaller
        31,87 AXButton Hide Sidebar
        31,237 Uninstaller
        31,567 AXButton Find a Tool
        31,606 AXButton Refresh
        31,641 AXButton Review Removal
        47,688 AXButton Search
        50,60 AXButton this button also has an action to zoom the window
        86,14 AXButton Care | Expanded
        91,245 AXHeading Installed Apps
        92,603 0
        108,25 AXButton Overview
        136,25 AXButton Protection
        164,25 AXButton Performance
        192,25 AXButton Apple Features
        230,14 AXButton Applications | Expanded
        252,25 AXButton Uninstaller
        280,25 AXButton App Updates
        308,25 AXButton Leftovers
        346,14 AXButton Tools | Expanded
        368,25 AXButton Space Explorer
        395,25 AXButton Duplicate Finder
        396,780 Select an App
        424,25 AXButton Similar Photos
        424,679 Select an app from the list to see all its related files across your system.
        451,25 AXHeading Cleanup
        479,25 AXHeading Developer Cleanup
        695,18 AXButton Settings
nothing called ^(Uninstall|Remove|Move to Trash|Delete)( |$|…)
nothing called ^(Uninstall|Remove|Move to Trash|Delete|Confirm|OK)( |$|…)
      in the Trash now:
- puremac | Visual Studio Code.app | THE APP IS STILL THERE
- puremac | Visual Studio Code.app | 5 of 5 places stay, 31880 KB: ~/.copilot (20 KB);~/.vscode (8 KB);~/.vscode-shared (24 KB);~/Library/Application Support/Code (31824 KB);~/Library/Preferences/com.microsoft.VSCode.plist (4 KB)

### zoom.us.app
  pearcleaner 01:47:02
pressed Close: ok
      AXWindow [512,382] Pearcleaner
        AXMenuButton [297,93] Drag
         AXStaticText [107,142] System
         AXStaticText [152,142] 30
         AXButton [207,179] AppCleaner, 7.6 MB
         AXButton [207,224] Figma, 293 MB
         AXButton [207,269] Firefox, 555.3 MB
         AXButton [207,314] Google Chrome, 790.7 MB
         AXButton [207,359] Google Chrome for Testing, 394.7 MB
         AXButton [207,404] IDLE, 188 KB
         AXButton [207,449] IDLE, 187 KB
         AXButton [207,494] IDLE, 187 KB
         AXButton [207,539] IDLE, 187 KB
         AXButton [207,584] IDLE, 188 KB
         AXButton [207,629] Microsoft Edge, 1 GB
         AXButton [207,674] OBS, 504.1 MB
         AXButton [207,719] PowerShell, 275 KB
         AXButton [207,764] PureMac, 12 MB
         AXButton [207,809] Python Launcher, 400 KB
         AXButton [207,854] Python Launcher, 397 KB
         AXButton [207,899] Python Launcher, 397 KB
         AXButton [207,944] Python Launcher, 397 KB
         AXButton [207,989] Python Launcher, 402 KB
         AXButton [207,1034] Slack, 285.2 MB
         AXButton [207,1079] Spotify, 458.2 MB
         AXButton [207,1124] Visual Studio Code, 968.1 MB
         AXButton [207,1169] Xcode_26.0.1, 11.39 GB
         AXButton [207,1214] Xcode_26.1.1, 11.46 GB
         AXButton [207,1259] Xcode_26.2, 11.53 GB
         AXButton [207,1304] Xcode_26.3, 11.57 GB
         AXButton [207,1349] Xcode_26.4.1, 11.84 GB
         AXButton [207,1394] Xcode_26.5, 11.88 GB
         AXButton [207,1439] Xcode_26.6, 11.9 GB
         AXImage [313,1485] Close
         AXButton [207,1484] Zoom
        AXUnknown [335,382] Right click to reset size
        AXImage [374,104] Search
        AXStaticText [379,142] 18/18 files
        AXStaticText [900,142] Updated 15s ago
          AXButton [363,191] Selected
          AXStaticText [452,182] Zoom | zoom.us.app
          AXStaticText [462,203] Applications | /Applications/zoom.us.app
          AXImage [500,203] Forward | /Applications/zoom.us.app
          AXStaticText [539,203] zoom.us.app | /Applications/zoom.us.app
          AXStaticText [912,191] 509.2 MB
          AXButton [363,245] Selected
          AXStaticText [533,236] BJ4HAAB9B3.ZoomClient3rd | BJ4HAAB9B3.ZoomClient3rd
          AXImage [648,237] applescript.fill | Application Script
          AXStaticText [446,257] Users | ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
          AXImage [468,257] Forward | ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
          AXStaticText [492,257] runner | ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
          AXImage [516,257] Forward | ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
          AXStaticText [541,257] Library | ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
          AXImage [566,257] Forward | ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
          AXStaticText [620,257] Application Scripts | ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
          AXImage [674,257] Forward | ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
          AXStaticText [752,257] BJ4HAAB9B3.ZoomClient3rd | ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
          AXStaticText [917,245] Zero KB
          AXButton [363,299] Selected
          AXStaticText [533,290] BJ4HAAB9B3.ZoomClient3rd | BJ4HAAB9B3.ZoomClient3rd
          AXImage [648,291] Box | Container
          AXStaticText [446,311] Users | ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
          AXImage [468,311] Forward | ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
          AXStaticText [492,311] runner | ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
          AXImage [516,311] Forward | ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
          AXStaticText [541,311] Library | ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
          AXImage [566,311] Forward | ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
          AXStaticText [616,311] Group Containers | ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
          AXImage [667,311] Forward | ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
          AXStaticText [745,311] BJ4HAAB9B3.ZoomClient3rd | ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
          AXStaticText [911,299] 645 bytes
          AXButton [363,353] Selected
          AXStaticText [541,344] us.zoom.pkg.videomeeting.bom | us.zoom.pkg.videomeeting.bom
          AXStaticText [439,365] var | /var/db/receipts/us.zoom.pkg.videomeeting.bom
          AXImage [455,365] Forward | /var/db/receipts/us.zoom.pkg.videomeeting.bom
          AXStaticText [469,365] db | /var/db/receipts/us.zoom.pkg.videomeeting.bom
          AXImage [484,365] Forward | /var/db/receipts/us.zoom.pkg.videomeeting.bom
          AXStaticText [511,365] receipts | /var/db/receipts/us.zoom.pkg.videomeeting.bom
          AXImage [539,365] Forward | /var/db/receipts/us.zoom.pkg.videomeeting.bom
          AXStaticText [624,365] us.zoom.pkg.videomeeting.bom | /var/db/receipts/us.zoom.pkg.videomeeting.bom
          AXStaticText [921,353] 2.7 MB
          AXButton [363,407] Selected
          AXStaticText [540,398] us.zoom.pkg.videomeeting.plist | us.zoom.pkg.videomeeting.plist
          AXImage [663,398] doc.badge.gearshape.fill | Plist File
          AXStaticText [439,419] var | /var/db/receipts/us.zoom.pkg.videomeeting.plist
          AXImage [455,419] Forward | /var/db/receipts/us.zoom.pkg.videomeeting.plist
          AXStaticText [469,419] db | /var/db/receipts/us.zoom.pkg.videomeeting.plist
          AXImage [484,419] Forward | /var/db/receipts/us.zoom.pkg.videomeeting.plist
          AXStaticText [511,419] receipts | /var/db/receipts/us.zoom.pkg.videomeeting.plist
          AXImage [539,419] Forward | /var/db/receipts/us.zoom.pkg.videomeeting.plist
          AXStaticText [623,419] us.zoom.pkg.videomeeting.plist | /var/db/receipts/us.zoom.pkg.videomeeting.plist
          AXStaticText [911,407] 254 bytes
          AXButton [363,461] Selected
          AXStaticText [529,452] us.zoom.updater.config.plist | us.zoom.updater.config.plist
          AXImage [641,452] doc.badge.gearshape.fill | Plist File
          AXStaticText [446,473] Users | ~/Library/Preferences/us.zoom.updater.config.plist
          AXImage [468,473] Forward | ~/Library/Preferences/us.zoom.updater.config.plist
          AXStaticText [492,473] runner | ~/Library/Preferences/us.zoom.updater.config.plist
          AXImage [516,473] Forward | ~/Library/Preferences/us.zoom.updater.config.plist
          AXStaticText [541,473] Library | ~/Library/Preferences/us.zoom.updater.config.plist
          AXImage [566,473] Forward | ~/Library/Preferences/us.zoom.updater.config.plist
          AXStaticText [603,473] Preferences | ~/Library/Preferences/us.zoom.updater.config.plist
          AXImage [640,473] Forward | ~/Library/Preferences/us.zoom.updater.config.plist
          AXStaticText [717,473] us.zoom.updater.config.plist | ~/Library/Preferences/us.zoom.updater.config.plist
          AXStaticText [912,461] 123 bytes
          AXButton [363,515] Selected
          AXStaticText [547,506] us.zoom.updater.login.check.plist | us.zoom.updater.login.check.plist
          AXImage [677,506] doc.badge.gearshape.fill | Plist File
          AXStaticText [449,527] Library | /Library/LaunchAgents/us.zoom.updater.login.check.plist
          AXImage [474,527] Forward | /Library/LaunchAgents/us.zoom.updater.login.check.plist
          AXStaticText [516,527] LaunchAgents | /Library/LaunchAgents/us.zoom.updater.login.check.plist
          AXImage [559,527] Forward | /Library/LaunchAgents/us.zoom.updater.login.check.plist
          AXStaticText [648,527] us.zoom.updater.login.check.plist | /Library/LaunchAgents/us.zoom.updater.login.check.plist
          AXStaticText [911,515] 604 bytes
          AXButton [363,569] Selected
          AXStaticText [506,560] us.zoom.updater.plist | us.zoom.updater.plist
          AXImage [594,560] doc.badge.gearshape.fill | Plist File
          AXStaticText [449,581] Library | /Library/LaunchAgents/us.zoom.updater.plist
          AXImage [474,581] Forward | /Library/LaunchAgents/us.zoom.updater.plist
          AXStaticText [516,581] LaunchAgents | /Library/LaunchAgents/us.zoom.updater.plist
          AXImage [559,581] Forward | /Library/LaunchAgents/us.zoom.updater.plist
          AXStaticText [619,581] us.zoom.updater.plist | /Library/LaunchAgents/us.zoom.updater.plist
          AXStaticText [911,569] 639 bytes
          AXButton [363,623] Selected
          AXStaticText [506,614] us.zoom.updater.plist | us.zoom.updater.plist
          AXImage [594,614] doc.badge.gearshape.fill | Plist File
          AXStaticText [446,635] Users | ~/Library/Preferences/us.zoom.updater.plist
          AXImage [468,635] Forward | ~/Library/Preferences/us.zoom.updater.plist
          AXStaticText [492,635] runner | ~/Library/Preferences/us.zoom.updater.plist
          AXImage [516,635] Forward | ~/Library/Preferences/us.zoom.updater.plist
          AXStaticText [541,635] Library | ~/Library/Preferences/us.zoom.updater.plist
          AXImage [566,635] Forward | ~/Library/Preferences/us.zoom.updater.plist
          AXStaticText [603,635] Preferences | ~/Library/Preferences/us.zoom.updater.plist
          AXImage [640,635] Forward | ~/Library/Preferences/us.zoom.updater.plist
          AXStaticText [700,635] us.zoom.updater.plist | ~/Library/Preferences/us.zoom.updater.plist
          AXStaticText [915,623] 90 bytes
          AXButton [363,677] Selected
          AXStaticText [475,668] us.zoom.xos | us.zoom.xos
          AXStaticText [439,689] var | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos
          AXImage [455,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos
          AXStaticText [480,689] folders | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos
          AXImage [505,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos
          AXStaticText [518,689] td | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos
          AXImage [531,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos
          AXStaticText [628,689] 609dj45d7gl546wl1mn7dsbh0000gn | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos
          AXImage [725,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos
          AXStaticText [737,689] C | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos
          AXImage [749,689] Forward | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos
          AXStaticText [787,689] us.zoom.xos | /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos
          AXStaticText [920,677] 148 KB
          AXButton [363,731] Selected
          AXStaticText [511,722] us.zoom.ZoomDaemon | us.zoom.ZoomDaemon
          AXStaticText [449,743] Library | /Library/PrivilegedHelperTools/us.zoom.ZoomDaemon
          AXImage [474,743] Forward | /Library/PrivilegedHelperTools/us.zoom.ZoomDaemon
          AXStaticText [534,743] PrivilegedHelperTools | /Library/PrivilegedHelperTools/us.zoom.ZoomDaemon
          AXImage [595,743] Forward | /Library/PrivilegedHelperTools/us.zoom.ZoomDaemon
          AXStaticText [658,743] us.zoom.ZoomDaemon | /Library/PrivilegedHelperTools/us.zoom.ZoomDaemon
          AXStaticText [920,731] 287 KB
          AXButton [363,785] Selected
          AXStaticText [528,776] us.zoom.ZoomDaemon.plist | us.zoom.ZoomDaemon.plist
          AXImage [638,776] doc.badge.gearshape.fill | Plist File
          AXStaticText [449,797] Library | /Library/LaunchDaemons/us.zoom.ZoomDaemon.plist
          AXImage [474,797] Forward | /Library/LaunchDaemons/us.zoom.ZoomDaemon.plist
          AXStaticText [522,797] LaunchDaemons | /Library/LaunchDaemons/us.zoom.ZoomDaemon.plist
          AXImage [571,797] Forward | /Library/LaunchDaemons/us.zoom.ZoomDaemon.plist
          AXStaticText [646,797] us.zoom.ZoomDaemon.plist | /Library/LaunchDaemons/us.zoom.ZoomDaemon.plist
          AXStaticText [911,785] 622 bytes
          AXButton [363,839] Selected
          AXStaticText [452,830] Zoom | Zoom
          AXStaticText [446,851] Users | ~/Documents/Zoom
          AXImage [468,851] Forward | ~/Documents/Zoom
          AXStaticText [492,851] runner | ~/Documents/Zoom
          AXImage [516,851] Forward | ~/Documents/Zoom
          AXStaticText [551,851] Documents | ~/Documents/Zoom
          AXImage [587,851] Forward | ~/Documents/Zoom
          AXStaticText [609,851] Zoom | ~/Documents/Zoom
          AXStaticText [923,839] 21 MB
          AXButton [363,893] Selected
          AXStaticText [461,884] zoom.us | zoom.us
          AXStaticText [446,905] Users | ~/Library/Logs/zoom.us
          AXImage [468,905] Forward | ~/Library/Logs/zoom.us
          AXStaticText [492,905] runner | ~/Library/Logs/zoom.us
          AXImage [516,905] Forward | ~/Library/Logs/zoom.us
          AXStaticText [541,905] Library | ~/Library/Logs/zoom.us
          AXImage [566,905] Forward | ~/Library/Logs/zoom.us
          AXStaticText [586,905] Logs | ~/Library/Logs/zoom.us
          AXImage [606,905] Forward | ~/Library/Logs/zoom.us
          AXStaticText [634,905] zoom.us | ~/Library/Logs/zoom.us
          AXStaticText [920,893] 130 KB
          AXButton [363,947] Selected
          AXStaticText [461,938] zoom.us | zoom.us
          AXStaticText [446,959] Users | ~/Library/Application Support/zoom.us
          AXImage [468,959] Forward | ~/Library/Application Support/zoom.us
          AXStaticText [492,959] runner | ~/Library/Application Support/zoom.us
          AXImage [516,959] Forward | ~/Library/Application Support/zoom.us
          AXStaticText [541,959] Library | ~/Library/Application Support/zoom.us
          AXImage [566,959] Forward | ~/Library/Application Support/zoom.us
          AXStaticText [622,959] Application Support | ~/Library/Application Support/zoom.us
          AXImage [678,959] Forward | ~/Library/Application Support/zoom.us
          AXStaticText [706,959] zoom.us | ~/Library/Application Support/zoom.us
          AXStaticText [920,947] 2.3 MB
          AXButton [363,1001] Selected
          AXStaticText [473,992] ZoomPhone | ZoomPhone
          AXStaticText [446,1013] Users | ~/Library/Logs/ZoomPhone
          AXImage [468,1013] Forward | ~/Library/Logs/ZoomPhone
          AXStaticText [492,1013] runner | ~/Library/Logs/ZoomPhone
          AXImage [516,1013] Forward | ~/Library/Logs/ZoomPhone
          AXStaticText [541,1013] Library | ~/Library/Logs/ZoomPhone
          AXImage [566,1013] Forward | ~/Library/Logs/ZoomPhone
          AXStaticText [586,1013] Logs | ~/Library/Logs/ZoomPhone
          AXImage [606,1013] Forward | ~/Library/Logs/ZoomPhone
          AXStaticText [643,1013] ZoomPhone | ~/Library/Logs/ZoomPhone
          AXStaticText [917,1001] Zero KB
          AXButton [363,1055] Selected
          AXStaticText [480,1046] ZoomUpdater | ZoomUpdater
          AXStaticText [446,1067] Users | ~/Library/Application Support/ZoomUpdater
          AXImage [468,1067] Forward | ~/Library/Application Support/ZoomUpdater
          AXStaticText [492,1067] runner | ~/Library/Application Support/ZoomUpdater
          AXImage [516,1067] Forward | ~/Library/Application Support/ZoomUpdater
          AXStaticText [541,1067] Library | ~/Library/Application Support/ZoomUpdater
          AXImage [566,1067] Forward | ~/Library/Application Support/ZoomUpdater
          AXStaticText [622,1067] Application Support | ~/Library/Application Support/ZoomUpdater
          AXImage [678,1067] Forward | ~/Library/Application Support/ZoomUpdater
          AXStaticText [719,1067] ZoomUpdater | ~/Library/Application Support/ZoomUpdater
          AXStaticText [927,1055] 5 KB
          AXButton [363,1109] Selected
          AXStaticText [492,1100] zoomusinstall.log | zoomusinstall.log
          AXStaticText [449,1121] Library | /Library/Logs/zoomusinstall.log
          AXImage [474,1121] Forward | /Library/Logs/zoomusinstall.log
          AXStaticText [494,1121] Logs | /Library/Logs/zoomusinstall.log
          AXImage [514,1121] Forward | /Library/Logs/zoomusinstall.log
          AXStaticText [564,1121] zoomusinstall.log | /Library/Logs/zoomusinstall.log
          AXStaticText [927,1109] 3 KB
        AXImage [551,641] Warning
        AXButton [569,655] Deselect All
        AXStaticText [669,641] Privileged Helper Not Installed!
        AXButton [705,655] Delete 535.8 MB
        AXButton [923,641] Close
        AXButton [609,689] Enable Helper | Open Settings to enable the Privileged Helper
        AXButton [901,689] See more
         AXLink [373,710] zoom.us
         AXButton [407,710] Remove
         AXMenuButton [178,57] Window
         AXImage [220,56] arrowshape.left.fill
         AXStaticText [271,56] Switch Utilities
        AXButton [341,57] Settings
        AXButton [749,57] Console
        AXButton [795,57] View
        AXButton [842,57] Name
        AXButton [888,57] Refresh
        AXButton [934,57] Info
       AXButton [88,57] 
       AXButton [134,57] 
       AXButton [111,57] 
         AXStaticText [512,280] Important
         AXStaticText [512,380] Always confirm the files marked for removal. In rare cases, unrelated files may be found when app names are too similar.
         AXButton [512,477] Close | Dismiss, Dismiss
pressed Delete 535.8 MB: ok
nothing called ^(Yes|OK|Uninstall|Remove|Delete|Confirm)
      in the Trash now:
- pearcleaner | zoom.us.app | THE APP IS STILL THERE
- pearcleaner | zoom.us.app | 12 of 12 places stay, 5408 KB: /Library/LaunchAgents/us.zoom.updater.login.check.plist (4 KB);/Library/LaunchAgents/us.zoom.updater.plist (4 KB);/Library/LaunchDaemons/us.zoom.ZoomDaemon.plist (4 KB);/Library/Logs/zoomusinstall.log (4 KB);/Library/PrivilegedHelperTools/us.zoom.ZoomDaemon (280 KB);/private/var/db/receipts/us.zoom.pkg.videomeeting.bom (2636 KB);/private/var/db/receipts/us.zoom.pkg.videomeeting.plist (4 KB);~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd (0 KB);~/Library/Application Support/zoom.us (2336 KB);~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd (4 KB);~/Library/Logs/zoom.us (132 KB);~/Library/Logs/ZoomPhone (0 KB)
  mole 01:47:45
      spawn mo uninstall zoom.us
      ]7501;state=working:app=mole\
      ◎ Matched 1 app(s):
      1. Zoom              525.3MB  |  Last: Today
      Files to be removed:
      ◎ Zoom · 525.6MB
        ✓ /Applications/zoom.us.app · 525.3MB
        ✓ ~/Library/Logs/zoom.us · 135KB
      Personal data to remove, press D to choose:
        ✓ /var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/us.zoom.xos · 156KB
      Personal data kept:
        ⊙ ~/Library/Application Support/zoom.us
      ➤ Remove 1 app, 525.6MB, including personal data  Enter confirm, ESC cancel: /tmp/uninst-parts.sh: line 8: 91815 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
      in the Trash now:
- mole | zoom.us.app | THE APP IS STILL THERE
- mole | zoom.us.app | 12 of 12 places stay, 5408 KB: /Library/LaunchAgents/us.zoom.updater.login.check.plist (4 KB);/Library/LaunchAgents/us.zoom.updater.plist (4 KB);/Library/LaunchDaemons/us.zoom.ZoomDaemon.plist (4 KB);/Library/Logs/zoomusinstall.log (4 KB);/Library/PrivilegedHelperTools/us.zoom.ZoomDaemon (280 KB);/private/var/db/receipts/us.zoom.pkg.videomeeting.bom (2636 KB);/private/var/db/receipts/us.zoom.pkg.videomeeting.plist (4 KB);~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd (0 KB);~/Library/Application Support/zoom.us (2336 KB);~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd (4 KB);~/Library/Logs/zoom.us (132 KB);~/Library/Logs/ZoomPhone (0 KB)
  puremac 01:51:29
pressed Uninstaller: ok
nothing called ^[Zz]oom
      window Uninstaller
        31,87 AXButton Hide Sidebar
        31,237 Uninstaller
        31,567 AXButton Find a Tool
        31,606 AXButton Refresh
        31,641 AXButton Review Removal
        47,688 AXButton Search
        50,60 AXButton this button also has an action to zoom the window
        86,14 AXButton Care | Expanded
        91,245 AXHeading Installed Apps
        92,603 0
        108,25 AXButton Overview
        136,25 AXButton Protection
        164,25 AXButton Performance
        192,25 AXButton Apple Features
        230,14 AXButton Applications | Expanded
        252,25 AXButton Uninstaller
        280,25 AXButton App Updates
        308,25 AXButton Leftovers
        346,14 AXButton Tools | Expanded
        368,25 AXButton Space Explorer
        395,25 AXButton Duplicate Finder
        396,780 Select an App
        424,25 AXButton Similar Photos
        424,679 Select an app from the list to see all its related files across your system.
        451,25 AXHeading Cleanup
        479,25 AXHeading Developer Cleanup
        695,18 AXButton Settings
nothing called ^(Uninstall|Remove|Move to Trash|Delete)( |$|…)
nothing called ^(Uninstall|Remove|Move to Trash|Delete|Confirm|OK)( |$|…)
      in the Trash now:
- puremac | zoom.us.app | THE APP IS STILL THERE
- puremac | zoom.us.app | 12 of 12 places stay, 5408 KB: /Library/LaunchAgents/us.zoom.updater.login.check.plist (4 KB);/Library/LaunchAgents/us.zoom.updater.plist (4 KB);/Library/LaunchDaemons/us.zoom.ZoomDaemon.plist (4 KB);/Library/Logs/zoomusinstall.log (4 KB);/Library/PrivilegedHelperTools/us.zoom.ZoomDaemon (280 KB);/private/var/db/receipts/us.zoom.pkg.videomeeting.bom (2636 KB);/private/var/db/receipts/us.zoom.pkg.videomeeting.plist (4 KB);~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd (0 KB);~/Library/Application Support/zoom.us (2336 KB);~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd (4 KB);~/Library/Logs/zoom.us (132 KB);~/Library/Logs/ZoomPhone (0 KB)
~/Documents/Discord server ideas
~/Documents/Figma
~/Documents/Notion
~/Documents/Slack
~/Documents/Slack notes.txt
~/Documents/vlc settings.txt
~/Documents/work
~/Documents/work/Signal
~/Documents/Zoom
~/Movies/OBS
~/Movies/TV
~/Music/Spotify
