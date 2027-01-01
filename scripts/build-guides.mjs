// Builds the guides: guides/*.html (source: a JSON header and the article body) -> site/guides/*.html (finished pages),
// plus the guides index, their lines in site/sitemap.xml and their section in site/llms.txt.
//
//   node scripts/build-guides.mjs           build everything
//   node scripts/check-guides.mjs           then check it (links, titles, structured data)
//
// The "What is this folder?" box on the guides page: guides/folders.json -> site/folders.json, read by site/folders.js.
// Its answers are written by hand from the guides. If a guide's verdict changes, change it there too.
//
// The site itself still has no build step: the finished pages are committed, like site/culprits.js.
// How to write a guide: guides/README.md.
import { readFileSync, writeFileSync, readdirSync, mkdirSync, rmSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const SRC = join(ROOT, "guides");
const SITE = join(ROOT, "site");
const OUT = join(SITE, "guides");
export const ORIGIN = "https://kippleclean.app";

export const CLUSTERS = JSON.parse(readFileSync(join(SRC, "clusters.json"), "utf8"));
/// Every guide that is planned or written (docs/seo/TOPICAL_MAP.md explains the choice).
export const PLAN = JSON.parse(readFileSync(join(SRC, "plan.json"), "utf8"));
/// What the "What is this folder?" box knows: places, a verdict, what it is, what to do, and the guide that says more.
/// "else" is where an entry leads as long as the guide in "to" isn't live yet.
/// Our own measurements, for the page "Mac storage in numbers". The guides they come from link back to it.
export const TESTS = JSON.parse(readFileSync(join(SRC, "tests.json"), "utf8"));
const TESTED = new Set(TESTS.map((x) => x.to.match(/^\/guides\/([\w-]+)/)?.[1]));
/// The words a Mac uses for its storage, for the page "Mac storage words".
export const TERMS = JSON.parse(readFileSync(join(SRC, "terms.json"), "utf8"));
/// The pages that aren't guides but answer the same questions, on the guides page.
const LISTS = [
  ["/mac-folders", "Mac folders from A to Z", (n) => `${n} folders and files: what each one is, whether it can go, and what you'd lose.`],
  ["/mac-storage-terms", "Mac storage words explained", () => `Purgeable, snapshot, System Data, swap: ${TERMS.length} words your Mac uses, in plain English.`],
  ["/mac-storage-tests", "Mac storage in numbers", () => `${TESTS.length} things we measured on test Macs, from full disks to 3,000 files on the desktop.`],
  ["/mac-cleaners", "Mac cleaners compared", () => "Price, what's free, where deleted files go, and what the AI in them does. All in one table."],
  ["/ai-folder-test", "We asked our AI about 500 folders", () => "What it got right, what it got wrong, and which folder names mislead it."],
];
export const FOLDERS = JSON.parse(readFileSync(join(SRC, "folders.json"), "utf8")).map(({ else: until, ...f }) =>
  until && !existsSync(join(SRC, `${f.to.split("#")[0]}.html`)) ? { ...f, to: until } : f);

export const esc = (s) => String(s).replace(/&(?!#?\w+;)/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
const unescape = (s) => s.replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;|&apos;/g, "'")
  .replace(/&nbsp;/g, " ").replace(/&rsquo;/g, "’").replace(/&amp;/g, "&");
export const plain = (html) => unescape(String(html).replace(/<[^>]+>/g, "")).replace(/\s+/g, " ").trim();
export const slugify = (s) => plain(s).toLowerCase().replace(/['’]/g, "").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
// "<" would end the script element early.
const ld = (o) => `<script type="application/ld+json">${JSON.stringify(o).replace(/</g, "\\u003c")}</script>`;
export const day = (iso) => new Date(iso + "T00:00:00Z").toLocaleDateString("en-US", { timeZone: "UTC", year: "numeric", month: "long", day: "numeric" });

export function readGuides() {
  return readdirSync(SRC).filter((f) => f.endsWith(".html")).sort().map((file) => {
    const raw = readFileSync(join(SRC, file), "utf8").replace(/\r\n/g, "\n");
    const m = raw.match(/^<!--\s*(\{[\s\S]*?\n\})\s*-->\n?([\s\S]*)$/);
    if (!m) throw new Error(`${file}: starts with <!-- { …JSON… } -->`);
    let meta;
    try { meta = JSON.parse(m[1]); } catch (e) { throw new Error(`${file}: header isn't valid JSON: ${e.message}`); }
    for (const k of ["title", "h1", "description", "cluster", "published", "updated", "answer", "card", "related"]) {
      if (meta[k] === undefined) throw new Error(`${file}: "${k}" is missing`);
    }
    if (!CLUSTERS[meta.cluster]) throw new Error(`${file}: unknown cluster "${meta.cluster}"`);
    return { slug: file.replace(/\.html$/, ""), file, ...meta, body: m[2].trim() };
  }).filter((g) => !g.draft);
}

const ICONS = `
  <link rel="icon" href="/favicon.ico" sizes="48x48">
  <link rel="icon" type="image/png" sizes="32x32" href="/favicon-32x32.png">
  <link rel="icon" type="image/png" sizes="16x16" href="/favicon-16x16.png">
  <link rel="apple-touch-icon" href="/apple-touch-icon.png">
  <link rel="manifest" href="/site.webmanifest">
  <link rel="alternate" type="application/rss+xml" title="Kipple guides" href="/guides/feed.xml">
  <link rel="preload" href="/fonts/InterVariable.woff2" as="font" type="font/woff2" crossorigin>
  <link rel="preload" href="/fonts/ShipporiMincho-SemiBold-latin.woff2" as="font" type="font/woff2" crossorigin>
  <link rel="stylesheet" href="/style.css">
  <link rel="stylesheet" href="/guides.css">`;

export function head({ title, description, url, type, extra = "", schema, picture = "/assets/og.png", script, copy, robots = "index, follow, max-image-preview:large, max-snippet:-1" }) {
  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${esc(title)}</title>
  <meta name="description" content="${esc(description)}">
  <meta name="author" content="Daniel Borodin">
  <meta name="robots" content="${robots}">
  <meta name="color-scheme" content="light">
  <meta name="theme-color" content="#f7f3eb">
  <link rel="canonical" href="${url}">
  <meta property="og:type" content="${type}">
  <meta property="og:site_name" content="Kipple">
  <meta property="og:locale" content="en_US">
  <meta property="og:title" content="${esc(title)}">
  <meta property="og:description" content="${esc(description)}">
  <meta property="og:url" content="${url}">
  <meta property="og:image" content="${ORIGIN}${picture}">
  <meta property="og:image:width" content="1200">
  <meta property="og:image:height" content="630">${extra}
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:creator" content="@danielborodin_">${ICONS}
  ${schema.map(ld).join("\n  ")}${script ? `\n  <script src="${script}" defer></script>\n  <noscript><style>.fbox { display: none; }</style></noscript>` : ""}${copy ? `\n  <script src="/copy.js" defer></script>` : ""}
  <script src="/count.js" defer></script>
</head>`;
}

export const NAV = `
<nav class="nav" aria-label="Main">
  <a class="brand" href="/"><img src="/assets/icon.png" alt="" width="28" height="28">Kipple</a>
  <a class="link" href="/#ai">AI</a>
  <a class="link" href="/#steps">How it works</a>
  <a class="link" href="/#features">Features</a>
  <a class="link" href="/guides/">Guides</a>
  <a class="link" href="/pricing">Pricing</a>
  <a class="btn btn-ink" href="/">See Kipple</a>
</nav>`;

export const FOOTER = `
<footer>
  <div class="wrap">
    <span class="brand"><img src="/assets/icon.png" alt="" width="22" height="22">Kipple</span>
    <span>Made by <a href="https://x.com/danielborodin_">Daniel Borodin</a> and Fakhraddin Yuzbashev · No cookies on this site · © 2026</span>
    <nav><a href="/pricing">Pricing</a><a href="/guides/">Guides</a><a href="/help/">Help</a><a href="/facts">Facts</a><a href="/about">About</a><a href="/privacy">Privacy</a><a href="/terms">Terms</a><a href="mailto:hello@kippleclean.app">Contact</a></nav>
  </div>
</footer>
</body>
</html>
`;

export const PERSON = { "@type": "Person", name: "Daniel Borodin", url: `${ORIGIN}/about`, jobTitle: "Developer of Kipple", sameAs: ["https://x.com/danielborodin_"] };
export const ORG = { "@type": "Organization", "@id": `${ORIGIN}/#org`, name: "Kipple", url: `${ORIGIN}/`, logo: { "@type": "ImageObject", url: `${ORIGIN}/icon-512.png` } };

/// Guides may link to guides that are planned but not live yet: until then only the words show. The link appears by
/// itself the next time the site is built with that guide in it.
function linkLive(html, live) {
  // A pointer that only makes sense as a link (<span data-when-live="slug"> …</span>) disappears until the guide is there.
  return html.replace(/<span data-when-live="([^"]+)">([\s\S]*?)<\/span>/g, (_, slug, words) => (live.has(slug) ? words : ""))
    .replace(/<a\b[^>]*href="\/guides\/([^"#\/]+)[^"]*"[^>]*>([\s\S]*?)<\/a>/g, (link, slug, words) => (live.has(slug) ? link : words));
}

/// Long paths and names may break after "/" and ".", and a very long name like DropboxFileProviderExtension between its words. Options like -a and --volumes, amounts, dates and the ending of a file name stay in one piece. Commands in <pre> stay as they are.
export function softBreaks(html) {
  return html.split(/(<pre>[\s\S]*?<\/pre>)/).map((part, i) => (i % 2 ? part
    : part.replace(/<code>((?:[^<]*\s)?--?[a-zA-Z][^<]*)<\/code>/g, (_, t) => `<code>${t.replace(/(^|\s)(--?[a-zA-Z][\w-]*)/g, '$1<span class="opt">$2</span>')}</code>`)
      .replace(/<code>([^<]{12,})<\/code>/g, (_, t) => `<code>${t.replace(t.includes(" ") && !t.includes("/") ? /(\.(?!\d|\w{2,5}$))(?=[^\s\/.])/g : /(\/|\.(?!\d))(?=[^\s\/.])/g, "$1<wbr>")
      .replace(/[A-Za-z0-9-]{15,}/g, w => w.replace(/([a-z0-9])(?=[A-Z][a-z])/g, "$1<wbr>"))
      .replace(/\b\d{4}-\d{2}-\d{2}(?:\.\w{2,5}$)?/g, '<span class="opt">$&</span>')}</code>`))).join("");
}

/// Each cell learns its column's heading, so phones can show a row as a small labelled card (guides.css).
export function labelCells(html) {
  return html.replace(/<table>([\s\S]*?)<\/table>/g, (table) => {
    const heads = [...(table.match(/<thead>([\s\S]*?)<\/thead>/)?.[1] ?? "").matchAll(/<th\b[^>]*>([\s\S]*?)<\/th>/g)].map((m) => plain(m[1]));
    return table.replace(/<tbody>[\s\S]*?<\/tbody>/g, (body) => body.replace(/<tr>([\s\S]*?)<\/tr>/g, (row) => {
      let i = 0;
      return row.replace(/<(th|td)\b/g, (cell) => { const label = heads[i++]; return label ? `${cell} data-th="${esc(label)}"` : cell; });
    }));
  });
}

/// Every h2 gets an id (its own, or one made from its text) and a line in "On this page".
export function withAnchors(body) {
  const toc = [];
  const html = body.replace(/<h2(?:\s+id="([^"]+)")?>([\s\S]*?)<\/h2>/g, (_, id, text) => {
    const anchor = id || slugify(text);
    toc.push([anchor, plain(text)]);
    return `<h2 id="${anchor}">${text}</h2>`;
  });
  return { html, toc };
}

function card(g) {
  return `<a class="gcard" href="/guides/${g.slug}"><b>${g.h1.replace(/<\/?span[^>]*>/g, "")}</b><span>${g.card}</span></a>`;
}

/// The folder search: site/folders.js fills it, in the browser. On the guides page, and in guides with "search": [three or four names to try].
export const folderBox = (names, list = true, label = "What is this folder?", hint = "A name or a path, like DerivedData") => `  <section class="fbox" id="what-is-this-folder">
    <label for="fq">${label}</label>
    <div class="ffield"><svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true"><circle cx="9" cy="9" r="6"/><path d="M13.5 13.5 17 17"/></svg><input id="fq" type="search" placeholder="${hint}" autocomplete="off" autocapitalize="off" autocorrect="off" spellcheck="false" aria-describedby="fhint"></div>
    <p class="fhint" id="fhint"><span>Try</span> ${names.map((n) => `<button type="button">${n}</button>`).join(" ")} <span>What you type stays in your browser.</span>${list ? ` <a href="/mac-folders">See every folder</a>` : ""}</p>
    <div class="fres" id="fres" aria-live="polite"></div>
  </section>`;

function article(g, all) {
  const url = `${ORIGIN}/guides/${g.slug}`;
  const cluster = CLUSTERS[g.cluster];
  const bySlug = new Map(all.map((x) => [x.slug, x]));
  const { html, toc } = withAnchors(labelCells(softBreaks(linkLive(g.body, bySlug))));
  const faq = (g.faq ?? []).map(({ q, a }) => ({ q, a: softBreaks(linkLive(a, bySlug)) }));
  const answer = linkLive(g.answer, bySlug);
  if (faq.length) toc.push(["questions", "Common questions"]);
  // The guides it names, as far as they're live. Fewer than three: more from the same topic, then the main guides.
  const related = g.related.map((s) => bySlug.get(s)).filter(Boolean);
  for (const x of [...all.filter((x) => x.cluster === g.cluster), ...all.filter((x) => x.pillar)]) {
    if (related.length < 3 && x.slug !== g.slug && !related.includes(x)) related.push(x);
  }

  // Its own picture for shared links, drawn by scripts/make-guide-cards.py
  const own = `/assets/guides/og/${g.slug}.jpg`;
  const picture = existsSync(join(SITE, own)) ? own : "/assets/og.png";
  const schema = [
    {
      "@context": "https://schema.org", "@type": "Article", headline: plain(g.h1), description: g.description,
      datePublished: g.published, dateModified: g.updated, author: PERSON, publisher: ORG,
      image: `${ORIGIN}${picture}`, mainEntityOfPage: url, articleSection: cluster.name, inLanguage: "en",
    },
    {
      "@context": "https://schema.org", "@type": "BreadcrumbList", itemListElement: [
        { "@type": "ListItem", position: 1, name: "Kipple", item: `${ORIGIN}/` },
        { "@type": "ListItem", position: 2, name: "Guides", item: `${ORIGIN}/guides/` },
        { "@type": "ListItem", position: 3, name: plain(g.h1), item: url },
      ],
    },
  ];
  if (faq.length) {
    schema.push({ "@context": "https://schema.org", "@type": "FAQPage",
      mainEntity: faq.map(({ q, a }) => ({ "@type": "Question", name: plain(q), acceptedAnswer: { "@type": "Answer", text: plain(a) } })) });
  }

  const facts = (g.facts ?? []).length
    ? `\n    <dl class="gfacts">${g.facts.map(([k, v]) => `<div><dt>${k}</dt><dd>${softBreaks(v)}</dd></div>`).join("")}</dl>` : "";
  const cta = g.cta ?? { h: "See what's filling your Mac", p: "Kipple explains what takes up space in plain English and says what's safe to remove. For folders nobody recognizes, ask its AI. Looking around is free." };

  return `${head({ title: g.title, description: g.description, url, type: "article", schema, picture, script: g.search && "/folders.js", copy: /<pre>/.test(g.body),
    extra: `\n  <meta property="article:published_time" content="${g.published}">\n  <meta property="article:modified_time" content="${g.updated}">` })}
<body class="gpage">
${NAV}

<main class="gwrap">
  <header class="ghead">
    <p class="gcrumb"><a href="/guides/">Guides</a> <span aria-hidden="true">›</span> <a href="/guides/#${g.cluster}">${cluster.name}</a></p>
    <h1>${g.h1}</h1>
    <p class="gby">By <a href="/about" rel="author">Daniel Borodin</a>, maker of Kipple · Updated <time datetime="${g.updated}">${day(g.updated)}</time></p>
  </header>

  <div class="gcols">
  <nav class="gtoc" aria-label="On this page"><b>On this page</b>${toc.map(([id, t]) => `<a href="#${id}">${esc(t)}</a>`).join("")}</nav>

  <article class="gbody">
    <div class="ganswer"><b>Short answer</b>${/^\s*<p/.test(answer) ? answer : `<p>${answer}</p>`}</div>${facts}${g.search ? `\n\n${folderBox(g.search)}` : ""}

${html}
${faq.length ? `
    <h2 id="questions">Common questions</h2>
    <div class="faq">${faq.map(({ q, a }) => `\n      <details><summary>${q}</summary><p>${a}</p></details>`).join("")}
    </div>` : ""}
${g.checked ? `\n    <p class="gchecked"><b>How this was checked.</b> ${g.checked}${TESTED.has(g.slug) ? ` Everything we've measured so far is on one page: <a href="/mac-storage-tests">Mac storage in numbers</a>.` : ""}</p>` : ""}
    <aside class="gcta">
      <img src="/assets/icon.png" alt="" width="52" height="52">
      <div><b>${cta.h}</b><p>${cta.p}</p></div>
      ${g.cluster === "cleaners" ? `<a class="btn btn-ink" href="/download">Download free</a>` : `<a class="btn btn-ink" href="/">See Kipple</a>`}
    </aside>

    <aside class="gauthor">
      <b><a href="/about">Daniel Borodin</a></b>
      <p>Independent developer and maker of Kipple, the AI cleaner and organizer for Mac. It explains what fills your disk and moves what you remove to the Trash first. Something here wrong or out of date? <a href="mailto:hello@kippleclean.app">Tell me</a> and I'll fix it.</p>
    </aside>
  </article>
  </div>
${related.length ? `
  <section class="grelated" aria-label="Related guides">
    <h2>Read next</h2>
    <div class="gcards">${related.map((r) => `\n      ${card(r)}`).join("")}
    </div>
  </section>` : ""}
</main>
${FOOTER}`;
}

function index(all) {
  const url = `${ORIGIN}/guides/`;
  const title = "Mac Storage and File Guides · Kipple";
  const description = "Plain-English guides to what fills a Mac, from System Data to Xcode and iPhone backups: what each thing is, whether it's safe to delete, and how.";
  const groups = Object.entries(CLUSTERS).map(([id, c]) => {
    const list = all.filter((g) => g.cluster === id).sort((a, b) => (b.pillar ? 1 : 0) - (a.pillar ? 1 : 0) || (a.order ?? 99) - (b.order ?? 99) || a.slug.localeCompare(b.slug));
    return { id, ...c, list };
  }).filter((c) => c.list.length);
  const schema = [
    { "@context": "https://schema.org", "@type": "CollectionPage", name: "Kipple guides", description, url, publisher: ORG,
      mainEntity: { "@type": "ItemList", itemListElement: groups.flatMap((c) => c.list).map((g, i) => ({ "@type": "ListItem", position: i + 1, url: `${ORIGIN}/guides/${g.slug}`, name: plain(g.h1) })) } },
    { "@context": "https://schema.org", "@type": "BreadcrumbList", itemListElement: [
      { "@type": "ListItem", position: 1, name: "Kipple", item: `${ORIGIN}/` }, { "@type": "ListItem", position: 2, name: "Guides", item: url }] },
  ];
  return `${head({ title, description, url, type: "website", schema, script: "/folders.js" })}
<body class="gpage">
${NAV}

<main class="gwrap">
  <header class="ghead">
    <span class="eyebrow">Guides</span>
    <h1>What's filling your Mac, <span class="ac">explained.</span></h1>
    <p class="lede">What each thing is, whether it's safe to delete, and how to do it by hand. No app needed, though Kipple does most of it for you.</p>
  </header>

${folderBox(["System Data", "duplicates", "vm_bundles", "Group Containers"], true, "Search the guides, or look up a folder", "Like Docker or iPhone backup")}
  <nav class="gtopics" aria-label="Topics">${groups.map((c) => `<a href="#${c.id}">${c.name} <small>${c.list.length}</small></a>`).join("")}<a href="#lists">Lists and tests <small>${LISTS.length}</small></a></nav>
${groups.map((c) => `
  <section class="ggroup" id="${c.id}">
    <h2>${c.name}</h2>
    <p>${c.intro}</p>
    <div class="gcards">${c.list.map((g) => `\n      ${card(g)}`).join("")}
    </div>
  </section>`).join("\n")}

  <section class="ggroup" id="lists">
    <h2>Lists and tests</h2>
    <p>Pages to look something up in, and what we found out by trying it.</p>
    <div class="gcards">${LISTS.map(([to, name, text]) => `\n      <a class="gcard" href="${to}"><b>${name}</b><span>${text(FOLDERS.length)}</span></a>`).join("")}
    </div>
  </section>

  <section class="ggroup ghow">
    <h2>How these guides are made</h2>
    <p>Kipple keeps a list of the folders that fill Macs, what makes them and whether they come back. These guides use that list. Commands and folder locations are checked against Apple's documentation or run on a real Mac, and each guide says which. What we measured there is <a href="/mac-storage-tests">on a page of its own</a>. When something can't be confirmed, it's left out. Kipple is a paid app, so where a guide mentions it, the free way to do the same thing is there too.</p>
  </section>
</main>
${FOOTER}`;
}

/// The guides on the homepage, in this order: the ones most people come for.
const HOMEPAGE = [
  "why-is-system-data-so-big-on-mac",
  "mac-storage-full-but-cant-find-files",
  "what-can-i-delete-from-mac-library-folder",
  "how-to-organize-files-on-mac",
  "do-you-need-a-mac-cleaner",
  "what-can-developers-delete-on-mac",
];

/// Rewrites what's between two marker lines, adding the markers at `before` the first time.
export function between(text, open, close, content, before) {
  const block = `${open}\n${content}\n${close}`;
  const a = text.indexOf(open), b = text.indexOf(close);
  if (a >= 0 && b > a) return text.slice(0, a) + block + text.slice(b + close.length);
  const at = before ? text.indexOf(before) : text.length;
  if (at < 0) throw new Error(`can't find where to add ${open}`);
  return text.slice(0, at) + block + "\n" + text.slice(at);
}

/// The 40 guides changed last, for feed readers and for search engines that look here for news (robots.txt names it too).
function feed(all) {
  const day = (d) => new Date(`${d}T00:00:00Z`).toUTCString();
  const newest = [...all].sort((a, b) => b.updated.localeCompare(a.updated) || b.published.localeCompare(a.published) || a.slug.localeCompare(b.slug)).slice(0, 40);
  return `<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:atom="http://www.w3.org/2005/Atom">
<channel>
  <title>Kipple guides</title>
  <link>${ORIGIN}/guides/</link>
  <atom:link href="${ORIGIN}/guides/feed.xml" rel="self" type="application/rss+xml"/>
  <description>What fills a Mac, what can go, and how to keep files in order. By the maker of Kipple, the AI cleaner and organizer for Mac.</description>
  <language>en-us</language>
  <lastBuildDate>${day(newest[0].updated)}</lastBuildDate>
${newest.map((g) => `  <item>
    <title>${esc(plain(g.h1))}</title>
    <link>${ORIGIN}/guides/${g.slug}</link>
    <guid isPermaLink="true">${ORIGIN}/guides/${g.slug}</guid>
    <pubDate>${day(g.updated)}</pubDate>
    <description>${esc(plain(g.answer))}</description>
  </item>`).join("\n")}
</channel>
</rss>
`;
}

export function build() {
  const all = readGuides();
  if (existsSync(OUT)) rmSync(OUT, { recursive: true });
  mkdirSync(OUT, { recursive: true });
  for (const g of all) writeFileSync(join(OUT, `${g.slug}.html`), article(g, all));
  writeFileSync(join(OUT, "index.html"), index(all));

  const titles = new Map(all.map((g) => [g.slug, plain(g.h1)]));
  writeFileSync(join(SITE, "folders.json"), `[\n${FOLDERS.map((f) => JSON.stringify({ ...f, guide: titles.get(f.to.split("#")[0]) })).join(",\n")}\n]\n`);

  writeFileSync(join(OUT, "feed.xml"), feed(all));

  const newest = all.map((g) => g.updated).sort().at(-1);
  const sitemap = readFileSync(join(SITE, "sitemap.xml"), "utf8").replace(/\r\n/g, "\n");
  const urls = [`  <url><loc>${ORIGIN}/guides/</loc><lastmod>${newest}</lastmod></url>`,
    ...all.map((g) => `  <url><loc>${ORIGIN}/guides/${g.slug}</loc><lastmod>${g.updated}</lastmod></url>`)];
  writeFileSync(join(SITE, "sitemap.xml"), between(sitemap, "  <!-- guides -->", "  <!-- /guides -->", urls.join("\n"), "</urlset>"));

  const llms = readFileSync(join(SITE, "llms.txt"), "utf8").replace(/\r\n/g, "\n");
  const lines = ["## Guides", "", ...all.map((g) => `- [${plain(g.h1)}](${ORIGIN}/guides/${g.slug}): ${plain(g.card)}`)];
  writeFileSync(join(SITE, "llms.txt"), between(llms.endsWith("\n") ? llms : llms + "\n", "<!-- guides -->", "<!-- /guides -->", lines.join("\n"), null));

  const home = readFileSync(join(SITE, "index.html"), "utf8").replace(/\r\n/g, "\n");
  const picks = HOMEPAGE.map((slug) => {
    const g = all.find((x) => x.slug === slug);
    if (!g) throw new Error(`the homepage links to a guide that doesn't exist: ${slug}`);
    return `      ${card(g)}`;
  });
  writeFileSync(join(SITE, "index.html"), between(home, "      <!-- guides -->", "      <!-- /guides -->", picks.join("\n"), null));
  return all;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  console.log(`Built ${build().length} guides.`);
}
