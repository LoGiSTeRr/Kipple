# Kipple: the AI cleaner and organizer for Mac

**Kipple is a Mac app that shows what fills your disk, explains folders in plain words, and names and sorts messy files.** Looking around is free. Kipple Pro ($27, once) does the cleaning and sorting for you. It runs on macOS 14 Sonoma or later, on Apple silicon and Intel.

[Website](https://kippleclean.app) · [Download](https://kippleclean.app/download) · [Pricing](https://kippleclean.app/pricing) · [Help](https://kippleclean.app/help/) · [All the facts](https://kippleclean.app/facts)

![Kipple's storage view with sample data: the disk drawn as a jar with one pebble for each thing that takes up space](site/assets/guides/kipple-storage-jar.webp)

*Kipple with sample data.*

## What does it do?

- **Explains your storage.** Kipple knows 44 kinds of things that fill a Mac, such as app caches, old iPhone backups, Xcode's leftovers, AI models and Time Machine's local copies. For each one it says what it is, whether it comes back, and what happens if you remove it.
- **Asks AI about the rest.** Some big folders aren't on any list. If you say yes, Kipple sends a short description of them to Anthropic's Claude and shows what each one probably is, and whether it should stay.
- **Cleans up safely.** You see every item before it goes. What you remove goes to the Trash and can be put back. A few things, like Time Machine's local copies, can only be deleted for good, and those ask separately.
- **Names and sorts files.** It reads documents and pictures on your Mac, turns `scan_0012.pdf` into a name that says what's in it, and proposes folders. You see the names first, and every sort can be undone.
- **Finds duplicates** by comparing what's in the files, not their names.

![Kipple's Tidy view with sample data: new names and folders proposed for a messy Downloads folder](site/assets/guides/kipple-tidy-downloads.webp)

## What's free, and what does Pro cost?

| | Free | Pro |
|---|---|---|
| Price | $0 | $27 once for one Mac, $39 once for up to 3 Macs |
| See what fills your Mac, with explanations | Yes | Yes |
| AI analysis of unknown folders | One | More, with 300 AI credits included |
| Preview new names and folders | Yes | Yes |
| Sort files | The first 10 | As many as you like |
| Find duplicates | Yes | Yes, and remove them |
| One-click cleanup, automatic tidying of Downloads, emergency mode, menu bar | No | Yes |

There's no subscription and no account. Every future version is included, and you can have your money back within 14 days.

## How does Kipple use AI?

In two separate places.

1. **File names and sorting** use the text and picture recognition that's built into macOS. It works without internet, and nothing leaves your Mac.
2. **AI analysis of unknown folders** uses Claude by Anthropic, either with Kipple's credits or with your own Anthropic key. It's off until you say yes.

The AI only gives an opinion. Nothing it finds is ticked for you, and Kipple checks a folder by itself before it offers to remove it. We asked it about 500 invented folders and published [what it got right and wrong](https://kippleclean.app/ai-folder-test), with [all folders, the answer key and the script](server/license/eval-500).

## What does it send?

Your files are never uploaded. Kipple goes online for four things: checking a license, checking for updates, messages you write, and AI analysis. An AI analysis sends the folder's path without your name, its size, the kinds of files in it, dates, up to 8 file names, and names of known project files. It never sends what's inside a file. There are no analytics in the app. More: [What does Kipple read, and what does it send?](https://kippleclean.app/help/what-kipple-reads-and-sends)

## What will it never remove?

Your Photos library, Messages, mailboxes, passwords and macOS itself. That rule is in the code, in [PathGuard.swift](KippleCore/Sources/KippleCore/PathGuard.swift), and neither the AI nor a faulty list can get around it. The full list: [What does Kipple never touch?](https://kippleclean.app/help/what-kipple-never-touches)

## When is something else the better choice?

- You only want a map of your disk: [DaisyDisk](https://daisydiskapp.com) does that very well.
- You want to write your own exact sorting rules: [Hazel](https://www.noodlesoft.com) is built for it.
- You like the Terminal and want it free: [Mole](https://github.com/tw93/Mole) is open source.
- You want malware scans and speed tools too: CleanMyMac has them, Kipple doesn't.

How they compare: [Kipple vs. CleanMyMac](https://kippleclean.app/guides/kipple-vs-cleanmymac), [Hazel](https://kippleclean.app/guides/kipple-vs-hazel), [Mole](https://kippleclean.app/guides/kipple-vs-mole).

## What did we find out by testing?

Most advice about Mac storage comes without a number, so we measured it on test Macs with macOS 15, 26 and 27:

- A Mac with 3 GB free was as quick as one with 100. At 2 GB, saving and searching took about twice as long.
- Deleting a copy made in Finder freed nothing, because such copies share their data.
- 13 deleted apps left 4 GB behind, in 112 places.
- 3,000 files on the desktop cost Finder about 770 MB of memory. Use Stacks doesn't give it back. One folder does.

All results, with the guide each one comes from: [Mac storage in numbers](https://kippleclean.app/mac-storage-tests).

## Free guides

More than 130 free guides about Mac storage, none of which need Kipple. The most useful ones:

- [Why is System Data so big on my Mac?](https://kippleclean.app/guides/why-is-system-data-so-big-on-mac)
- [What can I delete from my Mac's Library folder?](https://kippleclean.app/guides/what-can-i-delete-from-mac-library-folder)
- [What is this folder on my Mac?](https://kippleclean.app/guides/what-is-this-folder-on-my-mac)
- [Is it safe to let AI clean your Mac?](https://kippleclean.app/guides/is-it-safe-to-let-ai-clean-your-mac)
- [All guides](https://kippleclean.app/guides/)

## Questions

**Is Kipple open source?** No. The code is public so you can read what it does, but the [license](LICENSE) doesn't allow copying or selling it.

**Is this the clipboard manager called Kipple?** No. That's a different, open source project, and the two have nothing to do with each other.

**Who makes it?** Two co-founders: Daniel Borodin, who builds it, and Fakhraddin Yuzbashev. macOS shows Fakhraddin Yuzbashev as the developer, because Kipple is signed with that Apple Developer account. Write to hello@kippleclean.app and a person answers. Found a safety problem? See [SECURITY.md](SECURITY.md).

**How is it built?** [docs/development.md](docs/development.md) has the project layout, the tests, the safety rules in code and the release steps.
