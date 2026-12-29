# Facts, download, help and price pages

`pages/facts.json` is the one place for version, price, limits and requirements. The pages use them as `{{version}}`, `{{price}}` and so on, so
every page says the same. `node scripts/build-pages.mjs` writes `site/help/*.html`, `site/facts.html`, `site/download.html` (and previews),
their lines in the sitemap and in llms.txt. `node scripts/check-pages.mjs` must pass before it goes live: it also compares the facts with the
home page, the terms, the structured data, the update feed and the app's own code.

`/mac-storage-terms` is made from `guides/terms.json`: a word, two or three plain sentences, and the guide that says what to do. It has to say the same as the guide.
`/mac-storage-tests` is made from `guides/tests.json`: only things we measured ourselves, each with the guide that describes it. A new line there needs
the same number in that guide.

A page about a test names the version it was made with: `"version": "0.9.4"` in its header. Without that line, a page shows the newest one.

A help page: the title is the question, the first two sentences are the whole answer, 200 to 400 words, the exact words of the buttons.
After a new version: change `version`, `released` and `size`, add it to `pages/versions.json`, build, check. (The Release workflow does the first part.)
