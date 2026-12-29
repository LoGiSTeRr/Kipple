# Writing a guide

One file per guide: `guides/<slug>.html`. `node scripts/build-guides.mjs` turns it into `site/guides/<slug>.html`, and adds
it to the guides index, the sitemap and llms.txt. `node scripts/check-guides.mjs` must pass before it goes live.
Never edit anything in `site/guides/` by hand.

## The file

A JSON header in a comment, then the article body in plain HTML:

```html
<!--
{
  "title": "Is It Safe to Delete Xcode DerivedData?",
  "h1": "Is it safe to delete <span class=\"ac\">DerivedData?</span>",
  "description": "90 to 160 characters. Says what the page answers, in words a person would search for.",
  "cluster": "developer",
  "pillar": false,
  "order": 2,
  "published": "2026-12-24",
  "updated": "2026-12-24",
  "answer": "20 to 85 words that fully answer the question on their own. This is what gets quoted.",
  "facts": [["Where it is", "<code>~/Library/Developer/Xcode/DerivedData</code>"], ["Comes back?", "Yes, on the next build"]],
  "card": "One sentence for the guides index and the 'Read next' cards.",
  "faq": [{ "q": "A real follow-up question?", "a": "A short answer. May contain links and <code>." }],
  "related": ["other-guide-slug", "another", "a-third"],
  "checked": "Exactly what was verified, how and on what. Never claim more than was done.",
  "cta": { "h": "Optional: a heading for the Kipple card", "p": "Optional: one or two sentences." }
}
-->
<h2>A question or a plain statement</h2>
<p>…</p>
```

`cluster` is an id from `clusters.json`. The closing `}` of the header sits alone at the start of its line.

## Building blocks

- A link to a guide that isn't written yet turns into plain words. If the words make no sense without the link ("More on X."), put
  `<span data-when-live="slug"> <a href="/guides/slug">More on X</a>.</span>` around it: it stays away until that guide exists.
- `<h2>` for sections (each one gets an anchor and a line in "On this page"), `<h3>` inside them. Never `<h1>`.
- `<ol>` for steps, `<ul>` for lists, `<pre><code>…</code></pre>` for commands (they get a Copy button; `<pre class="out">` for what a program shows, without one), `<code>` for paths and file names,
  `<kbd>` for keys, `<b>` for button and menu names.
- Menu paths: `<b>System Settings › General › Storage</b>`.
- Tables: `<div class="gtable"><table>…</table></div>`, numbers with `class="num"`, an optional `<caption>` for the source.
- Labels in tables: `<span class="v v-safe">Safe</span>`, `<span class="v v-care">Your call</span>`,
  `<span class="v v-keep">Leave it</span>`.
- `<p class="gnote">…</p>` for an aside, `<p class="gnote gwarn">…</p>` for something that can lose data.
- Pictures: `<figure><img src="/assets/guides/x.webp" alt="…" width="…" height="…" loading="lazy"><figcaption>…</figcaption></figure>`.
- Links to other guides: `/guides/<slug>`, from words that say what's there.

## The rules

`docs/seo/PLAYBOOK.md` says what makes a guide good enough to publish, and ends with the checklist a reviewer uses. The
rules below are the ones to have in mind while writing.

1. **One question per page.** If it needs an "and", it's two pages.
2. **Answer first.** The short answer stands alone. Each section opens with its own answer, then explains.
3. **True or not there.** Every path, command, menu name, size and version is verified against Apple's or the vendor's
   documentation, or was run on a real Mac (`docs/seo/lab/`). Not sure means leave it out. No invented tests, quotes,
   statistics or personal stories.
4. **Something others don't have.** What the folder really is, what makes it, whether it comes back and what that
   costs, what goes wrong. A page that only repeats the top results isn't worth publishing.
5. **Warn before the step, not after it.** Anything that can lose data says so first, and says how to undo it, or that
   it can't be undone.
6. **The free way comes first.** Every guide can be followed without Kipple. Mention Kipple where it truly helps, once or
   twice, by what it does today. The card at the end is added by the template.
7. **Kipple facts** come from README.md, site/index.html and Culprits.json (44 space hogs). They describe the
   newest version. Free: scan, explanations, previews, duplicate finding. Pro ($27 once): cleaning,
   renaming, sorting, Auto-tidy, removing duplicates, emergency mode, menu bar, AI analysis of big folders it doesn't know.
   Nothing is cleaned without your click, and files go to the Trash; the few things that can't (Time Machine snapshots, for
   example) say so first. Kipple never touches Photos, Messages, Mail or passwords.
8. **Voice:** short, plain, warm sentences, for someone who isn't technical unless the page is for developers. Sentence
   case. No em or en dashes, no exclamation marks, no hype, no filler openings, no "in this guide we will".
9. **Competitors fairly.** Say what they do well. Prices and features from their own site, with the date checked.
10. **Links:** at least three other guides from the text, where they help the reader right there, one of them the main
    guide of the cluster. `guides/plan.json` lists every guide and its address. Link to planned ones freely: until they're
    live the builder shows only the words, and the link appears by itself later. Sources that back a claim
    (Apple Support, vendor docs) are linked too.

## The picture for shared links

`python -X utf8 scripts/make-guide-cards.py` draws `site/assets/guides/og/<slug>.jpg` with the guide's headline for every guide
that has none. Changed a headline? Run it with the slug. Then build again.

## Pictures you can use

In `site/assets/guides/`. All of them are real Kipple screens with sample data: say so in the caption ("Kipple with sample
data"), and never quote the sizes in them as facts. One picture per guide at most, where it shows what the text is about.

| File | Size | Shows |
|---|---|---|
| kipple-storage-jar.webp | 954x490 | The disk as a jar, one pebble per thing, with the totals |
| kipple-app-caches.webp | 660x629 | App caches: what they are, steps by hand, sizes per app |
| kipple-iphone-backups.webp | 660x629 | iPhone and iPad backups with device names and dates |
| kipple-app-leftovers.webp | 660x629 | Leftovers of deleted apps |
| kipple-photos-library.webp | 660x629 | Photos library: Kipple only explains, Apple's tool does it |
| kipple-snapshots-confirm.webp | 580x620 | The warning before Time Machine snapshots are deleted for good |
| kipple-trash-confirm.webp | 580x620 | The list you see before anything moves to the Trash |
| kipple-tidy-downloads.webp | 972x966 | Tidy: new names and folders proposed for Downloads |
| kipple-tidy-sorted.webp | 970x650 | Tidy: the folder after sorting |
| kipple-duplicates.webp | 956x900 | Duplicates found by content, one kept |
| kipple-history.webp | 970x600 | History: every rename and move, with Undo |
| kipple-menu-bar.webp | 320x330 | The menu bar watcher |
