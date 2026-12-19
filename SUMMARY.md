# CI for 7513f3b

- Unit tests: failure
- Server tests (license, support): success
- Build: success
- Sparkle keys: success
- Test build for testers: success
- Screenshots: success
- Flow tests: success
- Hero video: skipped
- Launch smoke test: success
- Real-disk scan: success

## Build errors
```
```
## Test failures
```
Test Case '-[KippleCoreTests.CatalogTests testUnknownDetectorIsSkippedNotFatal]' started.
Test Case '-[KippleCoreTests.CatalogTests testUnknownDetectorIsSkippedNotFatal]' passed (0.001 seconds).
/Users/runner/work/Kipple/Kipple/KippleCore/Tests/KippleCoreTests/TidyTests.swift:469: error: -[KippleCoreTests.DuplicateTests testDuplicatesNeverReachIntoAPhotoOrMusicAppsCatalogFolder] : XCTAssertTrue failed
Test Case '-[KippleCoreTests.DuplicateTests testDuplicatesNeverReachIntoAPhotoOrMusicAppsCatalogFolder]' failed (0.135 seconds).
Test Suite 'DuplicateTests' failed at 2026-12-19 07:43:17.476.
IOServiceMatchingfailed for: AppleM2ScalerParavirtDriver
Test Suite 'KippleCorePackageTests.xctest' failed at 2026-12-19 07:43:23.940.
Test Suite 'All tests' failed at 2026-12-19 07:43:23.941.
```

# Flow tests

## Storage: clean to the Trash, the jar, Put Back
- ok: the scan's items are pebbles in the jar
- ok: Clean up offers the 8 MB of test caches (offers 8 MB)
- ok: the caches left their folder
- ok: both are in the Removal Log (2)
- ok: both are in the Trash
- ok: the Put Back strip offers both
- ok: the list below no longer shows them
- ok: the jar waits while the result sheet covers it
- ok: after the sheet closes, the jar counts 8 MB cleaned (8 MB)
- ok: their pebbles crumbled away
- ok: the bin holds them (8 MB)
- ok: Put Back brought both folders home
- ok: the list shows them again
- ok: the jar no longer counts them as cleaned
- ok: their pebbles are back in the jar

## Tidy: read, sort into folders, Undo
- ok: Kipple read the folder
- ok: all 5 files are on the desk (5)
- ok: it suggests at least 3 changes (5)
    - Figma-124.5.dmg → Installers/Figma-124.5.dmg
    - IMG_4240.jpg → Pictures/IMG_4240.jpg
    - Screenshot 2026-11-28 at 10.14.03.png → Screenshots/Screenshot 2026-11-28 at 10.14.03.png
    - document (3).pdf → Invoices/Invoice $96.00 2026-11-12.pdf
    - tax-pack-2025.zip → Archives/tax-pack-2025.zip
- ok: Pro is on for the sort
- ok: the sort finished
- ok: every file is at its new name and place, none left behind
- ok: the shelf counted every file that moved (5 of 5)
- ok: every changed file left the desk
- ok: names don't repeat the document's heading (no "Invoice invoice")
- ok: Undo put every file back under its old name
- ok: nothing was left behind in the sorted folders
- ok: after Undo, Kipple read the folder again

All flows passed.