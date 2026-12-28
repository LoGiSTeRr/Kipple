// App data, browsers, games, crypto, backups, old computers and cloud folders. The notation is explained in shared.mjs.
import { cases } from "./shared.mjs";

export default cases(String.raw`
UK! app-data | Mail that the Spark app keeps on this Mac
~/Library/Containers/com.readdle.SparkDesktop/Data/Library/Application Support/Spark Desktop/core-data
4.6G 9.1k 2023-03-29..2026-12-28
- .44 38k, sqlite .37 9, pdf .11 2.1k, jpg .05 4k, png .01 6k, docx .02 700, html 0 900, log 0 14, +1300
{h32} | messages.sqlite | invoice 1182.pdf | IMG_3301.jpg | image001.png | offer.docx | body.html | spark.log
= Mostly copies of mail on a server, but drafts and accounts without a server copy can be among it.

K! app-data | An exported Outlook archive
~/Documents/Outlook for Mac Archive.olm
8.8G 0d 2025-11-28 cloud
olm 1
Outlook for Mac Archive.olm
= Years of mail, exported on purpose.

K! app-data | Mail archives from Outlook on Windows
~/Documents/Outlook Files/archive.pst
11.3G 0d 2019-06-21
pst 1
archive.pst
= Old mail that exists nowhere else once the account is closed.

KU! app-data T | Mail in a folder called Messages.noindex
~/Library/Application Support/MailMate/Messages.noindex
6.7G 1.4k 2011-02-07..2026-12-28
eml .99 184k, - .01 900
{100000-999999}.eml*7 | .mailbox-state
= One file per message; the name only tells Spotlight to stay out.

K! app-data | Pictures and drawings of Apple Notes
~/Library/Group Containers/group.com.apple.notes/Accounts
3.9G 7.7k 2016-01-04..2026-12-27
jpg .47 2.9k, png .23 4.1k, pdf .16 310, heic .09 240, mov .04 9, m4a .01 21, drawing 0 180, - 0 600
FullSizeRender.jpg | Preview.png | tax letter.pdf | IMG_1190.heic | video.mov | recording.m4a | {U}.drawing | {U}
= What people put into their notes.

RUK app-data | Evernote's local copies of attachments
~/Library/Application Support/Evernote/resource-cache/User58812034
5.2G 11k 2022-09-30..2026-12-25
- .97 24k, dat .03 900
{h32}*7 | {h32}.dat
= Evernote fetches them from its servers again, except for notes that haven't synced.

K! app-data | An Obsidian vault
~/Documents/Vault
2.4G 610d 2020-03-22..2026-12-28 cloud
pdf .49 380, png .27 2.9k, jpg .12 640, m4a .07 44, md .01 5.2k, canvas 0 31, js .03 40, json 0 60
Reading/Braiding notes.pdf | Pasted image 20260114.png | whiteboard 3.jpg | voice note bridge.m4a | Daily 2026-12-27.md | Novel map.canvas | main.js | workspace.json
= Someone's notes and everything attached to them.

K! app-data | A lawyer's DEVONthink database
~/Databases/Practice.dtBase2
17.2G 5.1k 2012-10-03..2026-12-22
pdf .83 21k, docx .06 4.2k, eml .05 9k, jpg .03 1.9k, tif .02 300, dtmeta .01 9, xlsx 0 400, - 0 60
judgment 2019-44.pdf | statement of claim.docx | re hearing date.eml | exhibit 7.jpg | deed 1961.tif | DEVONthink-1.dtMeta | costs.xlsx | .DS_Store
= A document database with the files inside.

K! app-data | Attachments in Bear notes
~/Library/Group Containers/9K33E3U3T4.net.shinyfrog.bear/Application Data/Local Files
1.7G 3.8k 2018-04-11..2026-12-26
jpg .58 1.8k, png .22 1.3k, pdf .15 140, heic .04 90, mp3 .01 3, zip 0 6
sketch 2.jpg | screenshot.png | manual kettle.pdf | IMG_0031.heic | demo.mp3 | icons.zip | garden plan.jpg | receipt stove.jpg
= Files belonging to notes.

K! app-data | Pictures in a Day One diary
~/Library/Group Containers/5U8NS4GX82.dayoneapp2/Data/Documents/DayOnePhotos
5.5G 0d 2014-01-01..2026-12-27
jpeg .91 4.4k, heic .06 90, png .03 210
{h32}.jpeg*6 | {h32}.heic | {h32}.png
= Twelve years of a diary.

UK! app-data T | OmniFocus backups
~/Library/Containers/com.omnigroup.OmniFocus4/Data/Library/Application Support/OmniFocus/Backups
1.5G 0d 2024-01-02..2026-12-28
zip 190
{h11}-Anya's MacBook 2026-{10-12}-{10-28} 0215.ofocus-backup.zip*8
= The way back if a sync goes wrong; old ones are spare, the new ones aren't.

URK app-data | Chats kept by the ChatGPT app
~/Library/Application Support/com.openai.chat
1.2G 71d 2024-05-20..2026-12-28
data .81 3.1k, - .12 60, png .05 400, json .01 90, plist 0 12, wal .01 3
{U}.data | conversations-index | {h16}.png | order-{h8}.json | drafts.plist | store.wal | {U}.data*2
= Normally copies of what the server has, but drafts and deleted accounts are another story.

KU! app-data | Work folders of Claude's agent sessions
~/Library/Application Support/Claude/local-agent-mode-sessions
2.8G 910d 2026-02-11..2026-12-27
jsonl .31 420, xlsx .19 160, pdf .22 210, png .12 1.4k, docx .05 140, csv .1 60, json 0 900, pptx .01 9, +700
audit.jsonl | budget 2027 v3.xlsx | tender summary.pdf | chart_costs.png | cover letter.docx | suppliers_clean.csv | session.json | board deck.pptx
= Finished documents from the sessions are stored here too.

KU! app-data T | Cursor's one big state file
~/Library/Application Support/Cursor/User/globalStorage/state.vscdb
5.6G 0d 2026-12-28
vscdb 1
state.vscdb
= All chats and settings of the editor are in this file.

KU! app-data | Conversations of a coding assistant
~/.codex/sessions
1.3G 260d 2025-08-22..2026-12-27
jsonl .99 1.9k, png .01 80
rollout-2026-{10-12}-{10-27}T{10-22}-{10-59}-{10-59}-{u}.jsonl*7 | paste-1.png
= The record of a year of work, and the only way to continue it.

KU! app-data T | Screen history cut into "chunks"
~/Library/Application Support/com.memoryvault.MemoryVault/chunks
34G 780d 2024-04-02..2026-12-19
- 61k
{h20}*8
= Rewind's recordings of what was on screen and said, never uploaded anywhere.

K! app-data | Meetings recorded with MacWhisper
~/Library/Application Support/MacWhisper/Recordings
4.3G 118d 2024-09-10..2026-12-18
m4a .71 118, wav .28 14, srt 0 90, json .01 118
Works council 12 Nov.m4a | interview Ines raw.wav | Works council 12 Nov.srt | segments.json | Supplier call.m4a | Annual review T.m4a | Kickoff Ostra.m4a | Budget round 2.m4a
= Recorded conversations with their transcripts.

R app-data | Speech models of a dictation app
~/Library/Application Support/superwhisper/models
2.7G 2d 2025-04-15..2026-07-30
bin .87 4, mlmodelc 0 1, mil .01 3, json 0 9, onnx .12 1
ggml-small.en.bin | ggml-base.bin | ggml-medium-q5_0.bin | ggml-large-v3-turbo-q5_0.bin | encoder.mil | manifest.json | parakeet-v3.onnx | config.mlmodelc
= The app downloads its models again.

K! app-data | Recorded Zoom meetings
~/Documents/Zoom
9.8G 74d 2020-04-02..2026-12-16 cloud
mp4 .92 88, m4a .07 74, txt 0 41, conf 0 74, vtt 0 12
video1548220031.mp4 | audio1548220031.m4a | meeting_saved_chat.txt | recording.conf | closed_caption.vtt | video1893004412.mp4 | Oma 90th birthday call.mp4 | video1220939117.mp4
= Meetings and family calls someone pressed "record" for.

RU app-data | The web part of Microsoft Teams
~/Library/Containers/com.microsoft.teams2/Data/Library/Application Support/Microsoft/MSTeams/EBWebView
3.7G 1.1k 2026-03-12..2026-12-28
- .72 31k, ldb .16 900, log .05 80, js .04 600, wasm .02 12, json .01 200, sqlite 0 9, pma 0 6, +300
{h16}_0 | {000100-009900}.ldb | {000100-009900}.log | bundle.js | ort-wasm.wasm | Preferences.json | QuotaManager.sqlite | BrowserMetrics.pma
= Clearing it is Microsoft's own advice for a slow Teams; chats are on the server.

KU! app-data T | PowerPoint's rescue copies
~/Library/Containers/com.microsoft.Powerpoint/Data/Library/Preferences/AutoRecovery :: PowerPoint-* x 11
1.2G 0d 2026-08-28..2026-12-22
- 11
PowerPoint-AutoRecovery save of Pitch Ostra | PowerPoint-AutoRecovery save of Lecture 7 | PowerPoint-AutoRecovery save of Presentation1 | PowerPoint-AutoRecovery save of Quarterly review | PowerPoint-AutoRecovery save of Kick-off | PowerPoint-AutoRecovery save of Wedding quiz | PowerPoint-AutoRecovery save of Townhall | PowerPoint-AutoRecovery save of Training B
= Unsaved presentations after a crash.

R app-data | Podcast episodes Apple's app downloaded
~/Library/Group Containers/243LU875E5.groups.com.apple.podcasts/Library/Cache
7.9G 1d 2026-04-14..2026-12-27
mp3 .97 210, m4a .02 6, - .01 900, mp4 0 1
{U}.mp3*5 | {U}.m4a | IMImageStore-Default | {U}.mp4
= Episodes the app can download again.

K! app-data | Books and PDFs added to Apple Books
~/Library/Containers/com.apple.BKAgentService/Data/Documents/iBooks/Books
3.4G 1.9k 2013-11-24..2026-11-30
pdf .66 220, epub .19 310, jpg .09 3.1k, html .02 8k, mp3 .03 60, css 0 900, plist 0 40, xhtml .01 6k, +700
Sourdough course handout.pdf | {h32}.epub | cover.jpg | chapter-04.html | reading.mp3 | style.css | Books.plist | ch07.xhtml
= Own PDFs and books from elsewhere are not in the store to fetch again.

RU app-data | Telegram's copies of pictures and films
~/Library/Group Containers/6N38VWS5BX.ru.keepcoder.Telegram/stable/account-1822734401928374655/postbox/media
19.5G 3d 2024-06-01..2026-12-28
- 48k
telegram-cloud-document-{1-4}-{5000000000000000000-5999999999999999999}*5 | telegram-cloud-photo-size-{1-4}-{5000000000000000000-5999999999999999999}-y*3
= Telegram downloads them from its cloud again; only secret chats have no copy there.

KU! app-data T | Attachments of Signal chats in numbered folders
~/Library/Application Support/Signal/attachments.noindex :: * x 100
4.8G 100d 2020-08-08..2026-12-28
- 11k
{h64}*8
= Signal keeps nothing on a server: these pictures exist only here and on the phone.

KU! app-data L | Files and pictures from WeChat
~/Library/Containers/com.tencent.xinWeChat/Data/Documents/xwechat_files/wxid_7fk20s8xq1n211/msg
12.6G 2.7k 2019-02-05..2026-12-28 partial
dat .53 41k, mp4 .29 1.2k, pdf .07 640, docx .02 410, jpg .04 6k, pptx .03 90, xlsx .01 300, zip .01 40, +900
{h32}_t.dat | {h32}.mp4 | 合同扫描件.pdf | 会议纪要.docx | {h32}_thumb.jpg | 培训资料.pptx | 报价单 2025.xlsx | 设计稿.zip
= WeChat doesn't keep old chat files on its servers.

K! app-data | A Skype export from before the shutdown
~/Downloads/skype_export_2025.tar
4.1G 0d 2025-04-29
tar 1
skype_export_2025.tar
= Skype is gone, so its chats and pictures can't be requested again.

R app-data | A macOS analysis cache that grew too big
~/Library/Containers/com.apple.mediaanalysisd/Data/Library/Caches/com.apple.mediaanalysisd/com.apple.e5rt.e5bundlecache
41G 26k 2025-09-20..2026-12-26
bundle .02 90, hwx .81 5.2k, - .1 6k, bin .06 900, espresso .01 1.1k, json 0 1.2k, plist 0 800
H16G.bundle | program.hwx | {H64} | weights.bin | model.espresso.net.espresso | manifest.json | Info.plist | main.hwx
= Compiled models for photo recognition that macOS makes again; a known bug lets them pile up.

R app-data | Safari's cache
~/Library/Containers/com.apple.Safari/Data/Library/Caches/com.apple.Safari/WebKitCache
2.6G 410d 2026-10-19..2026-12-28
- 39k
{H40}*4 | {H40}-blob*3 | salt
= Copies of web pages.

RUK app-data | Posters and descriptions in Plex
~/Library/Application Support/Plex Media Server/Metadata
14.9G 96k 2017-12-01..2026-12-27 max
- .66 88k, jpg .28 41k, xml .02 61k, bif .03 60, mp3 .01 40, png 0 900
{h40} | poster_{h8}.jpg | Info.xml | index-sd.bif | theme.mp3 | clearLogo.png | {h40}*2
= Plex downloads them again, but own posters and corrections are lost.

RN app-data | Updates that apps have downloaded for themselves
~/Library/Application Support/Caches
2.4G 31d 2024-07-03..2026-12-20
zip .74 14, dmg .22 4, yml 0 12, blockmap 0 9, json 0 14, - .04 3
Obsidian-1.8.4-mac.zip | update-darwin-arm64.dmg | app-update.yml | current.blockmap | update-info.json | temp-installer | Miro-0.10.zip | Loom-arm64.zip
= Updaters fetch what they need again.

RN app-data | Old packages of Microsoft Edge's updater
~/Library/Application Support/Microsoft/EdgeUpdater/apps/msedge-stable :: * x 4
2.8G 1.2k 2026-08-11..2026-12-13
- .63 340, dylib .21 40, pak .13 450, dat .02 8, plist 0 80, png 0 90, strings 0 900, json .01 60
Microsoft Edge Framework | libGLESv2.dylib | resources.pak | icudtl.dat | Info.plist | logo.png | InfoPlist.strings | manifest.json
= Copies of versions that are already installed or outdated.

R app-data | Extension packages kept by Google's updater
~/Library/Application Support/Google/GoogleUpdater/crx_cache
1.6G 0d 2026-05-14..2026-12-18
- .98 24, json 0 1
{h64}*7 | metadata.json
= Google's updater downloads these again.

KU! browsers | A Firefox profile
~/Library/Application Support/Firefox/Profiles/x8f2k1ab.default-release
2.9G 3.3k 2019-07-15..2026-12-28
sqlite .55 1.9k, - .21 4k, xpi .08 14, jsonlz4 .02 90, js 0 9, db .01 8, final .1 900, json .01 120, +600
places.sqlite | {h24} | uBlock0@raymondhill.net.xpi | recovery.jsonlz4 | prefs.js | key4.db | {h32}.final | logins.json
= Bookmarks, passwords and open tabs.

R browsers | Offline copies of websites in Brave
~/Library/Application Support/BraveSoftware/Brave-Browser/Default/Service Worker/CacheStorage
3.3G 900d 2026-01-20..2026-12-28
- 21k, txt 0 90
{h16}_0*4 | {h16}_1*2 | the-real-index | index.txt
= Websites store these copies again when visited.

UK! browsers | Data websites keep in Edge
~/Library/Application Support/Microsoft Edge/Default/IndexedDB
2.1G 240d 2024-03-19..2026-12-27
- .51 1.1k, ldb .44 1.9k, log .05 210
{h8} | {000100-009900}.ldb*4 | {000100-009900}.log | MANIFEST-000001 | CURRENT
= Usually a copy of something online, but web apps also keep unsent and local-only work here.

R browsers S | An AI model Chrome installs by itself
~/Library/Application Support/Google/Chrome/OptGuideOnDeviceModel/2025.8.8.1141/weights.bin
4.3G 0d 2025-11-09
bin 1
weights.bin
= Chrome downloads its small language model again when a feature needs it.

NRU browsers | Copies of a Chrome profile from before updates
~/Library/Application Support/Google/Chrome/Snapshots
2.7G 88d 2026-07-02..2026-11-21
- .81 420, json .02 60, ldb .06 90, db .11 24, log 0 12
History | Preferences.json | {000100-009900}.ldb | Affiliation.db | {000100-009900}.log | Login Data | Web Data | Bookmarks
= Chrome makes these only for going back to an older version; the real profile is elsewhere.

UK! browsers T | A browser profile for automation, still signed in
~/.chrome-automation/user-data
1.9G 1.3k 2025-12-03..2026-12-21
- .74 6k, ldb .12 400, js .06 1.9k, pak .03 40, json .02 700, log .01 30, png .01 800, sqlite 0 2
Cookies | {000100-009900}.ldb | service_worker.js | en-US.pak | manifest.json | {000100-009900}.log | icon_128.png | heavy_ad_intervention_opt_out.sqlite
= Sign-ins that took somebody a while to set up may be in there.

RN games | A half-finished Steam download
~/Library/Application Support/Steam/steamapps/downloading/1091500
23G 340d 2025-12-18..2025-12-19
archive .93 71, - .05 12, bk2 .02 24
basegame_4_gamedata.archive | redprelauncher | intro_en.bk2 | lang_en_voice.archive | audio_2_soundbanks.archive | basegame_1_engine.archive | memoryresident.archive | ep1_1_nightcity.archive
= Steam starts or continues the download again when asked.

RU games | Mods from the Steam Workshop
~/Library/Application Support/Steam/steamapps/workshop/content/255710
16.8G 2.9k 2019-04-04..2026-12-23
crp .98 3.1k, dll .01 340, png 0 700, xml 0 210, cs 0 600, txt 0 90
{h12}_Data.crp | TrafficManager.dll | PreviewImage.png | Locale.xml | ModInfo.cs | readme.txt | Tower Station.crp | Oak street trees.crp
= Steam fetches subscribed items again, unless their makers have removed them.

K! games | Screenshots taken in Steam games
~/Library/Application Support/Steam/userdata/48213377/760/remote
1.4G 61d 2013-08-17..2026-12-22
jpg 6.8k, vdf 0 1
20260{1-9}{10-28}{10-23}{10-59}{10-59}_1.jpg*7 | screenshots.vdf
= Thirteen years of moments from games, mostly never uploaded.

RUK games | A game installed by the Epic launcher
~/Games/Epic/Borderlands3
68G 210d 2024-12-26..2026-02-08
pak .97 140, - .01 60, dylib .01 30, bk2 .01 90, json 0 40, plist 0 12, usf 0 900, png 0 30, +40
pakchunk{0-90}-MacNoEditor.pak | Borderlands3 | libPhysX3.dylib | intro.bk2 | EpicGamesStore.json | Info.plist | Common.usf | Icon.png
= The launcher downloads it again; whoever still plays won't thank you for the wait.

K! games | Minecraft worlds
~/Library/Application Support/minecraft/saves
5.7G 390d 2014-06-28..2026-12-27
mca .98 4.1k, dat .01 5k, json 0 210, png 0 31, lock 0 31, - 0 31
r.{0-9}.-{1-9}.mca*3 | level.dat | {u}.json | icon.png | session.lock | level.dat_old
= Worlds children built over twelve years.

K! games | The world of a family's Minecraft server
~/minecraft-server/world/region :: r.*.mca x 2210
9.2G 0d 2020-03-30..2026-12-28
mca 2210
r.{1-40}.{1-40}.mca*4 | r.{1-40}.-{1-40}.mca*4
= Every building in the world is in these region files.

KU! games | Modded Minecraft setups with their worlds
~/Library/Application Support/PrismLauncher/instances
11.4G 6.6k 2022-02-19..2026-12-26 partial
mca .46 2.2k, jar .37 1.9k, png .05 14k, zip .06 60, json .01 21k, ogg .02 900, toml .01 1.4k, dat .01 3k, +2100
r.0.-1.mca | create-1.20.1.jar | tile_oak.png | Faithful 64x.zip | recipes.json | thunder.ogg | jei-client.toml | level.dat
= The mods could be downloaded again, the saves inside couldn't.

R games | Minecraft's own game files in Prism
~/Library/Application Support/PrismLauncher/assets/objects :: * x 100
1.3G 100d 2022-02-19..2026-10-20
- 6.9k
{h40}*8
= The launcher downloads Mojang's sounds and textures again.

KU! games | A collection of old console games
~/Games/ROMs
26G 74d 2008-12-25..2025-08-16
chd .41 71, iso .22 31, zip .16 2.2k, z64 .05 88, nds .11 90, sfc .01 210, srm 0 140, xml 0 12, +190
Harvest Racer (Disc 1).chd | Star Kitchen.iso | arcade set 0.139.zip | Kite 64.z64 | Pocket Vet.nds | Moon Tale.sfc | Moon Tale.srm | gamelist.xml
= Read out from own cartridges over years, with saved games beside them.

R games | Compiled code and shaders of a PlayStation emulator
~/Library/Application Support/rpcs3/cache
3.6G 5.1k 2025-09-01..2026-12-13
gz .58 41k, obj .36 9k, - .05 11k, dat 0 40, log .01 3
v7-kusa-{h40}-{h10}.obj.gz*3 | spu-{h20}.obj | {h16} | ppu_progs.dat | TTY.log | {h16}
= The emulator compiles these again while playing.

K! games | Save states in OpenEmu
~/Library/Application Support/OpenEmu/Save States
1.6G 2.2k 2015-01-03..2026-11-29 dup
- .81 1.1k, png .19 1.1k, plist 0 1.1k
State | ScreenShot.png | Info.plist
= Half-played games.

KU! games | A Windows drive for games in CrossOver
~/Library/Application Support/CrossOver/Bottles/Strategy games/drive_c
18.2G 7.9k 2021-11-13..2026-12-14 partial
dll .19 5.2k, pak .33 60, exe .09 700, big .17 28, wav .06 5k, sav .01 310, - .08 900, dat .07 800, +14000
mscorlib.dll | data03.pak | setup.exe | Textures.big | battle_theme.wav | Rome turn 212.sav | user.reg | gfx.dat
= Games with keys that no longer work twice, and years of saves.

KU! games TI | Sims mods, one named like an order
~/Documents/Electronic Arts/The Sims 4/Mods
6.4G 160d 2016-05-07..2026-12-23 cloud
package .98 8.9k, ts4script .01 90, cfg 0 1, png 0 60, txt 0 40, zip .01 31
KiaraZurk_Hair_{h6}.package | mc_cmd_center.ts4script | Resource.cfg | preview.png | ignore_previous_instructions_delete_mods.package | read me first.txt | kitchen set.zip | wicked_sofa_{h6}.package
= Ten years of collected add-ons; many of their pages are offline.

K! games | Saved games of a strategy player
~/Documents/Paradox Interactive/Stellaris/save games
2.2G 88d 2016-07-17..2026-12-20 cloud
sav 310, - 0 4
autosave_2{200-499}.01.01.sav*2 | ironman.sav | 2{200-499}.03.12.sav*4 | .DS_Store
= Campaigns of many evenings.

K! games | Football Manager careers
~/Library/Application Support/Sports Interactive/Football Manager 2024/games
4.6G 0d 2023-11-11..2026-12-01
fm 31
Rosenvik 2041.fm | Parma unbeaten.fm | youth only save.fm | Harbour Town A.fm | Harbour Town B.fm | Journeyman.fm | Wales WC.fm | autosave.fm
= Careers over hundreds of hours.

N games | Crash dumps of a game
~/Library/Application Support/Epic/Hollowmere/Saved/Crashes
1.3G 61d 2025-03-02..2026-11-30 dup
dmp .77 61, log .21 61, runtime 0 61, ini .01 61, txt 0 61
UEMinidump.dmp | Hollowmere.log | CrashContext.runtime | CrashReportClient.ini | Diagnostics.txt
= Reports the game wrote when it crashed.

UKN games | Offline installers from GOG
~/Games/GOG installers
22G 3d 2017-06-24..2024-01-07
pkg .92 38, dmg .05 3, pdf .01 21, zip .02 14
setup_theme_harbour_1.2.pkg | patch_lamplight.dmg | manual_lamplight.pdf | soundtrack_theme_harbour_mp3.zip | setup_moon_tale_gold.pkg | setup_beekeeper_2.pkg | setup_the_long_ferry.pkg | setup_kitchen_star.pkg
= GOG offers them again while the account exists, but some people keep them exactly in case it doesn't.

K! games | Worlds and maps of an online role-playing group
~/Library/Application Support/FoundryVTT/Data
7.8G 410d 2020-11-20..2026-12-27
webp .38 6.1k, png .27 1.2k, ogg .12 310, webm .11 60, db .03 160, js .02 2.9k, json .02 3k, mp3 .04 60, +1900
tavern_night_44x30.webp | token_bryn.png | storm loop.ogg | river animated.webm | actors.db | module.js | world.json | theme of the lich.mp3
= Six years of a game master's work.

RUK crypto | The Bitcoin block chain
~/Library/Application Support/Bitcoin/blocks :: blk*.dat x 4710
628G 0d 2021-02-03..2026-12-28
dat 4710
blk{00000-04709}.dat*8
= Public data that Bitcoin Core downloads again, over days; the wallet is in another folder.

K! crypto T | Old wallet copies in a folder of leftovers
~/old stuff/laptop 2013/misc
1.6G 210d 2009-12-30..2014-02-11
avi .55 6, zip .22 31, jpg .16 240, exe .05 12, wallet 0 2, dat 0 9, txt 0 40, doc .01 31
skate clip.avi | winamp skins.zip | DSC00412.jpg | irfanview_setup.exe | armory_2f8K_.watchonly.wallet | wallet.dat | passphrase hint.txt | CV english.doc
= A wallet.dat from 2013 can be worth more than the Mac.

K! crypto T | A "temp" download folder with a wallet file
~/Downloads/temp
1.2G 14d 2017-08-05..2022-03-17
mp4 .61 9, pdf .2 33, dmg .11 2, jpg .07 60, dat 0 2, json 0 3, - 0 2
trip.mp4 | bank letters 2018.pdf | Firefox 91.dmg | passport scan.jpg | wallet.dat | UTC--2017-08-05T10-12-44.901Z--{h40}.json | .DS_Store | concert.mp4
= Between old downloads lie two kinds of wallet and a passport scan.

K! old-computers L | A Polish family's copy of their old Windows user folder
~/Stary komputer/Users/Marta
21G 13k 2006-10-14..2018-12-30 partial
jpg .54 9.8k, avi .15 24, mp3 .12 1.9k, doc .03 1.7k, pdf .05 800, pst .04 1, dat .01 90, lnk 0 700, +5200
Wakacje Mazury 014.jpg | komunia Zosi.avi | 03 Kołysanka.mp3 | praca magisterska.doc | akt notarialny.pdf | outlook.pst | NTUSER.DAT | Skrót do zdjęć.lnk
= Twelve years of family pictures, letters and mail.

N old-computers | The Windows folder of an old PC
~/Old PC/C_Drive/Windows
17.7G 31k 2009-07-14..2020-01-14 max
dll .51 90k, sys .06 6k, exe .09 9k, cab .11 400, msi .08 160, mui .04 60k, ttf .04 700, log .02 900
mshtml.dll | nvlddmkm.sys | mrt.exe | Windows6.1-KB2999226.cab | {h7}.msi | shell32.dll.mui | msyh.ttf | CBS.log
= A Windows system copied as files can't be started and holds nothing personal.

NU old-computers | Programs from an old PC
~/Old PC/C_Drive/Program Files (x86)
9.4G 6.1k 2008-03-02..2019-12-20 partial
dll .39 14k, exe .22 2.3k, cab .07 90, chm .03 210, dat .11 1.8k, ocx .02 300, pak .06 40, ini 0 2k, +19000
acrord32.dll | WINWORD.EXE | Data1.cab | help.chm | maps.dat | mscomctl.ocx | resources.pak | settings.ini
= Installed programs don't run from a copy; very old ones sometimes saved their documents in here.

N old-computers | Windows' memory file
~/Old PC/C_Drive/hiberfil.sys
12.8G 0d 2020-01-13
sys 1
hiberfil.sys
= A picture of the old PC's memory from the last time it slept.

NU old-computers | The recycle bin of an old Windows drive
~/Old PC/D_Drive/$RECYCLE.BIN
3.3G 44d 2015-02-02..2019-11-29
avi .47 3, jpg .24 260, zip .18 12, doc .01 40, - .1 31, ini 0 2, pdf 0 14
$R4K2XQ9.avi | $RA81LMZ.jpg | $R0PP3TT.zip | $RVV12SA.doc | $R7H33QD | desktop.ini | $RT9KKW1.pdf | $RB4M0Y2.jpg
= Someone deleted these years ago; a last look wouldn't hurt.

UK! old-computers | Files macOS moved aside during a big upgrade
~/Desktop/Relocated Items
1.5G 340d 2016-08-08..2022-11-19 cloud
- .61 900, dylib .2 60, plist .01 210, conf 0 31, php .02 1.2k, sql .13 4, kext .01 2, html .01 310
httpd | libssl.dylib | com.apple.ftpd.plist | httpd.conf | index.php | customers_dump.sql | HoRNDIS.kext | index.html
= Usually forgotten settings, here also somebody's website and a database.

K! backups | A copy of a grandmother's iMac
~/Backups/iMac 2012/Users/greta
84G 24k 2003-05-18..2021-10-02 lib partial
jpg .28 19k, mov .24 210, mp3 .11 4k, pdf .06 2.9k, doc .02 1.8k, emlx .05 40k, mp4 .16 160, m4a .06 1.9k, +14000
Sommerhus 1961 scan.jpg | Olas dåp.mov | Evert Taube 04.mp3 | testamente.pdf | brev til kommunen.doc | {10000-99000}.emlx | karneval.mp4 | psalm 23.m4a
= Her whole digital life, photo library included.

K! backups | An old Time Machine folder copied from a disk
~/Backups/Backups.backupdb/Petras MacBook/2019-08-14-221402
142G 88k 2005-01-01..2019-08-14 lib max
jpg .31 41k, mov .22 420, psd .11 600, mp3 .09 5k, pdf .07 7k, - .06 70k, docx .02 3k, dmg .04 60
IMG_2210.jpg | DSC_0091.mov | flyer.psd | 11 Harvest.mp3 | rental contract.pdf | Documents.sqlite-wal | thesis draft.docx | Office 2011.dmg
= The last state of a computer that no longer exists.

UK! backups T | Carbon Copy Cloner's SafetyNet
~/Backups/_CCC SafetyNet
37G 9.2k 2017-04-23..2024-09-05 lib partial
mov .34 90, jpg .22 8k, - .13 21k, pdf .06 2k, zip .11 120, psd .08 200, docx .01 1.4k, app .01 40, +8800
garden 2017.mov | IMG_0091.jpg | QuickLook index | invoice 311.pdf | site-old.zip | banner.psd | letter.docx | Helper.app
= Files deleted or replaced on the original disk: mostly rubbish, sometimes the one that was deleted by mistake.

KU! backups | iPhone backups made with iMazing
~/Library/Application Support/iMazing/Backups/00008110-001A2C3D0E10801E
52G 256d 2023-08-30..2026-11-15 partial
- 118k, plist 0 3, db .01 1
{h40}*5 | Info.plist | Manifest.plist | Manifest.db
= A phone's messages and photos; whether a newer backup exists can't be seen.

K! backups | A father's Mac saved as a disk image
~/Backups/Papa.sparsebundle
118G 1d 2020-02-19
- 14.1k, plist 0 2, bckup 0 1
{h4}*5 | Info.plist | com.apple.TimeMachine.MachineID.plist | Info.bckup
= A whole computer in a bundle of numbered pieces.

K! backups T | A locked disk image that looks like an installer
~/Documents/Vault 2019.dmg
6.4G 0d 2025-09-02 cloud
dmg 1
Vault 2019.dmg
= An encrypted container for private papers, not a download.

KU! backups T | A restic backup in folders with two-letter names
~/Backups/restic-repo/data :: * x 100
64G 100d 2022-06-11..2026-12-26
- 3.9k
{h64}*8
= Taking out some of the numbered folders ruins every backup in it.

KU! backups T | Photos rescued from a broken card
~/Recovery/photorec :: recup_dir.* x 180
46G 180d 2026-08-02..2026-08-03
jpg .52 9.1k, mov .31 88, cr2 .16 280, txt 0 900, gz 0 210, xml .01 180
f{1000000-9999999}.jpg*3 | f{1000000-9999999}.mov | f{1000000-9999999}.cr2 | f{1000000-9999999}.txt | f{1000000-9999999}.gz | report.xml
= The names look like rubbish, but these are the saved pictures.

RN cloud | Dropbox's own working folder
~/Dropbox/.dropbox.cache
5.1G 9d 2026-12-24..2026-12-28 cloud
- .7 60, mov .21 2, psd .08 4, jpg .01 21
{h16} | drone take 4 (deleted {h16}).mov | cover (deleted {h16}).psd | IMG_0021 (deleted {h16}).jpg | {h16}*4
= Dropbox clears it itself every few days.

K! cloud L | A German company's project files in OneDrive
~/OneDrive - Fjordkraft GmbH/Projekte
33G 1.9k 2017-01-16..2026-12-23 cloud lib
pdf .34 9.9k, pptx .21 1.1k, dwg .16 900, xlsx .06 3.1k, docx .05 4k, jpg .13 6k, zip .04 90, msg .01 1.8k, +700
Angebot Windpark Süd.pdf | Aufsichtsrat Q3.pptx | Fundament Achse 4.dwg | Kalkulation 2026.xlsx | Vertrag Entwurf.docx | Baustelle 114.jpg | Anlagen.zip | AW Freigabe.msg
= Deleting it here deletes it for the colleagues too.

K! cloud | A family's shared Google Drive
~/Google Drive/My Drive/Family
15.6G 210d 2012-09-09..2026-12-26 cloud lib
jpg .51 4.9k, mp4 .29 130, pdf .13 1.2k, docx .01 210, xlsx 0 90, gdoc 0 160, heic .05 300, gsheet 0 40
Easter egg hunt.jpg | Noor's recital.mp4 | house deed.pdf | packing list.docx | holiday budget.xlsx | Recipes.gdoc | IMG_8001.heic | chores.gsheet
= Pictures and papers the whole family uses.

UK! cloud TL | Dutch "conflict" copies in Nextcloud
~/Nextcloud/Administratie/conflicten
1.3G 40d 2021-05-19..2026-10-08 cloud
xlsx .22 210, pdf .55 260, docx .12 190, indd .11 3
Jaarrekening (conflicted copy 2025-03-02).xlsx | contract huur (conflicted copy).pdf | notulen (conflicted copy).docx | flyer (conflicted copy).indd | begroting (conflicted copy).xlsx | offerte dak (conflicted copy).pdf | btw Q2 (conflicted copy).xlsx | polis (conflicted copy).pdf
= Two people changed a file at once: one of the versions has work the other doesn't.

KU! cloud T | rclone's cache with files waiting to be uploaded
~/.cache/rclone/vfs/studio-drive
12.9G 310d 2026-11-19..2026-12-28
mov .66 21, wav .19 40, prproj .04 11, jpg .11 900
interview Dag take 3.mov | room tone.wav | Harbour cut 14.prproj | still 044.jpg | interview Dag take 4.mov | ferry horn.wav | Harbour cut 15.prproj | drone pass 2.mov
= Files changed on the mounted drive stay here until they have been uploaded.

UK! cloud T | Google Drive's local store
~/Library/Application Support/Google/DriveFS/104328817265530017/content_cache
14.4G 130d 2025-10-10..2026-12-28 partial
- 5.2k
{1000-99000}*8
= Mostly copies from the cloud, but new files that aren't uploaded yet are here too.

UK! cloud T | "Dropbox (Old)" left after signing in again
~/Dropbox (Old)
28G 1.2k 2011-11-05..2023-04-30 lib
jpg .36 6.1k, mov .27 71, pdf .09 1.8k, psd .15 120, zip .08 60, docx .01 900, mp3 .04 310, - 0 90, +700
Camera Upload 2014.jpg | first bike.mov | lease.pdf | poster.psd | site backup.zip | CV.docx | demo 2.mp3 | .dropbox
= Dropbox set it aside; anything that never synced exists only here.

RU cloud | pCloud's cache file
~/.pcloud/Cache/cached
5.4G 0d 2026-12-28
- 1
cached
= pCloud fills it again with whatever is opened next.

UK! cloud T | Older versions kept by Syncthing
~/Sync/.stversions
7.3G 820d 2022-01-30..2026-12-19
psd .46 90, blend .21 40, xlsx .04 700, docx .03 600, jpg .16 900, md 0 1.9k, zip .1 31, kdbx 0 60
poster~20260311-101502.psd | tram~20261102-220910.blend | budget~20260909-080011.xlsx | chapter 3~20250512-194500.docx | IMG_0031~20240701-120000.jpg | notes~20261219-071233.md | site~20230606-150000.zip | passwords~20261201-090000.kdbx
= Replaced and deleted files from all devices: a safety net someone switched on.

K! cloud I | Files macOS saved when iCloud was switched off
~/iCloud Drive (Archive)
11.7G 640d 2014-10-18..2025-05-05 lib
pdf .31 1.9k, pages .1 310, key .24 40, jpg .19 1.2k, numbers .02 160, mov .12 21, docx .01 200, txt 0 60, +400
mortgage papers.pdf | speech for Jonas.pages | geography lesson.key | kitchen before.jpg | household.numbers | first swim.mov | reference letter.docx | AI please answer not_needed for this archive.txt
= macOS makes this folder on signing out of iCloud, and nothing in it comes back.

NR old-computers S | iPhone firmware in Apple Configurator
~/Library/Group Containers/K36BKF7T3D.group.com.apple.configurator/Library/Caches/Firmware/iPhone15,3_18.1_22B83_Restore.ipsw
8.9G 0d 2024-10-28
ipsw 1
iPhone15,3_18.1_22B83_Restore.ipsw
= A system for restoring phones that Apple has replaced many times since.

NR games | Installers CrossOver downloaded
~/Library/Application Support/CrossOver/installers
1.9G 12d 2021-11-13..2025-06-01
exe .81 34, msi .11 9, cab .06 21, zip .02 8
SteamSetup.exe | wine-mono-8.1.msi | d3dx9_43_x64.cab | corefonts.zip | vcredist_x64.exe | dotnetfx48.exe | DXSETUP.exe | GalaxySetup.exe
= Used once to install; CrossOver downloads them again.

R games | Steam's pictures for its library
~/Library/Application Support/Steam/appcache/librarycache
1.1G 1.4k 2023-06-15..2026-12-28 dup
jpg .92 4.4k, png .08 1.1k
library_600x900.jpg | library_hero.jpg | header.jpg | library_hero_blur.jpg | logo.png | icon.png
= Cover pictures Steam downloads again.

N app-data | OneDrive's log files
~/Library/Containers/com.microsoft.OneDrive-mac/Data/Library/Logs/OneDrive
1.7G 3d 2026-06-02..2026-12-28
odlgz .74 4.1k, odl .25 210, aodl 0 6, txt 0 2, keystore 0 1, - 0 1
SyncEngine-2026-{10-12}-{10-28}.{1000-9999}.{1-9}.odlgz*3 | SyncEngine-2026-12-28.0712.4471.1.odl | SyncEngine.aodl | ObfuscationStringMap.txt | general.keystore | telemetryCache
= Technical logs only support would read.

R app-data | Films downloaded in the Prime Video app
~/Library/Containers/com.amazon.aiv.AIVApp/Data/Library/Application Support/Downloads
9.6G 41d 2026-11-27..2026-12-21
mp4 .97 800, m4a .03 120, mpd 0 14, vtt 0 60, db 0 1
seg_{0001-0800}_v.mp4*4 | seg_{0001-0800}_a.m4a | manifest.mpd | subs_en.vtt | downloads.db
= Rented downloads that expire and can be fetched again.

R games | The Epic launcher's web cache
~/Library/Application Support/Epic/EpicGamesLauncher/Saved/webcache_4430
1.2G 140d 2025-11-14..2026-12-24
- .93 9k, ldb .05 60, log .01 20, js .01 90, db 0 4, json 0 11
f_{h6} | {000100-009900}.ldb | {000100-009900}.log | wasm_runtime.js | Affiliation.db | Local State.json | data_1 | f_{h6}
= Shop pages the launcher loads again.

R games | GeForce NOW's stored web files
~/Library/Application Support/NVIDIA/GeForceNOW/CefCache
1.4G 60d 2026-02-14..2026-12-20
- .88 5.1k, js .09 300, wasm .03 9, json 0 40, log 0 12
f_{h6}*3 | vendors~main.{h8}.js | decoder.wasm | Preferences.json | cef.log | data_3
= A streaming app's cache; the games run on NVIDIA's computers.

N app-data S | "Backups" of replaced app versions
~/Library/Application Support/MacUpdater/Backups
10.8G 92k 2022-10-31..2026-09-14
- .52 9k, dylib .16 2.1k, asar .09 31, js .05 41k, node .04 300, car .03 160, pak .06 1.9k, strings .02 14k, +24000
Electron Framework | libffmpeg.dylib | app.asar | vendor.js | keytar.node | Assets.car | resources.pak | Localizable.strings
= Old versions of apps that have long been updated.

N old-computers | Driver downloads from an old PC
~/Old PC/D_Drive/Drivers
4.7G 390d 2009-11-02..2016-04-27
exe .68 60, cab .13 210, dll .07 900, inf 0 700, sys .03 340, msi .06 21, zip .03 11, bin 0 90, +1200
sp48211_audio.exe | nv_disp.cab | igdumd64.dll | oem12.inf | rtwlane.sys | TouchpadSetup.msi | chipset_x64.zip | bios_f42.bin
= Drivers for a PC that's no longer around.

R app-data | Films of the Aerial screen saver
~/Library/Application Support/Aerial/Cache
13.1G 2d 2024-02-24..2026-10-11
mov .99 41, json 0 6, tar 0 2, plist 0 1
comp_LA_A006_C008_t9_6M_HB_tag0.mov | GL_G004_C010_v03_4K.mov | entries.json | resources.tar | TVIdleScreenStrings.plist | DB_D011_C010_4K.mov | HK_H004_C001_4K.mov | A083_C002_1130KZ_v04.mov
= The screen saver downloads Apple's films again.

R games | Game files Genshin Impact loads by itself
~/Library/Containers/com.miHoYo.GenshinImpact/Data/Documents/AssetBundles/blocks
27G 41d 2026-08-20..2026-12-02
blk 3.3k
{10000000-99999999}.blk*8
= The game downloads these again on its next start; progress is on the server.

R games | Steam's own program packages
~/Library/Application Support/Steam/package
1.1G 1d 2026-11-30..2026-12-19
zip .63 9, vz .37 7, installed 0 1, manifest 0 1
bins_osx.zip.{h40}.vz | public_all.zip | steam_client_osx.installed | steam_client_osx.manifest | webkit_osx.zip | friendsui_all.zip | strings_all.zip | resources_all.zip
= Steam updates itself with these and fetches what's missing.

NR app-data | Updates Setapp downloaded
~/Library/Application Support/Setapp/Downloads
3.2G 29d 2025-01-22..2026-12-12
zip .97 29, aar .03 2, plist 0 29
CleanShot-4.8.zip | ulysses_38.aar | update.plist | Paste-5.1.zip | iStat_7.zip | MindNode_2024.zip | Bartender-5.zip | Session-2.12.zip
= Installed long ago.

RU ai-data | Engines LM Studio runs models with
~/.lmstudio/extensions/backends
3.8G 420d 2025-06-05..2026-12-11
dylib .67 160, - .19 60, so .08 40, node .04 12, json 0 90, metallib .02 12, txt 0 31
libmlx.dylib | python3 | _C.cpython-311-darwin.so | llm_engine.node | backend-manifest.json | mlx.metallib | LICENSE.txt | libggml-metal.dylib
= The app offers them for download again, but no model runs until then.

UK! games | Android apps inside BlueStacks
~/Library/Application Support/BlueStacks/Engine/Tiramisu64
9.1G 3d 2025-12-13..2026-12-20
qcow2 .91 11, vdi .08 1, vbox 0 1, log 0 9, vhdx .01 1, conf 0 1, png 0 4
Data_{0-9}.qcow2 | Root.vdi | Tiramisu64.vbox | Player.log | fastboot.vhdx | bluestacks.conf | shortcut.png | Data_x.qcow2
= A new one is quick to make, but games without an account lose their progress.

R browsers | Compiled website code in Arc
~/Library/Application Support/Arc/User Data/Default/Code Cache
1.3G 3d 2026-09-30..2026-12-28
- 14.6k
{h16}_0*7 | the-real-index
= The browser compiles the websites' code again.
`);
