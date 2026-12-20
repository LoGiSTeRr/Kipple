# Launch checklist (Kipple 1.0)

Everything that has to be true before kippleclean.app goes from "Coming soon" to selling. Tick in order.

## Signing: the friend's Apple Developer account (decided: it signs every version, for good)

macOS ties Full Disk Access to the signer. Changing accounts later would make every user turn it on again, so
Kipple stays on this one account. Fill these in when the certificate exists (never the secrets themselves):

| What | Value |
|---|---|
| Apple Developer account holder | _the friend's name: TBD_ |
| Team ID | `TBD__________` (10 characters) |
| Certificate | `Developer ID Application: TBD (TBD__________)` |
| Notarization key ID | `TBD_______` |
| Certificate expires | _TBD (5 years after it's made)_ |

Steps: [release-setup.md](release-setup.md) sections 1 to 3 (the friend makes the certificate and the
notarization key; you add them as GitHub secrets). The release refuses to run, naming every missing secret,
until they're all there.

## Before tagging

- [ ] The secrets above are on GitHub (Settings › Secrets and variables › Actions).
- [ ] `docs/release-notes/1.0.0.md` reads right (it's what the update window and GitHub show).
- [ ] CI is green on main (Build & test).
- [ ] Payments: a test purchase sent the key email; the key activated; the refund turned it off
      (`node check.mjs https://license.kippleclean.app <key>` in server/license before and after).

## Release 1.0.0

```
git tag v1.0.0
git push origin v1.0.0
```

The Release workflow builds, signs, notarizes and staples the app and the DMG, publishes them on GitHub,
writes the update feed (site/appcast.xml), switches the site to launched (Download serves the signed DMG,
Buy is back), and deletes the public test build.

- [ ] On a Mac that never had Kipple: download from kippleclean.app, open it. No "unidentified developer"
      warning, no "Open Anyway".
- [ ] Full Disk Access step, scan, jar, clean, Put Back, Tidy, Undo: a quick pass.
- [ ] Buy on the site: checkout, key email, Activate in the app.

## Prove updates work (before telling anyone)

Updates have never run for real until now. Ship a tiny 1.0.1 right away and watch a 1.0.0 Mac pick it up:

1. Change something small (a word in a screen), write `docs/release-notes/1.0.1.md`.
2. `git tag v1.0.1 && git push origin v1.0.1`.
3. On the Mac with 1.0.0: Kipple › Check for Updates…
   - [ ] The window shows "Kipple 1.0.1 is available" with the notes.
   - [ ] Install Update: Kipple quits, reopens as 1.0.1 by itself.
   - [ ] Still Pro, Full Disk Access still on, History still there.
4. In Settings, switch on "Install updates by themselves" for the next one.

If any box stays empty, don't announce: tell Claude what happened.

## Critical fixes later

If an update fixes something serious (anything that could touch the wrong file), put a line
`<!-- critical -->` in its release notes: Sparkle then shows it without "Skip This Version".
