# CI for 587e5c9

- Unit tests: success
- Server tests (license, support): success
- Build: success
- Sparkle keys: success
- Test build for testers: success
- Screenshots: success
- Flow tests: success
- Flow tests without internet: success
- Hero video: skipped
- Launch smoke test: success
- Updates itself after one click: success
- Real-disk scan: success

## Build errors
```
```
## Test failures
```
Test Case '-[KippleCoreTests.CatalogTests testUnknownDetectorIsSkippedNotFatal]' started.
Test Case '-[KippleCoreTests.CatalogTests testUnknownDetectorIsSkippedNotFatal]' passed (0.001 seconds).
IOServiceMatchingfailed for: AppleM2ScalerParavirtDriver
```

# Flow tests

## Storage: clean to the Trash, the jar, Put Back
- ok: the scan's items are pebbles in the jar
- ok: Clean up offers the 8 MB of test caches (offers 8 MB)
- ok: during a scan, nothing is cleaned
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
- ok: Stop stops the reading, and the folder waits
- ok: …and it doesn't start again by itself
- ok: Read the files starts it again
- ok: Kipple read the folder
- ok: all 5 files are on the desk (5)
- ok: it suggests at least 3 changes (5)
    - Figma-124.5.dmg → Installers/Figma-124.5.dmg
    - IMG_4240.jpg → Pictures/IMG_4240.jpg
    - Screenshot 2026-11-28 at 10.14.03.png → Screenshots/Screenshot 2026-11-28 at 10.14.03.png
    - document (3).pdf → Invoices/Northwind Hosting invoice $96.00 2026-11-12.pdf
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

## Tidy without Pro: the first files are free, then the rest
- ok: without Pro, Auto-tidy can still be switched off, with no window about Pro
- ok: with 2 free files left, Sort takes 2 of 5
- ok: …without asking for Pro
- ok: the free sort finished
- ok: exactly 2 files moved (2)
- ok: no free files are left (0)
- ok: the others wait (3)
- ok: Undo works without Pro, and the folder is read again
- ok: …and gives the free files back (2)
- ok: sorted again
- ok: the rest opens Kipple Pro, and nothing moves (Your 10 free files are sorted. The other 3 are part of Kipple Pro.)
- ok: with Pro on, the rest is sorted by itself
- ok: every file is in its place (5 of 5)

## AI analysis: find unknown folders, describe them, answers, clean to the Trash, Put Back
    Kipple doesn't recognize these (free):
- ok: after the scan, Kipple looks for folders it doesn't recognize, in the background
- ok: the search finished (done)
    - c1: …/AIHome/Projects/ai-animations/out (bundle-a*, 4 members), 7 MB
    - c2: …/AIHome/Movies/Exports, 3 MB
    - c3: …/AIHome/Recordings, 3 MB
- ok: it lists the four render bundles as one group with their size (7 MB)
- ok: …the recordings folder (3 MB)
- ok: …and ~/Movies/Exports (3 MB)
- ok: no row claims to know what its folder is
- ok: no row offers to remove anything (Show in Finder only)
- ok: Clean up never includes them
- ok: the private stone's message points at the list
    One free analysis without Pro:
- ok: the free analysis is there
- ok: the button first shows what gets sent, and sends nothing
- ok: the free analysis finished (done)
- ok: it asked about the 3 folders, once, without a license key
- ok: it's used now, and AI analysis isn't switched on for good
- ok: the answers say it was the free one (Your free analysis)
- ok: the real answers open
- ok: closing them opens the buy window
- ok: …with what AI found on this Mac (7 MB)
- ok: it opens by itself only once
- ok: Move to Trash leads to Pro (Moving 2 MB to the Trash is part of Kipple Pro.)
- ok: with Pro on, the confirmation opens by itself
- ok: the second analysis opens Kipple Pro, saying why
- ok: installed again, Kipple thinks the free one is there
- ok: …the server says no, and Kipple Pro opens
- ok: …and it's remembered
    - c1: group …/AIHome/Projects/ai-animations/out (bundle-a*, 4 members), 7 MB
    - c2: folder …/AIHome/Movies/Exports, 3 MB
    - c3: folder …/AIHome/Recordings, 3 MB
- ok: the four render bundles were found (3 candidates)
- ok: …as one group (bundle-a*)
- ok: the recordings folder was found
- ok: no description holds the home folder's path
- ok: no description holds the user's name
- ok: every folder is described from ~
- ok: the bundles' description names the project's package.json
- ok: the server got every description (3)
- ok: …and answered each one
- ok: a Quick analysis cost what Quick costs (1)
- ok: the render bundles can be removed (4 in Found by AI analysis)
- ok: the recordings are not removable
- ok: the recordings are explained, under keep
- ok: nothing is ticked for the user
- ok: every removable folder says what it is
- ok: the path guard's list leaves the recordings out
- ok: Found by AI analysis is in the list (4 folders, 7 MB)
- ok: the list holds 2 group(s) of AI answers
- ok: every folder AI answered for is on one row, once (3 rows)
- ok: …with what AI called it
- ok: AI findings are never part of Clean up or emergency mode
- ok: the detail sheet knows what the AI said about each folder
- ok: the jar shows them as pebbles
- ok: the four bundles are picked by hand (4)
- ok: each says it changed in the last two days
- ok: a bundle with a key in it stays, whatever the AI said
- ok: the bundles left the project
- ok: the recordings stayed where they were
- ok: all four are in the Removal Log (4)
- ok: all four are in the Trash
- ok: the list no longer shows them
- ok: Put Back brought all four home
- ok: the list shows them again (4)
- ok: a saved analysis comes back into a new scan's results
- ok: an analysis from 31 days ago is saved
- ok: one older than 30 days doesn't come back
- ok: …on no row either
- ok: …and its saved file is gone

## Ask AI about these: the list's folders to the fake server, the answers back on the rows
- ok: before asking, 3 folders and no answers
- ok: the analysis finished
- ok: AI was asked about exactly the folders the list shows (3 of 3)
- ok: the level picked under the button (Quick) went along (["quick"])
- ok: the balance and the list's line show what it cost (Used 1 credit · 299 left)
- ok: the answers are in the list
- ok: …on the same rows, none twice (3 of 3)
- ok: the bundles' row now says what AI called them
- ok: …and leads to Found by AI analysis, where you choose
- ok: the rows still offer no way to remove anything themselves
- ok: the results open on what may be removable
- ok: a folder left out stays in the list, marked (Exports)
- ok: the next analysis asks about one less (2 of 3)
- ok: …and never mentions its name
- ok: with all of them left out, nothing is sent (The big folders left are private or left out by you, so nothing was sent to AI. Nothing was charged.)
- ok: Include Again in Settings brings them back

## AI credits: the level, out of credits, your own key, redeeming a code
- ok: Deep goes to the server as Deep
- ok: …and the line says what Deep cost (Used 13 credits · 287 left)
- ok: without enough credits, the credits sheet opens (for deep)
- ok: …nothing was charged (2 left)
- ok: …and the answers on screen stayed as they were
- ok: with no credits left, the button opens the credits sheet and asks nothing
- ok: with a key saved and switched on, the caption says Own API key
- ok: with your own key, the analysis went to the own-key analyzer
- ok: …nothing went to the credits server
- ok: …the credit balance didn't change (0 left)
- ok: …and the list says it used your own key
- ok: a credits code adds its 300 credits (300 of 600 credits left · 300 included, 300 bought)
- ok: an unknown code is refused, in plain words
- ok: a kipple://redeem link opens the credits sheet with its code (FLOW-LINK-1)
- ok: …also over the out-of-credits window
- ok: without Pro, the link opens Kipple Pro first, saying why

## AI as part of the scan: a yes first, then the answers come by themselves
- ok: while Kipple looks, it asks whether AI may look too
- ok: without a yes, the scan sends nothing
- ok: a yes during the scan waits for the scan, and the question is gone
- ok: …and Kipple no longer says that nothing leaves the Mac
- ok: the answers come with the scan, and it was the free one (done)
- ok: no window opens by itself: one line says what AI found (AI explained 2 big folders, 10 MB in all. 7 MB of it may be yours to remove.)
- ok: every folder on the list has its answer (3 of 3)
- ok: its button opens the answers
- ok: closing them opens the buy window, like after the button
- ok: the next scan sends nothing, and the answers are still there
- ok: Pro with AI analysis on, but no yes to every scan: nothing is sent
- ok: the yes doesn't pay for folders AI has explained before (Everything big on this Mac is already explained. Nothing was charged.)
- ok: a later scan asks only about the new folder, on Quick (["~/KippleFlowTest/AIHome/New Recordings/Take one.mp4"])
- ok: …and says so in a line (AI explained 1 new folder, 4 MB. Nothing in it looks safe to remove.)
- ok: …the earlier answers are all still there (4 of 4)
- ok: nothing new: nothing sent, nothing said
- ok: without internet a later scan stays quiet
- ok: …and the next one asks

All flows passed.