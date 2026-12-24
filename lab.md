# Lab results, searching for big files, macOS 27.0.1 (26A434), arm64, 2026-12-24 b312857

## prepare

ProductName:		macOS
ProductVersion:		27.0.1
BuildVersion:		26A434
~/Downloads/backup.zip
/Applications/Microsoft Edge.app

## typed

### typed: size:>1GB
window Searching “This Mac”
  91,314 Searching “This Mac”
  91,605 AXButton Share | Share the selected items
  91,641 AXButton Edit Tags | Edit Tags
  98,496 AXPopUpButton as Icons
  98,723 AXTextField size:>1GB
  99,727 AXButton search
  99,928 AXButton cancel
  100,238 AXButton back
  100,274 AXButton forward
  109,116 AXButton this button also has an action to zoom the window
  148,291 AXRadioButton This Mac | 1 | Search your entire computer
  148,367 AXRadioButton “runner” | 0 | Search in “runner”
  148,880 AXButton Save
  148,930 AXCheckBox hide search criteria | 1
  150,97 Recents
  150,238 Search:
  180,235 AXPopUpButton Kind
  180,334 AXPopUpButton Any
  180,897 AXButton remove
  180,930 AXButton add
  182,97 Shared
  182,317 is
  219,67 Favorites
  246,97 Applications
  278,97 Desktop
  310,97 Documents
  342,97 Downloads
  379,67 Locations
  406,97 iCloud Drive
  438,97 runner
  470,97 Macintosh HD
  502,97 AirDrop
  533,570 0 items
  534,97 Trash
  571,67 Tags
  598,97 Red
  630,97 Orange
  662,97 Yellow
  694,97 Green
### typed: size:>1000000000
window Searching “This Mac”
  91,314 Searching “This Mac”
  91,605 AXButton Share | Share the selected items
  91,641 AXButton Edit Tags | Edit Tags
  98,496 AXPopUpButton as Icons
  98,723 AXTextField size:>1000000000
  99,727 AXButton search
  99,928 AXButton cancel
  100,238 AXButton back
  100,274 AXButton forward
  109,116 AXButton this button also has an action to zoom the window
  148,291 AXRadioButton This Mac | 1 | Search your entire computer
  148,367 AXRadioButton “runner” | 0 | Search in “runner”
  148,880 AXButton Save
  148,930 AXCheckBox hide search criteria | 1
  150,97 Recents
  150,238 Search:
  180,235 AXPopUpButton Kind
  180,334 AXPopUpButton Any
  180,897 AXButton remove
  180,930 AXButton add
  182,97 Shared
  182,317 is
  219,67 Favorites
  246,97 Applications
  278,97 Desktop
  310,97 Documents
  342,97 Downloads
  379,67 Locations
  406,97 iCloud Drive
  438,97 runner
  470,97 Macintosh HD
  502,97 AirDrop
  533,570 8 items
  534,97 Trash
  571,67 Tags
  598,97 Red
  630,97 Orange
  662,97 Yellow
  694,97 Green
### typed: size:>1 GB
window Searching “This Mac”
  91,314 Searching “This Mac”
  91,605 AXButton Share | Share the selected items
  91,641 AXButton Edit Tags | Edit Tags
  98,496 AXPopUpButton as Icons
  98,723 AXTextField size:>1 GB
  99,727 AXButton search
  99,928 AXButton cancel
  100,238 AXButton back
  100,274 AXButton forward
  109,116 AXButton this button also has an action to zoom the window
  148,291 AXRadioButton This Mac | 1 | Search your entire computer
  148,367 AXRadioButton “runner” | 0 | Search in “runner”
  148,880 AXButton Save
  148,930 AXCheckBox hide search criteria | 1
  150,97 Recents
  150,238 Search:
  180,235 AXPopUpButton Kind
  180,334 AXPopUpButton Any
  180,897 AXButton remove
  180,930 AXButton add
  182,97 Shared
  182,317 is
  219,67 Favorites
  246,97 Applications
  278,97 Desktop
  310,97 Documents
  342,97 Downloads
  379,67 Locations
  406,97 iCloud Drive
  438,97 runner
  470,97 Macintosh HD
  502,97 AirDrop
  533,563 664 items
  534,97 Trash
  571,67 Tags
  598,97 Red
  630,97 Orange
  662,97 Yellow
  694,97 Green

## rule

  choice: Kind
  choice: Last opened date
  choice: Last modified date
  choice: Created date
  choice: Name
  choice: Contents
  choice: Other…
popup Other: ok
pressed Attribute is in menu | 0: ok
pressed OK: ok
### after ticking In Menu
  choice: Name
  choice: Last opened date
  choice: Contents
  choice: Created date
  choice: Last modified date
  choice: File Size
  choice: Kind
  choice: Other…
popup ^File [Ss]ize: ok
window Searching “This Mac”
  91,314 Searching “This Mac”
  91,605 AXButton Share | Share the selected items
  91,641 AXButton Edit Tags | Edit Tags
  98,496 AXPopUpButton as Icons
  99,727 AXButton search
  100,238 AXButton back
  100,274 AXButton forward
  109,116 AXButton this button also has an action to zoom the window
  148,291 AXRadioButton This Mac | 1 | Search your entire computer
  148,367 AXRadioButton “runner” | 0 | Search in “runner”
  148,880 AXButton Save
  148,930 AXCheckBox hide search criteria | 1
  150,97 Recents
  150,238 Search:
  180,235 AXPopUpButton File Size
  180,390 AXPopUpButton equals
  180,626 AXPopUpButton KB
  180,897 AXButton remove
  180,930 AXButton add
  182,97 Shared
  219,67 Favorites
  246,97 Applications
  278,97 Desktop
  310,97 Documents
  342,97 Downloads
  379,67 Locations
  406,97 iCloud Drive
  438,97 runner
  470,97 Macintosh HD
  502,97 AirDrop
  533,570 0 items
  534,97 Trash
  571,67 Tags
  598,97 Red
  630,97 Orange
  662,97 Yellow
  694,97 Green
  726,97 Blue
  758,97 Purple
  choice: equals
  choice: is less than
  choice: is greater than
  choice: is not
popup (?i)greater: ok
  choice: KB
  choice: MB
  choice: GB
popup ^GB: ok
    AXPopUpButton [310,191] File Size
    AXPopUpButton [463,191] is greater than
    AXPopUpButton [656,191] GB
   AXPopUpButton [519,117] as Icons
nothing called AXTextField
### the rule, filled in
window Searching “This Mac”
  91,314 Searching “This Mac”
  91,605 AXButton Share | Share the selected items
  91,641 AXButton Edit Tags | Edit Tags
  98,496 AXPopUpButton as Icons
  99,727 AXButton search
  100,238 AXButton back
  100,274 AXButton forward
  109,116 AXButton this button also has an action to zoom the window
  148,291 AXRadioButton This Mac | 1 | Search your entire computer
  148,367 AXRadioButton “runner” | 0 | Search in “runner”
  148,880 AXButton Save
  148,930 AXCheckBox hide search criteria | 1
  150,97 Recents
  150,238 Search:
  180,235 AXPopUpButton File Size
  180,390 AXPopUpButton is greater than
  180,626 AXPopUpButton GB
  180,897 AXButton remove
  180,930 AXButton add
  182,97 Shared
  219,67 Favorites
  246,97 Applications
  278,97 Desktop
  310,97 Documents
  342,97 Downloads
  379,67 Locations
  406,97 iCloud Drive
  438,97 runner
  470,97 Macintosh HD
  502,97 AirDrop
  533,570 0 items
  534,97 Trash
  571,67 Tags
  598,97 Red
  630,97 Orange
  662,97 Yellow
  694,97 Green
  726,97 Blue
  758,97 Purple
  790,97 Gray
  822,97 All Tags…
window 

## documents


61:        AXStaticText [457,532] Applications
62:        AXButton [842,532] Show Detail
65:        AXStaticText [450,577] Developer
66:        AXButton [842,577] Show Detail
69:        AXStaticText [454,622] Documents
70:        AXButton [842,622] Show Detail
76:        AXStaticText [441,721] macOS
77:        AXButton [842,721] Show Detail
Documents row at y=622
window Storage
  56,459 Storage
  117,155 AXButton Search
  132,404 Macintosh HD | Macintosh HD
  132,683 167.1 GB of 203.49 GB used
  138,282 Documents – 19.87 GB
  156,282 Sort through documents and permanently erase files you no longer need.
  158,158 AXButton Sign in, Apple Account
  160,772 Available | 36.39 GB
  210,242 AXRadioButton Large Files | 1
  210,363 AXRadioButton Downloads | 0
  210,484 AXRadioButton Unsupported Apps | 0
  210,654 AXRadioButton File Browser | 0
  217,158 AXButton Software Update Available | 1
  238,404 AXHeading Recommendations
  244,232 AXButton Name
  244,459 AXButton Kind
  244,575 AXButton Last Accessed
  244,691 AXButton Size
  271,728 AXButton Store in iCloud…
  274,444 Store in iCloud
  275,265 backup.zip
  275,461 ZIP archive
  275,577 12/24/26, 8:54 PM
  275,693 1.26 GB
  292,444 Store all files, photos, and messages in iCloud and save space by keeping only recent files and optimized photos on this Mac when storage space is needed.
  299,265 interview.mov
  299,461 QuickTime movie
  299,577 12/24/26, 8:54 PM
  299,693 1.16 GB
  323,265 short.mov
  323,461 QuickTime movie
  323,577 12/24/26, 8:55 PM
  323,693 325 MB
  347,265 extractor.real
  347,461 Document
  347,577 1/1/80, 12:00 AM
  347,693 173.9 MB
  368,763 AXButton Optimize…
  371,265 lib_InternalSwiftScan.dylib
  371,461 Unix Executable File
  371,577 9/3/26, 5:07 PM
  371,693 172.6 MB
  371,444 Optimize Storage
  389,444 Save space by automatically removing movies and TV shows that you’ve already watched from this Mac.
  395,265 lib_InternalSwiftScan.dylib
  395,461 Unix Executable File
  395,577 9/3/26, 5:07 PM
  395,693 172.6 MB
  419,265 modules
  419,461 Document
  419,577 11/17/26, 2:06 PM
  419,693 144.6 MB
  439,769 AXButton Turn On…
  442,444 Empty Trash automatically
  443,159 AXButton General
  443,265 modules
  443,461 Document
  443,577 11/17/26, 2:56 PM
  443,693 141.8 MB
  460,444 Save space by automatically erasing items that have been in the Trash for more than 30 days.
  467,265 modules
  467,461 Document
  467,577 11/17/26, 1:51 PM
  467,693 141 MB
  475,159 AXButton Accessibility
  491,265 modules
  491,461 Document
  491,577 11/18/26, 1:03 AM
  491,693 129 MB
pressed Large Files | 1: ok
### tab Large Files
  56,459 Storage
  132,404 Macintosh HD | Macintosh HD
  132,683 167.1 GB of 203.49 GB used
  160,772 Available | 36.39 GB
  210,484 AXRadioButton Unsupported Apps | 0
  210,654 AXRadioButton File Browser | 0
  238,404 AXHeading Recommendations
  244,459 AXButton Kind
  244,575 AXButton Last Accessed
  244,691 AXButton Size
  271,728 AXButton Store in iCloud…
  274,444 Store in iCloud
  275,461 ZIP archive
  275,577 12/24/26, 8:54 PM
  275,693 1.26 GB
  292,444 Store all files, photos, and messages in iCloud and save space by keeping only recent files and optimized photos on this Mac when storage space is needed.
  299,461 QuickTime movie
  299,577 12/24/26, 8:54 PM
  299,693 1.16 GB
  323,461 QuickTime movie
  323,577 12/24/26, 8:55 PM
  323,693 325 MB
  347,461 Document
  347,577 1/1/80, 12:00 AM
  347,693 173.9 MB
  368,763 AXButton Optimize…
  371,461 Unix Executable File
  371,577 9/3/26, 5:07 PM
  371,693 172.6 MB
  371,444 Optimize Storage
  389,444 Save space by automatically removing movies and TV shows that you’ve already watched from this Mac.
  395,461 Unix Executable File
  395,577 9/3/26, 5:07 PM
  395,693 172.6 MB
  419,461 Document
  419,577 11/17/26, 2:06 PM
  419,693 144.6 MB
  439,769 AXButton Turn On…
  442,444 Empty Trash automatically
  443,461 Document
  443,577 11/17/26, 2:56 PM
  443,693 141.8 MB
  460,444 Save space by automatically erasing items that have been in the Trash for more than 30 days.
  467,461 Document
  467,577 11/17/26, 1:51 PM
  467,693 141 MB
  491,461 Document
  491,577 11/18/26, 1:03 AM
  491,693 129 MB
  515,461 Unix Executable File
pressed Downloads | 0: ok
### tab Downloads
  56,459 Storage
  132,404 Macintosh HD | Macintosh HD
  132,683 167.1 GB of 203.49 GB used
  160,772 Available | 36.38 GB
  210,484 AXRadioButton Unsupported Apps | 0
  210,654 AXRadioButton File Browser | 0
  238,404 AXHeading Recommendations
  244,476 AXButton Kind
  244,592 AXButton Last Accessed
  244,708 AXButton Size
  271,728 AXButton Store in iCloud…
  274,444 Store in iCloud
  275,478 ZIP archive
  275,594 12/24/26, 8:54 PM
  275,710 1.26 GB
  292,444 Store all files, photos, and messages in iCloud and save space by keeping only recent files and optimized photos on this Mac when storage space is needed.
  368,763 AXButton Optimize…
  371,444 Optimize Storage
  389,444 Save space by automatically removing movies and TV shows that you’ve already watched from this Mac.
  439,769 AXButton Turn On…
  442,444 Empty Trash automatically
  460,444 Save space by automatically erasing items that have been in the Trash for more than 30 days.
  520,403 Applications
  524,834 AXButton Show Detail
  524,765 19.88 GB
  524,765 19.88 GB
  529,708 AXButton Delete…
  565,403 Developer
  569,834 AXButton Show Detail
  569,765 24.49 GB
  569,765 24.49 GB
  594,728 AXButton Done
  610,403 Documents
  614,834 AXButton Show Detail
  614,765 19.87 GB
  614,765 19.87 GB
  664,403 Other Users & Shared
  668,802 1.79 GB
  668,802 1.79 GB
  709,403 macOS
  713,834 AXButton Show Detail
  713,765 25.88 GB
  713,765 25.88 GB
  754,403 System Data
  758,802 75.11 GB
  758,802 75.2 GB
  798,838 AXButton Help
pressed Unsupported Apps | 0: ok
### tab Unsupported Apps
  56,459 Storage
  132,404 Macintosh HD | Macintosh HD
  132,674 167.75 GB of 203.49 GB used
  160,773 Available | 35.74 GB
  210,484 AXRadioButton Unsupported Apps | 1
  210,654 AXRadioButton File Browser | 0
  238,404 AXHeading Recommendations
  244,476 AXButton Kind
  244,592 AXButton Last Accessed
  244,708 AXButton Size
  271,728 AXButton Store in iCloud…
  274,444 Store in iCloud
  292,444 Store all files, photos, and messages in iCloud and save space by keeping only recent files and optimized photos on this Mac when storage space is needed.
  368,763 AXButton Optimize…
  371,444 Optimize Storage
  389,444 Save space by automatically removing movies and TV shows that you’ve already watched from this Mac.
  439,769 AXButton Turn On…
  442,444 Empty Trash automatically
  460,444 Save space by automatically erasing items that have been in the Trash for more than 30 days.
  520,403 Applications
  524,834 AXButton Show Detail
  524,765 19.88 GB
  524,765 19.88 GB
  529,708 AXButton Delete…
  565,403 Developer
  569,834 AXButton Show Detail
  569,765 24.49 GB
  569,765 24.49 GB
  594,728 AXButton Done
  610,403 Documents
  614,834 AXButton Show Detail
  614,765 19.87 GB
  614,765 19.87 GB
  664,403 Other Users & Shared
  668,802 1.79 GB
  668,802 1.79 GB
  709,403 macOS
  713,834 AXButton Show Detail
  713,765 25.88 GB
  713,765 25.88 GB
  754,403 System Data
  758,794 75.11 GB
  758,794 75.84 GB
  798,838 AXButton Help
nothing called ^Containers
### tab Containers
  56,459 Storage
  132,404 Macintosh HD | Macintosh HD
  132,674 167.75 GB of 203.49 GB used
  160,773 Available | 35.74 GB
  210,484 AXRadioButton Unsupported Apps | 1
  210,654 AXRadioButton File Browser | 0
  238,404 AXHeading Recommendations
  244,476 AXButton Kind
  244,592 AXButton Last Accessed
  244,708 AXButton Size
  271,728 AXButton Store in iCloud…
  274,444 Store in iCloud
  292,444 Store all files, photos, and messages in iCloud and save space by keeping only recent files and optimized photos on this Mac when storage space is needed.
  368,763 AXButton Optimize…
  371,444 Optimize Storage
  389,444 Save space by automatically removing movies and TV shows that you’ve already watched from this Mac.
  439,769 AXButton Turn On…
  442,444 Empty Trash automatically
  460,444 Save space by automatically erasing items that have been in the Trash for more than 30 days.
  520,403 Applications
  524,834 AXButton Show Detail
  524,765 19.88 GB
  524,765 19.88 GB
  529,708 AXButton Delete…
  565,403 Developer
  569,834 AXButton Show Detail
  569,765 24.49 GB
  569,765 24.49 GB
  594,728 AXButton Done
  610,403 Documents
  614,834 AXButton Show Detail
  614,765 19.87 GB
  614,765 19.87 GB
  664,403 Other Users & Shared
  668,802 1.79 GB
  668,802 1.79 GB
  709,403 macOS
  713,834 AXButton Show Detail
  713,765 25.88 GB
  713,765 25.88 GB
  754,403 System Data
  758,794 75.11 GB
  758,794 75.84 GB
  798,838 AXButton Help
pressed File Browser | 0: ok
### tab File Browser
  56,459 Storage
  132,404 Macintosh HD | Macintosh HD
  132,674 167.75 GB of 203.49 GB used
  160,773 Available | 35.74 GB
  210,484 AXRadioButton Unsupported Apps | 0
  210,654 AXRadioButton File Browser | 1
  238,404 AXHeading Recommendations
  251,410 2.66 GB
  271,728 AXButton Store in iCloud…
  273,412 1.26 GB
  274,444 Store in iCloud
  292,444 Store all files, photos, and messages in iCloud and save space by keeping only recent files and optimized photos on this Mac when storage space is needed.
  295,404 461.1 MB
  317,402 314.6 MB
  339,400 289.6 MB
  361,417 5.7 MB
  368,763 AXButton Optimize…
  371,444 Optimize Storage
  383,416 5.5 MB
  389,444 Save space by automatically removing movies and TV shows that you’ve already watched from this Mac.
  405,418 459 KB
  427,424 111 KB
  439,769 AXButton Turn On…
  442,444 Empty Trash automatically
  449,426 29 KB
  460,444 Save space by automatically erasing items that have been in the Trash for more than 30 days.
  471,428 16 KB
  493,428 16 KB
  515,434 4 KB
  520,403 Applications
  524,834 AXButton Show Detail
  524,765 19.88 GB
  524,765 19.88 GB
  537,394 Zero bytes
  559,394 Zero bytes
  565,403 Developer
  569,834 AXButton Show Detail
  569,765 24.49 GB
  569,765 24.49 GB
  581,394 Zero bytes
  594,728 AXButton Done
  603,450 --
  610,403 Documents
  614,834 AXButton Show Detail
  614,765 19.87 GB
  614,765 19.87 GB
  664,403 Other Users & Shared
  668,802 1.79 GB
  668,802 1.79 GB
  709,403 macOS
