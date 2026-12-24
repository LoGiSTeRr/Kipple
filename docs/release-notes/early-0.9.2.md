An early version of Kipple, out before Apple has finished setting up the developer account that signs it. It's the full app: a license key from kippleclean.app works in it.

New in 0.9.2:

- Attachments you opened in Mail are listed by their own file name, not by a folder code. Kipple also warns that a form you filled in may exist only there.
- pnpm's store isn't offered for cleaning anymore. Tools you installed with `pnpm add -g` live in it, so Kipple now shows its size and pnpm's own command instead.
- Old macOS installers: the size in the explanation is up to date.

**Because Apple hasn't checked this version yet, macOS stops it the first time you open it:**

1. Open the download and drag Kipple to Applications. If you have 0.9.1, let the new one replace it.
2. Open Kipple. macOS says it can't check it. Click **Done** (not Move to Trash).
3. Open System Settings › Privacy & Security, scroll down to Security and click **Open Anyway**. The button is there for about an hour after step 2.
4. Confirm with your password, then click Open.

You do this once for each early version. After the change, macOS may ask you to turn on Full Disk Access again. The signed version will open without these steps.

macOS 14 Sonoma or later, Apple silicon and Intel.
