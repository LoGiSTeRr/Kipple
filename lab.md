# Lab results, uninstallers and duplicate finders, macOS 26.7.3 (25G342), arm64, 2026-12-24 123f6e9

## prepare

accessibility: true
ProductName:		macOS
ProductVersion:		26.7.3
BuildVersion:		25G342
🍺  appcleaner was successfully installed!
🍺  pearcleaner was successfully installed!
🍺  puremac was successfully installed!
::error::duplicate-file-finder: Download failed for duplicate-file-finder.
🍺  gemini was successfully installed!
czkawka_gui requires $XDG_DATA_DIRS to contain "/opt/homebrew/share".
AppCleaner 3.7.0
Pearcleaner 5.4.3
PureMac 3.4.0
Gemini 2 2.10.1

## dupes

planted: real copy 300 MB, Finder-style copy (shares data) 200 MB, hard link 100 MB, 3 report copies of 3 MB, 2 empty files, 1 pair that differs in one byte, photo + smaller version, copies inside a Photos library, a hidden folder and an app
3000000 3105991 ~/Dupes/.hidden/report.pdf
3000000 3105992 ~/Dupes/Tool.app/Contents/report.pdf
300000000 3105859 ~/Dupes/A/film.mov
5000000 3105954 ~/Dupes/A/almost.bin
0 3105952 ~/Dupes/A/empty1
284347 3105986 ~/Dupes/A/photo.jpg
200000000 3105909 ~/Dupes/A/clip.mov
100000000 3105934 ~/Dupes/A/data.bin
3000000 3105946 ~/Dupes/A/report.pdf
284347 3105990 ~/Dupes/Photos Library.photoslibrary/originals/1.jpg
3000000 3105951 ~/Dupes/B/report (3).pdf
5000000 3105955 ~/Dupes/B/almost.bin
3000000 3105948 ~/Dupes/B/report (2).pdf
190562 3105989 ~/Dupes/B/photo smaller.jpg
300000000 3105903 ~/Dupes/B/film from email.mov
100000000 3105934 ~/Dupes/B/data second name.bin
3000000 3105947 ~/Dupes/B/report (1).pdf
200000000 3105933 ~/Dupes/B/clip copy.mov
0 3105953 ~/Dupes/B/empty2
### czkawka
Results of searching ["/Users/runner/Dupes"] with reference paths [], excluded paths [] and excluded items []
(Before optimizations - included paths: ["/Users/runner/Dupes"], excluded paths: [], reference paths: [])
-------------------------------------------------Files with same hashes-------------------------------------------------
Found 8 duplicated files which in 4 groups which takes 491.41 MiB.

---- Size 286.10 MiB (300000000) - 2 files
"/Users/runner/Dupes/A/film.mov"
"/Users/runner/Dupes/B/film from email.mov"

---- Size 190.73 MiB (200000000) - 2 files
"/Users/runner/Dupes/A/clip.mov"
"/Users/runner/Dupes/B/clip copy.mov"

---- Size 2.86 MiB (3000000) - 6 files
"/Users/runner/Dupes/.hidden/report.pdf"
"/Users/runner/Dupes/A/report.pdf"
"/Users/runner/Dupes/B/report (1).pdf"
"/Users/runner/Dupes/B/report (2).pdf"
"/Users/runner/Dupes/B/report (3).pdf"
"/Users/runner/Dupes/Tool.app/Contents/report.pdf"

---- Size 277.68 KiB (284347) - 2 files
"/Users/runner/Dupes/A/photo.jpg"
"/Users/runner/Dupes/Photos Library.photoslibrary/originals/1.jpg"
-------------------------------MESSAGES--------------------------------
Properly saved to file ⁨12⁩ cache entries.
---------------------------END OF MESSAGES-----------------------------
### fclones
[2026-12-24 21:33:10.433] fclones:  info: Started grouping
[2026-12-24 21:33:10.532] fclones:  info: Scanned 27 file entries
[2026-12-24 21:33:10.532] fclones:  info: Found 17 (1.2 GB) files matching selection criteria
[2026-12-24 21:33:10.532] fclones:  info: Found 9 (520.3 MB) candidates after grouping by size
[2026-12-24 21:33:10.532] fclones:  info: Found 9 (520.3 MB) candidates after grouping by paths
[2026-12-24 21:33:10.534] fclones:  info: Found 9 (520.3 MB) candidates after grouping by prefix
[2026-12-24 21:33:10.534] fclones:  info: Found 8 (515.3 MB) candidates after grouping by suffix
[2026-12-24 21:33:10.779] fclones:  info: Found 8 (515.3 MB) redundant files
# Report by fclones 0.35.0
# Timestamp: 2026-12-24 21:33:10.799 +0000
# Command: fclones group --hidden -s 1 /Users/runner/Dupes
# Base dir: /Users/runner/work/Kipple/Kipple
# Total: 1018568694 B (1018.6 MB) in 12 files in 4 groups
# Redundant: 515284347 B (515.3 MB) in 8 files
# Missing: 0 B (0 B) in 0 files
078668940f7d8f6917688630e8ef1682, 300000000 B (300.0 MB) * 2:
    /Users/runner/Dupes/A/film.mov
    /Users/runner/Dupes/B/film from email.mov
3dae43d76be460f71f4a893c666d9843, 200000000 B (200.0 MB) * 2:
    /Users/runner/Dupes/A/clip.mov
    /Users/runner/Dupes/B/clip copy.mov
c32ed24b0c192acdda493ad31199a4ce, 3000000 B (3.0 MB) * 6:
    /Users/runner/Dupes/.hidden/report.pdf
    /Users/runner/Dupes/A/report.pdf
    /Users/runner/Dupes/B/report (1).pdf
    /Users/runner/Dupes/B/report (2).pdf
    /Users/runner/Dupes/B/report (3).pdf
    /Users/runner/Dupes/Tool.app/Contents/report.pdf
a2cc21a9efea36f2ac2227e78b3a463d, 284347 B (284.3 KB) * 2:
    /Users/runner/Dupes/A/photo.jpg
    /Users/runner/Dupes/Photos Library.photoslibrary/originals/1.jpg
2
### Gemini 2
Unable to find application named 'Gemini 2'
not running: Gemini 2
not running: Gemini 2
not running: Gemini 2
not running: Gemini 2
Unable to find application named 'Gemini 2'
not running: Gemini 2
not running: Gemini 2
not running: Gemini 2
not running: Gemini 2

## puremac

Unable to find application named 'PureMac'
not running: PureMac
not running: PureMac
not running: PureMac
not running: PureMac
not running: PureMac
not running: PureMac
not running: PureMac
not running: PureMac
not running: PureMac

## installs

Slack.app: 2 places
    ~/Library/Application Support/Slack
    ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
Discord.app: 2 places
    ~/Library/Application Support/discord
    ~/Library/Preferences/com.hnc.Discord.plist
Spotify.app: 8 places
    ~/Library/Application Support/Google
    ~/Library/Application Support/io.branch
    ~/Library/Application Support/Spotify
    ~/Library/Caches/com.spotify.client
    ~/Library/Caches/io.branch.network.cache
    ~/Library/HTTPStorages/com.spotify.client
    ~/Library/Preferences/com.spotify.client.plist
    ~/Library/WebKit/com.spotify.client
zoom.us.app: 17 places
    /Library/LaunchAgents/us.zoom.updater.login.check.plist
    /Library/LaunchAgents/us.zoom.updater.plist
    /Library/LaunchDaemons/us.zoom.ZoomDaemon.plist
    /Library/Logs/zoomusinstall.log
    /Library/PrivilegedHelperTools
    /private/var/db/receipts/us.zoom.pkg.videomeeting.bom
    /private/var/db/receipts/us.zoom.pkg.videomeeting.plist
    ~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd
    ~/Library/Application Support/zoom.us
    ~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd
    ~/Library/Logs/zoom.us
    ~/Library/Logs/ZoomPhone
    ~/Library/Preferences/us.zoom.updater.config.plist
    ~/Library/Preferences/us.zoom.xos.Hotkey.plist
    ~/Library/Preferences/us.zoom.xos.plist
    ~/Library/Preferences/us.zoom.ZoomMeeting.plist
    ~/Library/Preferences/ZoomChat.plist
Signal.app: 4 places
    ~/Library/Application Support/Signal
    ~/Library/Caches/org.whispersystems.signal-desktop.ShipIt
    ~/Library/Preferences/ByHost/org.whispersystems.signal-desktop.ShipIt.F7AA4825-2366-5C1F-A3A2-7EA98888C66E.plist
    ~/Library/Preferences/org.whispersystems.signal-desktop.plist
Notion.app: 4 places
    ~/Library/Application Support/Google/Chrome
    ~/Library/Application Support/Notion
    ~/Library/Logs/Notion
    ~/Library/Preferences/notion.id.plist
VLC.app: 2 places
    ~/Library/Caches/org.videolan.vlc
    ~/Library/Preferences/org.videolan.vlc.plist
OBS.app: 1 places
    ~/Library/Application Support/obs-studio
Visual Studio Code.app: 5 places
    ~/.copilot
    ~/.vscode
    ~/.vscode-shared
    ~/Library/Application Support/Code
    ~/Library/Preferences/com.microsoft.VSCode.plist
firefox: already here

## uninstallers

OVERVIEW: Command-line interface for the Pearcleaner app

USAGE: pear <subcommand>

OPTIONS:
  -h, --help              Show help information.

SUBCOMMANDS:
  list                    List application files available for uninstall at the
                          specified path
  list-orphaned           List orphaned files available for removal
  uninstall               Uninstall only the application bundle at the
                          specified path
  uninstall-all           Uninstall application bundle and ALL related files at
                          the specified path
  remove-orphaned         Remove ALL orphaned files (To ignore files, add them
                          to the exception list within Pearcleaner settings)
  helper                  Manage privileged helper tool status

  See 'pear help <subcommand>' for detailed help.
window 
  150,373 Check for updates automatically?
  174,373 Should AppCleaner automatically check for updates? You can always check for updates manually from the AppCleaner menu.
  222,372 AXCheckBox Automatically download and install updates | 0
  251,419 AXButton Don’t Check
  251,534 AXButton Check Automatically
window AppCleaner
  261,656 AXRadioButton Drop view | 1
  261,693 AXRadioButton App list view | 0
  268,469 AppCleaner
nothing called ^(OK|Continue|Not Now|No|Later)
   System Settings…, 1 update
   Settings…
     Services Settings…
menu Settings…: ok
window Settings
  103,482 Settings
  128,416 AXButton General | General
  128,472 AXButton SmartDelete | SmartDelete
  128,551 AXButton Updates | Updates
  197,499 AXPopUpButton Drop Zone
  199,411 Startup view:
  246,435 AXCheckBox Show protected apps | 1
  270,435 AXCheckBox Protect running apps | 1
  313,361 Add additional apps to keep safe below.
  474,362 AXButton add
  474,395 AXButton remove
window 
  150,373 Check for updates automatically?
  174,373 Should AppCleaner automatically check for updates? You can always check for updates manually from the AppCleaner menu.
  222,372 AXCheckBox Automatically download and install updates | 0
  251,419 AXButton Don’t Check
  251,534 AXButton Check Automatically
window AppCleaner
  261,656 AXRadioButton Drop view | 1
  261,693 AXRadioButton App list view | 0
  268,469 AppCleaner
Pearcleaner | Discord: 2 of 2; missed: []; extra: ['~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/c', '~/lab/truth/Discord']
AppCleaner | Discord: 2 of 2; missed: []; extra: ['~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/c']
    AppCleaner shows 5 boxes, ticked 4
Pearcleaner | Notion: 3 of 4; missed: ['~/Library/Application Support/Google/Chrome']; extra: ['~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/n', '~/lab/truth/Notion']
AppCleaner | Notion: 3 of 4; missed: ['~/Library/Application Support/Google/Chrome']; extra: ['~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/n']
    AppCleaner shows 6 boxes, ticked 5
Pearcleaner | OBS: 0 of 1; missed: ['~/Library/Application Support/obs-studio']; extra: ['~/lab/truth/OBS']
AppCleaner | OBS: 0 of 1; missed: ['~/Library/Application Support/obs-studio']; extra: []
    AppCleaner shows 1 boxes, ticked 0
Pearcleaner | Signal: 3 of 4; missed: ['~/Library/Preferences/ByHost/org.whispersystems.signal-desktop.ShipIt.F7AA4825-2366-5C1F-A3A2-7EA98888C66E.plist']; extra: ['~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/o', '~/hostedtoolcache/go/1.25.14/arm64/src/os/signal', '~/hostedtoolcache/go/1.26.12/arm64/src/os/signal', '~/hostedtoolcache/go/1.27.5/arm64/src/os/signal', '~/lab/truth/Signal']
AppCleaner | Signal: 0 of 4; missed: ['~/Library/Application Support/Signal', '~/Library/Caches/org.whispersystems.signal-desktop.ShipIt', '~/Library/Preferences/ByHost/org.whispersystems.signal-desktop.ShipIt.F7AA4825-2366-5C1F-A3A2-7EA98888C66E.plist', '~/Library/Preferences/org.whispersystems.signal-desktop.plist']; extra: []
    AppCleaner shows 1 boxes, ticked 0
Pearcleaner | Slack: 2 of 2; missed: []; extra: ['~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/c', '~/lab/truth/Slack']
window AppCleaner
  261,656 AXRadioButton Drop view | 0
  261,693 AXRadioButton App list view | 0
  268,469 AppCleaner
  410,403 Cannot remove protected apps
  436,403 You can choose which apps are protected in the settings.
  484,397 AXButton Settings…
  484,515 AXButton OK
window 
  150,373 Check for updates automatically?
  174,373 Should AppCleaner automatically check for updates? You can always check for updates manually from the AppCleaner menu.
  222,372 AXCheckBox Automatically download and install updates | 0
  251,419 AXButton Don’t Check
  251,534 AXButton Check Automatically
AppCleaner | Slack: 0 of 2; missed: ['~/Library/Application Support/Slack', '~/Library/Preferences/com.tinyspeck.slackmacgap.plist']; extra: []
    AppCleaner shows 1 boxes, ticked 0
Pearcleaner | Spotify: 6 of 8; missed: ['~/Library/Application Support/Google', '~/Library/Caches/io.branch.network.cache']; extra: ['~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/c', '~/lab/truth/Spotify']
AppCleaner | Spotify: 0 of 8; missed: ['~/Library/Application Support/Google', '~/Library/Application Support/io.branch', '~/Library/Application Support/Spotify', '~/Library/Caches/com.spotify.client', '~/Library/Caches/io.branch.network.cache', '~/Library/HTTPStorages/com.spotify.client', '~/Library/Preferences/com.spotify.client.plist', '~/Library/WebKit/com.spotify.client']; extra: []
    AppCleaner shows 1 boxes, ticked 0
Pearcleaner | Visual Studio Code: 4 of 5; missed: ['~/.copilot']; extra: ['~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/c', '~/lab/truth/Visual Studio Code']
AppCleaner | Visual Studio Code: 0 of 5; missed: ['~/.copilot', '~/.vscode', '~/.vscode-shared', '~/Library/Application Support/Code', '~/Library/Preferences/com.microsoft.VSCode.plist']; extra: []
    AppCleaner shows 1 boxes, ticked 0
Pearcleaner | VLC: 2 of 2; missed: []; extra: ['/Library/Application Support/iLifeMediaBrowser', '~/.local/share', '~/Library/Application Support/zoom.us', '~/lab/truth/VLC']
AppCleaner | VLC: 0 of 2; missed: ['~/Library/Caches/org.videolan.vlc', '~/Library/Preferences/org.videolan.vlc.plist']; extra: []
    AppCleaner shows 1 boxes, ticked 0
Pearcleaner | zoom.us: 15 of 17; missed: ['/private/var/db/receipts/us.zoom.pkg.videomeeting.bom', '/private/var/db/receipts/us.zoom.pkg.videomeeting.plist']; extra: []
AppCleaner | zoom.us: 0 of 17; missed: ['/Library/LaunchAgents/us.zoom.updater.login.check.plist', '/Library/LaunchAgents/us.zoom.updater.plist', '/Library/LaunchDaemons/us.zoom.ZoomDaemon.plist', '/Library/Logs/zoomusinstall.log', '/Library/PrivilegedHelperTools', '/private/var/db/receipts/us.zoom.pkg.videomeeting.bom', '/private/var/db/receipts/us.zoom.pkg.videomeeting.plist', '~/Library/Application Scripts/BJ4HAAB9B3.ZoomClient3rd', '~/Library/Application Support/zoom.us', '~/Library/Group Containers/BJ4HAAB9B3.ZoomClient3rd', '~/Library/Logs/zoom.us', '~/Library/Logs/ZoomPhone', '~/Library/Preferences/us.zoom.updater.config.plist', '~/Library/Preferences/us.zoom.xos.Hotkey.plist', '~/Library/Preferences/us.zoom.xos.plist', '~/Library/Preferences/us.zoom.ZoomMeeting.plist', '~/Library/Preferences/ZoomChat.plist']; extra: []
    AppCleaner shows 1 boxes, ticked 0
### really removing Signal with AppCleaner, Notion with Pearcleaner
nothing called ^(Remove|Delete)
window AppCleaner
  261,656 AXRadioButton Drop view | 0
  261,693 AXRadioButton App list view | 0
  268,469 AppCleaner
  410,403 Cannot remove protected apps
  436,403 You can choose which apps are protected in the settings.
  484,397 AXButton Settings…
  484,515 AXButton OK
window 
  150,373 Check for updates automatically?
  still there: ~/Library/Application Support/Signal
  still there: ~/Library/Caches/org.whispersystems.signal-desktop.ShipIt
  still there: ~/Library/Preferences/ByHost/org.whispersystems.signal-desktop.ShipIt.F7AA4825-2366-5C1F-A3A2-7EA98888C66E.plist
  still there: ~/Library/Preferences/org.whispersystems.signal-desktop.plist
tools26.sh: line 7: 31799 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
/Applications/Notion.app
  still there: ~/Library/Application Support/Google/Chrome
  still there: ~/Library/Application Support/Notion
  still there: ~/Library/Logs/Notion
  still there: ~/Library/Preferences/notion.id.plist
### apps already gone: put Discord's app in the Trash by hand, then ask both
Pearcleaner orphaned | Discord: 0 of 2; missed: ['~/Library/Application Support/discord', '~/Library/Preferences/com.hnc.Discord.plist']; extra: []
       1
tools26.sh: line 7: 33837 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
