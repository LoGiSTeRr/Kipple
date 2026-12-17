# Kipple support: "Talk to Daniel"

The app's **Talk to Daniel** tab writes here; you answer from your own inbox.

- A message from the app is saved, then emailed to you with **Reply-To: reply+<conversation>@kippleclean.app**.
- Hit Reply in Gmail (or any mail app). Your answer appears in their Kipple tab, and a copy goes to their inbox if
  they left an email. If they reply to that email, it joins the same conversation and comes to you again.
- Anything else sent to the domain (hello@…) is forwarded to you unchanged.
- No accounts. A conversation is a random id the app keeps; the app also sends its version, macOS version, Free/Pro
  and whether Full Disk Access is on (the user can switch that off). Nothing about their files.

## Set up (once, about 15 minutes)

1. **Resend** (sends the emails): make an account at resend.com, add the domain `kippleclean.app`, and add the DNS
   records it shows in Cloudflare (DNS › Records). Create an API key with "Sending access".
2. **Conversations store**: in this folder, `npx wrangler kv namespace create THREADS` and paste the id into
   `wrangler.toml`. Put your email in `FOUNDER_EMAIL` there.
3. **Deploy**: `npx wrangler deploy`, then `npx wrangler secret put RESEND_API_KEY` and paste the key.
4. **Address**: Workers › kipple-support › Settings › Domains & Routes › add the custom domain
   `support.kippleclean.app`.
5. **Email in**: Email › Email Routing: verify your own address as a destination, then Routing rules › Catch-all ›
   Send to a Worker › `kipple-support`.
6. The app's Info.plist (`KippleSupportServer`) points at `https://support.kippleclean.app`.

Without that key (or when the server can't be reached) the app's tab opens a pre-filled email to hello@kippleclean.app instead.

## Test

`node --test` (also runs in CI).
