# CI for a21ad63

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

## AI analysis: find unknown folders, describe them, answers, clean to the Trash, Put Back
    Kipple doesn't recognise these (free):
- ok: after the scan, Kipple looks for folders it doesn't recognise, in the background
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
- ok: the grey stone's message points at the list
- ok: Ask AI about these opens Kipple Pro for Free, saying why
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
- ok: the AI analysis section shows 2 group(s)
- ok: AI findings are never part of Clean up or emergency mode
- ok: the detail sheet knows what the AI said about each folder
- ok: the jar shows them as pebbles
- ok: the four bundles are picked by hand (4)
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
- ok: …and its saved file is gone

## Ask AI about these: the list's folders to the fake server, the answers back on the rows
- ok: before asking, 3 folders and no answers
- ok: the analysis finished
- ok: AI was asked about exactly the folders the list shows (3 of 3)
- ok: the level picked under the button (Quick) went along (["quick"])
- ok: the balance and the list's line show what it cost (Used 1 credit · 299 left)
- ok: the answers are in AI analysis's section
- ok: the bundles' row now says what AI called them
- ok: …and leads to Found by AI analysis, where you choose
- ok: the rows still offer no way to remove anything themselves
- ok: the results open on what may be removable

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
- ok: without Pro, the link opens Kipple Pro first, saying why

All flows passed.