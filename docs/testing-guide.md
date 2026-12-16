# Testing Kipple: a guide for testers

Thank you for trying Kipple before anyone else. Half an hour with the steps below already helps a lot.

## Install

1. Download **Kipple-test.dmg**:
   https://github.com/LoGiSTeRr/Kipple/releases/download/test-build/Kipple-test.dmg
2. Open it and drag **Kipple** onto **Applications**.
3. Open Kipple. macOS will refuse the first time (this test build isn't notarized by Apple yet). Go to
   **System Settings › Privacy & Security**, scroll down, click **Open Anyway**, and confirm.
4. To try everything, unlock Pro: when Kipple asks, enter the test key **KIPPLE-TEST-0000-0000-0000**.

Kipple does real things: **Clean up** really moves files to the Trash and **Sort** really renames and moves
files. Everything can be undone (Put Back under the jar, History in the sidebar), but start with things you
don't mind, and keep a Time Machine backup as you always should.

A newer test build can come any day: download it again from the same link (it doesn't update itself). macOS may
ask for Full Disk Access again after each new test build.

## What to try (about 30 minutes)

**Storage (the jar)**
1. First launch: read the welcome, click Start. Kipple then asks for Full Disk Access before it looks: follow its
   three steps. Did it notice by itself and start looking? Did macOS show any other permission prompt (it shouldn't)?
2. Note how long the scan takes and what your Mac is. Look at the jar: do the pebbles make sense? Is anything still
   a big grey stone? Click a few. Drag one onto the Trash.
3. Open a few things in the list below. Are the explanations clear? Anything wrong or scary?
4. Open **Get Kipple Pro** in the sidebar, then close it three ways: **Not now**, the **✕** in its corner, and Esc.
5. Open **Talk to Daniel** (bottom of the sidebar) and send anything: a bug, an idea, "hi". Until the support server
   is live it opens a ready-to-send email instead.
5. **Clean up** something small and safe (app caches are fine). Then click **Put Back**. Did everything come back?
6. Empty the Trash from the bin, if you're comfortable with that.

**Tidy (the desk)**
1. Click **Downloads** in the sidebar. Choose where sorted files should go.
2. Watch it read the files. Are the new names and folders sensible? Any name that's wrong or silly?
3. Leave a few files out, rename one yourself, right-click one › Put in Folder.
4. **Sort**. Then **Undo** in the header. Did every file go back under its old name?
5. Try **Duplicates** and **History**.

**Everything else**
- Settings (⌘,), the menu bar watcher, Auto-tidy for Downloads.
- Dark mode, a small window, a big window.
- Quit and reopen: does it remember things?

## What to report

Anything that surprised you, confused you, felt slow, looked broken or made you nervous. Small things count.

For each, if you can:
- **what you did**, **what happened**, **what you expected**;
- a **screenshot** (⇧⌘4) or a short screen recording (⇧⌘5);
- your **Mac** (Apple menu › About This Mac: chip, macOS version) and roughly how full your disk is.

If Kipple crashes, macOS offers to show a report: copy it into your message. Kipple's own log (counts only,
no file names) is in Console.app: search for `app.kipple`.

Send everything to the Kipple developer however you usually talk. Thank you!
