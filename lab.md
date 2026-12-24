# Lab results, app caches and guide commands, macOS 27.0.1 (26A434), arm64, 2026-12-24 d66e6ac

## prepare

accessibility: true
ProductName:		macOS
ProductVersion:		27.0.1
BuildVersion:		26A434
🍺  slack was successfully installed!
🍺  discord was successfully installed!
🍺  spotify was successfully installed!
🍺  microsoft-teams was successfully installed!
Discord.app
Microsoft Teams.app
Slack.app
Spotify.app

## commands


$ du -hd 1 ~/.cache | sort -rh
 28M	/Users/runner/.cache
 27M	/Users/runner/.cache/gem
448K	/Users/runner/.cache/powershell
4.0K	/Users/runner/.cache/Library
  0B	/Users/runner/.cache/demo
[exit 0, 5 lines]

$ find ~/.m2/repository -name maven-metadata-local.xml
[exit 0, 0 lines]

$ find ~/Projects -type d \( -name node_modules -o -name .venv -o -name target \) -prune -exec du -sh {} + | sort -rh
 40K	/Users/runner/Projects/demo/node_modules
[exit 0, 1 lines]

$ tmutil deletelocalsnapshots 2026-12-24-101530
Failed to delete local snapshot '2026-12-24-101530'
Command exited with status 70 (EX_SOFTWARE).
[exit 70, 2 lines]

$ tmutil listlocalsnapshots /
Snapshots for disk /:
[exit 0, 1 lines]

$ tmutil deletelocalsnapshots /
No local snapshots found for '/'
[exit 0, 1 lines]

$ du -shx /System/Library/AssetsV2/*SimulatorRuntime
3.5G	/System/Library/AssetsV2/com_apple_MobileAsset_appleTVOSSimulatorRuntime
 23G	/System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime
3.6G	/System/Library/AssetsV2/com_apple_MobileAsset_watchOSSimulatorRuntime
7.1G	/System/Library/AssetsV2/com_apple_MobileAsset_xrOSSimulatorRuntime
[exit 0, 4 lines]

$ find ~/Library /Library -maxdepth 2 -iname "*slack*" 2>/dev/null
[exit 0, 0 lines]

$ du -sh ~/.npm ~/Library/pnpm/store ~/Library/Caches/Yarn ~/.yarn/berry ~/.bun/install/cache ~/Library/Caches/deno ~/Library/Caches/pip ~/.cache/uv ~/Library/Caches/pypoetry ~/Library/Caches/Homebrew ~/Library/Caches/CocoaPods ~/.gradle ~/.m2/repository ~/.pub-cache ~/.cargo/registry ~/.cargo/git ~/go/pkg/mod ~/Library/Caches/go-build ~/.nuget/packages ~/Library/Caches/ms-playwright ~/Library/Caches/Cypress ~/.cache/puppeteer 2>/dev/null | sort -rh
739M	/Users/runner/Library/Caches/Homebrew
2.1M	/Users/runner/Library/Caches/pip
172K	/Users/runner/.gradle
 88K	/Users/runner/.npm
  0B	/Users/runner/Library/Caches/Yarn
  0B	/Users/runner/.m2/repository
[exit 0, 6 lines]

$ find ~/Projects -name node_modules -type d -prune -exec du -sh {} +
 40K	/Users/runner/Projects/demo/node_modules
[exit 0, 1 lines]

$ mdfind "kMDItemCFBundleIdentifier == 'com.spotify.client'"
/Applications/Spotify.app
[exit 0, 1 lines]

$ ls -lO /private/var/vm /System/Volumes/VM; sysctl vm.swapusage; sysctl hw.memsize
/private/var/vm:
total 0

/System/Volumes/VM:
total 0
vm.swapusage: total = 0.00M  used = 0.00M  free = 0.00M  (encrypted)
hw.memsize: 7516192768
[exit 0, 7 lines]

$ cd "$(getconf DARWIN_USER_TEMP_DIR)/.." && du -hd 2 . | sort -rh | head -15
267M	.
226M	./C
164M	./C/clang
 37M	./0
 20M	./0/com.apple.LaunchServices.dv
 18M	./C/com.apple.Safari.SafeBrowsing
 11M	./C/com.apple.iconservicesagent
9.1M	./0/com.apple.routined
8.9M	./C/com.apple.FontRegistry
6.9M	./C/com.apple.AvatarUI.AvatarPickerMemojiPicker
4.4M	./0/Store
3.7M	./T
3.7M	./C/com.apple.DeveloperTools
2.6M	./T/node-compile-cache
[exit 0, 15 lines]

$ cd ~/Projects/demo && git status --short --ignored; git stash list; git log --branches --not --remotes --oneline
!! node_modules/
683eef9 x
[exit 0, 2 lines]

$ ls ~/Library/Application\ Support/com.apple.wallpaper/aerials 2>&1; ls /Library/Application\ Support/com.apple.idleassetsd 2>&1
manifest
thumbnails
videos
ls: /Library/Application Support/com.apple.idleassetsd: No such file or directory
[exit 1, 4 lines]

$ pmset -g
System-wide power settings:
Currently in use:
 powernap             1
 sleep                0 (sleep prevented by addonsd, powerd)
 Sleep On Power Button 1
 ttyskeepawake        1
 tcpkeepalive         1
 disksleep            0
 standby              0
 displaysleep         0 (display sleep prevented by addonsd)
[exit 0, 10 lines]

$ sudo xcode-select -p; xcode-select -p
/Applications/Xcode_27.1.app/Contents/Developer
/Applications/Xcode_27.1.app/Contents/Developer
[exit 0, 2 lines]

$ codesign -dv /Applications/Spotify.app
Executable=/Applications/Spotify.app/Contents/MacOS/Spotify
Identifier=com.spotify.client
Format=app bundle with Mach-O thin (arm64)
CodeDirectory v=20500 size=79934 flags=0x10000(runtime) hashes=2487+7 location=embedded
Signature size=9034
Timestamp=Dec 15, 2026 at 2:24:22 PM
Info.plist entries=37
TeamIdentifier=2FNC3A47ZF
Runtime Version=27.0.0
Sealed Resources version=2 rules=13 files=189
Internal requirements count=1 size=180
[exit 0, 11 lines]

$ mdfind "kMDItemFSSize > 1000000000" | head -20
/Library/Developer/CoreSimulator/Images/8A299024-C8E9-4F2B-93C9-C2A2CBDB41E3.dmg
/Library/Developer/CoreSimulator/Images/BCED0C25-B02A-48E1-BF10-FE2CE91DCA67.dmg
/Library/Developer/CoreSimulator/Images/415301AD-2E09-48DC-92AE-5FA72A062D3C.dmg
/Applications/Microsoft Teams.app
/Applications/Xcode_27.app
/Applications/Xcode_27.3_Release_Candidate.app
/Applications/Xcode_27.2.app
/Applications/Xcode_27.1.app
/Library/Developer/CoreSimulator/Images/76AC4792-5753-4F5B-89B7-2F75C4E78C98.dmg
/Applications/Microsoft Edge.app
[exit 0, 10 lines]

$ cp -Rv ~/Projects/demo/package.json /tmp/ ; cd /tmp && ls -lhrS | tail -3; echo y | rm -i /tmp/package.json
/Users/runner/Projects/demo/package.json -> /tmp/package.json
total 8
-rw-r--r--  1 runner  wheel    68B Dec 24 19:56 package.json
remove /tmp/package.json? [exit 0, 3 lines]

$ diskutil apfs list | grep -E "Role|Capacity Consumed|Name"
|   |   APFS Volume Disk (Role):   disk2s1 (System)
|   |   Name:                      Macintosh HD (Case-insensitive)
|   |   Capacity Consumed:         13653508096 B (13.7 GB)
|   |   APFS Volume Disk (Role):   disk2s2 (Preboot)
|   |   Name:                      Preboot (Case-insensitive)
|   |   Capacity Consumed:         10730655744 B (10.7 GB)
|   |   APFS Volume Disk (Role):   disk2s3 (Recovery)
|   |   Name:                      Recovery (Case-insensitive)
|   |   Capacity Consumed:         1495040000 B (1.5 GB)
|   |   APFS Volume Disk (Role):   disk2s5 (Data)
|   |   Name:                      Data (Case-insensitive)
|   |   Capacity Consumed:         135339134976 B (135.3 GB)
|       APFS Volume Disk (Role):   disk2s6 (VM)
|       Name:                      VM (Case-insensitive)
|       Capacity Consumed:         20480 B (20.5 KB)
[exit 0, 15 lines]

$ du -shx /System/Library/AssetsV2/* 2>/dev/null | sort -h | tail
 96M	/System/Library/AssetsV2/com_apple_MobileAsset_TTSAXResourceModelAssets
106M	/System/Library/AssetsV2/com_apple_MobileAsset_UAF_SearchQueryUnderstanding
178M	/System/Library/AssetsV2/com_apple_MobileAsset_UAF_Siri_TextToSpeech
195M	/System/Library/AssetsV2/PreinstalledAssetsV2
252M	/System/Library/AssetsV2/com_apple_MobileAsset_UAF_LinguisticData
1.7G	/System/Library/AssetsV2/com_apple_MobileAsset_MetalToolchain
3.5G	/System/Library/AssetsV2/com_apple_MobileAsset_appleTVOSSimulatorRuntime
3.6G	/System/Library/AssetsV2/com_apple_MobileAsset_watchOSSimulatorRuntime
7.1G	/System/Library/AssetsV2/com_apple_MobileAsset_xrOSSimulatorRuntime
 23G	/System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime
[exit 0, 10 lines]

$ defaults read com.apple.screencapture; which trash; man -w trash; ls /Library/Application\ Support/GarageBand /Library/Application\ Support/Logic /Library/Audio/Apple\ Loops 2>&1
{
    "last-analytics-stamp" = "819834777.055786";
}
/usr/bin/trash
/usr/share/man/man8/trash.8
ls: /Library/Application Support/GarageBand: No such file or directory
ls: /Library/Application Support/Logic: No such file or directory
ls: /Library/Audio/Apple Loops: No such file or directory
[exit 1, 8 lines]

$ cd ~/Projects/demo && trash node_modules && ls ~/.Trash && npm ci
node_modules

added 2 packages, and audited 3 packages in 3s

found 0 vulnerabilities
[exit 0, 5 lines]

$ xcodebuild -help | grep -A3 -i devicesupport
Usage: xcodebuild [-project <projectname>] [[-target <targetname>]...|-alltargets] [-configuration <configurationname>] [-arch <architecture>]... [-sdk [<sdkname>|<sdkpath>]] [-showBuildSettings [-jso
       xcodebuild [-project <projectname>] -scheme <schemeName> [-destination <destinationspecifier>]... [-configuration <configurationname>] [-arch <architecture>]... [-sdk [<sdkname>|<sdkpath>]] [-s
       xcodebuild -workspace <workspacename> -scheme <schemeName> [-destination <destinationspecifier>]... [-configuration <configurationname>] [-arch <architecture>]... [-sdk [<sdkname>|<sdkpath>]] [
       xcodebuild -version [-sdk [<sdkfullpath>|<sdkname>] [-json] [<infoitem>] ]
       xcodebuild -list [[-project <projectname>]|[-workspace <workspacename>]] [-json]
       xcodebuild -showsdks [-json]
       xcodebuild -exportArchive -archivePath <xcarchivepath> [-exportPath <destinationpath>] -exportOptionsPlist <plistpath>
       xcodebuild -exportNotarizedApp -archivePath <xcarchivepath> -exportPath <destinationpath>
       xcodebuild -exportLocalizations -localizationPath <path> -project <projectname> [-defaultLanguage <language>] [-exportLanguage <targetlanguage>... [-includeScreenshots]]
       xcodebuild -importLocalizations -localizationPath <path> -project <projectname> [-mergeImport]
       xcodebuild -resolvePackageDependencies [-project <projectname>|-workspace <workspacename>] -clonedSourcePackagesDirPath <path>
       xcodebuild -create-xcframework [-help] [-framework <path>] [-library <path> [-headers <path>]] -output <path>
       xcodebuild -downloadPlatform <iOS|watchOS|tvOS|visionOS>  [-exportPath <destinationpath> -buildVersion <osversion> -architectureVariant <universal|arm64>]
       xcodebuild -downloadAllPlatforms [-exportPath <destinationpath> -architectureVariant <universal|arm64>]
[exit 1, 215 lines]

$ xcrun simctl --set previews list devices | head -5; xcrun simctl --set testing list devices | head -5
Using Previews Device Set: '/Users/runner/Library/Developer/Xcode/UserData/Previews/Simulator Devices'
Provided set path does not exist: /Users/runner/Library/Developer/Xcode/UserData/Previews/Simulator Devices
Using Parallel Testing Device Clones Device Set: '/Users/runner/Library/Developer/XCTestDevices'
Provided set path does not exist: /Users/runner/Library/Developer/XCTestDevices
[exit 0, 4 lines]

$ xcrun simctl runtime delete --notUsedSinceDays 90 --dry-run
No matching images found to delete
[exit 2, 1 lines]

$ xcrun simctl list devices
== Devices ==
-- iOS 27.0 --
    iPhone 18 Pro (60A4A74A-640F-4600-ABC5-2D85354622DE) (Shutdown) 
    iPhone 18 Pro Max (F009E434-8C1E-4D9B-B5D1-8995E032D0AB) (Shutdown) 
    iPhone 17e (FEE5AA99-E41B-40E7-94AA-3E9AAFF2632B) (Shutdown) 
    iPhone Air (B883A340-82CD-4A04-82B4-3E4F736D7CE5) (Shutdown) 
    iPhone 17 (67A19394-84B0-410F-B0E3-A58B4380B622) (Shutdown) 
    iPad Pro 13-inch (M5) (2A4C13B2-DA79-4D93-9813-EFC7026E7A8C) (Shutdown) 
    iPad Pro 11-inch (M5) (AFB5081C-5C5C-4641-9D87-655A12D168E5) (Shutdown) 
    iPad mini (A17 Pro) (CDBE4D77-F8A3-4133-BAB8-7768CD7A6AD9) (Shutdown) 
    iPad Air 13-inch (M4) (3075A677-B56E-43FF-BBD6-C883013293CF) (Shutdown) 
    iPad Air 11-inch (M4) (E4C979B6-7BA6-4BFA-AFC6-8AD2B0606964) (Shutdown) 
    iPad (A16) (AF1AB73E-9A53-4501-B2F1-8FAF1E704E40) (Shutdown) 
-- iOS 27.1 --
    iPhone Duo (02705C03-0C87-48E3-9E18-DA670F27CAE9) (Shutdown) 
-- iOS 27.2 --
    iPhone Duo (76F23A9A-4125-41F1-BB30-303F85A79E46) (Shutdown) 
-- iOS 27.2 --
    iPhone 18 Pro Max (8032D466-0CD8-413E-84DF-4E303703E126) (Shutdown) 
    iPhone 17e (E0512A00-C77B-4564-9BF2-EE24E6EBFC23) (Shutdown) 
[exit 0, 51 lines]

$ xcrun simctl list devices unavailable
== Devices ==
-- iOS 27.0 --
-- iOS 27.1 --
-- iOS 27.2 --
-- iOS 27.2 --
-- tvOS 27.0 --
-- tvOS 27.2 --
-- watchOS 27.0 --
-- watchOS 27.2 --
-- visionOS 27.0 --
-- visionOS 27.2 --
[exit 0, 11 lines]

$ xcrun simctl runtime list -v
== Disk Images ==
-- iOS --
iOS 27.2 (24B91016s) - DEC8B34C-4D6E-4B0D-B455-A3DEA4D5941D
    State: Ready
    Image Kind: Patchable Cryptex Disk Image
    Signature State: Unknown
    Deletable: YES
    Mounting Mode: Cryptex
    Mount Policy: Automatic
    Mounted: YES
    Mount Path: /private/var/run/com.apple.security.cryptexd/mnt/com.apple.iPhoneOS.SimulatorRuntime-v24.2.91016.19.EMgMkf
    Image Path: /System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime/246a2ca14728178a0982606799e2019b401aeace.asset/AssetData
    Size: 7.8G
    Bundle Path: /private/var/run/com.apple.security.cryptexd/mnt/com.apple.iPhoneOS.SimulatorRuntime-v24.2.91016.19.EMgMkf/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS 27.2.simruntime
    Supported Architectures: arm64
    Parent Mount Path: /System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime/246a2ca14728178a0982606799e2019b401aeace.asset/AssetData
iOS 27.0 (24A434) - 8A299024-C8E9-4F2B-93C9-C2A2CBDB41E3
    State: Ready
    Image Kind: Disk Image
    Signature State: Verified
    Deletable: YES
    Mounting Mode: Disk Image Mount
    Mount Policy: Automatic
    Mounted: YES
    Mount Path: /Library/Developer/CoreSimulator/Volumes/iOS_24A434
    Image Path: /Library/Developer/CoreSimulator/Images/8A299024-C8E9-4F2B-93C9-C2A2CBDB41E3.dmg
    Size: 7.5G
    Bundle Path: /Library/Developer/CoreSimulator/Volumes/iOS_24A434/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS 27.0.simruntime
    Supported Architectures: arm64
iOS 27.2 (24B8117) - FB175DD3-0A36-4CE1-BBB7-C48DE8B8D002
[exit 0, 143 lines]

$ brew cleanup -n | tail -3; brew --cache; du -sh "$(brew --cache)"
Would remove (empty directory): /opt/homebrew/lib/perl5/site_perl
Would remove (empty directory): /opt/homebrew/lib/gio/modules
Would remove (empty directory): /opt/homebrew/lib/gio
/Users/runner/Library/Caches/Homebrew
715M	/Users/runner/Library/Caches/Homebrew
[exit 0, 5 lines]

$ for app in /Applications/*.app; do codesign -dv "$app" 2>&1 | grep -q "=UBF8T346G9" && echo "$app"; done
/Applications/Microsoft Edge.app
/Applications/Microsoft Teams.app
[exit 1, 2 lines]

$ du -hd 1 ~/Library 2>/dev/null | sort -rh | head -20
 16G	/Users/runner/Library
 14G	/Users/runner/Library/Android
1.1G	/Users/runner/Library/Caches
464M	/Users/runner/Library/Application Support
420M	/Users/runner/Library/Developer
207M	/Users/runner/Library/Metadata
133M	/Users/runner/Library/DuetExpertCenter
111M	/Users/runner/Library/Containers
 57M	/Users/runner/Library/IntelligencePlatform
 47M	/Users/runner/Library/Biome
 34M	/Users/runner/Library/Trial
 31M	/Users/runner/Library/Daemon Containers
 30M	/Users/runner/Library/Group Containers
 15M	/Users/runner/Library/HomeKit
 13M	/Users/runner/Library/Shortcuts
7.1M	/Users/runner/Library/Finance
6.5M	/Users/runner/Library/Photos
5.1M	/Users/runner/Library/Weather
4.0M	/Users/runner/Library/AppleMediaServices
3.0M	/Users/runner/Library/Accessibility
[exit 0, 20 lines]

$ du -sh ~/Library/Developer/Xcode ~/Library/Developer/CoreSimulator ~/Library/Android/sdk ~/.android/avd ~/Library/Caches ~/.cache ~/Library/Containers/com.docker.docker ~/.ollama ~/.lmstudio ~/Library/Application\ Support/Claude ~/.npm ~/Library/pnpm ~/.gradle ~/.m2 ~/.cargo ~/go ~/.nvm ~/.pyenv ~/.rbenv /opt/homebrew 2>/dev/null | sort -rh
 14G	/Users/runner/Library/Android/sdk
6.1G	/opt/homebrew
1.1G	/Users/runner/Library/Caches
420M	/Users/runner/Library/Developer/CoreSimulator
 28M	/Users/runner/.cache
172K	/Users/runner/.gradle
104K	/Users/runner/Library/Developer/Xcode
 92K	/Users/runner/.npm
  0B	/Users/runner/.m2
[exit 0, 9 lines]

$ find ~ -type f -size +1G 2>/dev/null | head
[exit 0, 0 lines]

## caches

### Slack
    10.1 MB  ~/Library/Application Support/Slack
     0.0 MB  ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
    10.1 MB  ~/Library/Application Support/Slack
     5.8 MB  ~/Library/Application Support/Slack/GraphiteDawnCache
     2.1 MB  ~/Library/Application Support/Slack/Cache
     2.1 MB  ~/Library/Application Support/Slack/Cache/Cache_Data
     0.6 MB  ~/Library/Application Support/Slack/GPUCache
     0.6 MB  ~/Library/Application Support/Slack/DawnWebGPUCache
     0.6 MB  ~/Library/Application Support/Slack/DawnGraphiteCache
     0.2 MB  ~/Library/Application Support/Slack/Code Cache
     0.1 MB  ~/Library/Application Support/Slack/Code Cache/electron-preload
     0.1 MB  ~/Library/Application Support/Slack/Shared Dictionary
     0.0 MB  ~/Library/Application Support/Slack/Code Cache/js
     0.0 MB  ~/Library/Application Support/Slack/logs/default
     0.0 MB  ~/Library/Application Support/Slack/logs
     0.0 MB  ~/Library/Application Support/Slack/Session Storage
### Discord
   857.6 MB  ~/Library/Application Support/discord
     0.0 MB  ~/Library/Preferences/com.hnc.Discord.plist
   857.6 MB  ~/Library/Application Support/discord
   779.3 MB  ~/Library/Application Support/discord/app-0.0.429
   545.9 MB  ~/Library/Application Support/discord/app-0.0.429/Discord.app
   215.6 MB  ~/Library/Application Support/discord/app-0.0.429/modules
    34.4 MB  ~/Library/Application Support/discord/download-app
    23.8 MB  ~/Library/Application Support/discord/Code Cache
    23.8 MB  ~/Library/Application Support/discord/Code Cache/js
    17.9 MB  ~/Library/Application Support/discord/app-0.0.429/launcher
    11.3 MB  ~/Library/Application Support/discord/Cache
    11.3 MB  ~/Library/Application Support/discord/Cache/Cache_Data
     6.0 MB  ~/Library/Application Support/discord/GraphiteDawnCache
     0.6 MB  ~/Library/Application Support/discord/GPUCache
     0.6 MB  ~/Library/Application Support/discord/DawnWebGPUCache
     0.6 MB  ~/Library/Application Support/discord/DawnGraphiteCache
### Spotify
    60.0 MB  ~/Library/Caches/com.spotify.client
     0.6 MB  ~/Library/WebKit/com.spotify.client
     0.1 MB  ~/Library/HTTPStorages/com.spotify.client
     0.0 MB  ~/Library/Application Support/Spotify
     0.0 MB  ~/Library/Application Support/io.branch/com.spotify.client
     0.0 MB  ~/Library/Preferences/com.spotify.client.plist
     0.0 MB  ~/Library/Application Support/Spotify
     0.0 MB  ~/Library/Application Support/Spotify/PersistentCache
     0.0 MB  ~/Library/Application Support/Spotify/PersistentCache/public.ldb
     0.0 MB  ~/Library/Application Support/Spotify/PersistentCache/Storage
    60.0 MB  ~/Library/Caches/com.spotify.client
    22.3 MB  ~/Library/Caches/com.spotify.client/component_crx_cache
    20.4 MB  ~/Library/Caches/com.spotify.client/WidevineCdm/4.10.3112.0
    20.4 MB  ~/Library/Caches/com.spotify.client/WidevineCdm
     5.8 MB  ~/Library/Caches/com.spotify.client/GraphiteDawnCache
     3.0 MB  ~/Library/Caches/com.spotify.client/Browser
     2.9 MB  ~/Library/Caches/com.spotify.client/Default
     0.6 MB  ~/Library/Caches/com.spotify.client/OptimizationHints/802
     0.6 MB  ~/Library/Caches/com.spotify.client/OptimizationHints
     0.6 MB  ~/Library/Caches/com.spotify.client/Default/GPUCache
     0.6 MB  ~/Library/Caches/com.spotify.client/Default/DawnWebGPUCache
     0.6 MB  ~/Library/Caches/com.spotify.client/Default/DawnGraphiteCache
     0.6 MB  ~/Library/Caches/com.spotify.client/Browser/GPUCache
     0.6 MB  ~/Library/Caches/com.spotify.client/Browser/DawnWebGPUCache
### Teams
    27.0 MB  ~/Library/Containers/com.microsoft.teams2
     2.6 MB  ~/Library/Containers/com.microsoft.teams2.agent
     0.2 MB  ~/Library/Group Containers/UBF8T346G9.com.microsoft.teams
     0.0 MB  ~/Library/Containers/com.microsoft.teams2.respawn
     0.0 MB  ~/Library/Containers/com.microsoft.teams2.notificationcenter
     0.0 MB  ~/Library/Preferences/com.microsoft.teams2.helper.plist
     0.0 MB  ~/Library/Containers/com.microsoft.teams2.widgetextension
     0.0 MB  ~/Library/Application Scripts/UBF8T346G9.com.microsoft.teams
     0.0 MB  ~/Library/Application Scripts/com.microsoft.teams2.widgetextension
     0.0 MB  ~/Library/Application Scripts/com.microsoft.teams2.respawn
     0.0 MB  ~/Library/Application Scripts/com.microsoft.teams2.notificationcenter
     0.0 MB  ~/Library/Application Scripts/com.microsoft.teams2.agent
     0.0 MB  ~/Library/Application Scripts/com.microsoft.teams2
    27.0 MB  ~/Library/Containers/com.microsoft.teams2
    27.0 MB  ~/Library/Containers/com.microsoft.teams2/Data
    27.0 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library
    13.7 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library/Caches
    13.3 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library/Caches/Microsoft/MSTeams/EBWebView
    13.3 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library/Caches/Microsoft/MSTeams
    13.3 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library/Caches/Microsoft
    13.3 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library/Application Support
    13.2 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library/Application Support/Microsoft/MSTeams
    13.2 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library/Application Support/Microsoft
    10.9 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library/Application Support/Microsoft/MSTeams/EBWebView
     0.4 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library/Caches/com.microsoft.teams2
     0.2 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library/Application Support/Microsoft/MSTeams/tfw
     0.1 MB  ~/Library/Containers/com.microsoft.teams2/Data/Library/HTTPStorages/com.microsoft.teams2
     0.2 MB  ~/Library/Group Containers/UBF8T346G9.com.microsoft.teams
     0.2 MB  ~/Library/Group Containers/UBF8T346G9.com.microsoft.teams/Library
     0.2 MB  ~/Library/Group Containers/UBF8T346G9.com.microsoft.teams/Library/Application Support/Logs
     0.2 MB  ~/Library/Group Containers/UBF8T346G9.com.microsoft.teams/Library/Application Support
     0.0 MB  ~/Library/Group Containers/UBF8T346G9.com.microsoft.teams/Library/Preferences
     0.0 MB  ~/Library/Group Containers/UBF8T346G9.com.microsoft.teams/Library/Caches
     0.0 MB  ~/Library/Group Containers/UBF8T346G9.com.microsoft.teams/Library/Application Scripts
### menus that mention a cache
Slack:
     Clear Menu
   Troubleshooting
     Clear Cache and Restart
     Reset App Data…
Discord:
Spotify:
     Clear Menu
   Troubleshooting
     Reset App Data and Restart
Microsoft Teams:
     Clear Menu
### after deleting only the cache folders inside, do they start again and what comes back
trash ~/Library/Application Support/Slack/Cache
trash ~/Library/Application Support/Slack/Code Cache
trash ~/Library/Application Support/Slack/GPUCache
trash ~/Library/Application Support/discord/Cache
trash ~/Library/Application Support/discord/Code Cache
trash ~/Library/Application Support/discord/GPUCache
trash ~/Library/Application Support/discord/Service Worker/CacheStorage
ls: ~/Library/Containers/com.microsoft.teams2: No such file or directory
ls: ~/Library/Group Containers/UBF8T346G9.com.microsoft.teams: No such file or directory
/Applications/Microsoft Teams.app/Contents/MacOS/MSTeams
/Applications/Slack.app/Contents/MacOS/Slack
/Applications/Spotify.app/Contents/MacOS/Spotify
slack:
    10.2 MB  ~/Library/Application Support/Slack
     0.0 MB  ~/Library/Preferences/com.tinyspeck.slackmacgap.plist
discord:
   800.5 MB  ~/Library/Application Support/discord
     0.0 MB  ~/Library/Preferences/com.hnc.Discord.plist
spotify:
    12.1 MB  ~/Library/Caches/com.spotify.client
     0.6 MB  ~/Library/WebKit/com.spotify.client
     0.1 MB  ~/Library/HTTPStorages/com.spotify.client
     0.0 MB  ~/Library/Application Support/Spotify
teams:
    26.9 MB  ~/Library/Containers/com.microsoft.teams2
     2.6 MB  ~/Library/Containers/com.microsoft.teams2.agent
     0.2 MB  ~/Library/Group Containers/UBF8T346G9.com.microsoft.teams
     0.0 MB  ~/Library/Containers/com.microsoft.teams2.respawn

## mole

  /opt/homebrew/etc/bash_completion.d

Mole version 1.77.0
macOS: 27.0.1
  ○ Memoji picker cache · 40.4MB dry
  ○ Apple Media Services cache · 6 items, 4.4MB dry
  ○ Parsecd cache · 15 items, 17.6MB dry

➤ Browsers
  ✓ Nothing to clean

➤ Cloud & Office
  ✓ Nothing to clean

➤ Developer tools
  ○ npm cache · would clean
  ○ npm cache directory · 3 items, 82KB dry
  ○ npm logs · 4 items, 16KB dry
  ○ Corepack cache · would clean
  ○ pip cache · would clean
  ○ Azure CLI logs · 8KB dry
  ⊙ Android NDK versions · 3 · 27.3.13750724 and 28.2.13676358 besides 29.0.14206865 · ~/Library/Android/sdk/ndk
  ○ Xcode Simulator system cache · would remove 1 entries (25KB)
  ○ Android SDK cache · 42 items, 3.8MB dry
  ○ Clang module cache · 167.5MB dry
  ○ Simulator cache · 4KB dry
  ○ CoreSimulator logs · 201KB dry
  ○ Homebrew cache · 6 items, 697.0MB dry

➤ Apps & utilities
  ✓ Nothing to clean

➤ Virtualization
  ✓ Nothing to clean

➤ Application Support
  ✓ Nothing to clean

➤ App leftovers
  ✓ Nothing to clean

➤ Apple Silicon updates
  ✓ Nothing to clean

➤ Device backups & firmware
  ✓ Nothing to clean

➤ Time Machine
  ✓ Nothing to clean

➤ Large files
  ✓ Nothing to clean

➤ Project artifacts
  ✓ Nothing to clean


======================================================================
Dry run complete - no changes made
Potential space: 1.64GB · 227 items
Detailed file list: /Users/runner/.config/mole/clean-list.txt
Skipped in this preview · Discord, Slack
======================================================================

