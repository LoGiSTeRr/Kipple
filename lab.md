# Lab results, three cleaners with a window, macOS 26.7.3 (25G342), arm64, 2026-12-24

## prepare

accessibility: true
System Integrity Protection status: disabled.
🍺  puremac was successfully installed!
-rw-r--r--  1 runner  wheel  32297084 Dec 24 00:46 /tmp/b.dmg
yes: stdout: Broken pipe
Applications
BuhoCleaner.app
-rw-r--r--  1 runner  wheel  181259735 Dec 24 00:46 /tmp/n.dmg
yes: stdout: Broken pipe
Applications
MacCleaner 4 Pro
cp: /tmp/mn/*.app: No such file or directory
BuhoCleaner.app
PureMac.app

## pure

PureMac 3.4.0, com.puremac.app
full disk access given to com.puremac.app
Before:
  60.0 MB | ~/Library/Caches/com.example.player
  70.0 MB | ~/Library/Caches/ms-playwright
  40.0 MB | ~/Library/Caches/pypoetry/virtualenvs
  30.0 MB | ~/Library/Caches/JetBrains/IntelliJIdea2026.2/LocalHistory
  50.0 MB | ~/Library/Caches/JetBrains/IntelliJIdea2026.2/caches
  27.2 MB | ~/Library/Caches/pip
  35.0 MB | ~/.npm/_cacache
  45.0 MB | ~/.cache/uv
  80.0 MB | ~/.cache/huggingface
  80.0 MB | ~/.ollama/models
  90.0 MB | ~/Library/Developer/Xcode/DerivedData
  30.0 MB | ~/Library/Developer/Xcode/Archives
  60.0 MB | ~/Library/Developer/Xcode/iOS DeviceSupport
  20.0 MB | ~/Library/Application Support/Old Sketchbook
  10.0 MB | ~/Library/Application Support/com.example.oldnotes
  15.0 MB | ~/Library/Containers/com.example.oldpaint
  40.0 MB | ~/Library/Application Support/MobileSync
  5.0 MB | ~/Library/Logs/com.example.player
  50.0 MB | ~/Downloads/SomeApp-1.2.dmg
  1.0 MB | ~/Downloads/contract.pdf
  12.0 MB | ~/.Trash/deleted-last-week.key
  20.0 MB | ~/Projects/shop/node_modules
  in the Trash: deleted-last-week.key,
  free: 101.83 GB

-- pure step 1
AXWindow [512,377] PureMac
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
     AXHeading [302,118] Overview
     AXStaticText [387,162] Macintosh HD
     AXButton [991,162] Refresh disk information | Refresh disk information
     AXStaticText [365,187] Startup disk
     AXStaticText [901,187] 101.82 GB available of 343.07 GB
     AXStaticText [378,222] Used, 240.04 GB
     AXStaticText [493,222] Purgeable, 1.21 GB | Purgeable space is managed by macOS and is not included in cleanup.
     AXStaticText [296,277] Smart Scan
     AXStaticText [453,298] Check caches, logs, and other removable files without changing them.
     AXButton [947,287] Scan this Mac
     AXDisclosureTriangle [613,336] Scan scope, 13 areas | 0
      AXStaticText [302,336] Scan scope
      AXStaticText [973,336] 13 areas
     AXHeading [272,393] Tools
     AXButton [626,424] Space Explorer, Browse folders by size
     AXButton [626,462] Installed Apps, Remove apps and related files
  AXButton [108,57] Hide Sidebar
  AXButton [996,57] Find a Tool
 AXButton [66,57] this button also has an action to zoom the window
 AXStaticText [607,57] PureMac
>> pressed Scan this Mac: ok

-- pure step 2
AXWindow [512,377] PureMac
     AXOutline [114,378] Sidebar
         AXButton [120,93] Care | Expanded
        AXButton [118,116] Overview | Scanning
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
     AXHeading [350,118] Scanning your Mac
     AXStaticText [387,162] Macintosh HD
     AXButton [991,162] Refresh disk information | Refresh disk information
     AXStaticText [365,187] Startup disk
     AXStaticText [901,187] 101.82 GB available of 343.07 GB
     AXStaticText [378,222] Used, 240.04 GB
     AXStaticText [493,222] Purgeable, 1.21 GB | Purgeable space is managed by macOS and is not included in cleanup.
     AXStaticText [293,277] Xcode Junk
     AXStaticText [898,277] 46%
     AXButton [959,278] Stop scan | Stopping keeps the results found so far.
     AXProgressIndicator [626,309] Scanning your Mac | 0.4615384615384616
     AXImage [262,336] Current scan path | /Users/runner/.Trash/deleted-last-week.key
     AXStaticText [405,336] Current scan path | /Users/runner/.Trash/deleted-last-week.key
     AXStaticText [295,367] Found so far
     AXStaticText [626,394] System Junk, 673.8 MB
     AXStaticText [626,421] User Cache, 596 MB
     AXStaticText [626,448] Trash Bins, 12 MB
  AXButton [108,57] Hide Sidebar
  AXButton [996,57] Find a Tool
 AXButton [66,57] this button also has an action to zoom the window
 AXStaticText [607,57] PureMac

-- pure step 3
AXWindow [512,377] PureMac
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
     AXHeading [316,96] Scan results
     AXStaticText [895,100] Last scan, Dec 24, 2026 at 12:46 AM | 12/24/2026, 12:46 AM
     AXHeading [318,135] Category estimates | Each bar compares its category with the largest estimate. Categories can overlap.
     AXPopUpButton [916,136] By category | All categories | Each bar compares its category with the largest estimate. Categories can overlap.
     AXButton [619,161] Xcode Junk, 90.12 GB | Each bar compares its category with the largest estimate. Categories can overlap.
     AXButton [619,187] System Junk, 673.8 MB | Each bar compares its category with the largest estimate. Categories can overlap.
     AXButton [619,213] User Cache, 596 MB | Each bar compares its category with the largest estimate. Categories can overlap.
     AXCheckBox [932,258] Selected only | 0
     AXRadioGroup [350,293] Review by
      AXRadioButton [302,293] Largest items | 1
      AXRadioButton [399,293] By category | 0
     AXStaticText [933,293] Matching items: 123
     AXStaticText [311,324] Name
     AXStaticText [804,324] Category
     AXStaticText [968,324] Size
     AXCheckBox [266,351] iOS 26.5 (23F77) | 0
     AXDisclosureTriangle [616,353] iOS 26.5 (23F77), Xcode Junk, 10.6 GB | 0 | iOS 26.5 (23F77)
      AXStaticText [343,353] iOS 26.5 (23F77) | iOS 26.5 (23F77)
      AXStaticText [812,353] Xcode Junk
      AXStaticText [950,353] 10.6 GB
     AXCheckBox [266,386] iOS 26.4.1 (23E254a) | 0
     AXDisclosureTriangle [616,388] iOS 26.4.1 (23E254a), Xcode Junk, 10.58 GB | 0 | iOS 26.4.1 (23E254a)
      AXStaticText [356,388] iOS 26.4.1 (23E254a) | iOS 26.4.1 (23E254a)
      AXStaticText [812,388] Xcode Junk
      AXStaticText [946,388] 10.58 GB
     AXCheckBox [266,421] iOS 26.2 (23C54) | 0
     AXDisclosureTriangle [616,423] iOS 26.2 (23C54), Xcode Junk, 10.41 GB | 0 | iOS 26.2 (23C54)
      AXStaticText [345,423] iOS 26.2 (23C54) | iOS 26.2 (23C54)
      AXStaticText [812,423] Xcode Junk
      AXStaticText [946,423] 10.41 GB
     AXCheckBox [266,456] visionOS 26.5 (23O470) | 0
     AXDisclosureTriangle [616,458] visionOS 26.5 (23O470), Xcode Junk, 9.34 GB | 0 | visionOS 26.5 (23O470)
      AXStaticText [365,458] visionOS 26.5 (23O470) | visionOS 26.5 (23O470)
      AXStaticText [812,458] Xcode Junk
      AXStaticText [950,458] 9.34 GB
     AXCheckBox [266,491] visionOS 26.4.1 (23O249a) | 0
     AXDisclosureTriangle [616,493] visionOS 26.4.1 (23O249a), Xcode Junk, 9.34 GB | 0 | visionOS 26.4.1 (23O249a)
      AXStaticText [373,493] visionOS 26.4.1 (23O249a) | visionOS 26.4.1 (23O249a)
      AXStaticText [812,493] Xcode Junk
      AXStaticText [950,493] 9.34 GB
     AXCheckBox [266,526] visionOS 26.2 (23N301) | 0
     AXDisclosureTriangle [616,528] visionOS 26.2 (23N301), Xcode Junk, 9.15 GB | 0 | visionOS 26.2 (23N301)
      AXStaticText [364,528] visionOS 26.2 (23N301) | visionOS 26.2 (23N301)
      AXStaticText [812,528] Xcode Junk
      AXStaticText [950,528] 9.15 GB
     AXCheckBox [266,561] watchOS 26.5 (23T570) | 0
     AXDisclosureTriangle [616,563] watchOS 26.5 (23T570), Xcode Junk, 5.24 GB | 0 | watchOS 26.5 (23T570)
      AXStaticText [364,563] watchOS 26.5 (23T570) | watchOS 26.5 (23T570)
      AXStaticText [812,563] Xcode Junk
      AXStaticText [950,563] 5.24 GB
     AXCheckBox [266,596] watchOS 26.4 (23T240b) | 0
     AXDisclosureTriangle [616,598] watchOS 26.4 (23T240b), Xcode Junk, 5.24 GB | 0 | watchOS 26.4 (23T240b)
      AXStaticText [369,598] watchOS 26.4 (23T240b) | watchOS 26.4 (23T240b)
      AXStaticText [812,598] Xcode Junk
      AXStaticText [950,598] 5.24 GB
     AXCheckBox [266,631] watchOS 26.2 (23S303) | 0
     AXDisclosureTriangle [616,633] watchOS 26.2 (23S303), Xcode Junk, 5.13 GB | 0 | watchOS 26.2 (23S303)
      AXStaticText [365,633] watchOS 26.2 (23S303) | watchOS 26.2 (23S303)
      AXStaticText [812,633] Xcode Junk
      AXStaticText [950,633] 5.13 GB
     AXCheckBox [266,666] tvOS 26.5 (23L470) | 0
     AXDisclosureTriangle [616,668] tvOS 26.5 (23L470), Xcode Junk, 5.02 GB | 0 | tvOS 26.5 (23L470)
      AXStaticText [352,668] tvOS 26.5 (23L470) | tvOS 26.5 (23L470)
      AXStaticText [812,668] Xcode Junk
      AXStaticText [950,668] 5.02 GB
     AXCheckBox [266,701] tvOS 26.4 (23L243a) | 0
     AXDisclosureTriangle [616,703] tvOS 26.4 (23L243a), Xcode Junk, 5.02 GB | 0 | tvOS 26.4 (23L243a)
      AXStaticText [356,703] tvOS 26.4 (23L243a) | tvOS 26.4 (23L243a)
      AXStaticText [812,703] Xcode Junk
      AXStaticText [950,703] 5.02 GB
     AXCheckBox [266,736] tvOS 26.2 (23K51) | 0
     AXDisclosureTriangle [616,738] tvOS 26.2 (23K51), Xcode Junk, 4.87 GB | 0 | tvOS 26.2 (23K51)
      AXStaticText [347,738] tvOS 26.2 (23K51) | tvOS 26.2 (23K51)
      AXStaticText [812,738] Xcode Junk
      AXStaticText [950,738] 4.87 GB
     AXCheckBox [266,771] mn | 1
     AXDisclosureTriangle [616,773] mn, System Junk, 347.8 MB | 0 | mn
      AXStaticText [301,773] mn | mn
      AXStaticText [816,773] System Junk
      AXStaticText [945,773] 347.8 MB
     AXCheckBox [266,806] bazel | 1
     AXDisclosureTriangle [616,808] bazel, User Cache, 186 MB | 0 | bazel
      AXStaticText [308,808] bazel | bazel
      AXStaticText [812,808] User Cache
      AXStaticText [951,808] 186 MB
     AXCheckBox [266,841] n.dmg | 1
     AXDisclosureTriangle [616,843] n.dmg, System Junk, 181.3 MB | 0 | n.dmg
      AXStaticText [311,843] n.dmg | n.dmg
      AXStaticText [816,843] System Junk
>> pressed Scan results: ok

-- pure step 4
AXWindow [512,377] PureMac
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
     AXHeading [316,96] Scan results
     AXStaticText [895,100] Last scan, Dec 24, 2026 at 12:46 AM | 12/24/2026, 12:46 AM
     AXHeading [318,135] Category estimates | Each bar compares its category with the largest estimate. Categories can overlap.
     AXPopUpButton [916,136] By category | All categories | Each bar compares its category with the largest estimate. Categories can overlap.
     AXButton [619,161] Xcode Junk, 90.12 GB | Each bar compares its category with the largest estimate. Categories can overlap.
     AXButton [619,187] System Junk, 673.8 MB | Each bar compares its category with the largest estimate. Categories can overlap.
     AXButton [619,213] User Cache, 596 MB | Each bar compares its category with the largest estimate. Categories can overlap.
     AXCheckBox [932,258] Selected only | 0
     AXRadioGroup [350,293] Review by
      AXRadioButton [302,293] Largest items | 1
      AXRadioButton [399,293] By category | 0
     AXStaticText [933,293] Matching items: 123
     AXStaticText [311,324] Name
     AXStaticText [804,324] Category
     AXStaticText [968,324] Size
     AXCheckBox [266,351] iOS 26.5 (23F77) | 0
     AXDisclosureTriangle [616,353] iOS 26.5 (23F77), Xcode Junk, 10.6 GB | 0 | iOS 26.5 (23F77)
      AXStaticText [343,353] iOS 26.5 (23F77) | iOS 26.5 (23F77)
      AXStaticText [812,353] Xcode Junk
      AXStaticText [950,353] 10.6 GB
     AXCheckBox [266,386] iOS 26.4.1 (23E254a) | 0
     AXDisclosureTriangle [616,388] iOS 26.4.1 (23E254a), Xcode Junk, 10.58 GB | 0 | iOS 26.4.1 (23E254a)
      AXStaticText [356,388] iOS 26.4.1 (23E254a) | iOS 26.4.1 (23E254a)
      AXStaticText [812,388] Xcode Junk
      AXStaticText [946,388] 10.58 GB
     AXCheckBox [266,421] iOS 26.2 (23C54) | 0
     AXDisclosureTriangle [616,423] iOS 26.2 (23C54), Xcode Junk, 10.41 GB | 0 | iOS 26.2 (23C54)
      AXStaticText [345,423] iOS 26.2 (23C54) | iOS 26.2 (23C54)
      AXStaticText [812,423] Xcode Junk
      AXStaticText [946,423] 10.41 GB
     AXCheckBox [266,456] visionOS 26.5 (23O470) | 0
     AXDisclosureTriangle [616,458] visionOS 26.5 (23O470), Xcode Junk, 9.34 GB | 0 | visionOS 26.5 (23O470)
      AXStaticText [365,458] visionOS 26.5 (23O470) | visionOS 26.5 (23O470)
      AXStaticText [812,458] Xcode Junk
      AXStaticText [950,458] 9.34 GB
     AXCheckBox [266,491] visionOS 26.4.1 (23O249a) | 0
     AXDisclosureTriangle [616,493] visionOS 26.4.1 (23O249a), Xcode Junk, 9.34 GB | 0 | visionOS 26.4.1 (23O249a)
      AXStaticText [373,493] visionOS 26.4.1 (23O249a) | visionOS 26.4.1 (23O249a)
      AXStaticText [812,493] Xcode Junk
      AXStaticText [950,493] 9.34 GB
     AXCheckBox [266,526] visionOS 26.2 (23N301) | 0
     AXDisclosureTriangle [616,528] visionOS 26.2 (23N301), Xcode Junk, 9.15 GB | 0 | visionOS 26.2 (23N301)
      AXStaticText [364,528] visionOS 26.2 (23N301) | visionOS 26.2 (23N301)
      AXStaticText [812,528] Xcode Junk
      AXStaticText [950,528] 9.15 GB
     AXCheckBox [266,561] watchOS 26.5 (23T570) | 0
     AXDisclosureTriangle [616,563] watchOS 26.5 (23T570), Xcode Junk, 5.24 GB | 0 | watchOS 26.5 (23T570)
      AXStaticText [364,563] watchOS 26.5 (23T570) | watchOS 26.5 (23T570)
      AXStaticText [812,563] Xcode Junk
      AXStaticText [950,563] 5.24 GB
     AXCheckBox [266,596] watchOS 26.4 (23T240b) | 0
     AXDisclosureTriangle [616,598] watchOS 26.4 (23T240b), Xcode Junk, 5.24 GB | 0 | watchOS 26.4 (23T240b)
      AXStaticText [369,598] watchOS 26.4 (23T240b) | watchOS 26.4 (23T240b)
      AXStaticText [812,598] Xcode Junk
      AXStaticText [950,598] 5.24 GB
     AXCheckBox [266,631] watchOS 26.2 (23S303) | 0
     AXDisclosureTriangle [616,633] watchOS 26.2 (23S303), Xcode Junk, 5.13 GB | 0 | watchOS 26.2 (23S303)
      AXStaticText [365,633] watchOS 26.2 (23S303) | watchOS 26.2 (23S303)
      AXStaticText [812,633] Xcode Junk
      AXStaticText [950,633] 5.13 GB
     AXCheckBox [266,666] tvOS 26.5 (23L470) | 0
     AXDisclosureTriangle [616,668] tvOS 26.5 (23L470), Xcode Junk, 5.02 GB | 0 | tvOS 26.5 (23L470)
      AXStaticText [352,668] tvOS 26.5 (23L470) | tvOS 26.5 (23L470)
      AXStaticText [812,668] Xcode Junk
      AXStaticText [950,668] 5.02 GB
     AXCheckBox [266,701] tvOS 26.4 (23L243a) | 0
     AXDisclosureTriangle [616,703] tvOS 26.4 (23L243a), Xcode Junk, 5.02 GB | 0 | tvOS 26.4 (23L243a)
      AXStaticText [356,703] tvOS 26.4 (23L243a) | tvOS 26.4 (23L243a)
      AXStaticText [812,703] Xcode Junk
      AXStaticText [950,703] 5.02 GB
     AXCheckBox [266,736] tvOS 26.2 (23K51) | 0
     AXDisclosureTriangle [616,738] tvOS 26.2 (23K51), Xcode Junk, 4.87 GB | 0 | tvOS 26.2 (23K51)
      AXStaticText [347,738] tvOS 26.2 (23K51) | tvOS 26.2 (23K51)
      AXStaticText [812,738] Xcode Junk
      AXStaticText [950,738] 4.87 GB
     AXCheckBox [266,771] mn | 1
     AXDisclosureTriangle [616,773] mn, System Junk, 347.8 MB | 0 | mn
      AXStaticText [301,773] mn | mn
      AXStaticText [816,773] System Junk
      AXStaticText [945,773] 347.8 MB
     AXCheckBox [266,806] bazel | 1
     AXDisclosureTriangle [616,808] bazel, User Cache, 186 MB | 0 | bazel
      AXStaticText [308,808] bazel | bazel
      AXStaticText [812,808] User Cache
      AXStaticText [951,808] 186 MB
     AXCheckBox [266,841] n.dmg | 1
     AXDisclosureTriangle [616,843] n.dmg, System Junk, 181.3 MB | 0 | n.dmg
      AXStaticText [311,843] n.dmg | n.dmg
      AXStaticText [816,843] System Junk
>> pressed Scan results: ok

-- pure step 5
AXWindow [512,377] PureMac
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
     AXHeading [316,96] Scan results
     AXStaticText [895,100] Last scan, Dec 24, 2026 at 12:46 AM | 12/24/2026, 12:46 AM
     AXHeading [318,135] Category estimates | Each bar compares its category with the largest estimate. Categories can overlap.
     AXPopUpButton [916,136] By category | All categories | Each bar compares its category with the largest estimate. Categories can overlap.
     AXButton [619,161] Xcode Junk, 90.12 GB | Each bar compares its category with the largest estimate. Categories can overlap.
     AXButton [619,187] System Junk, 673.8 MB | Each bar compares its category with the largest estimate. Categories can overlap.
     AXButton [619,213] User Cache, 596 MB | Each bar compares its category with the largest estimate. Categories can overlap.
     AXCheckBox [932,258] Selected only | 0
     AXRadioGroup [350,293] Review by
      AXRadioButton [302,293] Largest items | 1
      AXRadioButton [399,293] By category | 0
     AXStaticText [933,293] Matching items: 123
     AXStaticText [311,324] Name
     AXStaticText [804,324] Category
     AXStaticText [968,324] Size
     AXCheckBox [266,351] iOS 26.5 (23F77) | 0
     AXDisclosureTriangle [616,353] iOS 26.5 (23F77), Xcode Junk, 10.6 GB | 0 | iOS 26.5 (23F77)
      AXStaticText [343,353] iOS 26.5 (23F77) | iOS 26.5 (23F77)
      AXStaticText [812,353] Xcode Junk
      AXStaticText [950,353] 10.6 GB
     AXCheckBox [266,386] iOS 26.4.1 (23E254a) | 0
     AXDisclosureTriangle [616,388] iOS 26.4.1 (23E254a), Xcode Junk, 10.58 GB | 0 | iOS 26.4.1 (23E254a)
      AXStaticText [356,388] iOS 26.4.1 (23E254a) | iOS 26.4.1 (23E254a)
      AXStaticText [812,388] Xcode Junk
      AXStaticText [946,388] 10.58 GB
     AXCheckBox [266,421] iOS 26.2 (23C54) | 0
     AXDisclosureTriangle [616,423] iOS 26.2 (23C54), Xcode Junk, 10.41 GB | 0 | iOS 26.2 (23C54)
      AXStaticText [345,423] iOS 26.2 (23C54) | iOS 26.2 (23C54)
      AXStaticText [812,423] Xcode Junk
      AXStaticText [946,423] 10.41 GB
     AXCheckBox [266,456] visionOS 26.5 (23O470) | 0
     AXDisclosureTriangle [616,458] visionOS 26.5 (23O470), Xcode Junk, 9.34 GB | 0 | visionOS 26.5 (23O470)
      AXStaticText [365,458] visionOS 26.5 (23O470) | visionOS 26.5 (23O470)
      AXStaticText [812,458] Xcode Junk
      AXStaticText [950,458] 9.34 GB
     AXCheckBox [266,491] visionOS 26.4.1 (23O249a) | 0
     AXDisclosureTriangle [616,493] visionOS 26.4.1 (23O249a), Xcode Junk, 9.34 GB | 0 | visionOS 26.4.1 (23O249a)
      AXStaticText [373,493] visionOS 26.4.1 (23O249a) | visionOS 26.4.1 (23O249a)
      AXStaticText [812,493] Xcode Junk
      AXStaticText [950,493] 9.34 GB
     AXCheckBox [266,526] visionOS 26.2 (23N301) | 0
     AXDisclosureTriangle [616,528] visionOS 26.2 (23N301), Xcode Junk, 9.15 GB | 0 | visionOS 26.2 (23N301)
      AXStaticText [364,528] visionOS 26.2 (23N301) | visionOS 26.2 (23N301)
      AXStaticText [812,528] Xcode Junk
      AXStaticText [950,528] 9.15 GB
     AXCheckBox [266,561] watchOS 26.5 (23T570) | 0
     AXDisclosureTriangle [616,563] watchOS 26.5 (23T570), Xcode Junk, 5.24 GB | 0 | watchOS 26.5 (23T570)
      AXStaticText [364,563] watchOS 26.5 (23T570) | watchOS 26.5 (23T570)
      AXStaticText [812,563] Xcode Junk
      AXStaticText [950,563] 5.24 GB
     AXCheckBox [266,596] watchOS 26.4 (23T240b) | 0
     AXDisclosureTriangle [616,598] watchOS 26.4 (23T240b), Xcode Junk, 5.24 GB | 0 | watchOS 26.4 (23T240b)
      AXStaticText [369,598] watchOS 26.4 (23T240b) | watchOS 26.4 (23T240b)
      AXStaticText [812,598] Xcode Junk
      AXStaticText [950,598] 5.24 GB
     AXCheckBox [266,631] watchOS 26.2 (23S303) | 0
     AXDisclosureTriangle [616,633] watchOS 26.2 (23S303), Xcode Junk, 5.13 GB | 0 | watchOS 26.2 (23S303)
      AXStaticText [365,633] watchOS 26.2 (23S303) | watchOS 26.2 (23S303)
      AXStaticText [812,633] Xcode Junk
      AXStaticText [950,633] 5.13 GB
     AXCheckBox [266,666] tvOS 26.5 (23L470) | 0
     AXDisclosureTriangle [616,668] tvOS 26.5 (23L470), Xcode Junk, 5.02 GB | 0 | tvOS 26.5 (23L470)
      AXStaticText [352,668] tvOS 26.5 (23L470) | tvOS 26.5 (23L470)
      AXStaticText [812,668] Xcode Junk
      AXStaticText [950,668] 5.02 GB
     AXCheckBox [266,701] tvOS 26.4 (23L243a) | 0
     AXDisclosureTriangle [616,703] tvOS 26.4 (23L243a), Xcode Junk, 5.02 GB | 0 | tvOS 26.4 (23L243a)
      AXStaticText [356,703] tvOS 26.4 (23L243a) | tvOS 26.4 (23L243a)
      AXStaticText [812,703] Xcode Junk
      AXStaticText [950,703] 5.02 GB
     AXCheckBox [266,736] tvOS 26.2 (23K51) | 0
     AXDisclosureTriangle [616,738] tvOS 26.2 (23K51), Xcode Junk, 4.87 GB | 0 | tvOS 26.2 (23K51)
      AXStaticText [347,738] tvOS 26.2 (23K51) | tvOS 26.2 (23K51)
      AXStaticText [812,738] Xcode Junk
      AXStaticText [950,738] 4.87 GB
     AXCheckBox [266,771] mn | 1
     AXDisclosureTriangle [616,773] mn, System Junk, 347.8 MB | 0 | mn
      AXStaticText [301,773] mn | mn
      AXStaticText [816,773] System Junk
      AXStaticText [945,773] 347.8 MB
     AXCheckBox [266,806] bazel | 1
     AXDisclosureTriangle [616,808] bazel, User Cache, 186 MB | 0 | bazel
      AXStaticText [308,808] bazel | bazel
      AXStaticText [812,808] User Cache
      AXStaticText [951,808] 186 MB
     AXCheckBox [266,841] n.dmg | 1
     AXDisclosureTriangle [616,843] n.dmg, System Junk, 181.3 MB | 0 | n.dmg
      AXStaticText [311,843] n.dmg | n.dmg
      AXStaticText [816,843] System Junk
>> pressed Scan results: ok
>> the same button three times, stopping

After PureMac:
  60.0 MB | ~/Library/Caches/com.example.player
  70.0 MB | ~/Library/Caches/ms-playwright
  40.0 MB | ~/Library/Caches/pypoetry/virtualenvs
  30.0 MB | ~/Library/Caches/JetBrains/IntelliJIdea2026.2/LocalHistory
  50.0 MB | ~/Library/Caches/JetBrains/IntelliJIdea2026.2/caches
  27.2 MB | ~/Library/Caches/pip
  35.0 MB | ~/.npm/_cacache
  45.0 MB | ~/.cache/uv
  80.0 MB | ~/.cache/huggingface
  80.0 MB | ~/.ollama/models
  90.0 MB | ~/Library/Developer/Xcode/DerivedData
  30.0 MB | ~/Library/Developer/Xcode/Archives
  60.0 MB | ~/Library/Developer/Xcode/iOS DeviceSupport
  20.0 MB | ~/Library/Application Support/Old Sketchbook
  10.0 MB | ~/Library/Application Support/com.example.oldnotes
  15.0 MB | ~/Library/Containers/com.example.oldpaint
  40.0 MB | ~/Library/Application Support/MobileSync
  5.0 MB | ~/Library/Logs/com.example.player
  50.0 MB | ~/Downloads/SomeApp-1.2.dmg
  1.0 MB | ~/Downloads/contract.pdf
  12.0 MB | ~/.Trash/deleted-last-week.key
  20.0 MB | ~/Projects/shop/node_modules
  in the Trash: deleted-last-week.key,
  free: 101.75 GB
menu Settings…: ok
  AXRadioGroup [512,132] Settings
   AXRadioButton [189,132] General | 1
   AXRadioButton [405,132] Cleaning | 0
   AXRadioButton [618,132] Schedule | 0
   AXRadioButton [834,132] Updates | 0
     AXRadioButton [539,229] System | 1
     AXRadioButton [665,229] Light | 0
     AXRadioButton [791,229] Dark | 0
    AXCheckBox [841,268] Animate interface transitions | 1
    AXCheckBox [841,560] 0
    AXRadioButton [312,679] Strict, Exact bundle ID and name matches only. Safest option. | 0
    AXRadioButton [322,713] Enhanced, Includes partial name matching and bundle ID components. | 1
    AXRadioButton [344,747] Deep, Includes company name, entitlements, and team identifier matching. | 0
    AXCheckBox [841,847] 0
    AXCheckBox [841,976] 1
     AXCheckBox [932,258] Selected only | 0
     AXRadioGroup [350,293] Review by
      AXRadioButton [302,293] Largest items | 1
      AXRadioButton [399,293] By category | 0
     AXCheckBox [266,351] iOS 26.5 (23F77) | 0
     AXCheckBox [266,386] iOS 26.4.1 (23E254a) | 0
     AXCheckBox [266,421] iOS 26.2 (23C54) | 0
     AXCheckBox [266,456] visionOS 26.5 (23O470) | 0
     AXCheckBox [266,491] visionOS 26.4.1 (23O249a) | 0
     AXCheckBox [266,526] visionOS 26.2 (23N301) | 0
     AXCheckBox [266,561] watchOS 26.5 (23T570) | 0
     AXCheckBox [266,596] watchOS 26.4 (23T240b) | 0
     AXCheckBox [266,631] watchOS 26.2 (23S303) | 0
     AXCheckBox [266,666] tvOS 26.5 (23L470) | 0
     AXCheckBox [266,701] tvOS 26.4 (23L243a) | 0

## buho

BuhoCleaner 1.19.2, com.drbuho.BuhoCleaner
full disk access given to com.drbuho.BuhoCleaner
Before:
  60.7 MB | ~/Library/Caches/com.example.player
  84.8 MB | ~/Library/Caches/ms-playwright
  40.8 MB | ~/Library/Caches/pypoetry/virtualenvs
  30.3 MB | ~/Library/Caches/JetBrains/IntelliJIdea2026.2/LocalHistory
  50.2 MB | ~/Library/Caches/JetBrains/IntelliJIdea2026.2/caches
  27.3 MB | ~/Library/Caches/pip
  35.6 MB | ~/.npm/_cacache
  46.0 MB | ~/.cache/uv
  84.8 MB | ~/.cache/huggingface
  84.8 MB | ~/.ollama/models
  101.6 MB | ~/Library/Developer/Xcode/DerivedData
  30.3 MB | ~/Library/Developer/Xcode/Archives
  60.7 MB | ~/Library/Developer/Xcode/iOS DeviceSupport
  20.9 MB | ~/Library/Application Support/Old Sketchbook
  10.4 MB | ~/Library/Application Support/com.example.oldnotes
  15.6 MB | ~/Library/Containers/com.example.oldpaint
  40.8 MB | ~/Library/Application Support/MobileSync
  5.1 MB | ~/Library/Logs/com.example.player
  50.2 MB | ~/Downloads/SomeApp-1.2.dmg
  1.0 MB | ~/Downloads/contract.pdf
  12.0 MB | ~/.Trash/deleted-last-week.key
  20.9 MB | ~/Projects/shop/node_modules
  in the Trash: deleted-last-week.key,
  free: 101.66 GB

-- buho step 1
AXWindow [512,302] 
 AXStaticText [512,268] BuhoCleaner
 AXStaticText [512,337] Please read our Privacy Policy and Terms and Conditions to learn more about how we protect your personal information. By click
 AXStaticText [425,377] Privacy Policy
 AXStaticText [486,377] and
 AXStaticText [573,377] Terms and Conditions
 AXImage [512,192] alert icon2
 AXStaticText [586,467] Quit App
 AXButton [722,468] Accept
AXWindow [512,381] 
     AXStaticText [78,197] Flash Clean
     AXStaticText [84,249] App Uninstall
     AXStaticText [76,301] Large Files
     AXStaticText [75,353] Duplicates
     AXStaticText [85,405] Startup Items
     AXStaticText [62,457] Toolkit
     AXImage [157,457] New: AI Agent Cleanup
 AXImage [23,113] icon char
 AXStaticText [97,113] BuhoCleaner
 AXButton [87,681] Unlock Full Version
 AXStaticText [612,224] Flash Clean
 AXStaticText [612,278] Find and clean junk files to free up disk space on your Mac.
 AXButton [612,412] Scan
 AXStaticText [512,381] Welcome to BuhoCleaner
 AXImage [502,257] icon char 1024
 AXButton [54,57] this button also has an action to zoom the window
>> pressed Accept: ok

-- buho step 2
AXWindow [512,381] 
     AXStaticText [78,197] Flash Clean
     AXStaticText [84,249] App Uninstall
     AXStaticText [76,301] Large Files
     AXStaticText [75,353] Duplicates
     AXStaticText [85,405] Startup Items
     AXStaticText [62,457] Toolkit
     AXImage [157,457] New: AI Agent Cleanup
 AXImage [23,113] icon char
 AXStaticText [97,113] BuhoCleaner
 AXButton [87,681] Unlock Full Version
 AXStaticText [612,224] Flash Clean
 AXStaticText [612,278] Find and clean junk files to free up disk space on your Mac.
 AXButton [612,412] Scan
 AXStaticText [512,381] Welcome to BuhoCleaner
 AXButton [512,460] Let's Get Started
 AXImage [502,257] icon char 1024
 AXButton [54,57] this button also has an action to zoom the window
>> pressed Scan: ok

-- buho step 3
AXWindow [512,381] 
     AXStaticText [78,197] Flash Clean
     AXStaticText [84,249] App Uninstall
     AXStaticText [76,301] Large Files
     AXStaticText [75,353] Duplicates
     AXStaticText [85,405] Startup Items
     AXStaticText [62,457] Toolkit
     AXImage [157,457] New: AI Agent Cleanup
 AXImage [23,113] icon char
 AXStaticText [97,113] BuhoCleaner
 AXButton [87,681] Unlock Full Version
 AXStaticText [612,159] Found Junk 3.04 GB
 AXStaticText [538,211] Purgeable Space
 AXStaticText [751,211] 1.21 GB
 AXStaticText [537,242] User Cache Files
 AXStaticText [743,242] 940.9 MB
 AXStaticText [521,273] Xcode Junk
 AXStaticText [744,273] 798.2 MB
 AXStaticText [532,304] Browser Cache
 AXStaticText [749,304] 18.7 MB
 AXStaticText [515,335] Trash Can
 AXStaticText [755,335] 12 MB
 AXStaticText [537,366] System Log Files
 AXStaticText [750,366] 11.5 MB
 AXStaticText [529,397] User Log Files
 AXStaticText [752,397] 5.4 MB
 AXStaticText [519,428] Downloads
 AXStaticText [755,428] 51 MB
 AXStaticText [612,475] View Details
 AXStaticText [553,547] Smart-selected
 AXStaticText [672,536] 969.8 MB
 AXButton [612,601] Remove
 AXStaticText [264,59] Start Over
 AXStaticText [512,381] Welcome to BuhoCleaner
 AXButton [512,460] Let's Get Started
 AXImage [502,257] icon char 1024
 AXButton [54,57] this button also has an action to zoom the window
>> pressed Flash Clean: by clicking

-- buho step 4
AXWindow [512,381] 
     AXStaticText [78,197] Flash Clean
     AXStaticText [84,249] App Uninstall
     AXStaticText [76,301] Large Files
     AXStaticText [75,353] Duplicates
     AXStaticText [85,405] Startup Items
     AXStaticText [62,457] Toolkit
     AXImage [157,457] New: AI Agent Cleanup
 AXImage [23,113] icon char
 AXStaticText [97,113] BuhoCleaner
 AXButton [87,681] Unlock Full Version
 AXStaticText [612,159] Found Junk 3.04 GB
 AXStaticText [538,211] Purgeable Space
 AXStaticText [751,211] 1.21 GB
 AXStaticText [537,242] User Cache Files
 AXStaticText [743,242] 940.9 MB
 AXStaticText [521,273] Xcode Junk
 AXStaticText [744,273] 798.2 MB
 AXStaticText [532,304] Browser Cache
 AXStaticText [749,304] 18.7 MB
 AXStaticText [515,335] Trash Can
 AXStaticText [755,335] 12 MB
 AXStaticText [537,366] System Log Files
 AXStaticText [750,366] 11.5 MB
 AXStaticText [529,397] User Log Files
 AXStaticText [752,397] 5.4 MB
 AXStaticText [519,428] Downloads
 AXStaticText [755,428] 51 MB
 AXStaticText [612,475] View Details
 AXStaticText [553,547] Smart-selected
 AXStaticText [672,536] 969.8 MB
 AXButton [612,601] Remove
 AXStaticText [264,59] Start Over
 AXStaticText [512,381] Welcome to BuhoCleaner
 AXButton [512,460] Let's Get Started
 AXImage [502,257] icon char 1024
 AXButton [54,57] this button also has an action to zoom the window
>> pressed Flash Clean: by clicking

-- buho step 5
AXWindow [512,381] 
     AXStaticText [78,197] Flash Clean
     AXStaticText [84,249] App Uninstall
     AXStaticText [76,301] Large Files
     AXStaticText [75,353] Duplicates
     AXStaticText [85,405] Startup Items
     AXStaticText [62,457] Toolkit
     AXImage [157,457] New: AI Agent Cleanup
 AXImage [23,113] icon char
 AXStaticText [97,113] BuhoCleaner
 AXButton [87,681] Unlock Full Version
 AXStaticText [612,159] Found Junk 3.04 GB
 AXStaticText [538,211] Purgeable Space
 AXStaticText [751,211] 1.21 GB
 AXStaticText [537,242] User Cache Files
 AXStaticText [743,242] 940.9 MB
 AXStaticText [521,273] Xcode Junk
 AXStaticText [744,273] 798.2 MB
 AXStaticText [532,304] Browser Cache
 AXStaticText [749,304] 18.7 MB
 AXStaticText [515,335] Trash Can
 AXStaticText [755,335] 12 MB
 AXStaticText [537,366] System Log Files
 AXStaticText [750,366] 11.5 MB
 AXStaticText [529,397] User Log Files
 AXStaticText [752,397] 5.4 MB
 AXStaticText [519,428] Downloads
 AXStaticText [755,428] 51 MB
 AXStaticText [612,475] View Details
 AXStaticText [553,547] Smart-selected
 AXStaticText [672,536] 969.8 MB
 AXButton [612,601] Remove
 AXStaticText [264,59] Start Over
 AXStaticText [512,381] Welcome to BuhoCleaner
 AXButton [512,460] Let's Get Started
 AXImage [502,257] icon char 1024
 AXButton [54,57] this button also has an action to zoom the window
>> pressed Flash Clean: by clicking
>> the same button three times, stopping

After BuhoCleaner:
  60.7 MB | ~/Library/Caches/com.example.player
  84.8 MB | ~/Library/Caches/ms-playwright
  40.8 MB | ~/Library/Caches/pypoetry/virtualenvs
  30.3 MB | ~/Library/Caches/JetBrains/IntelliJIdea2026.2/LocalHistory
  50.2 MB | ~/Library/Caches/JetBrains/IntelliJIdea2026.2/caches
  27.3 MB | ~/Library/Caches/pip
  35.6 MB | ~/.npm/_cacache
  46.0 MB | ~/.cache/uv
  84.8 MB | ~/.cache/huggingface
  84.8 MB | ~/.ollama/models
  101.6 MB | ~/Library/Developer/Xcode/DerivedData
  30.3 MB | ~/Library/Developer/Xcode/Archives
  60.7 MB | ~/Library/Developer/Xcode/iOS DeviceSupport
  20.9 MB | ~/Library/Application Support/Old Sketchbook
  10.4 MB | ~/Library/Application Support/com.example.oldnotes
  15.6 MB | ~/Library/Containers/com.example.oldpaint
  40.8 MB | ~/Library/Application Support/MobileSync
  5.1 MB | ~/Library/Logs/com.example.player
  50.2 MB | ~/Downloads/SomeApp-1.2.dmg
  1.0 MB | ~/Downloads/contract.pdf
  12.0 MB | ~/.Trash/deleted-last-week.key
  20.9 MB | ~/Projects/shop/node_modules
  in the Trash: deleted-last-week.key,
  free: 101.92 GB
menu Preferences: ok
 AXCheckBox [279,233] 1
 AXStaticText [515,335] Trash Can
 AXButton [612,601] Remove

## nek

2026-12-24 00:49:02.313 defaults[6289:22318] 
The domain/default pair of (/Applications/.app/Contents/Info, CFBundleShortVersionString) does not exist
 , 
