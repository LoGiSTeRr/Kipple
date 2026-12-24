# Lab results, simctl runtime delete --dry-run, macOS 26.7.3, Xcode 26.6 Build version 17F113 , 2026-12-24 083ff37

## help
Perform operations on runtimes
Usage: simctl runtime <operation> <arguments>

Supported Operations:
	add <path> [-ma]
	     Add a runtime disk image to the secure storage area. The image will be staged, verified, and mounted.
	     When possible the image file will be cloned so no additional disk space will be used.
	     If stdout is a terminal and a copy is required then progress will be reported.

	     --move | -m
	          Remove the original file if the image is added successfully. If the image cannot be staged
	          or the add fails the original is not removed.
	     --async | -a
	          Print the UUID of the new image then exit, do not wait on the results of the add operation.

	delete (<identifier>|--notUsedSinceDays <days>) [--dry-run] [--keep-asset]
	     Delete a simulator runtime from the secure storage area. If runtime is a disk image
	     any booted simulators are shutdown and the disk is unmounted first.
	     Use the alias 'all' to delete all images.

	     --notUsedSinceDays <days> | -d <days>
	          Delete images not used within the past <days> days.
	     --dry-run | -n
	          Print what images would be deleted without actually deleting anything.
	     --keep-asset | -k
	          Keep the associated mobile asset when deleting the runtime.

	unmount <identifier>
	     Unmount a simulator runtime disk image without deleting it. Any booted simulators
	     using this runtime are shutdown and the disk is unmounted. The runtime remains
	delete (<identifier>|--notUsedSinceDays <days>) [--dry-run] [--keep-asset]
	     Delete a simulator runtime from the secure storage area. If runtime is a disk image
	     any booted simulators are shutdown and the disk is unmounted first.
	     Use the alias 'all' to delete all images.
--
	     --dry-run | -n
	          Print what images would be deleted without actually deleting anything.
	     --keep-asset | -k
	          Keep the associated mobile asset when deleting the runtime.
## before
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
ID 9E5E88EC-EB36-46F0-B865-8CA93ABA668D of 12
## dry run with the ID
Would delete P: 9E5E88EC-EB36-46F0-B865-8CA93ABA668D xrOS (26.4.1 - 23O249a) (Ready)
exit 0
## a minute later
xrOS 26.4.1 (23O249a) - 9E5E88EC-EB36-46F0-B865-8CA93ABA668D (Ready)
now 12 of 12
## the same without it
/dev/disk2s5   335032320 213195988 100653472    68% 1921028 1006534720    0%   /System/Volumes/Data
exit 0
gone after 15 s
/dev/disk2s5   335032320 200994924 112854536    65% 1922228 1128545360    0%   /System/Volumes/Data
