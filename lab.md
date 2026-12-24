# Lab results, finding large files, macOS 27.0.1 (26A434), arm64, 2026-12-24 5746f1d

## prepare

ProductName:		macOS
ProductVersion:		27.0.1
BuildVersion:		26A434
32 -rw-------  1 runner  staff    20G Dec 24 20:40 /Users/runner/VMs/disk.img
/System/Volumes/Data:
	Indexing enabled. 

## terminal

### mdfind kMDItemFSSize > 1000000000
~/Library/Application Support/LabApp/data.db
~/Documents/Projects/interview.mov
~/Movies/Old.fcpbundle/clip.mov
/Users/Shared/Games/game.pak
~/VMs/disk.img
~/Documents/old/Installer.dmg
/Library/Developer/CoreSimulator/Images/76AC4792-5753-4F5B-89B7-2F75C4E78C98.dmg
/Library/Developer/CoreSimulator/Images/8A299024-C8E9-4F2B-93C9-C2A2CBDB41E3.dmg
/Library/Developer/CoreSimulator/Images/BCED0C25-B02A-48E1-BF10-FE2CE91DCA67.dmg
/Library/Developer/CoreSimulator/Images/415301AD-2E09-48DC-92AE-5FA72A062D3C.dmg
~/Downloads/backup.zip
/Applications/Xcode_27.app
/Applications/Xcode_27.3_Release_Candidate.app
/Applications/Xcode_27.2.app
/Applications/Xcode_27.1.app
/Applications/Microsoft Edge.app
### find ~ -type f -size +1G
~/Library/Application Support/LabApp/data.db
~/Library/Caches/net.lab.app/cache.bin
~/.hiddenapp/model.gguf
~/Movies/Old.fcpbundle/clip.mov
~/Documents/Projects/interview.mov
~/Documents/old/Installer.dmg
~/Downloads/backup.zip
~/VMs/disk.img

real	0m21.160s
user	0m0.367s
sys	0m8.810s
### the same with sizes, biggest first
1.6G	~/Movies/Old.fcpbundle/clip.mov
1.5G	~/Library/Caches/net.lab.app/cache.bin
1.4G	~/Library/Application Support/LabApp/data.db
1.3G	~/.hiddenapp/model.gguf
1.2G	~/Downloads/backup.zip
1.1G	~/Documents/Projects/interview.mov
1.0G	~/Documents/old/Installer.dmg
 16K	~/VMs/disk.img
### whole Data volume
/System/Volumes/Data/Library/Application Support/LabApp/pack.bin
/System/Volumes/Data/Library/Developer/CoreSimulator/Images/8A299024-C8E9-4F2B-93C9-C2A2CBDB41E3.dmg
/System/Volumes/Data/Library/Developer/CoreSimulator/Images/415301AD-2E09-48DC-92AE-5FA72A062D3C.dmg
/System/Volumes/Data/Library/Developer/CoreSimulator/Images/76AC4792-5753-4F5B-89B7-2F75C4E78C98.dmg
/System/Volumes/Data/Library/Developer/CoreSimulator/Images/BCED0C25-B02A-48E1-BF10-FE2CE91DCA67.dmg
/System/Volumes/Data/System/Library/AssetsV2/com_apple_MobileAsset_watchOSSimulatorRuntime/3aff592da3c35d0a31902be45adcec78a043cc14.asset/AssetData/Restore/141-09036-168.dmg
/System/Volumes/Data/System/Library/AssetsV2/com_apple_MobileAsset_appleTVOSSimulatorRuntime/26e058a7e71f6667cf062c33c3b3d95705b35641.asset/AssetData/Restore/141-10967-179.dmg
/System/Volumes/Data/System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime/1d40f14271d1b0588751a983be44d71887c32527.asset/AssetData/Restore/043-77717-424.dmg
/System/Volumes/Data/System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime/7a0695c167683c7fbc650e5913eca65d628b525d.asset/AssetData/Restore/141-80522-035.dmg
/System/Volumes/Data/System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime/246a2ca14728178a0982606799e2019b401aeace.asset/AssetData/Restore/141-28211-088.dmg
/System/Volumes/Data/System/Library/AssetsV2/com_apple_MobileAsset_xrOSSimulatorRuntime/c7808306262ca3d8a618e83435315e1e0c1730ac.asset/AssetData/Restore/141-17665-166.dmg
/System/Volumes/Data/Users/runner/Library/Application Support/LabApp/data.db
/System/Volumes/Data/Users/runner/Library/Caches/net.lab.app/cache.bin
/System/Volumes/Data/Users/runner/.hiddenapp/model.gguf
/System/Volumes/Data/Users/runner/Movies/Old.fcpbundle/clip.mov
/System/Volumes/Data/Users/runner/Documents/Projects/interview.mov
/System/Volumes/Data/Users/runner/Documents/old/Installer.dmg
/System/Volumes/Data/Users/runner/Downloads/backup.zip
/System/Volumes/Data/Users/runner/VMs/disk.img
/System/Volumes/Data/Users/Shared/Games/game.pak

real	1m49.365s
user	0m1.930s
sys	0m48.783s
### folders
 40G	~
 19G	~/Library
6.5G	~/.dotnet
5.5G	~/hostedtoolcache
4.0G	~/Documents
1.6G	~/Movies
1.3G	~/.hiddenapp
1.2G	~/Downloads
471M	~/.rustup
440M	~/actions-runner
276M	~/actionarchivecache
 28M	~/.cache
 20M	~/.Azure
5.3M	~/Pictures
5.1M	~/.yarn

real	0m25.034s
user	0m0.508s
sys	0m10.359s
4.0G	~/Documents
1.9G	~/Documents/scans
1.1G	~/Documents/Projects
1.0G	~/Documents/old

## finder

Finder window id 32
### typed size:>1GB in the search field
window Searching “This Mac”
  120,343 Searching “This Mac”
  120,634 AXButton Share | Share the selected items
  177,320 AXRadioButton This Mac | 1 | Search your entire computer
  562,599 0 items
  91,809 AXButton Share | Share the selected items
  533,570 0 items
### the same with a rule
  choice: Kind
  choice: Last opened date
  choice: Last modified date
  choice: Created date
  choice: Name
  choice: Contents
  choice: Other…
popup Other: ok
window Searching “This Mac”
  120,343 Searching “This Mac”
  120,634 AXButton Share | Share the selected items
  120,670 AXButton Edit Tags | Edit Tags
  127,525 AXPopUpButton as Icons
  128,756 AXButton search
  129,267 AXButton back
  129,303 AXButton forward
  177,320 AXRadioButton This Mac | 1 | Search your entire computer
  177,396 AXRadioButton “runner” | 0 | Search in “runner”
  177,909 AXButton Save
  177,959 AXCheckBox hide search criteria | 1
  179,126 Recents
  179,267 Search:
  185,663 AXButton search
  188,239 Select a search attribute:
  209,264 AXPopUpButton Kind
  209,363 AXPopUpButton Any
  209,926 AXButton remove
  209,959 AXButton add
  211,126 Shared
  211,346 is
  222,241 AXButton Attribute
  222,248 Album
  222,395 AXButton Description
  222,396 Title for a collection of media, such as a record album
  222,739 AXButton In Menu
  223,740 AXCheckBox Attribute is in menu | 0
  241,248 Alpha channel
  241,396 Whether the image has an Alpha channel
  242,740 AXCheckBox Attribute is in menu | 0
  248,96 Favorites
  260,248 Alternate display names
  260,396 Alternate names of the file
  261,740 AXCheckBox Attribute is in menu | 0
  275,126 Applications
  279,248 Altitude
  279,396 The altitude of the item in meters above sea level, expressed using the WGS84 datum. Negative values lie below
  280,740 AXCheckBox Attribute is in menu | 0
  298,248 Aperture value
  298,396 Size of the lens aperture as a log-scale APEX value
  299,740 AXCheckBox Attribute is in menu | 0
  307,126 Desktop
  317,248 Application Categories
  317,396 Categories application is a member of
  318,740 AXCheckBox Attribute is in menu | 0
  336,248 Attachment Names
  336,396 A list of the names of attachments associated with a message
  337,740 AXCheckBox Attribute is in menu | 0
  339,126 Documents
  355,248 Attachment Types
  355,396 A list of the types for attachments associated with a message
  356,740 AXCheckBox Attribute is in menu | 0
  371,126 Downloads
  374,248 Audiences
  374,396 Who the document is intended for
  375,740 AXCheckBox Attribute is in menu | 0
  393,248 Audio bit rate
  393,396 Bit rate of the audio in the media
  394,740 AXCheckBox Attribute is in menu | 0
pressed File Size: by clicking
pressed OK: ok
no pop-up equals
no pop-up ^KB
window Searching “This Mac”
  120,343 Searching “This Mac”
  120,634 AXButton Share | Share the selected items
  177,320 AXRadioButton This Mac | 1 | Search your entire computer
  562,599 0 items
  91,809 AXButton Share | Share the selected items
  533,570 3 items

Initializing Plist...
### smart folder: (kMDItemFSSize > 1000000000)
  120,838 AXButton Share | Share the selected items
  562,595 11 items

Initializing Plist...
### smart folder: (kMDItemFSSize > 1000000000) && (kMDItemSupportFileType = *) 
  120,838 AXButton Share | Share the selected items
  562,595 11 items


## settings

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
      AXButton [357,154] 
      AXButton [357,154] 
      AXButton [365,544] 
      AXButton [365,157] 
     AXButton [167,131] Search
       AXUnknown [482,170] Documents
       AXButton [790,283] Store in iCloud…
       AXButton [807,380] Optimize…
       AXButton [810,451] Turn On…
        AXButton [842,532] Show Detail
        AXButton [842,577] Show Detail
        AXStaticText [454,622] Documents
        AXButton [842,622] Show Detail
        AXButton [842,721] Show Detail
      AXButton [850,810] Help
       AXButton [865,108] 
       AXButton [865,108] 
       AXButton [873,620] 
       AXButton [873,111] 
    AXMenuButton [400,82] Go Back | Go Back
    AXMenuButton [436,82] Go Forward | Go Forward
 AXButton [168,82] 
 AXButton [214,82] 
 AXButton [191,82] 
nothing called (?i)documents.*(info|more|show)|(info|more|show).*documents
window Storage
  56,459 Storage
  117,155 AXButton Search
  132,404 Macintosh HD | Macintosh HD
  132,674 172.61 GB of 203.49 GB used
  158,158 AXButton Sign in, Apple Account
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
  524,834 AXButton Show Detail
  524,765 19.87 GB
  524,765 19.87 GB
  539,159 AXButton Desktop & Dock
  565,403 Developer
  569,834 AXButton Show Detail
  569,765 24.49 GB
  569,765 24.49 GB
  571,159 AXButton Displays
  603,159 AXButton Menu Bar
  610,403 Documents
  614,834 AXButton Show Detail
  614,765 22.83 GB
  614,765 22.83 GB
  635,159 AXButton Siri
  664,403 Other Users & Shared
  667,159 AXButton Spotlight
  668,802 1.78 GB
  668,802 1.78 GB
  709,403 macOS
  713,834 AXButton Show Detail
  713,765 25.88 GB
  713,765 25.88 GB
  754,403 System Data
  758,794 77.78 GB
  758,794 77.76 GB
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
  798,838 AXButton Help
nothing called ^Large Files
### tab Large Files
  56,459 Storage
  117,155 AXButton Search
  132,404 Macintosh HD | Macintosh HD
  132,675 171.67 GB of 203.49 GB used
  158,158 AXButton Sign in, Apple Account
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
  524,834 AXButton Show Detail
  524,765 19.87 GB
  524,765 19.87 GB
  539,159 AXButton Desktop & Dock
  565,403 Developer
  569,834 AXButton Show Detail
  569,765 24.49 GB
  569,765 24.49 GB
  571,159 AXButton Displays
  603,159 AXButton Menu Bar
  610,403 Documents
  614,834 AXButton Show Detail
  614,765 22.83 GB
  614,765 22.83 GB
  635,159 AXButton Siri
  664,403 Other Users & Shared
  667,159 AXButton Spotlight
  668,802 1.78 GB
  668,802 1.78 GB
  709,403 macOS
  713,834 AXButton Show Detail
  713,765 25.88 GB
  713,765 25.88 GB
  754,403 System Data
  758,794 77.78 GB
nothing called ^Downloads
### tab Downloads
  56,459 Storage
  117,155 AXButton Search
  132,404 Macintosh HD | Macintosh HD
  132,675 171.67 GB of 203.49 GB used
  158,158 AXButton Sign in, Apple Account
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
  524,834 AXButton Show Detail
  524,765 19.87 GB
  524,765 19.87 GB
  539,159 AXButton Desktop & Dock
  565,403 Developer
  569,834 AXButton Show Detail
  569,765 24.49 GB
  569,765 24.49 GB
  571,159 AXButton Displays
  603,159 AXButton Menu Bar
  610,403 Documents
  614,834 AXButton Show Detail
  614,765 22.83 GB
  614,765 22.83 GB
  635,159 AXButton Siri
  664,403 Other Users & Shared
  667,159 AXButton Spotlight
  668,802 1.78 GB
  668,802 1.78 GB
  709,403 macOS
  713,834 AXButton Show Detail
  713,765 25.88 GB
  713,765 25.88 GB
  754,403 System Data
  758,794 77.78 GB
nothing called ^File Browser
### tab File Browser
  56,459 Storage
  117,155 AXButton Search
  132,404 Macintosh HD | Macintosh HD
  132,675 171.67 GB of 203.49 GB used
  158,158 AXButton Sign in, Apple Account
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
  524,834 AXButton Show Detail
  524,765 19.87 GB
  524,765 19.87 GB
  539,159 AXButton Desktop & Dock
  565,403 Developer
  569,834 AXButton Show Detail
  569,765 24.49 GB
  569,765 24.49 GB
  571,159 AXButton Displays
  603,159 AXButton Menu Bar
  610,403 Documents
  614,834 AXButton Show Detail
  614,765 22.83 GB
  614,765 22.83 GB
  635,159 AXButton Siri
  664,403 Other Users & Shared
  667,159 AXButton Spotlight
  668,802 1.78 GB
  668,802 1.78 GB
  709,403 macOS
  713,834 AXButton Show Detail
  713,765 25.88 GB
  713,765 25.88 GB
  754,403 System Data
  758,794 77.78 GB
