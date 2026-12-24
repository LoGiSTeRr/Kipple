# Lab results, the Trash on macOS 27.0.1 (26A434), arm64, 2026-12-24 62f44c0

## prepare
accessibility: true
ProductName:		macOS
ProductVersion:		27.0.1
BuildVersion:		26A434
System Integrity Protection status: disabled.
runner
sudo without a password

## long_continue
folder a-very-long-folder-name-number-01-of-many of item .Trash of folder runner of folder Users of startup disk
pressed Empty Trash: ok
says:
  215,373 Can’t move “a-very-long-folder-name-number-23-of-many” to the Trash because its pathname is too long.
  255,429 AXButton Skip
  255,523 AXButton Stop
  255,617 AXButton Continue
left in the Trash: a-very-long-folder-name-number-01-of-many 
pressed Continue: ok
folders left:       27
left in the Trash: a-very-long-folder-name-number-01-of-many 

## long_rename
folder a-very-long-folder-name-number-01-of-many of item .Trash of folder runner of folder Users of startup disk
1
2
3
4
5
6
     873
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 
left in the Trash: 

## long_now
folder a-very-long-folder-name-number-01-of-many of item .Trash of folder runner of folder Users of startup disk
menu Delete Immediately…: ok
  232,403 Are you sure you want to delete “a-very-long-folder-name-number-01-of-many”?
  290,403 This item will be deleted immediately. You can’t undo this action.
  354,397 AXButton Cancel
  354,515 AXButton Delete
  151,899 AXButton Empty
  406,97 iCloud Drive
  533,550 1 of 1 selected
  822,97 All Tags…
pressed Delete: ok
  215,373 Can’t move “a-very-long-folder-name-number-01-of-many” to the Trash because its pathname is too long.
  255,617 AXButton OK
  151,899 AXButton Empty
  406,97 iCloud Drive
  533,550 1 of 1 selected
  822,97 All Tags…
left in the Trash: a-very-long-folder-name-number-01-of-many 
pressed OK: ok
left in the Trash: a-very-long-folder-name-number-01-of-many 

## long_terminal
folder a-very-long-folder-name-number-01-of-many of item .Trash of folder runner of folder Users of startup disk
rm: exit 0
left in the Trash: 

## long_out
folder a-very-long-folder-name-number-01-of-many of item .Trash of folder runner of folder Users of startup disk
folder a-very-long-folder-name-number-04-of-many of item .Trash of folder runner of folder Users of startup disk
pressed Empty Trash: ok
says:
left in the Trash: 
left in the Trash: 
