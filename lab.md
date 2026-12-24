# Lab results, the Trash on macOS 15.8.3 (24H241), arm64, 2026-12-24 09d4db4

## prepare
accessibility: true
ProductName:		macOS
ProductVersion:		15.8.3
BuildVersion:		24H241
System Integrity Protection status: disabled.
runner
sudo without a password

## byhand
--- a locked file, moved to the Trash with Command-Delete
says:
  208,373 Item “locked.txt” is locked. Do you want to move it to the Trash anyway?
  248,523 AXButton Stop
  248,617 AXButton Continue
  87,292 T
  98,627 AXPopUpButton icon view | as Icons
  335,91 iCloud Drive
  591,91 All Tags…
pressed Continue: ok
  87,292 T
  98,627 AXPopUpButton icon view | as Icons
  335,91 iCloud Drive
  591,91 All Tags…
left in the Trash: locked.txt 
/Users/runner/.Trash:
total 8
-rw-r--r--  1 runner  staff  uchg 2 Dec 24 22:08 locked.txt

/Users/runner/Desktop/T:
total 0

## locked
-rw-r--r--  1 runner  staff  uchg 2 Dec 24 22:08 locked.txt
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 

## open_file
document file open.bin of item .Trash of folder runner of folder Users of item .nofollow of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 

## open_doc
document file letter.txt of item .Trash of folder runner of folder Users of item .nofollow of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 
TextEdit still runs

## running_app
2270 /Users/runner/Desktop/T/Calc.app/Contents/MacOS/Calculator
application file Calc.app of item .Trash of folder runner of folder Users of item .nofollow of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 
2270 /Users/runner/Desktop/T/Calc.app/Contents/MacOS/Calculator

## mounted_dmg
document file lab.dmg of item .Trash of folder runner of folder Users of item .nofollow of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 
LabDisk Macintosh HD "disk5" ejected.

## admins_folder
folder rootish of item .Trash of folder runner of folder Users of item .nofollow of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 

## forbidden
document file acl.txt of item .Trash of folder runner of folder Users of item .nofollow of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 

## system_lock
document file schg.txt of item .Trash of folder runner of folder Users of item .nofollow of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 

## long_path
    1116
folder a-very-long-folder-name-number-01-of-many of item .Trash of folder runner of folder Users of item .nofollow of startup disk
pressed Empty Trash: ok
says:
  208,373 Can’t move “a-very-long-folder-name-number-23-of-many” to the Trash because its pathname is too long.
  248,429 AXButton Skip
  248,523 AXButton Stop
  248,617 AXButton Continue
left in the Trash: a-very-long-folder-name-number-01-of-many 
pressed Skip: ok
left in the Trash: a-very-long-folder-name-number-01-of-many 

## many
folder many of item .Trash of folder runner of folder Users of item .nofollow of startup disk
pressed Empty Trash: ok
100,000 files gone after 15 s

## readonly_disk
says:
  92,487 ReadOnly
"disk5" ejected.
