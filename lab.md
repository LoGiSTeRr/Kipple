# Lab results, Homebrew --zap, macOS 26.7.3, arm64, 2026-12-29 796c79f
Homebrew 7.0.23
ProductName:		macOS ProductVersion:		26.7.3 BuildVersion:		25G342

### zoom: the list, before anything
🍺  zoom was successfully installed.
[33mWarning:[0m [1mcat[0m is a developer command, so Homebrew's
developer mode has been automatically turned on.
To turn developer mode off, run:
  brew developer off

::error::zoom's source doesn't exist on disk.
The name may be wrong, or the tap hasn't been tapped. Instead try:
  brew info --github --cask zoom

### zoom: dry run with --zap
Would uninstall Cask zoom
chat.txt
video1.mp4

### zoom: dry run without
Would uninstall Cask zoom

### zoom: plain uninstall
[32m==>[0m [1mUninstalling Cask [32mzoom[39m[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.updater[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.updater.login.check[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.ZoomDaemon[0m
[34m==>[0m [1mUninstalling packages with `sudo` (which may request your password)...[0m
us.zoom.pkg.videomeeting
[34m==>[0m [1mRemoving files:[0m
/Library/PrivilegedHelperTools/us.zoom.ZoomDaemon
[34m==>[0m [1mPurging files for version 7.3.0.93366 of Cask zoom[0m
chat.txt
video1.mp4
Trash:
left:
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

### zoom: zap after the app is already gone
[32m==>[0m [1mZapping Cask [32mzoom[39m[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.updater[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.updater.login.check[0m
[34m==>[0m [1mRemoving launchctl service us.zoom.ZoomDaemon[0m
[34m==>[0m [1mUninstalling packages with `sudo` (which may request your password)...[0m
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
ls: /Users/runner/Documents/Zoom/2026-12-28 10.00.00 Team meeting: No such file or directory
Trash:
    BJ4HAAB9B3.ZoomClient3rd
    BJ4HAAB9B3.ZoomClient3rd 02-26-14-048.ZoomClient3rd
    us.zoom.updater.config.plist
    us.zoom.xos.Hotkey.plist
    us.zoom.xos.plist
    us.zoom.ZoomMeeting.plist
    Zoom
    zoom.us
    zoom.us 02-26-14-051.us
    ZoomChat.plist
    ZoomPhone

### Finder: Put Back
folder Zoom of item .Trash of folder runner of folder Users of startup disk
   Empty Trash…
   Empty Trash
   Put Back
   Trash
   Trash
menu Put Back: ok
chat.txt
video1.mp4
Trash:
    BJ4HAAB9B3.ZoomClient3rd
    BJ4HAAB9B3.ZoomClient3rd 02-26-14-048.ZoomClient3rd
    us.zoom.updater.config.plist
    us.zoom.xos.Hotkey.plist
    us.zoom.xos.plist
    us.zoom.ZoomMeeting.plist
    zoom.us
    zoom.us 02-26-14-051.us
    ZoomChat.plist
    ZoomPhone

### the same with the app installed
🍺  zoom was successfully installed.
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
ls: /Users/runner/Documents/Zoom/2026-12-28 10.00.00 Team meeting: No such file or directory
Trash:
    Zoom
    zoom.us

### openttd
🍺  openttd was successfully installed.
app: OpenTTD.app
made by the app itself:
    ~/Documents/OpenTTD
    ~/Documents/OpenTTD/ai
    ~/Documents/OpenTTD/baseset
    ~/Documents/OpenTTD/content_download
    ~/Documents/OpenTTD/game
    ~/Documents/OpenTTD/newgrf
    ~/Documents/OpenTTD/save
    ~/Documents/OpenTTD/scenario
    ~/Documents/OpenTTD/screenshot
    ~/Documents/OpenTTD/social_integration
[32m==>[0m [1mZapping Cask [32mopenttd[39m[0m
[34m==>[0m [1mBacking up App 'OpenTTD.app' to '/opt/homebrew/Caskroom/openttd/16.0/OpenTTD.app'[0m
[34m==>[0m [1mRemoving App '/Applications/OpenTTD.app'[0m
[34m==>[0m [1mTrashing files:[0m
~/Documents/OpenTTD
[34m==>[0m [1mRemoving all staged versions of Cask 'openttd'[0m
GONE: ~/Documents/OpenTTD/save/mine.txt
Trash:
    OpenTTD

### scummvm-app
🍺  scummvm-app was successfully installed.
app: Xcode.app
made by the app itself:
[32m==>[0m [1mZapping Cask [32mscummvm-app[39m[0m
[34m==>[0m [1mBacking up App 'ScummVM.app' to '/opt/homebrew/Caskroom/scummvm-app/2026.4.0/ScummVM.app'[0m
[34m==>[0m [1mRemoving App '/Applications/ScummVM.app'[0m
[34m==>[0m [1mTrashing files:[0m
~/Documents/ScummVM Savegames
[34m==>[0m [1mRemoving all staged versions of Cask 'scummvm-app'[0m
GONE: ~/Documents/ScummVM Savegames/mine.txt
Trash:
    ScummVM Savegames

### actual
🍺  actual was successfully installed.
app: Xcode.app
made by the app itself:
[32m==>[0m [1mZapping Cask [32mactual[39m[0m
[34m==>[0m [1mBacking up App 'Actual.app' to '/opt/homebrew/Caskroom/actual/26.12.0/Actual.app'[0m
[34m==>[0m [1mRemoving App '/Applications/Actual.app'[0m
[34m==>[0m [1mTrashing files:[0m
~/Documents/Actual
[34m==>[0m [1mRemoving all staged versions of Cask 'actual'[0m
GONE: ~/Documents/Actual/mine.txt
Trash:
    Actual

### mixxx
🍺  mixxx was successfully installed.
app: Mixxx.app
made by the app itself:
[32m==>[0m [1mZapping Cask [32mmixxx[39m[0m
[34m==>[0m [1mBacking up App 'Mixxx.app' to '/opt/homebrew/Caskroom/mixxx/2.6.1/Mixxx.app'[0m
[34m==>[0m [1mRemoving App '/Applications/Mixxx.app'[0m
[34m==>[0m [1mTrashing files:[0m
~/Music/Mixxx
[34m==>[0m [1mRemoving all staged versions of Cask 'mixxx'[0m
GONE: ~/Music/Mixxx/Recordings/mine.txt
Trash:
    Mixxx
    Mixxx 02-30-02-512.mixxx
    org.mixxx.mixxx

### shutter-encoder
🍺  shutter-encoder was successfully installed.
app: Shutter Encoder.app
made by the app itself:
[32m==>[0m [1mZapping Cask [32mshutter-encoder[39m[0m
[34m==>[0m [1mUninstalling packages with `sudo` (which may request your password)...[0m
com.paulpacifico.shutterencoder
[34m==>[0m [1mTrashing files:[0m
~/Documents/Shutter Encoder
[34m==>[0m [1mRemoving all staged versions of Cask 'shutter-encoder'[0m
GONE: ~/Documents/Shutter Encoder/mine.txt
Trash:
    Shutter Encoder

### bruno
🍺  bruno was successfully installed.
app: Xcode.app
made by the app itself:
[32m==>[0m [1mZapping Cask [32mbruno[39m[0m
[34m==>[0m [1mBacking up App 'Bruno.app' to '/opt/homebrew/Caskroom/bruno/4.4.0/Bruno.app'[0m
[34m==>[0m [1mRemoving App '/Applications/Bruno.app'[0m
[34m==>[0m [1mTrashing files:[0m
[34m==>[0m [1mRemoving directories if empty:[0m
~/Documents/bruno
[34m==>[0m [1mRemoving all staged versions of Cask 'bruno'[0m
STILL THERE: ~/Documents/bruno/mine.txt
Trash:
