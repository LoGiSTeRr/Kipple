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
1. First launch: read the welcome, click **Start with AI** or **Start without AI**. Kipple then asks for Full Disk Access before it looks: follow its
   three steps. Did it notice by itself and start looking? Did macOS show any other permission prompt (it shouldn't)?
2. Note how long the scan takes and what your Mac is. Look at the jar: do the pebbles make sense? Is there
   a big stone that doesn't say what it is? Click a few. Drag one onto the Trash.
3. Open a few things in the list below. Are the explanations clear? Anything wrong or scary?
4. Open **Get Kipple Pro** in the sidebar, then close it three ways: **Not now**, the **✕** in its corner, and Esc.
5. Open **Talk to Daniel** (bottom of the sidebar, or Help › Talk to Daniel) and send anything: a bug, an idea,
   "hi". Daniel's reply shows up right there.
6. **Clean up** something small and safe (app caches are fine). Then click **Put Back**. Did everything come back?
7. Empty the Trash from the bin, if you're comfortable with that.

**Tidy (the desk)**
1. Click **Downloads** in the sidebar. Choose where sorted files should go.
2. Watch it read the files. Are the new names and folders sensible? Any name that's wrong or silly?
3. Leave a few files out, rename one yourself, right-click one › Put in Folder.
4. **Sort**. Then **Undo** in the header. Did every file go back under its old name?
5. Try **Duplicates** and **History**.

**The free parts (no key needed, in the download from the website)**

1. If you chose **Start with AI**, the answers come by themselves after the scan. Otherwise press **AI analysis** on **Storage** ("The first one is free"). A sheet says what is sent. Press **Analyze for Free**.
2. Do the answers make sense for folders you know? Is anything called safe to remove that you'd miss?
3. Close the answers: the buy window opens once, with the amount AI found. **Not now** closes it for good.
4. Press **AI analysis** again: it has a lock now and leads to Kipple Pro.
5. In **Tidy**, the button says "Sort 10 files free" (or fewer, if there are fewer). Sort, look at the result, then
   **Undo**: the files are back, and so are the free ones.

**AI analysis (Pro, needs a real Pro key)**

AI analysis asks an AI about the big folders Kipple doesn't recognise. It goes through Kipple's license server,
which only knows real keys: with the test key it says it isn't available. Ask Daniel if you'd like to try it.
Each license comes with 300 AI credits: a Quick analysis uses about 1, a Deep one about 13.

1. On **Storage**, press **AI analysis** (the sparkles). The first time, a sheet says exactly what is sent and asks
   you to turn it on. Is it clear? Does anything in it worry you?
2. Turn it on. When it's done, look at **Found by AI analysis**: do the answers make sense for folders you know?
   Is anything called safe to remove that you'd actually miss? That's the most important thing to tell us.
3. Nothing in "Found by AI analysis" should be ticked for you, and **Clean up safe items** shouldn't include it.
   Tick one small thing you agree with, clean it, then **Put Back**.
4. **AI analysis: keep**: these are explained only. Check there's no way to remove them from Kipple.
5. Under the button you should see how many credits are left, a little fewer than before. Click it: can you tell Quick
   from Deep? Quit and reopen: are the answers still there?
6. Turn Wi-Fi off and press it again: Kipple should explain that it couldn't connect, and no credits should go.
7. **Settings › AI analysis** turns it off. Afterwards, does the button ask again before sending anything?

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
