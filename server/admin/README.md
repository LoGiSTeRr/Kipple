# kippleclean.app/admin

Who visits the website, from where, and what they do. A Cloudflare Worker (`kipple-admin`) beside the site, with its own
D1 database. The site itself doesn't need it: if it's down, pages work and nothing is counted.

- `site/count.js` on every page sends page views, the time on the page and a few clicks (demo, download, checkout, exit
  links) to `/api/hit`. `count.js` here stores them. No cookies; the IP address is never stored: it goes into a number
  made with a secret that changes every day and is deleted the next (`tidy`). So a "visitor" is one person on one day.
  What we promise about it: site/privacy.html › This website. Change both together.
- `worker.js` serves the dashboard and its data to one person: a button emails a sign-in link to
  `FOUNDER_EMAIL`. The button isn't on /admin, where anyone could press it, but at `/admin/<DOOR>`. `DOOR` is a secret of
  this Worker (32 to 64 of a-z and 0-9): `npx wrangler secret put DOOR`. A new one closes the old address.
- Sales come from Whop through the license server's back door (`server/license/inside.js`, a service binding), without
  names. A sale goes to the visitor who saw the thank-you page at that moment; the others count in the totals only.
- `ui/` is the page (React, built into `public/admin/`, committed). `ui/stats.js` does all the adding up in the browser.
- Browsers that opened /admin aren't counted (`kippleMe` in their local storage).

```
npm test                 # node 22.13+: the counter, signing in, the sums
npm install && npm run build      # after changing ui/
npx wrangler d1 migrations apply kipple-admin --remote     # after adding a file to migrations/
npx wrangler deploy      # after `npm run deploy` in server/license, when inside.js changed
```
