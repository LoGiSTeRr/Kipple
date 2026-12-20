# Kipple support: "Talk to Daniel"

The app's **Talk to Daniel** tab writes here; you answer from your own inbox.

- A message from the app is saved, then emailed to you with **Reply-To: reply+<conversation>@kippleclean.app**.
- Hit Reply in Gmail (or any mail app). Your answer appears in their Kipple tab, and a copy goes to their inbox if
  they left an email. If they reply to that email, it joins the same conversation and comes to you again.
- **Write your answer above the quoted text** (below it or between quoted lines also works). A reply with nothing
  left once the quote is taken out is not posted: you get a "your reply wasn't posted" email instead.
- Only replies from `FOUNDER_EMAIL` count as yours; their replies count only from the address they left.
- If they answer by email with attachments, the text joins the conversation and the original email (with the files)
  is forwarded to you.
- If the email telling you about a message fails (Resend down, key revoked, quota), the message is still saved and
  the Worker retries every 10 minutes. Every morning (07:00 UTC) you get a digest of conversations whose last message
  is theirs and has waited more than a day (for up to a week), with the address to answer each one.
- If they clear their email in the app, copies stop going to it.
- Anything else sent to the domain (hello@…) is forwarded to you unchanged.
- No accounts. A conversation is a random id the app keeps; the app also sends its version, macOS version, the Mac
  model, Free/Pro, whether Full Disk Access is on, and the disk's free and total space (the user can switch that off).
  Nothing about their files.

## Set up (once, about 15 minutes)

1. **Resend** (sends the emails): make an account at resend.com, add the domain `kippleclean.app`, and add the DNS
   records it shows in Cloudflare (DNS › Records). Create an API key with "Sending access".
2. **Conversations store**: in this folder, `npx wrangler kv namespace create THREADS` and paste the id into
   `wrangler.toml`. Put your email in `FOUNDER_EMAIL` there.
3. **Deploy**: `npx wrangler deploy`, then `npx wrangler secret put RESEND_API_KEY` and paste the key, and
   `npx wrangler secret put REPLY_SECRET` and paste any long random string (`openssl rand -hex 32`). Without
   REPLY_SECRET, anyone who knows a conversation's id can forge your From: address and post as you. The cron
   triggers in `wrangler.toml` are set up by the deploy.
4. **Address**: Workers › kipple-support › Settings › Domains & Routes › add the custom domain
   `support.kippleclean.app`.
5. **Email in**: Email › Email Routing: verify your own address as a destination, then Routing rules › Catch-all ›
   Send to a Worker › `kipple-support`.
6. The app's Info.plist (`KippleSupportServer`) points at `https://support.kippleclean.app`.

Without that key the app's tab opens a pre-filled email to hello@kippleclean.app instead.

## Look after it

- **A message didn't reach you**: Workers › kipple-support › Logs. Look for `founder email not sent`,
  `email refused by Resend` (with the HTTP status) and `founder email sent on retry`. Logs never hold message text
  or addresses. Waiting retries: `npx wrangler kv key list --binding THREADS --prefix unnotified:`.
- **Delete a conversation** (privacy request): the id is the 32 characters after `reply+` in the reply address.
  `npx wrangler kv key delete --binding THREADS <id>` (and `unnotified:<id>` if it exists). The app can also send
  `DELETE /v1/threads/<id>`. Copies in your mailbox and in Resend's logs are separate.

## Test

`node --test` (also runs in CI).
