# Release setup: signing, notarization, updates, domain

Four one-time jobs. After them, a release is one command: `git tag v1.0.0 && git push origin v1.0.0`.
Secrets go into **GitHub › LoGiSTeRr/Kipple › Settings › Secrets and variables › Actions › New repository
secret**. Never paste them into chat, email or the repo.

---

## 1. Your friend: Developer ID certificate (about 15 minutes, on his Mac)

Only the **Account Holder** of an Apple Developer account can make a Developer ID certificate.

1. **Make a request file.** Open *Keychain Access* › menu *Keychain Access* › *Certificate Assistant* ›
   *Request a Certificate From a Certificate Authority…*. His email, common name "Kipple", choose
   *Saved to disk*. This also creates the private key in his keychain.
2. **Make the certificate.** [developer.apple.com/account](https://developer.apple.com/account) ›
   *Certificates, IDs & Profiles* › *Certificates* › **+** › **Developer ID Application** › Continue ›
   *Profile type: G2 Sub-CA* › upload the request file › Download. Double-click the `.cer` to install it.
3. **Export it with its key.** Keychain Access › *login* › *My Certificates* › find
   "Developer ID Application: *His Name* (*TEAMID*)" › right-click › **Export…** › format `.p12` ›
   set a strong password. This file plus its password can sign apps as him: share it only through a
   password manager's secure share (1Password, Bitwarden) or in person, never over chat or email.
4. **Note two things:**
   - the full name exactly as shown, e.g. `Developer ID Application: John Smith (AB12CD34EF)`;
   - the **Team ID** (the 10 characters in brackets; also at developer.apple.com › *Membership details*).

## 2. Your friend: notarization key (about 5 minutes)

Notarization is Apple scanning each release so Macs open it without warnings. Use an API key, not his Apple
ID password: it can do nothing else, and he can revoke it any time without touching his account.

1. [appstoreconnect.apple.com](https://appstoreconnect.apple.com) › *Users and Access* › *Integrations* ›
   *App Store Connect API* › *Team Keys* › **+** (if asked, request access first; needs Admin).
2. Name "Kipple notarization", access **Developer** › Generate.
3. **Download API Key** (a `.p8` file; Apple lets you download it only once). Note the **Key ID** (next to
   the key) and the **Issuer ID** (top of the page).

## 3. You: add the secrets on GitHub

On Windows, turn the two files into text with PowerShell (this copies it to the clipboard):

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\Certificates.p12")) | Set-Clipboard
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\AuthKey_XXXXXXXXXX.p8")) | Set-Clipboard
```

| Secret | Value |
|---|---|
| `MACOS_CERTIFICATE_P12_BASE64` | the `.p12`, as base64 (first command) |
| `MACOS_CERTIFICATE_PASSWORD` | the password set when exporting the `.p12` |
| `DEVELOPER_ID_APPLICATION` | the full name, e.g. `Developer ID Application: John Smith (AB12CD34EF)` |
| `APPLE_TEAM_ID` | e.g. `AB12CD34EF` |
| `APPLE_API_KEY_P8_BASE64` | the `.p8`, as base64 (second command) |
| `APPLE_API_KEY_ID` | the Key ID |
| `APPLE_API_ISSUER_ID` | the Issuer ID |
| `SPARKLE_ED_PRIVATE_KEY` | the contents of `C:\Users\UM3402YA\kipple-secrets\sparkle-private-key.txt` (section 4) |

Then delete the base64 text from your clipboard history and keep the original files in your password manager.

**Good to know about using a friend's account**
- Kipple is signed as his team. Users don't see his name when they open it, but it's visible in the app's
  signature, and he's the one vouching for it to Apple.
- Moving to your own account later works, but macOS treats it as a different developer: users would be asked
  for Full Disk Access again once. Easiest is to stay on one account for the life of Kipple 1.
- The certificate lasts 5 years. If it's ever revoked, Kipple keeps working on Macs that already have it,
  but new downloads won't open until a release is signed with a new one.

## 4. The Sparkle key (updates)

Sparkle is what makes Kipple say "a new version is available" and update itself. Every update is signed with
a private key, and Kipple only installs updates whose signature matches the public key built into it. That
is what stops anyone else from pushing a fake "update" to your users.

- The **public** key is already in `Kipple/Info.plist` (`SUPublicEDKey`). Nothing to do.
- The **private** key was made on your PC on 15 December 2026:
  `C:\Users\UM3402YA\kipple-secrets\sparkle-private-key.txt` (one line of text). It is not in the repo.

What to do with it:
1. **Back it up now**, in your password manager (a secure note), and ideally a second place you control.
   If it's lost, every copy of Kipple already installed can never update again (they'd have to download
   a new version by hand). If someone else gets it, they could sign fake updates (they'd still need to
   host them where Kipple looks, on your site).
2. **Add it to GitHub** as the secret `SPARKLE_ED_PRIVATE_KEY` (open the file in Notepad, copy the one line).
   The release workflow signs each DMG with it and writes the update feed.
3. **Never make a new pair** (`scripts/sparkle-keys.mjs` refuses if the file exists): a new key wouldn't match
   the public key in copies people already have.

## 5. You: domain and site (kippleclean.app)

1. Register **kippleclean.app** (Cloudflare Registrar is simplest, since everything else is on Cloudflare).
   `.app` sites always use HTTPS, which Cloudflare handles.
2. **Site:** Cloudflare › *Workers & Pages* › *Create* › *Pages* › connect GitHub › `LoGiSTeRr/Kipple` ›
   build command: *(none)*, output directory: `site` › Deploy. Then *Custom domains* › add `kippleclean.app`.
   Every push to main updates the site, including the update feed (`site/appcast.xml`) after each release.
3. **Email:** Cloudflare › your domain › *Email* › *Email Routing* › route `hello@kippleclean.app` to your
   Gmail. Free, and replies can come from Gmail.
4. **License server:** after the Whop setup (`docs/whop-setup.md`), it can live at
   `license.kippleclean.app` (Worker › Settings › Domains & Routes) or on its `workers.dev` address.

## 6. First release

1. Whop done, license server deployed, its address in `Kipple/Info.plist` › `KippleLicenseServer`, the
   checkout link in `site/config.js` (I do these once you send the Whop details).
2. Write `docs/release-notes/1.0.0.md` (a few plain lines).
3. `git tag v1.0.0` then `git push origin v1.0.0`. The workflow checks every secret first and names anything
   missing, then builds, signs, notarizes and publishes `Kipple-1.0.0.dmg`, `Kipple.dmg` and the update feed.
4. Set `downloadURL` in `site/config.js` to
   `https://github.com/LoGiSTeRr/Kipple/releases/latest/download/Kipple.dmg`.
