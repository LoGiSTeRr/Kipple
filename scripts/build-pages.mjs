// Builds the facts, download, help and price pages and the folder list: pages/*.html and pages/help/*.html (a JSON header and the body, like the guides)
// -> site/. The numbers come from pages/facts.json, so every page says the same. How to write one: pages/README.md.
//
//   node scripts/build-pages.mjs && node scripts/check-pages.mjs
import { readFileSync, writeFileSync, readdirSync, existsSync, rmSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { ORIGIN, FOLDERS, TESTS, TERMS, head, NAV, FOOTER, PERSON, ORG, esc, plain, day, withAnchors, labelCells, softBreaks, between, folderBox, readGuides } from "./build-guides.mjs";
import { folderList } from "./folder-list.mjs";
import { cleanerList } from "./cleaner-list.mjs";
import { testList } from "./test-list.mjs";
import { termList, termId } from "./term-list.mjs";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const SRC = join(ROOT, "pages");
const SITE = join(ROOT, "site");
const DMG = "https://github.com/LoGiSTeRr/Kipple/releases/latest/download/Kipple.dmg";

export const FACTS = JSON.parse(readFileSync(join(SRC, "facts.json"), "utf8"));
/// The checkout links have one home: site/config.js.
const CONFIG = readFileSync(join(SITE, "config.js"), "utf8");
const link = (name) => { const m = CONFIG.match(new RegExp(`\\b${name}: "(https:[^"]+)"`)); if (!m) throw new Error(`site/config.js: no ${name}`); return m[1]; };
const BUY = link("buyURL"), BUY_FAMILY = link("familyBuyURL");
export const VERSIONS = JSON.parse(readFileSync(join(SRC, "versions.json"), "utf8"));
const TITLES = new Map(readGuides().map((g) => [g.slug, plain(g.h1)]));
const LIST = folderList(FOLDERS, TITLES);
const CLEANERS = cleanerList(JSON.parse(readFileSync(join(ROOT, "guides/cleaners.json"), "utf8")), FACTS, TITLES);
const TOKENS = { ...FACTS, ...LIST, ...CLEANERS.tokens, ...testList(TESTS), ...termList(TERMS, TITLES), releasedLong: day(FACTS.released),
  versions: VERSIONS.map((v) => `<h3>${v.v}, ${day(v.d)}</h3>\n<ul>${v.new.map((n) => `<li>${n}</li>`).join("")}</ul>`).join("\n") };
const fill = (text, file) => text.replace(/\{\{(\w+)\}\}/g, (_, k) => {
  if (TOKENS[k] === undefined) throw new Error(`${file}: no fact called ${k} in pages/facts.json`);
  return TOKENS[k];
});

function read(file, slug) {
  const raw = readFileSync(join(SRC, file), "utf8").replace(/\r\n/g, "\n");
  const m = raw.match(/^<!--\s*(\{[\s\S]*?\n\})\s*-->\n?([\s\S]*)$/);
  if (!m) throw new Error(`${file}: starts with <!-- { …JSON… } -->`);
  const meta = JSON.parse(fill(m[1], file));
  for (const k of ["title", "h1", "description", "answer", "checked"]) if (!meta[k]) throw new Error(`${file}: "${k}" is missing`);
  return { slug, file, ...meta, body: fill(m[2], file).trim() };
}

export const readHelp = () => readdirSync(join(SRC, "help")).filter((f) => f.endsWith(".html")).map((f) => read(`help/${f}`, f.replace(/\.html$/, ""))).sort((a, b) => a.order - b.order);
export const readPages = () => ["facts", "download", "mac-folders", "mac-cleaners", "mac-storage-tests", "mac-storage-terms"].map((slug) => read(`${slug}.html`, slug));

/// The price page, and the page about the AI test. With "preview": true a page gets "-preview" in its address, stays out of search engines, the
/// sitemap and llms.txt, and nothing links to it. Taking that line out puts it live (and /pricing out of site/_redirects).
const SPECIAL = ["pricing", "ai-folder-test"];
export const readSpecial = () => SPECIAL.filter((slug) => existsSync(join(SRC, `${slug}.html`))).map((slug) => {
  const p = read(`${slug}.html`, slug);
  return p.preview ? { ...p, slug: `${slug}-preview` } : p;
});

/// Written by hand, in the same folder: it belongs in the list too.
const OWN_KEY = { slug: "own-key", h1: "How do I use my own Anthropic key?", short: "Use your own Anthropic key", card: "Get a key, add it to Kipple, and what an analysis costs with it." };
const card = (h) => `<a class="gcard" href="/help/${h.slug}"><b>${h.h1.replace(/<\/?span[^>]*>/g, "")}</b><span>${h.card}</span></a>`;
const crumbs = (list) => ({ "@context": "https://schema.org", "@type": "BreadcrumbList", itemListElement: list.map(([name, item], i) => ({ "@type": "ListItem", position: i + 1, name, item })) });
const pageSchema = (p, url, type = "WebPage") => ({ "@context": "https://schema.org", "@type": type, name: plain(p.h1), description: p.description, url, dateModified: p.checked, inLanguage: "en",
  author: PERSON, publisher: ORG, about: { "@type": "SoftwareApplication", name: "Kipple", url: `${ORIGIN}/`, applicationCategory: "UtilitiesApplication", operatingSystem: FACTS.macos, softwareVersion: p.version || FACTS.version } });
const by = (p) => `<p class="gby">By <a href="/about" rel="author">Daniel Borodin</a>, maker of Kipple · Checked <time datetime="${p.checked}">${day(p.checked)}</time>, version ${p.version || FACTS.version}</p>`;

const STUCK = `
    <aside class="gcta">
      <img src="/assets/icon.png" alt="" width="52" height="52">
      <div><b>Still stuck?</b><p>In Kipple, choose Help › Talk to Daniel, or write to <a href="mailto:${FACTS.email}">${FACTS.email}</a>. You'll usually have an answer within a day.</p></div>
    </aside>`;
/// "kind": "list" is a page about Macs, not about the app: the folder list, which is a data set as well. "cleaners" is the same for the cleaner list, "tests" for our measurements, "terms" for the words.
const byList = (p) => `<p class="gby">By <a href="/about" rel="author">Daniel Borodin</a>, maker of Kipple · Checked <time datetime="${p.checked}">${day(p.checked)}</time></p>`;
const isList = (p) => ["list", "cleaners", "tests", "terms"].includes(p.kind);
const dataset = (p, url) => p.kind === "tests"
  ? { name: "Mac storage tests", description: `${TESTS.length} things measured on Macs with macOS 15, 26 and 27 in December 2026: what frees space, what makes a Mac slow, how big things are, and why the numbers in different places differ.`, keywords: ["macOS", "disk space", "free space", "Finder", "benchmark"], file: "/tests.json" }
  : p.kind === "cleaners"
  ? { name: "Mac cleaners compared", description: `${CLEANERS.data.length} Mac cleaners: price, what works without paying, where deleted files go, what the AI in them does, newest version and the macOS each one needs.`, keywords: ["Mac cleaner", "CleanMyMac", "price", "Trash", "AI"], file: "/cleaners.json" }
  : { name: "Mac folders and whether they can be deleted", description: `${LIST.folderCount} entries with ${LIST.folderNames} paths and names of folders and files on a Mac: what each one is, whether it can be deleted, and what to do.`, keywords: ["macOS", "Library folder", "disk space", "caches", "what is this folder"], file: "/folders.json" };
/// Words aren't data: they get the type made for a glossary.
const termSet = (p, url) => ({ "@context": "https://schema.org", "@type": "DefinedTermSet", name: "Mac storage words", description: p.description, url, inLanguage: "en", creator: PERSON, publisher: ORG,
  hasDefinedTerm: TERMS.map((t) => ({ "@type": "DefinedTerm", name: t.term, ...(t.also ? { alternateName: t.also } : {}), description: t.what, url: `${url}#${termId(t)}` })) });
const listSchema = (p, url, data = dataset(p, url)) => [
  { "@context": "https://schema.org", "@type": "Article", headline: plain(p.h1), description: p.description, url, mainEntityOfPage: url, dateModified: p.checked, datePublished: "2026-12-29", inLanguage: "en", author: PERSON, publisher: ORG, image: `${ORIGIN}/assets/og.png` },
  p.kind === "terms" ? termSet(p, url) : { "@context": "https://schema.org", "@type": "Dataset", name: data.name, description: data.description, url, dateModified: p.checked, inLanguage: "en", creator: PERSON, publisher: ORG,
    keywords: data.keywords, isAccessibleForFree: true,
    distribution: [{ "@type": "DataDownload", encodingFormat: "application/json", contentUrl: `${ORIGIN}${data.file}` }] },
];
const TRY = `
    <aside class="gcta">
      <img src="/assets/icon.png" alt="" width="52" height="52">
      <div><b>See it on your own Mac</b><p>Looking around is free, with one AI analysis and the first ${FACTS.freeSorts} sorted files.</p></div>
      <a class="btn btn-ink" href="/download">Download free</a>
    </aside>`;

function helpPage(h, all) {
  const url = `${ORIGIN}/help/${h.slug}`;
  const { html } = withAnchors(labelCells(softBreaks(h.body)));
  const list = [...all, OWN_KEY];
  const next = h.next.map((s) => { const x = list.find((y) => y.slug === s); if (!x) throw new Error(`${h.file}: no help page called ${s}`); return x; });
  return `${head({ title: h.title, description: h.description, url, type: "article",
    schema: [pageSchema(h, url), crumbs([["Kipple", `${ORIGIN}/`], ["Help", `${ORIGIN}/help/`], [plain(h.h1), url]])] })}
<body class="gpage">
${NAV}

<main class="gwrap">
  <header class="ghead">
    <p class="gcrumb"><a href="/help/">Help</a> <span aria-hidden="true">›</span> ${esc(h.short)}</p>
    <h1>${h.h1}</h1>
    ${by(h)}
  </header>

  <div class="gcols">
  <nav class="gtoc" aria-label="Help"><b>Help</b>${list.map((x) => `<a href="/help/${x.slug}"${x.slug === h.slug ? ' aria-current="page"' : ""}>${esc(x.short)}</a>`).join("")}</nav>

  <article class="gbody">
    <div class="ganswer"><b>Short answer</b><p>${h.answer}</p></div>

${html}
${STUCK}
  </article>
  </div>

  <section class="grelated" aria-label="More help">
    <h2>Read next</h2>
    <div class="gcards">${next.map((x) => `\n      ${card(x)}`).join("")}
    </div>
  </section>
</main>
${FOOTER}`;
}

function helpIndex(all) {
  const url = `${ORIGIN}/help/`;
  const title = "Kipple Help: Answers in Plain English";
  const description = "Help for the Mac app Kipple: what it reads and sends, what's free, the price, which Macs it runs on, AI analysis, undo, and how to uninstall it.";
  const list = [...all, OWN_KEY];
  return `${head({ title, description, url, type: "website", schema: [
    { "@context": "https://schema.org", "@type": "CollectionPage", name: title, description, url, publisher: ORG,
      mainEntity: { "@type": "ItemList", itemListElement: list.map((h, i) => ({ "@type": "ListItem", position: i + 1, url: `${ORIGIN}/help/${h.slug}`, name: plain(h.h1) })) } },
    crumbs([["Kipple", `${ORIGIN}/`], ["Help", url]])] })}
<body class="gpage">
${NAV}

<main class="gwrap">
  <header class="ghead">
    <span class="eyebrow">Help</span>
    <h1>How can <span class="ac">I help?</span></h1>
    <p class="lede">${FACTS.sentence} Here are the questions people ask before and after they install it.</p>
  </header>

  <section aria-label="All help pages">
    <div class="gcards">${list.map((h) => `\n      ${card(h)}`).join("")}
    </div>
  </section>

  <section class="ggroup" id="more">
    <h2>Looking for something else?</h2>
    <p>Price, version and limits are on <a href="/facts">the facts page</a>. If you want to know what a folder on your Mac is, the <a href="/guides/#what-is-this-folder">folder search in the guides</a> knows the usual ones. For everything else, choose <b>Help › Talk to Daniel</b> in Kipple or write to <a href="mailto:${FACTS.email}">${FACTS.email}</a>.</p>
  </section>
</main>
${FOOTER}`;
}

// The picture for shared links: scripts/make-guide-cards.py pages.
const sharePicture = (slug) => existsSync(join(SITE, `assets/pages/${slug}.jpg`)) ? `/assets/pages/${slug}.jpg` : undefined;

function singlePage(p) {
  const url = `${ORIGIN}/${p.slug}`;
  const { html, toc } = withAnchors(labelCells(softBreaks(p.body)));
  return `${head({ title: p.title, description: p.description, url, type: "website", picture: sharePicture(p.slug), robots: p.preview ? "noindex" : undefined, script: p.search && "/folders.js", schema: [...(isList(p) ? listSchema(p, url) : [pageSchema(p, url)]), ...(p.faq ? [faqSchema(p.faq)] : []), crumbs([["Kipple", `${ORIGIN}/`], [p.crumb, url]])] })}
<body class="gpage">
${NAV}

<main class="gwrap">
  <header class="ghead">
    <h1>${p.h1}</h1>
    ${isList(p) ? byList(p) : by(p)}
  </header>

  <div class="gcols">
  <nav class="gtoc" aria-label="On this page"><b>On this page</b>${toc.map(([id, t]) => `<a href="#${id}">${esc(t)}</a>`).join("")}</nav>

  <article class="gbody">
    <div class="ganswer"><b>${p.button ? "Official download" : "In short"}</b><p>${p.answer}</p></div>
${p.button ? `    <p><a class="btn btn-ink" href="${DMG}">Download for Mac</a></p>\n    <p class="gphone">On a phone? <a href="mailto:?subject=Kipple%20for%20Mac&amp;body=https%3A%2F%2Fkippleclean.app%2Fdownload">Mail yourself the link</a> and open it on your Mac.</p>\n` : ""}${p.search ? `${folderBox(p.search, false)}\n` : ""}
${html}
${p.faq ? `    ${faqList(p.faq)}\n` : ""}${p.button ? STUCK : TRY}
  </article>
  </div>
</main>
${FOOTER}`;
}

const faqSchema = (faq) => ({ "@context": "https://schema.org", "@type": "FAQPage", mainEntity: faq.map(({ q, a }) => ({ "@type": "Question", name: plain(q), acceptedAnswer: { "@type": "Answer", text: plain(a) } })) });
const faqList = (faq) => `<h2 id="questions">Common questions</h2>
    <div class="faq">${faq.map(({ q, a }) => `\n      <details><summary>${q}</summary><p>${a}</p></details>`).join("")}
    </div>`;

function pricePage(p) {
  const url = `${ORIGIN}/${p.slug}`, offer = (name, price, path) => ({ "@type": "Offer", name, price: price.replace("$", ""), priceCurrency: "USD", url: `${ORIGIN}${path}`, availability: "https://schema.org/InStock" });
  const { html } = withAnchors(labelCells(softBreaks(p.body)));
  const app = { "@context": "https://schema.org", "@type": "SoftwareApplication", name: "Kipple", url: `${ORIGIN}/`, description: FACTS.sentence, applicationCategory: "UtilitiesApplication", operatingSystem: FACTS.macos, softwareVersion: FACTS.version, publisher: ORG,
    offers: [offer("Free", "$0", "/download"), offer("Kipple Pro (one Mac)", FACTS.price, "/pricing"), offer(`Kipple Pro Family (up to ${FACTS.familyMacs} Macs)`, FACTS.family, "/pricing")] };
  return `${head({ title: p.title, description: p.description, url, type: "website", picture: sharePicture(p.slug), robots: p.preview ? "noindex" : undefined, schema: [app, faqSchema(p.faq), crumbs([["Kipple", `${ORIGIN}/`], [p.crumb, url]])] })}
<body class="gpage">
${NAV}

<main class="gwrap pprice">
  <header class="head">
    <span class="eyebrow">Pricing</span>
    <h1>${p.h1}</h1>
    <p class="lede">${p.answer}</p>
  </header>

  <div class="plans three">
    <div class="plan">
      <div class="nm">Free</div>
      <div class="price">$0 <small>forever</small></div>
      <ul><li>See what's filling your Mac</li><li>One AI analysis</li><li>Sort your first ${FACTS.freeSorts} files</li><li>Preview every new name and folder</li><li>Find duplicates</li></ul>
      <a class="btn btn-line" href="${DMG}">Download for Mac</a>
    </div>
    <div class="plan pro">
      <div class="nm">Kipple Pro <span class="badge">Recommended</span></div>
      <div class="price">${FACTS.price} <small>once, for one Mac</small></div>
      <ul><li>Everything in Free</li><li>Rename and sort without a limit</li><li>${FACTS.credits} AI credits for unknown folders</li><li>One-click clean up</li><li>Auto-tidy Downloads</li><li>Remove duplicates</li><li>Emergency mode and menu bar</li></ul>
      <a class="btn btn-ink" href="${BUY}">Buy Kipple Pro</a>
    </div>
    <div class="plan">
      <div class="nm">Family</div>
      <div class="price">${FACTS.family} <small>once, up to ${FACTS.familyMacs} Macs</small></div>
      <ul><li>Everything in Kipple Pro</li><li>One key for up to ${FACTS.familyMacs} Macs</li><li>${FACTS.credits} AI credits for each Mac</li></ul>
      <a class="btn btn-line" href="${BUY_FAMILY}">Buy Family</a>
    </div>
  </div>
  <p class="fine">${p.calm}<br>Secure checkout by Whop. Your key comes by email, usually within a minute.</p>

  <article class="gbody">
${html}
    ${faqList(p.faq)}
    <p class="gchecked">By <a href="/about" rel="author">Daniel Borodin</a>, maker of Kipple. Prices checked on <time datetime="${p.checked}">${day(p.checked)}</time>.</p>
${TRY}
  </article>
</main>
${FOOTER}`;
}

export function build() {
  const help = readHelp(), special = readSpecial(), pages = readPages();
  for (const slug of SPECIAL) for (const f of [slug, `${slug}-preview`]) if (!special.some((p) => p.slug === f)) rmSync(join(SITE, `${f}.html`), { force: true });
  for (const p of special) writeFileSync(join(SITE, `${p.slug}.html`), (p.slug.startsWith("pricing") ? pricePage : singlePage)(p));
  const listed = [...pages, ...special.filter((p) => !p.preview)];
  for (const h of help) writeFileSync(join(SITE, "help", `${h.slug}.html`), helpPage(h, help));
  writeFileSync(join(SITE, "help", "index.html"), helpIndex(help));
  for (const p of pages) writeFileSync(join(SITE, `${p.slug}.html`), singlePage(p));
  // The list as a file: what the page says, without the parts that only the tables need.
  writeFileSync(join(SITE, "cleaners.json"), JSON.stringify(CLEANERS.data.map(({ group, page, guide, from, once, three, ...c }) => ({ ...c, priceOnce: once, threeYears: three, more: `${ORIGIN}${page ?? `/guides/${guide}`}` })), null, 1) + "\n");

  writeFileSync(join(SITE, "tests.json"), `[\n${TESTS.map(({ to, macos, ...x }) => JSON.stringify({ ...x, macOS: macos, more: `${ORIGIN}${to}` })).join(",\n")}\n]\n`);

  const newest = help.map((h) => h.checked).sort().at(-1);
  const map = readFileSync(join(SITE, "sitemap.xml"), "utf8").replace(/\r\n/g, "\n");
  writeFileSync(join(SITE, "sitemap.xml"), between(map, "  <!-- pages -->", "  <!-- /pages -->", [
    ...listed.map((p) => `  <url><loc>${ORIGIN}/${p.slug}</loc><lastmod>${p.checked}</lastmod><priority>0.8</priority></url>`),
    `  <url><loc>${ORIGIN}/help/</loc><lastmod>${newest}</lastmod></url>`,
    ...help.map((h) => `  <url><loc>${ORIGIN}/help/${h.slug}</loc><lastmod>${h.checked}</lastmod></url>`),
    `  <url><loc>${ORIGIN}/help/own-key</loc><lastmod>2026-12-28</lastmod></url>`,
  ].join("\n"), "  <!-- guides -->"));

  const llms = readFileSync(join(SITE, "llms.txt"), "utf8").replace(/\r\n/g, "\n");
  writeFileSync(join(SITE, "llms.txt"), between(llms, "<!-- pages -->", "<!-- /pages -->", ["## Facts and help", "",
    ...listed.map((p) => `- [${plain(p.h1).replace(/\.$/, "")}](${ORIGIN}/${p.slug}): ${plain(p.answer)}`),
    ...help.map((h) => `- [${plain(h.h1)}](${ORIGIN}/help/${h.slug}): ${plain(h.answer)}`), ""].join("\n"), "<!-- guides -->"));
  return help.length + 1 + pages.length + special.length;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) console.log(`Built ${build()} pages.`);
