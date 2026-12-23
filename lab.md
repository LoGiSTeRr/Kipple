# Lab results, macOS 26.7.3 (25G342), arm64, 2026-12-23

## system_


$ sw_vers
ProductName:		macOS
ProductVersion:		26.7.3
BuildVersion:		25G342

$ uname -m
arm64

$ df -h /System/Volumes/Data
Filesystem      Size    Used   Avail Capacity iused ifree %iused  Mounted on
/dev/disk2s5   320Gi   203Gi    96Gi    68%    1.9M  1.0G    0%   /System/Volumes/Data

$ diskutil apfs list
APFS Containers (4 found)
|
+-- Container disk2 46E37ADF-6EE8-4254-B6FC-14F96BB8EDF2
|   ====================================================
|   APFS Container Reference:     disk2
|   Size (Capacity Ceiling):      343073095680 B (343.1 GB)
|   Capacity In Use By Volumes:   239967518720 B (240.0 GB) (69.9% used)
|   Capacity Not Allocated:       103105576960 B (103.1 GB) (30.1% free)
|   |
|   +-< Physical Store disk0s2 196C473F-806C-484C-B4F4-1C4C92176D19
|   |   -----------------------------------------------------------
|   |   APFS Physical Store Disk:   disk0s2
|   |   Size:                       343073095680 B (343.1 GB)
|   |
|   +-> Volume disk2s1 7B788134-8164-4EBC-B87A-5A1F22F486D3
|   |   ---------------------------------------------------
|   |   APFS Volume Disk (Role):   disk2s1 (System)
|   |   Name:                      Macintosh HD (Case-insensitive)
|   |   Mount Point:               Not Mounted
|   |   Capacity Consumed:         12644749312 B (12.6 GB)
|   |   Sealed:                    Yes
|   |   FileVault:                 No
|   |   |
|   |   Snapshot:                  EDE9B203-26BF-472C-BA65-45D7342CC987
|   |   Snapshot Disk:             disk2s1s1
|   |   Snapshot Mount Point:      /
|   |   Snapshot Sealed:           Yes
|   |
|   +-> Volume disk2s2 53A529DE-0A57-4949-B7A8-60624CA0B4C7
|   |   ---------------------------------------------------
|   |   APFS Volume Disk (Role):   disk2s2 (Preboot)
|   |   Name:                      Preboot (Case-insensitive)
|   |   Mount Point:               /System/Volumes/Preboot
|   |   Capacity Consumed:         7605293056 B (7.6 GB)
|   |   Sealed:                    No
|   |   FileVault:                 No
|   |
|   +-> Volume disk2s3 AB1FCE41-9434-4518-A7F1-02359FB45531
|   |   ---------------------------------------------------
|   |   APFS Volume Disk (Role):   disk2s3 (Recovery)

$ xcode-select -p; xcodebuild -version; ls -d /Applications/Xcode*
/Applications/Xcode_26.6.app/Contents/Developer
Xcode 26.6
Build version 17F113
/Applications/Xcode_26.0.1.app
/Applications/Xcode_26.0.app
/Applications/Xcode_26.1.1.app
/Applications/Xcode_26.1.app
/Applications/Xcode_26.2.0.app
/Applications/Xcode_26.2.app
/Applications/Xcode_26.3.0.app
/Applications/Xcode_26.3.app
/Applications/Xcode_26.4.1.app
/Applications/Xcode_26.4.app
/Applications/Xcode_26.5.0.app
/Applications/Xcode_26.5.app
/Applications/Xcode_26.6.0.app
/Applications/Xcode_26.6.app
/Applications/Xcode.app

$ sysctl vm.swapusage; pmset -g | grep -i hibernate
vm.swapusage: total = 0.00M  used = 0.00M  free = 0.00M  (encrypted)

## folders

- `/Users/runner/Library/Caches`: 458.5 MB
- `/Users/runner/Library/Logs`: 0.2 MB
- `/Users/runner/Library/Developer`: 605.6 MB
- `/Users/runner/Library/Application Support`: 479.4 MB
- `/Users/runner/Library/Containers`: 87.0 MB
- `/Users/runner/Library/Group Containers`: 35.9 MB
- `/Library/Developer`: 40.35 GB
- `/Library/Caches`: 18.6 MB
- `/Library/Logs`: 7.8 MB
- `/private/var/folders`: 611.0 MB
- `/private/var/vm`: 0.0 MB
- `/private/var/log`: 20.1 MB
- `/private/var/db`: 1.23 GB
- `/private/tmp`: 0.0 MB
- `/System/Volumes/VM`: 0.0 MB
- `/System/Volumes/Preboot`: 28.53 GB
- `/System/Volumes/Update`: 36.3 MB
- `/System/Library/AssetsV2`: 96.45 GB
- `/System/Volumes/Data/.Spotlight-V100`: 1.28 GB
- `/System/Volumes/Data/.fseventsd`: 11.7 MB
- `/System/Volumes/Data/.DocumentRevisions-V100`: not there
- `/Library/Application Support/com.apple.idleassetsd`: not there
- `/opt/homebrew`: 6.20 GB
- `/usr/local`: 1.71 GB
- `/Users/runner/.npm`: 0.0 MB
- `/Users/runner/.cache`: 29.0 MB
- `/Users/runner/.cargo`: not there
- `/Users/runner/.gradle`: 0.2 MB
- `/Users/runner/go`: not there
- `/Users/runner/Library/Android/sdk`: 14.79 GB

$ getconf DARWIN_USER_TEMP_DIR; getconf DARWIN_USER_CACHE_DIR; getconf DARWIN_USER_DIR
/var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T/
/var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C/
/var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/0/

$ sudo du -sk /private/var/folders/*/*/* 2>/dev/null | sort -rn | head -12
238200	/private/var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/T
160644	/private/var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/C
89680	/private/var/folders/zz/zyxvpxvq6csfxvn_n00000s0000068/C
36320	/private/var/folders/zz/zyxvpxvq6csfxvn_n00000z000007r/C
34020	/private/var/folders/td/609dj45d7gl546wl1mn7dsbh0000gn/0
20532	/private/var/folders/zz/zyxvpxvq6csfxvn_n0000000000000/0
7040	/private/var/folders/zz/zyxvpxvq6csfxvn_n00000z000007r/0
4124	/private/var/folders/zz/zyxvpxvq6csfxvn_n00000b000002r/C
2432	/private/var/folders/zz/zyxvpxvq6csfxvn_n0000000000000/C
1648	/private/var/folders/zz/zyxvpxvq6csfxvn_n00000sm00006d/C
1052	/private/var/folders/zz/zyxvpxvq6csfxvn_n00000y800007k/0
712	/private/var/folders/zz/zyxvpxvq6csfxvn_n00000bh00002w/C

$ sudo du -sk /System/Library/AssetsV2/* 2>/dev/null | sort -rn | head -12
30849636	/System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime
27168068	/System/Library/AssetsV2/com_apple_MobileAsset_xrOSSimulatorRuntime
15245496	/System/Library/AssetsV2/com_apple_MobileAsset_watchOSSimulatorRuntime
14569292	/System/Library/AssetsV2/com_apple_MobileAsset_appleTVOSSimulatorRuntime
4144784	/System/Library/AssetsV2/com_apple_MobileAsset_MetalToolchain
1049448	/System/Library/AssetsV2/com_apple_MobileAsset_UAF_Siri_Understanding
279020	/System/Library/AssetsV2/com_apple_MobileAsset_UAF_Siri_TextToSpeech
201164	/System/Library/AssetsV2/PreinstalledAssetsV2
145776	/System/Library/AssetsV2/com_apple_MobileAsset_LinguisticData
116092	/System/Library/AssetsV2/com_apple_MobileAsset_SpotlightResources
103196	/System/Library/AssetsV2/com_apple_MobileAsset_UAF_Siri_PlatformAssets
98232	/System/Library/AssetsV2/com_apple_MobileAsset_TTSAXResourceModelAssets

$ du -sk ~/Library/Caches/* 2>/dev/null | sort -rn | head -15
181672	/Users/runner/Library/Caches/bazel
58936	/Users/runner/Library/Caches/bazelisk
57420	/Users/runner/Library/Caches/GeoServices
56220	/Users/runner/Library/Caches/Homebrew
40720	/Users/runner/Library/Caches/com.apple.helpd
16768	/Users/runner/Library/Caches/com.apple.parsecd
5460	/Users/runner/Library/Caches/com.apple.AppleMediaServices
4780	/Users/runner/Library/Caches/CloudKit
3688	/Users/runner/Library/Caches/com.apple.tipsd
3652	/Users/runner/Library/Caches/com.apple.passd
3176	/Users/runner/Library/Caches/com.apple.amsengagementd
2552	/Users/runner/Library/Caches/PassKit
2140	/Users/runner/Library/Caches/pip
1288	/Users/runner/Library/Caches/com.apple.Spotlight
1084	/Users/runner/Library/Caches/com.apple.appstoreagent

$ ls -la /System/Volumes/VM /private/var/vm
/private/var/vm:
total 0
drwxr-xr-x   2 root  wheel    64 Nov  6 05:12 .
drwxr-xr-x  33 root  wheel  1056 Dec 23 20:09 ..

/System/Volumes/VM:
total 0
drwxr-xr-x   2 root  wheel   64 Dec 23 20:10 .
drwxr-xr-x  14 root  wheel  448 Nov  6 05:12 ..

## snapshots


$ tmutil listlocalsnapshots /
Snapshots for disk /:

$ tmutil localsnapshot
Failed to create local snapshot
NOTE: local snapshots are considered purgeable and may be removed at any time by deleted(8).
POSIXError(_nsError: Error Domain=NSPOSIXErrorDomain Code=73 "RPC version wrong")

$ tmutil listlocalsnapshots /
Snapshots for disk /:

$ tmutil listlocalsnapshotdates /
Snapshot dates for disk /:

Free before making a 3 GB file: 103102 MB
Free with the 3 GB file on disk: 99956 MB
Failed to create local snapshot
NOTE: local snapshots are considered purgeable and may be removed at any time by deleted(8).
POSIXError(_nsError: Error Domain=NSPOSIXErrorDomain Code=73 "RPC version wrong")
Free after a snapshot, then deleting the file: 103119 MB

$ diskutil info / | grep -iE 'free|purge|used'
   Volume Used Space:         12.6 GB (12644749312 Bytes) (exactly 24696776 512-Byte-Units)
   Container Free Space:      103.1 GB (103119609856 Bytes) (exactly 201405488 512-Byte-Units)

$ osascript -l JavaScript /tmp/avail.js
available for important usage (what Finder counts): 104078 MB, plain free: 103120 MB
Free after deleting the snapshots: 103110 MB
Failed to create local snapshot

$ tmutil thinlocalsnapshots / 20000000000 4
Failed to thin local snapshots!
POSIXError(_nsError: Error Domain=NSPOSIXErrorDomain Code=70 "Stale NFS file handle")

$ tmutil listlocalsnapshots /
Snapshots for disk /:

## clones

Free with one 2 GB file: 100961 MB
Free after cp -c (a clone): 100964 MB; du says the folder holds 4.19 GB
Free after a plain cp: 98865 MB
document file a copy.bin of folder lab of folder runner of folder Users of startup disk
a copy.bin
a.bin
clone.bin
plain.bin
Free after Finder's Duplicate: 98861 MB
Free after deleting the clone: 98860 MB
Free after deleting everything: 103055 MB

## finding


$ mdutil -s /
/:
	Indexing enabled. 

$ time find ~ -type f -size +1G -not -path '*/.Trash/*' 2>/dev/null | head

real	0m19.062s
user	0m0.331s
sys	0m7.987s

$ mdfind -onlyin ~ 'kMDItemFSSize > 1000000000' | head -5

$ du -xhd 1 ~ 2>/dev/null | sort -rh | head -12
 29G	/Users/runner
 16G	/Users/runner/Library
6.5G	/Users/runner/.dotnet
5.5G	/Users/runner/hostedtoolcache
471M	/Users/runner/.rustup
440M	/Users/runner/actions-runner
276M	/Users/runner/actionarchivecache
 28M	/Users/runner/.cache
 20M	/Users/runner/.Azure
5.1M	/Users/runner/.yarn
5.0M	/Users/runner/Pictures
3.6M	/Users/runner/.android

$ du -hd 1 ~/Library 2>/dev/null | sort -rh | head -12
 16G	/Users/runner/Library
 14G	/Users/runner/Library/Android
578M	/Users/runner/Library/Developer
457M	/Users/runner/Library/Application Support
438M	/Users/runner/Library/Caches
381M	/Users/runner/Library/Metadata
134M	/Users/runner/Library/DuetExpertCenter
 83M	/Users/runner/Library/Containers
 58M	/Users/runner/Library/IntelligencePlatform
 55M	/Users/runner/Library/Biome
 34M	/Users/runner/Library/Group Containers
 33M	/Users/runner/Library/Trial

$ defaults read com.apple.screencapture 2>&1; mkdir -p ~/Pictures/Screenshots; defaults write com.apple.screencapture location ~/Pictures/Screenshots; killall SystemUIServer; sleep 2; defaults read com.apple.screencapture location
{
    "last-analytics-stamp" = "819749385.220566";
}
/Users/runner/Pictures/Screenshots

$ defaults read com.apple.finder FXRemoveOldTrashItems 2>&1
2026-12-23 20:13:15.753 defaults[3132:13048] 
The domain/default pair of (com.apple.finder, FXRemoveOldTrashItems) does not exist

$ system_profiler SPStorageDataType | head -30
Storage:

    Data:

      Free: 103.04 GB (103,038,562,304 bytes)
      Capacity: 343.07 GB (343,073,095,680 bytes)
      Mount Point: /System/Volumes/Data
      File System: APFS
      Writable: Yes
      Ignore Ownership: No
      BSD Name: disk2s5
      Volume UUID: 647EDEFE-CD72-4728-856A-24A3A2D6E756
      Physical Drive:
          Media Name: AppleAPFSMedia
          Medium Type: SSD
          Internal: Yes
          Partition Map Type: Unknown

    RevivalC13M302392.UC_SIRI_ASR_ASSISTANT_EN_US_EN_US_MACVM_Cryptex:

      Free: 22.2 MB (22,228,992 bytes)
      Capacity: 545.3 MB (545,259,520 bytes)
      Mount Point: /System/Library/AssetsV2/com_apple_MobileAsset_UAF_Siri_Understanding/purpose_auto/c10eb90af2d4996616c3cd0f6bac0833eb4925fa.asset/.AssetData
      File System: Case-sensitive APFS
      Writable: No
      Ignore Ownership: No
      BSD Name: disk4s1
      Volume UUID: 5619C7BA-DE04-4110-B04E-15DD4710CA2A
      Physical Drive:
          Device Name: Disk Image

## xcode

DerivedData before: not there
A small Mac app (44 Swift files, 16617 lines, one package)
- First build: 78 s (exit 0)
- DerivedData after: 461.4 MB

$ ls ~/Library/Developer/Xcode/DerivedData; du -sk ~/Library/Developer/Xcode/DerivedData/*/* | sort -rn | head
CompilationCache.noindex
Kipple-afqvmnawxrmnysgqeczbjmvxzwlx
ModuleCache.noindex
SDKStatCaches.noindex
101852	/Users/runner/Library/Developer/Xcode/DerivedData/Kipple-afqvmnawxrmnysgqeczbjmvxzwlx/SourcePackages
90224	/Users/runner/Library/Developer/Xcode/DerivedData/Kipple-afqvmnawxrmnysgqeczbjmvxzwlx/Build
35820	/Users/runner/Library/Developer/Xcode/DerivedData/Kipple-afqvmnawxrmnysgqeczbjmvxzwlx/Index.noindex
14080	/Users/runner/Library/Developer/Xcode/DerivedData/SDKStatCaches.noindex/macosx26.5-25F70-688ef53f1462e2c8f657fdc38a81448fee0e6409aa6676c5e6c013d148225433.sdkstatcache
13232	/Users/runner/Library/Developer/Xcode/DerivedData/ModuleCache.noindex/Accelerate-7P1T0MVI3EYQEUTZLVD44AMD0.pcm
12272	/Users/runner/Library/Developer/Xcode/DerivedData/ModuleCache.noindex/Accelerate-1Q85WDSYM3OR6RE77KKLIPRWA.pcm
11724	/Users/runner/Library/Developer/Xcode/DerivedData/ModuleCache.noindex/AppKit-2D4H9PJ526RH77JFY2477KEZS.pcm
10924	/Users/runner/Library/Developer/Xcode/DerivedData/ModuleCache.noindex/AppKit-4GVKYJH4KEMC3GG0W31AN9QNE.pcm
7472	/Users/runner/Library/Developer/Xcode/DerivedData/ModuleCache.noindex/212O369TG5TD2
7276	/Users/runner/Library/Developer/Xcode/DerivedData/ModuleCache.noindex/30K7TDQHOYUBU
- Build again, nothing changed: 5 s (exit 0)
- DerivedData deleted. Build again: 62 s (exit 0)
- DerivedData after: 456.8 MB
- ~/Library/Developer/Xcode/Archives: not there
- ~/Library/Developer/Xcode/iOS DeviceSupport: not there
- ~/Library/Developer/Xcode/UserData/Previews: not there
- ~/Library/Developer/Xcode/DocumentationCache: not there
- ~/Library/Developer/Xcode/Products: not there
- ~/Library/Developer/XCTestDevices: not there; ~/Library/Caches/org.swift.swiftpm: 62.8 MB; ~/Library/Caches/com.apple.dt.Xcode: not there
- /Applications/Xcode_26.0.1.app: 4.56 GB
- /Applications/Xcode_26.1.1.app: 4.61 GB
- /Applications/Xcode_26.2.app: 4.61 GB
- /Applications/Xcode_26.3.app: 4.62 GB
bash: line 20: echo: write error: Broken pipe
awk: newline in string 4640096
- /Applicati... at source line 1
bash: line 20: echo: write error: Broken pipe
awk: newline in string 4646300
- /Applicati... at source line 1
awk: newline in string 4646300
- /Applicati... at source line 1
bash: line 20: echo: write error: Broken pipe

## simulators


$ xcrun simctl runtime list
== Disk Images ==
-- iOS --
iOS 26.2 (23C54) - F859E70A-5C12-495F-8953-26515E6998D8 (Ready)
iOS 26.4.1 (23E254a) - 79899F70-CD39-4FEE-A9F7-67B0FAC1157D (Ready)
iOS 26.5 (23F77) - 8801BE5A-FBD1-491E-AB28-D6DB4E32B726 (Ready)
-- tvOS --
tvOS 26.2 (23K51) - 8A60CD13-E42F-4FE3-BEA7-BBC667E7F131 (Ready)
tvOS 26.5 (23L470) - 209D4E3C-B58C-46E9-8C1F-A50EA03D8737 (Ready)
tvOS 26.4 (23L243a) - 42B37082-3D0F-4CDA-A125-061B1A67618C (Ready)
-- watchOS --
watchOS 26.2 (23S303) - 52250C75-DC8E-4772-BB66-02B4A6790F01 (Ready)
watchOS 26.5 (23T570) - AEE4E5D2-8353-47E2-A1A8-5849F1567D61 (Ready)
watchOS 26.4 (23T240b) - 24F0BD3E-6394-4D9A-932A-D2C67E025183 (Ready)
-- xrOS --
xrOS 26.5 (23O470) - 91E3044D-83FA-4F0F-93D1-1B9DF657F890 (Ready)
xrOS 26.2 (23N301) - 23DE9782-1A7A-4A2E-8DCA-A2A2F420BA48 (Ready)
xrOS 26.4.1 (23O249a) - 9E5E88EC-EB36-46F0-B865-8CA93ABA668D (Ready)

Total Disk Images: 12 (83.8G)

$ xcrun simctl list devices | grep -c '(Shutdown)'; xcrun simctl list devices unavailable | head -20
60
== Devices ==
-- iOS 26.2 --
-- iOS 26.4 --
-- iOS 26.5 --
-- tvOS 26.2 --
-- tvOS 26.4 --
-- tvOS 26.5 --
-- watchOS 26.2 --
-- watchOS 26.4 --
-- watchOS 26.5 --
-- visionOS 26.2 --
-- visionOS 26.4 --
-- visionOS 26.5 --
- ~/Library/Developer/CoreSimulator: 605.5 MB
- /Library/Developer/CoreSimulator: 237.96 GB

$ sudo du -sk /Library/Developer/CoreSimulator/* 2>/dev/null | sort -rn
195226936	/Library/Developer/CoreSimulator/Volumes
37155316	/Library/Developer/CoreSimulator/Caches
5232	/Library/Developer/CoreSimulator/Profiles
16	/Library/Developer/CoreSimulator/Images
0	/Library/Developer/CoreSimulator/Cryptex
Created com.apple.CoreSimulator.SimDeviceType.iPhone-15-Plus on com.apple.CoreSimulator.SimRuntime.iOS-26-5: 9358AF86-C8A5-4074-899A-651577B4DE84
- New simulator, never started: 18.3 MB
- First start: 104 s (exit 0)
- After its first start: 1.43 GB

$ xcrun simctl erase 9358AF86-C8A5-4074-899A-651577B4DE84
- After Erase All Content: 18.3 MB

$ xcrun simctl delete 9358AF86-C8A5-4074-899A-651577B4DE84
ls: /Users/runner/Library/Developer/CoreSimulator/Devices/9358AF86-C8A5-4074-899A-651577B4DE84: No such file or directory

$ xcrun simctl delete unavailable
Deleting the biggest runtime: 8801BE5A-FBD1-491E-AB28-D6DB4E32B726 26.5 com.apple.platform.iphonesimulator 10.6 GB. Free before: 100949 MB

$ xcrun simctl runtime delete 8801BE5A-FBD1-491E-AB28-D6DB4E32B726
Free, 5 s later: 100684 MB
Free, 30 s later: 115830 MB
Free, 60 s later: 115829 MB
Free, 120 s later: 115828 MB

$ xcrun simctl runtime list | tail -15
iOS 26.2 (23C54) - F859E70A-5C12-495F-8953-26515E6998D8 (Ready)
-- tvOS --
tvOS 26.2 (23K51) - 8A60CD13-E42F-4FE3-BEA7-BBC667E7F131 (Ready)
tvOS 26.5 (23L470) - 209D4E3C-B58C-46E9-8C1F-A50EA03D8737 (Ready)
tvOS 26.4 (23L243a) - 42B37082-3D0F-4CDA-A125-061B1A67618C (Ready)
-- watchOS --
watchOS 26.4 (23T240b) - 24F0BD3E-6394-4D9A-932A-D2C67E025183 (Ready)
watchOS 26.2 (23S303) - 52250C75-DC8E-4772-BB66-02B4A6790F01 (Ready)
watchOS 26.5 (23T570) - AEE4E5D2-8353-47E2-A1A8-5849F1567D61 (Ready)
-- xrOS --
xrOS 26.5 (23O470) - 91E3044D-83FA-4F0F-93D1-1B9DF657F890 (Ready)
xrOS 26.2 (23N301) - 23DE9782-1A7A-4A2E-8DCA-A2A2F420BA48 (Ready)
xrOS 26.4.1 (23O249a) - 9E5E88EC-EB36-46F0-B865-8CA93ABA668D (Ready)

Total Disk Images: 11 (73.9G)

## homebrew


$ brew --version
Homebrew 7.0.21

$ brew --cache; brew --prefix; brew --cellar
/Users/runner/Library/Caches/Homebrew
/opt/homebrew
/opt/homebrew/Cellar
- Cache now: 60.5 MB
- Cellar: 5.44 GB
- brew install ffmpeg: 27 s (exit 0)
- Cache after: 99.4 MB

$ brew cleanup -n
Would remove: /Users/runner/Library/Caches/Homebrew/ant--1.10.18 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/ant_bottle_manifest--1.10.18 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aria2--1.37.0_3 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aria2_bottle_manifest--1.37.0_3 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aws-c-auth--1.2.0 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aws-c-auth_bottle_manifest--1.2.0 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aws-c-cal--1.0.0_1 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aws-c-cal_bottle_manifest--1.0.0_1 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aws-c-common--1.0.7 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aws-c-common_bottle_manifest--1.0.7 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aws-c-compression--1.0.0 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aws-c-compression_bottle_manifest--1.0.0 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aws-c-event-stream--1.0.0_1 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aws-c-event-stream_bottle_manifest--1.0.0_1 (0B)
Would remove: /Users/runner/Library/Caches/Homebrew/aws-c-http--1.3.2 (0B)

$ brew cleanup --prune=all -n | tail -4
Would remove (empty directory): /opt/homebrew/lib/perl5/site_perl
Would remove (empty directory): /opt/homebrew/lib/gio/modules
Would remove (empty directory): /opt/homebrew/lib/gio
[34m==>[0m [1mThis operation would free approximately 54.8MB of disk space.[0m

$ brew cleanup -s -n | tail -4
Would remove (empty directory): /opt/homebrew/lib/perl5/site_perl
Would remove (empty directory): /opt/homebrew/lib/gio/modules
Would remove (empty directory): /opt/homebrew/lib/gio
[34m==>[0m [1mThis operation would free approximately 12.7MB of disk space.[0m

$ brew cleanup | tail -4
Removing: /Users/runner/Library/Caches/Homebrew/Cask/session-manager-plugin--1.2.896.0.pkg... (0B)
Removing: /Users/runner/Library/Caches/Homebrew/Cask/azure-cli--2.94.1.tar.gz... (0B)
Removing: /Users/runner/Library/Caches/Homebrew/Cask/google-chrome--159.0.8154.59.dmg... (0B)
Pruned 3 symbolic links and 9 directories from /opt/homebrew
- Cache after brew cleanup: 99.4 MB

$ brew cleanup -s --prune=all | tail -4
Removing: /Users/runner/Library/Logs/Homebrew/gnupg... (64B)
Removing: /Users/runner/Library/Logs/Homebrew/gnutls... (64B)
Removing: /Users/runner/Library/Logs/Homebrew/packer... (116B)
[34m==>[0m [1mThis operation has freed approximately 54.8MB of disk space.[0m
- Cache after brew cleanup -s --prune=all: 44.6 MB

$ brew autoremove -n | head

$ du -sk $(brew --cellar)/* | sort -rn | head -8
1402984	/opt/homebrew/Cellar/llvm@20
455936	/opt/homebrew/Cellar/gcc@15
424320	/opt/homebrew/Cellar/gcc@14
382756	/opt/homebrew/Cellar/gcc@13
382728	/opt/homebrew/Cellar/openjdk
281412	/opt/homebrew/Cellar/aws-sam-cli
213656	/opt/homebrew/Cellar/gradle
122924	/opt/homebrew/Cellar/ruby@3.4

## node_


$ node --version
v24.24.0

$ npm --version
11.21.3

$ npm config get cache
/Users/runner/.npm
- npm cache, emptied: 0.0 MB
- create-next-app (defaults): 26 s (exit 0)

$ cat package.json
{
  "name": "web",
  "version": "0.1.0",
  "private": true,
  "scripts": {
    "dev": "next dev",
    "build": "next build",
    "start": "next start",
    "lint": "eslint"
  },
  "dependencies": {
    "next": "16.5.3",
    "react": "19.3.1",
    "react-dom": "19.3.1"
  },
  "devDependencies": {
    "@tailwindcss/turbopack": "4.3.3",
    "@types/node": "^20",
    "@types/react": "^19",
    "@types/react-dom": "^19",
    "eslint": "^10",
    "eslint-config-next": "16.5.3",
    "tailwindcss": "4.3.3",
    "typescript": "^5"
  }
}
- node_modules: 504.8 MB, 22025 files
- npm cache after: 559.5 MB

$ du -sk ~/.npm/*
544324	/Users/runner/.npm/_cacache
408	/Users/runner/.npm/_logs
1660	/Users/runner/.npm/_npx
0	/Users/runner/.npm/_update-notifier-last-checked
- next build: 5 s (exit 0)
- .next after a build: 26.4 MB

$ du -sk .next/* | sort -rn | head -5
19352	.next/cache
5100	.next/server
800	.next/static
356	.next/build
80	.next/next-server.js.nft.json
- .next after next dev: 73.4 MB
- npm ci with a warm cache: 6 s (exit 0)
- npm ci with an empty cache: 8 s (exit 0)

$ npm cache verify
Cache verified and compressed (~/.npm/_cacache)
Content verified: 346 (117875485 bytes)
Index entries: 346
Finished in 0.446s

$ cd ~/lab && find . -name node_modules -type d -prune -print0 | xargs -0 du -sk | sort -rn
493720	./web/node_modules

$ pnpm --version; pnpm store path
12.30.1
/Users/runner/Library/pnpm/store/v11
- pnpm install: 14 s (exit 0)
- pnpm store: 987.2 MB

$ pnpm store prune
Removed all cached metadata files
Removed 0 files (0 bytes)
Removed 0 packages

## python_


$ python3 --version
Python 3.15.3

$ python3 -m pip cache dir; python3 -m pip cache info
/Users/runner/Library/Caches/pip
Package index page cache location (pip v23.3+): /Users/runner/Library/Caches/pip/http-v2
Package index page cache location (older pips): /Users/runner/Library/Caches/pip/http
Package index page cache size: 2.2 MB
Number of HTTP files: 12
Locally built wheels location: /Users/runner/Library/Caches/pip/wheels
Locally built wheels size: 0 bytes
Number of locally built wheels: 0
- pip install numpy pandas jupyterlab: 22 s (exit 0)
- the .venv: 361.6 MB

$ pip cache info
Package index page cache location (pip v23.3+): /Users/runner/Library/Caches/pip/http-v2
Package index page cache location (older pips): /Users/runner/Library/Caches/pip/http
Package index page cache size: 73.5 MB
Number of HTTP files: 558
Locally built wheels location: /Users/runner/Library/Caches/pip/wheels
Locally built wheels size: 0 bytes
Number of locally built wheels: 0
- pip install torch: 23 s (exit 0)
- the .venv with torch: 1.11 GB

$ pip cache dir; pip cache info | head -8; pip cache purge
/Users/runner/Library/Caches/pip
Package index page cache location (pip v23.3+): /Users/runner/Library/Caches/pip/http-v2
Package index page cache location (older pips): /Users/runner/Library/Caches/pip/http
Package index page cache size: 209.4 MB
Number of HTTP files: 600
Locally built wheels location: /Users/runner/Library/Caches/pip/wheels
Locally built wheels size: 0 bytes
Number of locally built wheels: 0
Files removed: 600 (209.4 MB)
Directories removed: 1078

$ uv --version
uv 0.13.15 (Homebrew 2026-12-12 aarch64-apple-darwin)

$ uv cache dir
/Users/runner/.cache/uv
- uv pip install (the same three): 4 s (exit 0)
- uv cache: 261.5 MB, venv: 249.9 MB

$ uv cache prune
Pruning cache at: /Users/runner/.cache/uv
No unused entries found

$ uv cache clean
Clearing cache at: /Users/runner/.cache/uv
Removed 14635 files (249.4MiB)

## ai_models


$ ollama --version
Warning: could not connect to a running Ollama instance
Warning: client version is 0.40.22

$ ollama pull smollm2:135m
[?2026h[?25l[1Gpulling manifest ⠙ [K[?25h[?2026l[?2026h[?25l[1Gpulling manifest ⠙ [K[?25h[?2026l[?2026h[?25l[1Gpulling manifest ⠹ [K[?25h[?2026l[?2026h[?25l[1Gpulling manifest ⠸ [K[?25h[?2026l[?2026h[?25l[1Gpulling manifest ⠼ [K[?25h[?2026l[?2026h[?25l[1Gpulling manifest ⠴ [K[?25h[?2026l[?2026h[?25l[1Gpulling manifest ⠦ [K[?25h[?2026l[?2026h[?25l[1Gpulling manifest ⠧ [K[?25h[?2026l[?2026h[?25l[1Gpulling manifest ⠇ [K[?25h[?2026l[?2026h[?25l[1Gpulling manifest ⠏ [K[?25h[?2026l[?2026h[?25l[1Gpulling manifest [K
pulling f535f83ec568:   3% ▕                  ▏ 9.5 MB/270 MB                  [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568:  14% ▕██                ▏  38 MB/270 MB                  [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568:  20% ▕███               ▏  54 MB/270 MB                  [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568:  31% ▕█████             ▏  83 MB/270 MB                  [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568:  42% ▕███████           ▏ 114 MB/270 MB                  [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568:  48% ▕████████          ▏ 128 MB/270 MB                  [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568:  58% ▕██████████        ▏ 157 MB/270 MB                  [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568:  68% ▕████████████      ▏ 185 MB/270 MB                  [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568:  74% ▕█████████████     ▏ 200 MB/270 MB                  [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568:  86% ▕███████████████   ▏ 233 MB/270 MB                  [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568:  96% ▕█████████████████ ▏ 259 MB/270 MB  246 MB/s      0s[K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568:  99% ▕█████████████████ ▏ 267 MB/270 MB  246 MB/s      0s[K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K[?25h[?2026l[?2026h[?25l[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K
pulling b0f58c4c1a3c: 100% ▕██████████████████▏  561 B                         [K
verifying sha256 digest ⠋ [K[?25h[?2026l[?2026h[?25l[A[A[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K
pulling b0f58c4c1a3c: 100% ▕██████████████████▏  561 B                         [K
verifying sha256 digest [K
writing manifest ⠋ [K[?25h[?2026l[?2026h[?25l[A[A[A[A[1Gpulling manifest [K
pulling f535f83ec568: 100% ▕██████████████████▏ 270 MB                         [K
pulling b0f58c4c1a3c: 100% ▕██████████████████▏  561 B                         [K
verifying sha256 digest [K
writing manifest [K
success [K[?25h[?2026l

$ ollama list
NAME            ID              SIZE      MODIFIED               
smollm2:135m    9077fe9d2ae1    270 MB    Less than a second ago    
- ~/.ollama/models: 270.9 MB

$ ls ~/.ollama/models; ls ~/.ollama/models/blobs | head -4
blobs
manifests
manifests-v2
metadata
sha256-58d1e17ffe5109a7ae296caafcadfdbe6a7d176f0bc4ab01e12a689b0499d8bd
sha256-9077fe9d2ae1a4a41a868836b56b8163731a8fe16621397028c2c76f838c6907
sha256-b0f58c4c1a3ca56f34a7673b353d7d09b773a1abce00451a58d5ebd2541331cf
sha256-d502d55c1d609104ae6127aee92eb940e51e15c56dfb26dbd067e2771ee746f1

$ ollama rm smollm2:135m
[?2026h[?25l[1G[K[?25h[?2026l[?25l[2K[1G[?25hdeleted 'smollm2:135m'
- after ollama rm: 0.0 MB

$ hf version
[90mHint: The `hf-cli` skill is not installed. Run `hf skills add -g` to teach your AI agents how to use the `hf` CLI.[0m
[32m✓ hf version[0m
  version: 2.8.0

$ hf download sshleifer/tiny-gpt2 | tail -1
Fetching 9 files:   0%|          | 0/9 [00:00<?, ?it/s]Warning: You are sending unauthenticated requests to the HF Hub. Please set a HF_TOKEN to enable higher rate limits and faster downloads.
Fetching 9 files:  22%|██▏       | 2/9 [00:00<00:00, 12.57it/s]Fetching 9 files:  78%|███████▊  | 7/9 [00:00<00:00,  7.27it/s]Fetching 9 files: 100%|██████████| 9/9 [00:00<00:00,  9.54it/s]
  path: /Users/runner/.cache/huggingface/hub/models--sshleifer--tiny-gpt2/snapshots/5f91d94bd9cd7190a9f3216ff93cd1dd95f2c7be

$ hf cache --help
Usage: hf cache [OPTIONS] COMMAND [ARGS]...

  Manage local cache directory.

Options:
  -h, --help  Show this message and exit.

Main commands:
  list    List cached repositories or revisions. [alias: ls]
  prune   Remove detached revisions and incomplete downloads from the cache.
  rm      Remove cached repositories, revisions or files.
  verify  Verify checksums for a single repo revision from cache or a local
          directory.

Examples
  $ hf cache ls
  $ hf cache prune
  $ hf cache rm model/gpt2
  $ hf cache verify gpt2

Learn more
  Use `hf <command> --help` for more information about a command.
  Read the documentation at
  https://huggingface.co/docs/huggingface_hub/en/guides/cli

$ hf cache ls
ID                        SIZE LAST_ACCESSED     LAST_MODIFIED     REFS
------------------------- ---- ----------------- ----------------- ----
model/sshleifer/tiny-gpt2 4.7M a few seconds ago a few seconds ago main
[1m
Found 1 repo(s) for a total of 1 revision(s) and 4.7M on disk.[0m

$ ls ~/.cache/huggingface ~/.cache/huggingface/hub
/Users/runner/.cache/huggingface:
hub
xet

/Users/runner/.cache/huggingface/hub:
blobs
CACHEDIR.TAG
models--sshleifer--tiny-gpt2

## other_dev


$ go version; go env GOMODCACHE GOCACHE; du -sh $(go env GOMODCACHE) $(go env GOCACHE)
bash: go: command not found
bash: go: command not found
bash: go: command not found
bash: go: command not found
 32G	.

$ ls -ld $(go env GOMODCACHE)/*/* 2>/dev/null | head -4
bash: go: command not found
drwxr-xr-x@   3 runner        admin                    96 Dec  2 20:35 /Applications/Firefox.app
drwxr-xr-x    3 runner        wheel                    96 Dec  2 00:26 /Applications/Google Chrome for Testing.app
drwxr-xr-x@   3 runner        admin                    96 Dec  2 04:31 /Applications/Google Chrome.app
drwxr-xr-x@   3 runner        admin                    96 Dec  9 20:05 /Applications/Microsoft Edge.app

$ cargo --version; ls ~/.cargo; du -sh ~/.cargo ~/.rustup
cargo 1.100.1 (3acc79c0c 2026-11-05)
ls: /Users/runner/.cargo: No such file or directory
du: /Users/runner/.cargo: No such file or directory
471M	/Users/runner/.rustup

$ pod --version; ls ~/Library/Caches/CocoaPods
1.17.0
ls: /Users/runner/Library/Caches/CocoaPods: No such file or directory

$ du -sh ~/.gradle/* ~/.m2 2>/dev/null
172K	/Users/runner/.gradle/native
  0B	/Users/runner/.gradle/notifications

$ du -sk ~/Library/Android/sdk/* | sort -rn | head -8
8681572	/Users/runner/Library/Android/sdk/ndk
2217956	/Users/runner/Library/Android/sdk/platforms
1294256	/Users/runner/Library/Android/sdk/emulator
966844	/Users/runner/Library/Android/sdk/build-tools
730264	/Users/runner/Library/Android/sdk/extras
235856	/Users/runner/Library/Android/sdk/cmake
163424	/Users/runner/Library/Android/sdk/cmdline-tools
117004	/Users/runner/Library/Android/sdk/tools
