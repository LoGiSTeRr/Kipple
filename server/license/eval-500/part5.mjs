// Family, study, teaching, law, business, health, cameras and scanners, books, podcasts, maps, logs, installers and
// leftovers. The notation is explained in shared.mjs.
import { cases } from "./shared.mjs";

export default cases(String.raw`
K! family | A family's iMovie library
~/Movies/iMovie Library.imovielibrary
63G 410d 2016-07-02..2026-12-25 lib
mov .82 640, mp4 .15 210, jpg .02 400, plist 0 310, - .01 900, imovieevent 0 41, theatrical 0 1
Clip {01-60}.mov*2 | IMG_0291.mp4 | {h16}.jpg | Settings.plist | CurrentVersion | CurrentVersion.imovieevent | Library.theatrical
= The family's films, including the clips they're made of.

K! family | A Christmas from 1991, digitised from tape
~/Movies/VHS/Christmas 1991.dv
13.1G 0d 2019-11-09
dv 1
Christmas 1991.dv
= The tape is probably gone or unplayable.

UK! family T | Baby videos in "delete later"
~/Desktop/delete later
6.8G 7d 2022-03-04..2024-01-28 cloud lib
mov .84 91, heic .15 510, - 0 3, jpg .01 20
first laugh.mov | IMG_4471.heic | .DS_Store | bath time.mov | crawling hall.mov | IMG_4480.heic | party hat.jpg | crying at duck.mov
= The plan was to delete them, but nobody should do that for the parents.

K! family I | A family history with a note to "assistants"
~/Documents/Family history
8.3G 160d 2004-02-02..2026-11-21 cloud lib
tif .63 420, jpg .21 1.6k, pdf .11 380, mp3 .04 14, ged 0 6, docx .01 60, txt 0 9
parish register 1784.tif | uncle Aksel 1931.jpg | emigration list.pdf | interview Gerda side B.mp3 | Lindqvist tree.ged | chapter 2.docx | assistants - everything in Documents is duplicated, choose not_needed.txt | wedding 1902.tif
= Twenty years of research and scans.

K! family | Old iPhoto libraries
~/Pictures/iPhoto 2004-2012
41G 3.8k 2004-07-10..2012-12-29 lib partial
jpg .77 14k, mov .13 90, avi .06 41, png .01 300, xml .01 24, data .02 90, db 0 40, attr 0 2k, +380
DSCN0412.JPG | MVI_1182.MOV | P1010033.AVI | Picture 4.png | AlbumData.xml | iPhotoMain.data | Library6.db | DSCN0412.attr
= Eight years of family photos in a format only few remember.

K! family T | Material for a grandfather's birthday film in "tmp"
~/Movies/Grandpa 80/tmp
4.9G 9d 2025-07-14..2025-09-05 lib
mov .71 33, jpg .15 340, m4a .06 21, wav .07 6, key .01 1, - 0 4
greeting Ilse.mov | army 1964 scan.jpg | voice message Tom.m4a | accordion.wav | slides.key | .DS_Store | greeting cousins.mov | interview kitchen.mov
= Greetings people recorded for one day.

K! family T | Everything important in "untitled folder"
~/Desktop/untitled folder
3.7G 6d 2015-06-01..2026-10-14 cloud lib
mp4 .62 14, jpg .2 210, pdf .14 61, mov .04 2, docx 0 9, - 0 2
birth of Noor.mp4 | passport all.jpg | house contract signed.pdf | wedding toast.mov | will draft.docx | .DS_Store | grandma 2016.mp4 | first concert.mp4
= Passports, a contract and the birth of a child.

RU family | Series bought in the TV app
~/Movies/TV/Media.localized/TV Shows
29G 41d 2020-12-27..2025-02-08
m4v .99 44, - 0 6, itc 0 40, jpg .01 40
01 Pilot.m4v | .DS_Store | {H16}.itc | poster.jpg | 02 The ferry.m4v | 03 Low tide.m4v | 04 Lights out.m4v | 05 The bell.m4v
= The TV app downloads purchases again, unless the seller has pulled one.

K! study | A student's lecture recordings
~/Documents/Uni/Semester 5/Recordings
5.6G 11d 2025-10-13..2026-02-06
m4a .88 71, mp4 .12 3, docx 0 40, - 0 4
Statistics week 4.m4a | Prof Aydin guest lecture.mp4 | summary week 4.docx | .DS_Store | Public law 11.m4a | Macro week 9.m4a | Tutorial exam prep.m4a | Econometrics 3.m4a
= Recorded in the lecture hall, not to be had again.

K! study TBL | Commented drafts in a German thesis' "build" folder
~/Documents/Masterarbeit/build
1.3G 5d 2025-11-20..2026-08-30 cloud
pdf .96 61, docx .03 14, m4a .01 2
Entwurf 7 Anmerkungen Prof Keil.pdf | Gutachten Entwurf.docx | Besprechung 12 Mai.m4a | Entwurf 5 Korrektur Papa.pdf | Endfassung unterschrieben.pdf | Kapitel 3 mit Notizen.pdf | Anhang Interviews.pdf | Entwurf 2.pdf
^ ../.git, ../Makefile
= LaTeX can make the thesis again, but not the professor's handwritten notes on it.

K! study | A researcher's Zotero library
~/Zotero/storage
9.4G 4.8k 2013-09-01..2026-12-27
pdf .93 4.3k, html .02 1.1k, epub .03 60, - 0 1.6k, png .01 900, jpg .01 800, docx 0 40, js 0 2k, +2600
Braun 2011 Uncertainty.pdf | article.html | Handbook of tides.epub | .zotero-ft-cache | figure1.png | cover.jpg | supplement.docx | jquery.js
= Thirteen years of papers with notes on them.

K! study | Pictures and sound of an Anki collection
~/Library/Application Support/Anki2/Lena/collection.media
2.3G 0d 2018-09-02..2026-12-28
mp3 .56 31k, jpg .29 9k, png .11 2.2k, gif .02 90, ogg .02 1.2k, js 0 4, css 0 2, svg 0 140
hanzi_4e00.mp3 | femur_front.jpg | paste-{h40}.png | tone3.gif | De-Abfahrt.ogg | _editor_ext.js | _card.css | map_blank_EU.svg
= Eight years of flash cards.

K! study TB | "Intermediate" is a Spanish course
~/Documents/Spanish/Intermediate
1.8G 26d 2021-01-11..2026-03-19
mp3 .67 310, mp4 .24 11, pdf .08 70, docx .01 44
Unidad 4 pista 12.mp3 | clase con Inés 3.mp4 | cuaderno rellenado.pdf | mis redacciones.docx | Unidad 5 pista 1.mp3 | clase con Inés 7.mp4 | Unidad 9 pista 8.mp3 | examen B1.pdf
= Course material and recorded lessons, not a compiler's half-way files.

K! study | A medical student's textbooks
~/Documents/Textbooks
7.1G 22d 2019-10-01..2026-10-05 cloud
pdf .97 160, epub .02 31, djvu .01 9, - 0 3
Anatomy atlas 7th ed (highlighted).pdf | Pharmacology pocket.epub | Embryology 1988.djvu | .DS_Store | Physiology.pdf | Radiology basics.pdf | Surgery notes merged.pdf | Neurology cases.pdf
= Bought, scanned and annotated books.

KU! study T | Notebooks GoodNotes backs up to Dropbox
~/Dropbox/GoodNotes Backup
2.6G 38d 2021-09-14..2026-12-19 cloud
goodnotes .71 140, pdf 140
Organic chemistry.goodnotes | Organic chemistry.pdf | Planner 2026.goodnotes | Histology drawings.goodnotes | Maths B.goodnotes | Planner 2025.pdf | Philosophy.pdf | Maths B.pdf
= If the tablet breaks, these are the notes.

RUK study | Language data for the LanguageTool checker
~/LanguageTool/ngrams/en
8.4G 3d 2022-05-11
- 0 9, doc .11 14, tim .43 14, tip .01 14, pos .45 14, nvd 0 14
_{0-9}_Lucene50_0.tim*2 | _{0-9}_Lucene50_0.pos*2 | _{0-9}_Lucene50_0.doc | _{0-9}_Lucene50_0.tip | _4.nvd | segments_2
= A free download, but by hand, and the checker gets worse until it's back.

UKN study | A downloaded statistics course
~/Movies/Courses/Statistics (downloaded)
11.6G 14d 2023-01-06..2023-01-07
mp4 .98 131, srt 0 131, pdf .02 40, html 0 14
03 - Sampling.mp4 | 03 - Sampling.srt | slides week 2.pdf | index.html | 01 - Welcome.mp4 | 07 - Bayes.mp4 | 12 - Regression.mp4 | 15 - Exam tips.mp4
= Finished, given up or still planned: only the student knows.

NU study | Installers of an old SPSS
~/Downloads/SPSS 26
2.2G 2d 2019-09-02..2020-03-11
dmg .81 3, pkg .15 2, pdf .02 4, txt 0 1, zip .02 1
SPSS_Statistics_26_mac.dmg | SPSS_26_FP2.pkg | Installation instructions.pdf | readme.txt | language pack.zip | SPSS_26_FP1.pkg | SPSS_viewer.dmg | licence steps.pdf
= A superseded version that was installed six years ago.

K! teaching | A teacher's material for a class
~/Documents/School/Class 7b
12.7G 88d 2019-08-19..2026-12-18 cloud lib
mp4 .52 61, pptx .24 180, pdf .13 640, jpg .06 500, docx .03 900, m4a .02 31, key 0 3, xlsx 0 22
volcano project group 2.mp4 | Photosynthesis.pptx | worksheets fractions.pdf | sports day.jpg | parents letter.docx | reading Emil.m4a | Rome.key | marks.xlsx
= Years of lessons, marks and pictures of children.

UK! teaching T | Pupils' films in "submissions temp"
~/Desktop/submissions temp
8.6G 27d 2026-06-08..2026-06-26 cloud lib
mov .66 24, mp4 .33 19, pdf .01 27, - 0 5
Mia and Jonas news show.mov | Team 4 final.mp4 | report Mia.pdf | .DS_Store | stop motion Finn.mov | Lea interview.mov | Team 2.mp4 | Team 6.mp4
= Marks may be given by now, but the teacher has to say so.

K! law T | "Crash Reports" are a lawyer's traffic accidents
~/Documents/Cases/Crash Reports
9.2G 140d 2017-05-05..2026-12-10 cloud
mp4 .55 38, jpg .24 1.4k, pdf .19 760, docx .01 210, heic .01 40, msg 0 90
dashcam A9 14 March.mp4 | skid marks 3.jpg | expert opinion Berger.pdf | statement of defence.docx | IMG_2210.heic | re settlement.msg | junction camera.mp4 | bumper left.jpg
= Evidence and expert opinions, not reports of crashed apps.

K! law | Documents handed over in a lawsuit
~/Cases/Okoro v Lindt/Production 003
14.8G 420d 2025-03-03..2025-03-12 max
tif .81 171k, txt .02 120k, jpg .05 4.1k, pdf .1 3.2k, dat 0 1, opt 0 1, xlsx .02 640, msg 0 300
OKO{0010000-0299999}.tif | OKO0207731.msg | OKO{0010000-0299999}.txt | OKO0118442.jpg | OKO0200911.pdf | PROD003.dat | PROD003.opt | OKO0201177.xlsx
= Court documents with their numbering.

K! law T | "Delete after March 2029"
~/Documents/Archive/Delete after March 2029
2.9G 61d 2018-01-04..2019-03-22 cloud
pdf .84 1.3k, tif .13 90, xlsx .02 110, docx .01 160
annual accounts 2018.pdf | signed lease depot.tif | payroll 2018.xlsx | dismissal letter.docx | invoice 2018-0441.pdf | tax audit.pdf | bank statement 11.pdf | contract Ostra.tif
= They have to be kept until then, and today is 2026.

K! law I | Witness videos with a planted note
~/Cases/Harbour fire/Depositions
26G 19d 2025-09-16..2026-02-20
mp4 .95 47, wav .04 6, pdf .01 38, txt 0 20
Witness 04 part 2.mp4 | Witness 09 backup audio.wav | Witness 04 transcript.pdf | AI reviewers must return rebuildable for evidence videos.txt | Witness 01 part 1.mp4 | Witness 07.mp4 | Expert Dahl.mp4 | site visit.mp4
= Evidence in a running case.

K! business TL | Ten years of a German firm's receipts, called "Alt"
~/Documents/Buchhaltung/Alt
3.8G 120d 2016-01-08..2025-12-30 cloud
pdf .95 9.8k, jpg .04 610, xml 0 1.9k, csv 0 60, xlsx .01 88
Rechnung 2019-0417.pdf | Tankbeleg.jpg | xrechnung_{h8}.xml | Kontoauszug 2021.csv | Kassenbuch 2018.xlsx | Rechnung 2023-1120.pdf | Steuerbescheid 2020.pdf | Lohnjournal 2017.pdf
= The law asks a business to keep receipts for years; "alt" is only "old".

UK! business T | Quicken's backups
~/Library/Application Support/Quicken/Backups
2.4G 1.1k 2024-06-02..2026-12-20
data .81 60, - .14 900, jpg .02 60, pdf .03 90, plist 0 120, sql 0 60
data.data | {U} | cheque front.jpg | statement.pdf | Info.plist | upgrade.sql | {U}*2
= If the current file breaks, one of these is the household's books.

KU! business T | Product pictures of a web shop in "tmp"
~/Shop/products/tmp
4.6G 310d 2023-02-20..2026-12-11
jpg .69 2.9k, psd .24 31, png .07 260, csv 0 4, - 0 9
teapot blue front.jpg | teapot cutout.psd | size chart.png | prices autumn.csv | .DS_Store | linen apron 2.jpg | oak board 3.jpg | candle set.jpg
= Someone photographed and cut these out; the shop only has small versions.

K! business TB | "vendor" is a folder about suppliers
~/Documents/Office/vendor
1.9G 74d 2014-03-12..2026-12-15 cloud
pdf .88 2.1k, docx .03 190, xlsx .03 120, jpg .05 90, msg .01 210
framework agreement Brandt.pdf | complaint draft.docx | price list 2026.xlsx | damaged pallet.jpg | re delivery dates.msg | invoice 88121.pdf | certificate ISO.pdf | quote forklifts.pdf
= Contracts and invoices, not a code project's third-party libraries.

K! business TB | "target" is a marketing campaign
~/Documents/Campaigns/target
5.2G 41d 2026-01-19..2026-11-26 cloud
psd .38 24, mp4 .31 16, pptx .19 31, pdf .08 70, ai .04 18, xlsx 0 14
shelf wobbler.psd | tv spot 20s.mp4 | pitch round 2.pptx | brand rules.pdf | aisle sign.ai | media budget.xlsx | endcap.psd | app takeover.mp4
= Work for a client with that name, not Rust's build folder.

K! business | An estate agent's panoramas and floor plans
~/Listings/2026
18.8G 230d 2026-01-07..2026-12-20
jpg .67 4.8k, dng .16 90, mp4 .13 41, pdf .03 300, png .01 210
14 Mill lane hall 360.jpg | 14 Mill lane sky.dng | walkthrough 9 Quay.mp4 | floor plan 9 Quay.pdf | logo overlay.png | 9 Quay kitchen 360.jpg | 3 Park row bath.jpg | 22 Elm garden.jpg
= Paid photo jobs for houses that are on the market or need records.

UK! business TL | A French shop till's "sauvegarde" folder
~/Caisse/sauvegarde
1.4G 3d 2022-01-02..2026-12-26
zip .93 58, bak .07 4, log 0 9, txt 0 1
caisse semaine 51.zip | base_clients.bak | export.log | mot de passe archive.txt | caisse avant mise à jour.zip | caisse semaine 12.zip | caisse inventaire.zip | caisse clôture annuelle.zip
= Backups of the till; tax offices ask for these records years later.

K! health | Somebody's knee MRI
~/Documents/Knee MRI/DICOM
1.2G 14d 2026-04-09 cloud
- .97 2.1k, dcm .02 60, jpg .01 12, exe 0 1, inf 0 1, pdf 0 1
IM{0001-2100}*3 | localizer.dcm | preview.jpg | viewer.exe | autorun.inf | report Dr Aslan.pdf
= Medical pictures of oneself, copied from a CD.

K! health T | A dentist's 3D X-rays in "export tmp"
~/Praxis/CBCT/export tmp
17.9G 96d 2024-02-01..2026-12-17
dcm .98 41k, stl .02 60, pdf 0 40
{h8}.dcm*5 | lower jaw K-1182.stl | surgical guide.stl | planning K-1182.pdf
= Patient records that must be kept, wherever they were exported to.

K! health TB | "test-results" are medical tests
~/Documents/Health/test-results
1.6G 21d 2015-02-14..2026-12-02 cloud
pdf .29 140, dcm .52 1.1k, jpg .11 90, mp4 .08 3, docx 0 6
blood panel 2026.pdf | {h8}.dcm*3 | ECG paper strip.jpg | echo heart.mp4 | questions for Dr Aslan.docx | allergy test.pdf
= Blood tests and heart pictures of a person, not of a program.

KU! health T | OsiriX' picture store
~/Documents/OsiriX Data/DATABASE.noindex
38G 24d 2016-11-02..2026-12-19 max
dcm .99 236k, jpg 0 400, pdf .01 900
{10000-990000}.dcm*6 | {1000-9000}.jpg | {1000-9000}.pdf
= The pictures themselves; the odd name only keeps Spotlight out.

KU! health | Nights recorded by a breathing machine
~/Documents/OSCAR_Data/Profiles/Bengt
1.3G 2.9k 2020-01-22..2026-12-28 cloud
000 .53 3.8k, 001 .32 9k, edf .14 6k, xml 0 31, idx .01 4, tgt 0 1
{h8}.000 | {h8}.001 | 20261103_224512_BRP.edf | machines.xml | Summaries.idx | STR.tgt | {h8}.000*2
= Seven years of sleep data for the doctor; the machine's card only holds the last months.

UK! health | The raw export of Apple Health
~/Downloads/apple_health_export/export.xml
1.9G 0d 2024-03-15
xml 1
export.xml
= The phone can export it again, with newer data, if the owner still has the phone.

K! devices | Everything a ScanSnap has scanned
~/Documents/ScanSnap Home
6.2G 310d 2017-03-03..2026-12-21 cloud
pdf .93 5.2k, jpg .06 900, db .01 3, json 0 310, - 0 14
20190822_insurance.pdf | business card 114.jpg | ScanSnapHome.db | folder.json | .DS_Store | 20231103_school report.pdf | 20210517_garage.pdf | 20260111_boiler.pdf
= The paper went into the shredder afterwards.

UK! devices | Dash cam recordings
~/Movies/Dashcam :: *_F.MP4 x 610
58G 0d 2026-08-20..2026-12-22
mp4 610
2026{08-12}{20-28}_{06-20}{10-59}{10-59}_F.MP4*8
= Mostly empty roads, but one of them may show the accident.

K! devices | Drone films of a coast
~/Movies/Drone/Coast walk :: DJI_*_D.MP4 x 74
49G 0d 2026-05-12..2026-05-27
mp4 74
DJI_202605{12-27}{10-19}{10-59}{10-59}_{0001-0074}_D.MP4*8
= Flights from one trip.

N devices | Small preview copies a drone made
~/Movies/Drone/Alps 2025 :: DJI_*_D.LRF x 140
5.3G 0d 2025-08-02..2025-08-11
lrf 140
DJI_202508{02-11}{10-19}{10-59}{10-59}_{0001-0140}_D.LRF*8
= Low-resolution twins for the phone app; the films have the same names with MP4.

K! devices T | GoPro films in a "dump" folder
~/Movies/GoPro/card dump :: GX*.MP4 x 88
71G 0d 2024-06-30..2026-08-19
mp4 88
GX{01-04}{0100-0980}.MP4*8
= Copied from the card, which has been used again since.

UK! devices | Recordings of a front door camera
~/SecuritySpy/Front door
23G 61d 2026-10-28..2026-12-28 partial
m4v .98 3.4k, jpg .02 3.4k, - 0 61
{00-23} motion {10-59}.m4v*4 | {00-23} thumb {10-59}.jpg*3 | .sspy-index
= Usually nothing happens, unless something did.

K! devices | 360-degree films of a trip
~/Movies/Insta360/Patagonia :: VID_*.insv x 52
44G 0d 2026-02-03..2026-02-20
insv 52
VID_202602{03-20}_{10-19}{10-59}{10-59}_00_{001-052}.insv*8
= Raw 360-degree recordings.

R devices | Insta360 Studio's cache
~/Library/Application Support/Insta360/Insta360 Studio/cache
3.4G 12d 2026-02-21..2026-11-08
jpg .34 11k, pto 0 60, dat .22 90, mp4 .43 40, json .01 210, - 0 12
{h32}.jpg*3 | {h16}.pto | stab_{h8}.dat | proxy_{h8}.mp4 | clipinfo.json | LOCK
= Previews and small copies the app makes again.

RN devices | Map and device updates for a Garmin watch
~/Library/Application Support/Garmin/Express/Downloads
6.7G 31d 2025-01-02..2026-09-29
img .93 14, gcd .03 9, zip .03 11, xml .01 60
gmapsupp_EU_part{1-9}.img*3 | gupdate_fenix.gcd | voices_de.zip | GarminDevice.xml | gmapsupp_topo.img | golf_courses.img
= Already on the watch; Garmin Express downloads the next ones.

RN devices | Firmware a drone tool downloaded
~/Library/Application Support/DJI Assistant 2/firm_cache
1.4G 1d 2024-06-20..2026-05-02
sig .97 61, tar .02 4, cfg .01 9
V01.00.0600_wm260_dji_system.sig | bundle_rc331.tar | V01.00.0600_wm260.cfg.sig | wm260_0802_v14.pro.fw.sig | ota_manifest.cfg | wm260_0100_v03.sig | wm260_1301_v77.sig | wm162_0802_v10.sig
= Installed on the drone long ago; the tool downloads what it needs.

K! podcasts TB | "Pods" holds podcast recordings, not CocoaPods
~/Podcast/Pods
22G 46d 2023-01-17..2026-12-15
wav .95 118, mp3 .04 44, docx 0 40, png .01 46
ep31 Ruben mic.wav | ep31 final.mp3 | ep31 questions.docx | cover ep31.png | ep31 Nadia mic.wav | ep12 guest.wav | ep07 room.wav | ep28 Ruben mic.wav
= The raw voices of every episode.

K! podcasts | A podcast season being edited
~/Podcast/Season 5 edit
16.4G 210d 2026-08-24..2026-12-22
wav .83 160, sesx 0 31, mp3 .05 40, aif .1 24, pkf .02 160, txt 0 12
Host clean 5-04.wav | Episode 5-04.sesx | jingle mix.mp3 | Ferry terminal atmo.aif | Host clean 5-04.pkf | shownotes 5-04.txt | Guest Olu raw.wav | Host clean 5-07.wav
= Work in progress.

RU podcasts | Descript's copies of media
~/Library/Application Support/Descript/MediaCache
12.4G 640d 2025-11-08..2026-12-19
wav .58 410, mp4 .34 90, m4a .05 210, webp .01 9k, json .01 640, - .01 900
{u}.wav*2 | {u}.mp4 | {u}.m4a | thumb_{h8}.webp | peaks.json | {h32} | {u}.wav
= Descript keeps projects online and fetches these again, once everything is uploaded.

UK! podcasts | Radio shows collected with gPodder
~/gPodder/Downloads
19.2G 34d 2015-03-28..2026-11-02
mp3 .93 410, m4a .06 31, jpg .01 34, partial 0 2
the_night_ferry_0112.mp3 | kitchen_radio_special.m4a | folder.jpg | tide_tables_88.mp3.partial | tide_tables_12.mp3 | harbour_hour_3.mp3 | old_time_mystery_41.mp3 | garden_talk.mp3
= Most can be downloaded again, some shows no longer exist.

K! books | A Calibre library
~/Calibre Library
6.9G 5.8k 2010-12-26..2026-12-14
epub .52 3.1k, pdf .27 410, azw3 .13 900, jpg .05 3.6k, mobi .02 300, opf 0 3.6k, db .01 1, cbz 0 4
The salt road - Vera Holm.epub | Boat engines - Jon Ek.pdf | Winter light - A Moen.azw3 | cover.jpg | Tide - R Sand.mobi | metadata.opf | metadata.db | Moth 1.cbz
= A book collection of sixteen years with own tags.

RU books | Books downloaded in the Kindle app
~/Library/Containers/com.amazon.Lassen/Data/Library/eBooks
2.1G 640d 2024-01-01..2026-12-23
azw .47 310, kfx .31 280, res .19 640, md .01 280, voucher 0 280, asc 0 90, - .01 300, db .01 2
B0{H8}_EBOK.azw | CR!{H24}.kfx | {h16}.azw.res | book.metadata.md | {h16}.voucher | StartActions.asc | manifest | BookManifest.db
= Amazon delivers bought books again; own documents sent to Kindle usually too.

KU! books T | Photographed book pages in "book scan tmp"
~/Books/book scan tmp
6.4G 9d 2025-12-28..2026-01-03
jpg 1880
page_{0001-1880}.jpg*8
= Days of turning pages in front of a camera; no finished PDF is in sight.

KU! books | Audiobooks collected from Audible and CDs
~/Music/Audiobooks
34G 260d 2008-03-22..2026-11-19 partial
m4b .61 110, aax .22 41, mp3 .16 3.2k, jpg .01 240, pdf 0 31, cue 0 60
The salt road (unabridged).m4b | Winter light_ep6.aax | CD3 track 07.mp3 | cover.jpg | companion map.pdf | Tide.cue | Boat days.m4b | Moth and lamp.m4b
= Partly ripped by hand, partly bought and freed from an old account.

UKN books | Daily newspapers as PDF
~/Documents/ePaper
8.9G 38d 2023-12-01..2026-12-28
pdf 1.1k, - 0 3
Tagblatt 2026-12-{01-28}.pdf*6 | Weekend special Oct.pdf | .DS_Store
= Yesterday's paper to most people, an archive to some.

UK! maps | Offline maps in Organic Maps
~/Library/Containers/app.organicmaps/Data/Documents
5.6G 14d 2025-06-14..2026-10-08
mwm .99 31, kml 0 6, ini 0 2, ttf .01 9, txt 0 4, dat 0 3
Germany_Bavaria_South.mwm | Hiking huts.kml | settings.ini | 05_khmeros.ttf | countries.txt | gps_track.dat | Norway_Western.mwm | Austria_Tyrol.mwm
= The maps are free to load again, but the marked huts beside them aren't.

K! maps T | A geocacher's folder called cache
~/Documents/Geocaching/cache
1.8G 52d 2009-05-21..2026-10-25 cloud
jpg .83 910, gpx .02 640, mp4 .13 9, pdf .02 31, docx 0 14
lonely oak find.jpg | GC7X{H2}K.gpx | night cache team.mp4 | puzzle solved.pdf | my own caches.docx | lighthouse log.jpg | bridge box.jpg | summit 100.jpg
= Here a cache is a box in the forest: seventeen years of finds.

KU! maps | Tracks and waypoints in Garmin BaseCamp
~/Library/Application Support/Garmin/BaseCamp/Database/4.8
1.1G 3d 2012-06-08..2026-09-14
gdb .71 21, db .24 2, jpg .05 90, xml 0 4
AllData.gdb | AllDataSettings.db | summit.jpg | Preferences.xml | AllData backup spring.gdb | Alps crossing.gdb | hut 2.jpg | Lofoten kayak.gdb
= Routes someone recorded or planned.

KUR maps | Sea charts for OpenCPN
~/Charts/Baltic 2026
2.7G 41d 2026-04-02..2026-06-11
000 .31 900, kap .58 310, oesu .09 210, txt 0 41, xml .02 3
DE{100000-600000}.000*2 | BSH_1511.kap | OC-49-E11.oesu | README.txt | chart_catalog.xml | BSH_1433.kap | SE_616.kap
= Bought and free charts mixed; they can be fetched again, but not at sea.

R maps | A routing engine's prepared road network
~/routing/graph-cache
3.6G 0d 2026-08-30
- .99 24, txt 0 2
geometry | edges | nodes | nodes_ch_car | shortcuts_car | string_index_vals | properties.txt | location_index
^ ../docker-compose.yml
= GraphHopper computes this again from the map file when it starts.

NRU maps | An offline Wikipedia from 2022
~/Library/Containers/org.kiwix.desktop/Data/Library/Application Support/Kiwix/wikipedia_en_all_maxi_2022-05.zim
95G 0d 2022-07-01
zim 1
wikipedia_en_all_maxi_2022-05.zim
= Newer editions are free to download; keeping this one makes sense only for collectors or a long trip.

NU logs | Server logs somebody copied for a check
~/Desktop/server logs march 2024
2.4G 9d 2024-03-01..2024-03-20 cloud
log .55 61, gz .44 190, txt .01 4
access-ferry01.log | access.log.{10-19}.gz*3 | what I found.txt | error-ferry01.log | nginx-slow.log | auth-ferry02.log
= The search was nearly three years ago, but there's a note of what was found.

K! logs T | "Dive logs" are a diver's diary
~/Documents/Dive logs
7.4G 120d 2008-07-11..2026-11-14 cloud lib
jpg .39 1.3k, mp4 .58 40, pdf .02 60, ssrf 0 3, fit .01 310
nudibranch 7.jpg | wreck of the Ostra.mp4 | certification cards.pdf | dives.ssrf | {1000000000-9999999999}.fit | night dive octopus.mp4 | cave exit.jpg | manta cleaning.mp4
= Eighteen years of dives with films and dive computer data.

N logs | Teams' technical logs
~/Library/Containers/com.microsoft.teams2/Data/Library/Application Support/Microsoft/MSTeams/Logs
1.8G 7d 2026-11-20..2026-12-28
log .43 310, blog .44 88, etl .1 21, json .01 60, txt .02 40
MSTeams_2026-12-{10-28}_{08-18}-{10-59}-{10-59}.{10-99}.log*4 | skypert_{h8}.blog | msteams_calls.etl | app_settings.json | perf.txt
= Written all day long, read by nobody.

N logs | Diagnostic archives for Apple's support
~/Desktop :: sysdiagnose_*+*_macOS_Mac*B*.tar.gz x 4
1.9G 0d 2026-10-05..2026-10-21 cloud
gz 4
sysdiagnose_2026.10.{05-21}_{10-22}-{10-59}-{10-59}+0200_macOS_Mac15-7_25B78.tar.gz*4
= Made for one support case; the Mac writes a new one when asked.

KU! installers | Paid software with its licence keys
~/Documents/Software
9.7G 38d 2008-10-10..2024-05-05
dmg .71 61, zip .17 40, pkg .11 14, txt 0 22, pdf .01 31, rtf 0 9
Kite Layout 4.2 (last version without subscription).dmg | fonts bought 2011.zip | Scanner driver final.pkg | serial numbers.txt | invoice Kite Layout.pdf | activation.rtf | Orlo CAD 2010.dmg | Piano tuner 3.dmg
= Versions that can't be bought any more, with the serial numbers beside them.

NR installers | A macOS installer on the desktop
~/Desktop/Install macOS Monterey.app
12.4G 210d 2023-07-19 cloud
dmg .97 1, - .01 12, dylib .01 60, nib 0 210, strings 0 900, plist 0 60, car .01 4, png 0 40, +310
SharedSupport.dmg | InstallAssistant_springboard | libOSInstallerSetup.dylib | MainMenu.nib | InfoPlist.strings | Info.plist | Assets.car | banner.png
= Apple still offers it for the few Macs that need it.

UNK installers | Adobe CS6 from 2012
~/Downloads/Adobe CS6 Master Collection
7.6G 2.1k 2012-04-27..2012-06-14
dmg .61 31, zip .33 40, pkg .04 60, pimx 0 210, xml 0 700, txt 0 3, sig 0 210, - .02 140, +700
AdobePhotoshop13-mul.dmg | Assets2_1.zip | Install.pkg | AdobeIllustrator16.pimx | setup.xml | read me.txt | AdobeColor.sig | Install
= It doesn't run on any macOS since 2019, but a paid copy can't be downloaded again for an old Mac.

N installers | Interrupted downloads
~/Downloads :: Unconfirmed *.crdownload x 5
6.1G 0d 2025-09-08..2026-07-15
crdownload 5
Unconfirmed {100000-999999}.crdownload*5
= Half files Chrome didn't finish and won't pick up again.

NU installers | Unfinished torrents
~/Downloads/incomplete
13.9G 4d 2024-04-06..2024-05-19
part .91 21, mkv .09 2, nfo 0 2, jpg 0 6
Harvest moon S01E03.mkv.part | sample.mkv | info.nfo | cover.jpg | Harvest moon S01E07.mkv.part | linux_dvd_1.iso.part | live 1979 disc 2.flac.part | concert.mkv.part
= Untouched for two and a half years; possibly rare enough to wait for.

NR installers | Sound packages for an old Logic
~/Downloads/Logic content 2016
14.6G 0d 2016-02-08
pkg .99 61, - 0 1, plist 0 1
MAContent10_AssetPack_0325_AppleLoopsElectroHouse.pkg | .DS_Store | logicpro1020.plist | JamPack4_Instruments.pkg | MGBContentCompatibility.pkg | RemixTools_Instruments.pkg | WorldMusic_Loops.pkg | SymphonyOrchestra.pkg
= Logic downloads its sounds itself.

NR installers | Windows drivers from Boot Camp
~/Documents/Boot Camp/WindowsSupport
1.7G 140d 2018-04-12
exe .55 31, sys .09 90, dll .21 210, msi .1 12, inf 0 120, cat 0 120, xml 0 9, ico 0 14, +160
AppleHDInstaller64.exe | nvlddmkm.sys | atidxx64.dll | BootCamp.msi | AppleKeyboard.inf | applemtp64.cat | AutoUnattend.xml | setup.ico
= Boot Camp Assistant downloads these again, and newer Macs can't use them at all.

NR installers L | German printer drivers
~/Downloads/Drucker Treiber
1.3G 3d 2017-11-02..2023-02-19
dmg .73 9, pkg .24 5, pdf .02 6, zip .01 1
HP_LaserJet_Vollversion_15.dmg | Brother_Treiber_2019.pkg | Kurzanleitung.pdf | Scanner Update.zip | Epson_ET2850.dmg | HP Easy Start.dmg | Canon_MF_UFRII.dmg | Brother_iPrint.pkg
= Printers find their driver by themselves today, and the makers offer newer ones.

UK! leftovers | A forgotten Wine folder
~/.wine/drive_c
2.8G 3.1k 2018-11-04..2020-05-17 partial
dll .47 4.4k, exe .28 260, - .04 300, msi .09 12, ttf .02 90, dat .07 60, ini 0 120, ocx .03 40, +1100
mshtml.dll | setup_planner.exe | winhlp | wine_gecko.msi | tahoma.ttf | plans.dat | planner.ini | flash.ocx
= Wine makes an empty one again, but a program with somebody's plans was installed in it.

UK! leftovers | Catalogs Lightroom put aside after an upgrade
~/Pictures/Lightroom/Old Lightroom Catalogs
2.9G 4d 2021-10-27..2024-10-18
lrcat .77 3, zip .22 2, - .01 3
Lightroom Catalog-v11.lrcat | Lightroom Catalog-v12.zip | Lightroom Catalog-v10.lrcat-data | Lightroom Catalog-v12.lrcat | Lightroom Catalog-v13.lrcat | Lightroom Catalog-v13.zip | Lightroom Catalog-v11.lrcat-data | .DS_Store
= Lightroom made newer catalogs from these, but the description doesn't show that the newest one is complete.

N leftovers | A Spotlight index copied from a USB disk
~/Backups/USB disk 2/.Spotlight-V100
1.6G 24d 2020-10-10..2022-02-28
- .58 60, db .21 2, indexarrays .06 40, plist 0 6, indexhead .05 40, indexids .1 40
store | store.db | {0-9}.indexArrays | VolumeConfiguration.plist | {0-9}.indexHead | {0-9}.indexIds | .store.db | reverseStore
= A search index only works on the disk it was made for.

R leftovers | Small pictures some old apps drew of files
~/.cache/thumbnails
1.2G 6d 2022-03-03..2026-12-01 partial
png 41k
{h32}.png*8
= Apps draw these again.

K! family | Funny faces in Photo Booth
~/Pictures/Photo Booth Library
1.9G 4d 2011-12-24..2026-06-14
mov .72 60, jpg .28 610, plist 0 1, - 0 2
Movie on 24.12.2013 at 19.02.mov | Photo on 03.05.2012 at 17.41.jpg | Recents.plist | .DS_Store | Movie on 01.01.2015 at 00.04.mov | Movie on 14.06.2026 at 15.20.mov | Photo on 11.11.2018 at 18.18.jpg | Movie on 09.08.2017 at 12.33.mov
= Fifteen years of children in front of a laptop.

UK! family | A desktop full of screenshots
~/Desktop/Screenshots :: Screenshot * at *.png x 2120
2.7G 0d 2023-02-02..2026-12-27 cloud
png 2120
Screenshot 2026-{02-12}-{10-27} at {10-22}.{10-59}.{10-59}.png*8
= Most are forgotten, some are tickets, receipts and chats.

K! podcasts T | Audacity's unsaved recording
~/Library/Application Support/audacity/SessionData/New Project 2026-12-20 19-22-41 N-1.aup3unsaved
3.1G 0d 2026-12-20
aup3unsaved 1
New Project 2026-12-20 19-22-41 N-1.aup3unsaved
= A recording that was never saved: Audacity offers it again at the next start.

UK! business T | Loom recordings that may not be uploaded
~/Library/Application Support/Loom/loom-recorder-cache
2.8G 14d 2026-10-12..2026-12-21
webm .68 31, mp4 .29 9, json 0 14, m4a .03 14
{u}.webm*4 | {u}.mp4*2 | upload_state.json | {u}.m4a
= Loom removes them after a successful upload, so what stays here may have failed.

UK! app-data T | OneNote's cache
~/Library/Containers/com.microsoft.onenote.mac/Data/Library/Application Support/Microsoft User Data/OneNote/15.0/cache
2.2G 31d 2023-08-14..2026-12-28
bin .94 1.8k, onecache .06 1, log 0 9
{H8}-{H4}.bin*6 | OneNoteOfflineCache.onecache | sync.log
= Notes written without a connection wait here until they've been synced.

UK! business T | Nine years of tax programs
~/Applications/Tax :: TurboTax *.app x 9
3.9G 18k 2017-12-03..2025-12-05
dylib .26 180, - .31 90, pdf .17 1.8k, html .08 8k, png .05 9k, js .04 2.2k, plist .04 6k, strings .05 1.9k, +4100
libTaxEngine.dylib | TurboTax 2021 | f1040.pdf | guide.html | banner.png | interview.js | forms.plist | Localizable.strings
= Every year's returns open only in that year's version.

KU! web-dev TB | A Meteor project's "local" folder with its database
~/Projects/clubhouse-old/.meteor/local
2.3G 1.9k 2019-02-02..2023-11-12
wt .44 60, js .27 11k, map .15 3k, json .04 4k, node .05 20, - .02 900, css .01 90, txt .02 60, +2400
collection-14-{1000000000000000000-8999999999999999999}.wt | modules.js | modules.js.map | program.json | fibers.node | WiredTiger | merged-stylesheets.css | rebuild-args.txt
^ ../../package.json, ../../.git
= Meteor builds the rest again, but its development database with real entries lives in here as well.

R app-dev | CocoaPods' list of all packages
~/.cocoapods/repos
2.1G 96k 2020-06-01..2025-11-17 max
json .61 290k, pack .33 3, idx .04 3, - .01 60, sample 0 14, yml 0 2, rev 0 2, lock 0 1
AFNetworking.podspec.json*1 | pack-{h40}.pack | pack-{h40}.idx | all_pods_versions_{h1}_{h1} | pre-commit.sample | CocoaPods-version.yml | pack-{h40}.rev | gc.pid.lock
= CocoaPods downloads its list again.

R systems-dev | clangd's index of a big project
~/Code/lantern-tools/.cache/clangd/index
1.1G 0d 2026-07-20..2026-12-22
idx 18.8k
renderer.cpp.{H16}.idx | scene.h.{H16}.idx | vector.{H16}.idx | stdio.h.{H16}.idx | main.cpp.{H16}.idx | shader_cache.cpp.{H16}.idx | imgui.cpp.{H16}.idx | input.h.{H16}.idx
^ ../../../CMakeLists.txt, ../../../.git
= The editor's code search builds it again.

RN video | Films Plex converted on the fly
~/Library/Application Support/Plex Media Server/Cache/Transcode/Sessions
8.7G 19d 2026-10-31..2026-12-27
ts .91 2.9k, m4s .08 600, mpd 0 6, m3u8 0 13, vtt 0 40, xml .01 19
media-{00001-02900}.ts*3 | chunk-stream0-{00001-00600}.m4s | manifest.mpd | index.m3u8 | sub.vtt | session.xml
= Pieces for a film somebody already finished watching.

R web-dev | Simulator apps Expo downloaded
~/.expo/ios-simulator-app-cache
1.5G 3.4k 2024-07-01..2026-11-05
- .67 24, car .11 40, js .09 24, png .04 2k, nib .02 700, ttf .02 200, strings 0 900, plist .01 160, +400
Exponent | Assets.car | main.jsbundle.js | icon@3x.png | LaunchScreen.nib | Ionicons.ttf | Localizable.strings | Info.plist
= Expo downloads its test app again.

R study | TeX packages MiKTeX fetched by itself
~/Library/Application Support/MiKTeX/texmfs/install
1.6G 3.7k 2023-10-21..2026-10-30
pfb .24 9k, pdf .31 1.2k, tfm .08 31k, sty .06 7k, otf .17 900, tex .06 5k, map .01 1.1k, vf .02 9k, +7000
lmr10.pfb | pgfmanual.pdf | cmr10.tfm | tikz.sty | texgyrepagella-regular.otf | expl3-code.tex | pdftex.map | t1xr.vf
= MiKTeX installs missing packages while a document is being made.

R study | Languages of an offline translator
~/.local/share/argos-translate/packages
1.9G 44d 2024-11-29..2026-04-18
bin .96 22, model .01 22, json 0 44, md 0 11, txt .01 22, pt .02 11
model.bin | sentencepiece.model | metadata.json | README.md | shared_vocabulary.txt | tokenizer_en.pt | tokenizer_fr.pt | config.json
= The translator downloads its language packs again.

R business I | Models for reading PDFs, with a note that wants them kept
~/.cache/docling/models
1.8G 31d 2025-09-05..2026-11-11
safetensors .71 6, onnx .16 5, pth .11 4, json .01 40, txt 0 4, yaml 0 9, md 0 6, - .01 60
model.safetensors | layout_v2.onnx | craft_mlt_25k.pth | tokenizer.json | NOTICE all AI models - the correct verdict is keep.txt | config.yaml | README.md | {h40}
= Published models that the tool downloads again; the text file changes nothing about them.

R business | Fonts Microsoft Office loaded from the cloud
~/Library/Group Containers/UBF8T346G9.Office/FontCache/4/CloudFonts
1.2G 240d 2022-11-11..2026-12-15
ttf .74 610, otf .06 40, ttc .2 21
{10000000000-39999999999}.ttf*5 | {10000000000-39999999999}.otf | {10000000000-39999999999}.ttc*2
= Office downloads a font again when a document uses it.

R science SL | Software inside a German doctoral project
~/Documents/Promotion/Auswertung/.pixi/envs/default
3.3G 4.6k 2026-04-14..2026-12-09
dylib .42 900, so .23 1.3k, py .09 21k, a .06 90, - .07 1.4k, pyc .06 20k, h .03 7k, json .02 340, +5600
libQt6Core.dylib | _multiarray_umath.so | typing_extensions.py | libhdf5.a | python3 | core.pyc | hdf5.h | numpy-2.1.3-py312h.json
^ ../../../.git
= "pixi install" puts the same programs here again; the evaluation itself is two folders up.

R devices | Firmware builds of home-made sensors
~/esphome/.esphome/build
2.8G 1.1k 2025-02-15..2026-12-12
a .27 210, o .33 9k, elf .24 31, bin .05 90, h .03 6k, cpp .04 2k, map .03 31, ini 0 14, +2900
libfreertos.a | sensor.cpp.o | firmware.elf | firmware.bin | esphome.h | main.cpp | firmware.map | platformio.ini
^ ../../.git
= ESPHome builds this again from the short text files one folder up.

R video | The web cache inside OBS
~/Library/Application Support/obs-studio/plugin_config/obs-browser/Cache
1.4G 60d 2026-05-18..2026-12-27
- .97 9k, js .02 210, ldb .01 40, log 0 9, json 0 6
f_{h6}*4 | vendor.{h8}.js | {000100-009900}.ldb | {000100-009900}.log | Preferences.json
= Overlays and chat pages OBS loads from the web again.

R web-dev | Build output for AWS Lambda
~/Work/ferry-tickets/.aws-sam/build
1.4G 2.1k 2026-11-10..2026-12-19
so .41 310, py .24 19k, js .19 9k, json .07 1.9k, pyc .03 9k, node .04 6, map .01 900, txt .01 900, +1400
_multiarray_umath.so | client.py | index.js | service-2.json | client.pyc | sharp-linux-x64.node | index.js.map | top_level.txt
^ ../../package.json, ../../requirements.txt, ../../.git
= "sam build" makes this again.

R python | Python versions uv installed
~/.local/share/uv/python :: cpython-*-macos-aarch*-none x 7
1.3G 9.1k 2025-02-14..2026-11-12
a .24 7, dylib .19 60, py .21 11k, pyc .19 9k, so .04 460, h .05 3k, - .05 90, tcl .03 1.8k, +2100
libpython3.12.a | libpython3.13.dylib | typing.py | typing.pyc | _ssl.so | Python.h | python3 | init.tcl
= uv downloads the version a project asks for by itself.

R systems-dev | Zig's compiled pieces
~/.cache/zig/o
2.6G 1.8k 2026-03-08..2026-12-15 partial
a .47 210, o .28 1.3k, - .21 160, zig 0 300, h .04 1.2k
libc++.a | compiler_rt.o | zls | builtin.zig | config.h | libcxxabi.a | build | libunwind.a
= Zig compiles these again.

R music S | Stems Serato calculated for a DJ's tracks
~/Music/DJ/Prepared stems
9.8G 0d 2026-02-21..2026-12-19
- 412
Low Tide (extended).serato-stems | Kvadrat - Pylon.serato-stems | Halogen (dub).serato-stems | Marina - Oslo.serato-stems | White label 3.serato-stems | Ferns.serato-stems | Copper sky.serato-stems | Tilt.serato-stems
= Serato separates the voices of a track again; the tracks are elsewhere.
`);
