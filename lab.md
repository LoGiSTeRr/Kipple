# Lab results, which apps can go, macOS 27.0.1 (26A434), arm64, 2026-12-24 2911df5

## prepare

accessibility: true
ProductName:		macOS
ProductVersion:		27.0.1
BuildVersion:		26A434
System Integrity Protection status: disabled.

## sizes

### /System/Applications
drwxr-xr-x  51 root  wheel  restricted 1632 Sep 24 07:10 /System/Applications
    68.0 MB  /System/Applications/Music.app
    62.8 MB  /System/Applications/Freeform.app
    57.3 MB  /System/Applications/Books.app
    49.2 MB  /System/Applications/Maps.app
    46.9 MB  /System/Applications/TV.app
    41.2 MB  /System/Applications/Podcasts.app
    32.1 MB  /System/Applications/FindMy.app
    23.2 MB  /System/Applications/Journal.app
    22.4 MB  /System/Applications/Photos.app
    18.6 MB  /System/Applications/iPhone Mirroring.app
    18.4 MB  /System/Applications/Weather.app
    15.2 MB  /System/Applications/Reminders.app
    14.4 MB  /System/Applications/Notes.app
    13.4 MB  /System/Applications/Mail.app
    10.2 MB  /System/Applications/Chess.app
     8.7 MB  /System/Applications/Home.app
     8.6 MB  /System/Applications/App Store.app
     6.6 MB  /System/Applications/Preview.app
     6.0 MB  /System/Applications/Clock.app
     5.8 MB  /System/Applications/Calendar.app
     4.5 MB  /System/Applications/Font Book.app
     4.3 MB  /System/Applications/VoiceMemos.app
     4.1 MB  /System/Applications/Shortcuts.app
     4.1 MB  /System/Applications/News.app
     4.0 MB  /System/Applications/Image Playground.app
     3.9 MB  /System/Applications/Photo Booth.app
     3.6 MB  /System/Applications/Contacts.app
     3.4 MB  /System/Applications/Tips.app
     3.2 MB  /System/Applications/Siri AI.app
     3.1 MB  /System/Applications/QuickTime Player.app
     3.0 MB  /System/Applications/System Settings.app
     3.0 MB  /System/Applications/Games.app
     2.8 MB  /System/Applications/FaceTime.app
     2.7 MB  /System/Applications/Automator.app
     2.3 MB  /System/Applications/Calculator.app
     2.3 MB  /System/Applications/Messages.app
     2.2 MB  /System/Applications/Stocks.app
     2.0 MB  /System/Applications/Image Capture.app
     1.9 MB  /System/Applications/Siri.app
     1.3 MB  /System/Applications/Stickies.app
     1.0 MB  /System/Applications/Phone.app
     0.9 MB  /System/Applications/TextEdit.app
     0.9 MB  /System/Applications/Passwords.app
     0.9 MB  /System/Applications/Dictionary.app
     0.3 MB  /System/Applications/Time Machine.app
     0.3 MB  /System/Applications/Apps.app
     0.1 MB  /System/Applications/Mission Control.app
   594.8 MB in total, 47 apps
### /System/Applications/Utilities
drwxr-xr-x  21 root  wheel  restricted 672 Sep 24 07:10 /System/Applications/Utilities
    24.3 MB  /System/Applications/Utilities/AirPort Utility.app
     8.8 MB  /System/Applications/Utilities/Grapher.app
     8.6 MB  /System/Applications/Utilities/Audio MIDI Setup.app
     5.8 MB  /System/Applications/Utilities/VoiceOver Utility.app
     3.7 MB  /System/Applications/Utilities/Terminal.app
     3.4 MB  /System/Applications/Utilities/ColorSync Utility.app
     2.9 MB  /System/Applications/Utilities/Disk Utility.app
     2.4 MB  /System/Applications/Utilities/Screen Sharing.app
     2.2 MB  /System/Applications/Utilities/Print Center.app
     1.6 MB  /System/Applications/Utilities/Console.app
     1.6 MB  /System/Applications/Utilities/Activity Monitor.app
     1.2 MB  /System/Applications/Utilities/Script Editor.app
     1.1 MB  /System/Applications/Utilities/System Information.app
     0.9 MB  /System/Applications/Utilities/Bluetooth File Exchange.app
     0.6 MB  /System/Applications/Utilities/Migration Assistant.app
     0.5 MB  /System/Applications/Utilities/Digital Color Meter.app
     0.4 MB  /System/Applications/Utilities/Screenshot.app
     0.2 MB  /System/Applications/Utilities/Magnifier.app
    70.1 MB in total, 18 apps
### /Applications
drwxrwxr-x  26 root  admin  sunlnk 832 Dec 16 12:59 /Applications
  3664.4 MB  /Applications/Xcode_27.3_Release_Candidate.app
  3628.1 MB  /Applications/Xcode_27.2.app
  3592.6 MB  /Applications/Xcode_27.1.app
  3583.9 MB  /Applications/Xcode_27.app
  1004.6 MB  /Applications/Microsoft Edge.app
   792.1 MB  /Applications/Google Chrome.app
   555.8 MB  /Applications/Firefox.app
   396.2 MB  /Applications/Google Chrome for Testing.app
     0.3 MB  /Applications/PowerShell.app
     0.0 MB  /Applications/Xcode.app
     0.0 MB  /Applications/Xcode_27.3.app
     0.0 MB  /Applications/Xcode_27.3.0.app
     0.0 MB  /Applications/Xcode_27.2.0.app
     0.0 MB  /Applications/Xcode_27.1.0.app
     0.0 MB  /Applications/Xcode_27.0.app
     0.0 MB  /Applications/Xcode_27.0.0.app
     0.0 MB  /Applications/Safari.app
 17217.9 MB in total, 17 apps
### /Applications/Utilities
drwxr-xr-x  3 root  wheel  - 96 Sep 24 07:38 /Applications/Utilities
     0.0 MB in total, 0 apps
### Safari: where it really is
lrwxr-xr-x@ 1 root  wheel  54 Sep 24 07:38 /Applications/Safari.app -> ../System/Cryptexes/App/System/Applications/Safari.app
/System/Cryptexes/App/System/Applications/Safari.app
kMDItemPath = "/System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app"

## appstore

iMovie [('10.4.7', 3579, 'MB', '26.6', '2026-12-14')]
GarageBand [('10.4.15', 729, 'MB', '15.6', '2026-11-18')]
Pages []
Numbers []
Keynote []

## refuse

--- Chess, moved to the Trash with Finder
apps27.sh: line 7:  2223 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
ls: /Users/runner/.Trash/Chess.app: No such file or directory
/System/Applications/Chess.app
--- Stocks, moved to the Trash with Finder
29:91: execution error: Finder got an error: The Finder is busy. (-15260)
ls: /Users/runner/.Trash/Stocks.app: No such file or directory
/System/Applications/Stocks.app
--- News, moved to the Trash with Finder
29:89: execution error: Finder got an error: The Finder is busy. (-15260)
ls: /Users/runner/.Trash/News.app: No such file or directory
/System/Applications/News.app
--- Photos, moved to the Trash with Finder
29:91: execution error: Finder got an error: The Finder is busy. (-15260)
ls: /Users/runner/.Trash/Photos.app: No such file or directory
/System/Applications/Photos.app
--- Mail, moved to the Trash with Finder
29:89: execution error: Finder got an error: The Finder is busy. (-15260)
ls: /Users/runner/.Trash/Mail.app: No such file or directory
/System/Applications/Mail.app
--- by hand, in Finder's window
   Move to Trash
   Delete Immediately…
menu Move to Trash: ok
window 
  247,403 “Chess” can’t be modified or deleted because it’s required by macOS.
  311,397 AXButton OK
window 
pressed OK: ok
nothing called ^Cancel$
--- Command Delete
window Applications
  91,314 Applications
  91,809 AXButton Share | Share the selected items
  91,845 AXButton Edit Tags | Edit Tags
  98,927 AXButton Search
  100,238 AXButton back
  100,274 AXButton forward
  100,586 AXRadioButton icon view | 1
  100,627 AXRadioButton list view | 0
  100,667 AXRadioButton column view | 0
  100,708 AXRadioButton gallery view | 0
  109,116 AXButton this button also has an action to zoom the window
  150,97 Recents
  182,97 Shared
  219,67 Favorites
nothing called ^(OK|Cancel)$
--- Terminal, administrator
rm: /System/Applications/Chess.app/Contents/_CodeSignature/CodeResources: Read-only file system
rm: /System/Applications/Chess.app/Contents/_CodeSignature: Read-only file system
/System/Applications/Chess.app
--- Safari
apps27.sh: line 7:  3322 Alarm clock: 14         perl -e 'alarm shift; exec @ARGV' "$t" "$@"
/Applications/Safari.app

## delete

[34m==>[0m [1mLinking Binary 'unopkg' to '/opt/homebrew/bin/unopkg'[0m
🍺  libreoffice was successfully installed!
147M	/Applications/VLC.app
before:
   Container Free Space:      43.9 GB (43860504576 Bytes) (exactly 85665048 512-Byte-Units)
29:81: execution error: Finder got an error: The Finder is busy. (-15260)
in the Trash:
   Container Free Space:      43.8 GB (43841806336 Bytes) (exactly 85628528 512-Byte-Units)
menu Empty Trash…: ok
nothing called ^Empty Trash$
Trash emptied:
   Container Free Space:      43.8 GB (43796439040 Bytes) (exactly 85539920 512-Byte-Units)
808M	/Applications/LibreOffice.app
before:
   Container Free Space:      43.8 GB (43796434944 Bytes) (exactly 85539912 512-Byte-Units)
29:89: execution error: Finder got an error: The Finder is busy. (-15260)
in the Trash:
   Container Free Space:      43.8 GB (43782107136 Bytes) (exactly 85511928 512-Byte-Units)
menu Empty Trash…: ok
nothing called ^Empty Trash$
Trash emptied:
   Container Free Space:      43.8 GB (43788447744 Bytes) (exactly 85524312 512-Byte-Units)
--- Delete in the Apps view
not running: Apps

## storagesettings

window Storage
  56,459 Storage
  117,155 AXButton Search
  132,404 Macintosh HD | Macintosh HD
  132,671 159.62 GB of 203.49 GB used
  158,158 AXButton Sign in, Apple Account
  160,755 Available | 43.87 GB
  217,158 AXButton Software Update Available | 1
  238,404 AXHeading Recommendations
  270,159 AXButton Wi-Fi
  271,728 AXButton Store in iCloud…
  274,444 Store in iCloud
  292,444 Store all files, photos, and messages in iCloud and save space by keeping only recent files and optimized photos on this Mac when storage space is needed.
  302,159 AXButton Bluetooth
  334,159 AXButton Network
  366,159 AXButton VPN
  368,763 AXButton Optimize…
  371,444 Optimize Storage
  389,444 Save space by automatically removing movies and TV shows that you’ve already watched from this Mac.
  398,159 AXButton Energy
  439,769 AXButton Turn On…
  442,444 Empty Trash automatically
  443,159 AXButton General
  460,444 Save space by automatically erasing items that have been in the Trash for more than 30 days.
  475,159 AXButton Accessibility
  507,159 AXButton Appearance
  520,403 Applications
  539,159 AXButton Desktop & Dock
  565,403 Developer
  571,159 AXButton Displays
  603,159 AXButton Menu Bar
  610,403 Documents
  635,159 AXButton Siri
  664,403 macOS
  667,159 AXButton Spotlight
  668,834 AXButton Show Detail
  668,765 25.88 GB
  668,765 25.88 GB
  709,403 System Data
  753,838 AXButton Help
  768,0 AXButton Wallpaper
  768,0 AXButton Notifications
  768,0 AXButton Sound
  768,0 AXButton Focus
  768,0 AXButton Screen Time
  768,0 AXButton Lock Screen
  768,0 AXButton Privacy & Security
  768,0 AXButton Touch ID & Password
  768,0 AXButton Users & Groups
  768,0 AXButton Game Center
  768,0 AXButton iCloud
  768,0 AXButton Internet Accounts
  768,0 AXButton Wallet & Apple Pay
  768,0 AXButton Keyboard
  768,0 AXButton Mouse
  768,0 AXButton Printers & Scanners
pressed Applications: ok
window Storage
  56,459 Storage
  117,155 AXButton Search
  132,404 Macintosh HD | Macintosh HD
  132,671 159.63 GB of 203.49 GB used
  158,158 AXButton Sign in, Apple Account
  160,755 Available | 43.85 GB
  217,158 AXButton Software Update Available | 1
  238,404 AXHeading Recommendations
  270,159 AXButton Wi-Fi
  271,728 AXButton Store in iCloud…
  274,444 Store in iCloud
  292,444 Store all files, photos, and messages in iCloud and save space by keeping only recent files and optimized photos on this Mac when storage space is needed.
  302,159 AXButton Bluetooth
  334,159 AXButton Network
  366,159 AXButton VPN
  368,763 AXButton Optimize…
  371,444 Optimize Storage
  389,444 Save space by automatically removing movies and TV shows that you’ve already watched from this Mac.
  398,159 AXButton Energy
  439,769 AXButton Turn On…
  442,444 Empty Trash automatically
  443,159 AXButton General
  460,444 Save space by automatically erasing items that have been in the Trash for more than 30 days.
  475,159 AXButton Accessibility
  507,159 AXButton Appearance
  520,403 Applications
  539,159 AXButton Desktop & Dock
  565,403 Developer
  571,159 AXButton Displays
  603,159 AXButton Menu Bar
  610,403 Documents
  635,159 AXButton Siri
  664,403 macOS
  667,159 AXButton Spotlight
  668,834 AXButton Show Detail
  668,765 25.88 GB
  668,765 25.88 GB
  709,403 System Data
  753,838 AXButton Help
  768,0 AXButton Wallpaper
  768,0 AXButton Notifications
  768,0 AXButton Sound
  768,0 AXButton Focus
  768,0 AXButton Screen Time
  768,0 AXButton Lock Screen
  768,0 AXButton Privacy & Security
  768,0 AXButton Touch ID & Password
  768,0 AXButton Users & Groups
  768,0 AXButton Game Center
  768,0 AXButton iCloud
  768,0 AXButton Internet Accounts
  768,0 AXButton Wallet & Apple Pay
  768,0 AXButton Keyboard
  768,0 AXButton Mouse
  768,0 AXButton Printers & Scanners
