# Lab results, the Trash on macOS 27.0.1 (26A434), arm64, 2026-12-24 244aaab

## prepare
accessibility: true
ProductName:		macOS
ProductVersion:		27.0.1
BuildVersion:		26A434
System Integrity Protection status: disabled.
runner
sudo without a password

## byhand
--- a locked file, moved to the Trash with Command-Delete
says:
  215,373 Item “locked.txt” is locked. Do you want to move it to the Trash anyway?
  255,523 AXButton Stop
  255,617 AXButton Continue
  91,314 T
  406,97 iCloud Drive
  822,97 All Tags…
pressed Continue: ok
  91,314 T
  406,97 iCloud Drive
  822,97 All Tags…
left in the Trash: locked.txt 
/Users/runner/.Trash:
total 8
-rw-r--r--  1 runner  staff  uchg 2 Dec 24 21:34 locked.txt

/Users/runner/Desktop/T:
total 0

## locked
-rw-r--r--  1 runner  staff  uchg 2 Dec 24 21:34 locked.txt
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 

## open_file
document file open.bin of item .Trash of folder runner of folder Users of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 

## open_doc
document file letter.txt of item .Trash of folder runner of folder Users of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 
TextEdit still runs

## running_app
2922 /Users/runner/Desktop/T/Calc.app/Contents/MacOS/Calculator
application file Calc.app of item .Trash of folder runner of folder Users of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 
2922 /Users/runner/Desktop/T/Calc.app/Contents/MacOS/Calculator

## mounted_dmg
document file lab.dmg of item .Trash of folder runner of folder Users of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 
LabDisk Macintosh HD hdiutil: couldn't eject "disk5" - Resource busy

## admins_folder
folder rootish of item .Trash of folder runner of folder Users of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 

## forbidden
document file acl.txt of item .Trash of folder runner of folder Users of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 

## system_lock
document file schg.txt of item .Trash of folder runner of folder Users of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 

## long_path
    1116
folder a-very-long-folder-name-number-01-of-many of item .Trash of folder runner of folder Users of startup disk
pressed Empty Trash: ok
says:
  215,373 Can’t move “a-very-long-folder-name-number-23-of-many” to the Trash because its pathname is too long.
  255,429 AXButton Skip
  255,523 AXButton Stop
  255,617 AXButton Continue
left in the Trash: a-very-long-folder-name-number-01-of-many 
pressed Skip: ok
left in the Trash: a-very-long-folder-name-number-01-of-many 

## many
folder many of item .Trash of folder runner of folder Users of startup disk
pressed Empty Trash: ok
100,000 files gone after 12 s

## readonly_disk
says:
  100,152 ReadOnly
  534,462 1 of 1 selected
"disk7" ejected.
