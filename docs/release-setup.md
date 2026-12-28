# Release setup: signing, notarization, updates, domain

Four one-time jobs. After them, a release is one command: `git tag v1.0.0 && git push origin v1.0.0`.
**The short way:** `scripts/apple-signing.ps1` does the openssl work. `request` makes the private key and
`developer-id.csr`; with Apple's `.cer` and `.p8` in Downloads, `finish` packs them and puts each of the 8 GitHub secrets
on the clipboard, one after the other. Sections 1 to 3 say what it does and what to click at Apple.

Secrets go into **GitHub › LoGiSTeRr/Kipple › Settings › Secrets and variables › Actions › New repository
secret**. Never paste them into chat, email or the repo.

---

## 1. Developer ID certificate (about 15 minutes, on this Windows PC, no Mac)

Daniel's own Apple Developer account (Individual, $99/year) signs Kipple, for good. Only the **Account
Holder** can make a Developer ID certificate. Claude runs the openssl steps; the private key never leaves the PC.

1. **Make the request** (Git Bash, in a folder outside the repo, e.g. `C:\Users\UM3402YA\kipple-secrets`):
   ```bash
   openssl genrsa -out developer-id.key 2048
   MSYS_NO_PATHCONV=1 openssl req -new -key developer-id.key -out developer-id.csr -subj "/emailAddress=borodinplum@gmail.com/CN=Daniel Borodin/C=AZ"
   ```
2. **Make the certificate.** [developer.apple.com/account](https://developer.apple.com/account) ›
   *Certificates, IDs & Profiles* › *Certificates* › **+** › **Developer ID Application** › Continue ›
   *Profile type: G2 Sub-CA* › upload `developer-id.csr` › Download (`developerID_application.cer`).
3. **Package it with its key** as a `.p12` macOS accepts (`-legacy`: macOS 14 refuses newer encryption):
   ```bash
   openssl x509 -inform DER -in developerID_application.cer -out developer-id.pem
   openssl pkcs12 -export -legacy -inkey developer-id.key -in developer-id.pem -out Certificates.p12 \
     -name "Developer ID Application"
   ```
   Choose a strong export password. The `.p12` plus that password can sign apps as Daniel: keep both in a
   password manager, never in chat, email or the repo.
4. **Note two things:**
   - the full name exactly as Apple shows it, e.g. `Developer ID Application: Daniel Borodin (AB12CD34EF)`;
   - the **Team ID** (the 10 characters in brackets; also at developer.apple.com › *Membership details*).

## 2. Notarization key (about 5 minutes, on the web)

Notarization is Apple scanning each release so Macs open it without warnings. Use an API key, not the Apple ID
password: it can do nothing else, and it can be revoked any time without touching the account.

1. [appstoreconnect.apple.com](https://appstoreconnect.apple.com) › *Users and Access* › *Integrations* ›
   *App Store Connect API* › *Team Keys* › **+** (if asked, request access first).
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

**Good to know**
- Kipple is signed by Daniel's own account for its whole life: macOS ties Full Disk Access to the signer, so
  switching accounts later would make every user turn it on again.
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
