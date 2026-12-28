// Checks the guides before they go live. Exits 1 on any error; warnings are for a human to weigh.
//
//   node scripts/build-guides.mjs && node scripts/check-guides.mjs [slug …]
//
// With slugs, only those guides' problems are shown (links between guides are still checked for all of them).
import { readFileSync, readdirSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { readGuides, plain, ORIGIN, PLAN, FOLDERS } from "./build-guides.mjs";

const SITE = join(dirname(fileURLToPath(import.meta.url)), "..", "site");
const only = new Set(process.argv.slice(2));
const guides = readGuides();
const slugs = new Set(guides.map((g) => g.slug));
const planned = new Map(PLAN.map((p) => [p.slug, p]));
const problems = [];
const say = (level, slug, text) => { if (!only.size || only.has(slug)) problems.push({ level, slug, text }); };
const error = (slug, text) => say("error", slug, text);
const warn = (slug, text) => say("warning", slug, text);

/// The file a path on the site is served from ("/guides/x" -> guides/x.html), or null.
function fileFor(path) {
  const p = path.replace(/^\//, "");
  for (const candidate of [p, `${p}.html`, `${p.replace(/\/$/, "")}/index.html`, p === "" ? "index.html" : null]) {
    if (candidate && existsSync(join(SITE, candidate)) && /\.\w+$/.test(candidate)) return join(SITE, candidate);
  }
  return null;
}
const styledIds = new Set(["style.css", "guides.css"].flatMap((f) => [...readFileSync(join(SITE, f), "utf8").matchAll(/#([a-zA-Z][\w-]*)[^{};]*\{/g)].map((m) => m[1])));
const idsIn = (html) => new Set([...html.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]));

const VOID = new Set(["br", "hr", "img", "input", "meta", "link", "path", "circle", "rect", "source", "wbr", "col"]);
/// Tags that are opened and not closed, or closed and not opened.
function unbalanced(html) {
  const stack = [];
  for (const m of html.replace(/<!--[\s\S]*?-->/g, "").replace(/<(script|style)[\s\S]*?<\/\1>/g, "").matchAll(/<(\/?)([a-zA-Z][\w-]*)([^>]*)>/g)) {
    const tag = m[2].toLowerCase();
    if (VOID.has(tag) || m[3].endsWith("/")) continue;
    if (!m[1]) stack.push(tag);
    else if (stack.at(-1) === tag) stack.pop();
    else return `</${tag}> closes <${stack.at(-1) ?? "nothing"}>`;
  }
  return stack.length ? `<${stack.at(-1)}> is never closed` : null;
}

// Phrases that make a page read as filler or machine-written (docs/seo/PLAYBOOK.md).
const FILLER = [/in today['’]s (digital|fast)/i, /\bdelve\b/i, /\bseamless(ly)?\b/i, /\bgame[- ]chang/i, /\bunlock the\b/i, /in conclusion/i,
  /it['’]s important to note/i, /\blook no further\b/i, /\bin this (article|guide|post),? we/i, /\bwhether you['’]re an? .{3,40} or an? /i,
  /\bever[- ]evolving\b/i, /\brobust\b/i, /\bleverag(e|ing)\b/i, /\bnavigat(e|ing) the (world|complex)/i, /\bsay goodbye to\b/i, /\bultimate\b/i, /\beffortless/i, /\bcomprehensive\b/i, /let[['’]s dive/i, /\bpowerful\b/i,
  /not just .{2,40}, (it|they)[['’](s|re)\b/i, /\bthe (result|catch|good news|bad news|short version)\?/i];

const inbound = new Map(guides.map((g) => [g.slug, new Map()]));
const seen = { title: new Map(), description: new Map(), h1: new Map() };

for (const g of guides) {
  const { slug } = g;
  const page = readFileSync(join(SITE, "guides", `${slug}.html`), "utf8");
  const text = plain(g.body);
  const words = text.split(/\s+/).length;

  if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(slug) || slug.length > 60) error(slug, `slug: lowercase words and hyphens, up to 60 characters`);
  if (g.title.length > 60) error(slug, `title is ${g.title.length} characters (up to 60): ${g.title}`);
  if (!existsSync(join(SITE, "assets/guides/og", `${slug}.jpg`))) warn(slug, "no picture for shared links: run scripts/make-guide-cards.py, then build again");
  if (g.title.length < 25) warn(slug, `title is short (${g.title.length}): ${g.title}`);
  if (g.description.length > 160 || g.description.length < 90) error(slug, `description is ${g.description.length} characters (90 to 160)`);
  for (const k of ["title", "description", "h1"]) {
    const v = plain(g[k]).toLowerCase();
    if (seen[k].has(v)) error(slug, `same ${k} as ${seen[k].get(v)}`);
    seen[k].set(v, slug);
  }
  const answerWords = plain(g.answer).split(/\s+/).length;
  for (const id of idsIn(g.body)) if (styledIds.has(id)) error(slug, `id "${id}" is taken by a style for the homepage, which could hide it: use another`);
  if (/href="https:\/\/discussions\.apple\.com/.test(g.body + JSON.stringify(g.faq ?? []).replaceAll('\\"', '"'))) error(slug, "Apple's forum is closed, its links open an empty page: link a copy on web.archive.org");
  if (answerWords > 85 || answerWords < 20) error(slug, `the short answer is ${answerWords} words (20 to 85)`);
  if (words < 450) error(slug, `only ${words} words in the body: is this a page of its own?`);
  if (words > 2600) warn(slug, `${words} words in the body: is it more than one question?`);
  if (!g.checked) error(slug, `"checked" is missing: say how the facts were verified`);
  if ((g.faq ?? []).length && g.faq.length < 2) warn(slug, "one lonely question under Common questions");
  if (g.related.length < 3) error(slug, `"related" needs at least 3 guides`);
  for (const r of g.related) if (!slugs.has(r) && !planned.has(r)) error(slug, `related guide isn't written or planned (guides/plan.json): ${r}`);
  const plan = planned.get(slug);
  if (!plan) error(slug, "not in guides/plan.json");
  else if (plan.cluster !== g.cluster) error(slug, `cluster is "${plan.cluster}" in the plan`);
  else if (plan.hold) error(slug, `on hold until: ${plan.hold}`);
  if (g.related.includes(slug)) error(slug, "related to itself");

  for (const [name, html] of [["body", g.body], ["answer", g.answer], ...(g.faq ?? []).map((f) => ["faq", f.a])]) {
    const bad = unbalanced(html);
    if (bad) error(slug, `${name}: ${bad}`);
  }
  if (/<h1/i.test(g.body)) error(slug, "the body has an h1; the page already has one");
  if (/<table/.test(g.body) && !/<div class="gtable"/.test(g.body)) error(slug, 'tables go inside <div class="gtable">');
  if (/<(script|iframe)|\son\w+=|style="/i.test(g.body)) error(slug, "no scripts, frames or inline styles in a guide");
  for (const re of FILLER) { const m = plain(g.body + " " + g.answer).match(re); if (m) warn(slug, `reads like filler: "${m[0]}"`); }
  const dashes = (plain(g.body + g.answer + JSON.stringify(g.faq ?? [])).match(/—/g) ?? []).length;
  if (dashes) error(slug, `${dashes} em dash(es): use a comma, colon or full stop, like the rest of the site`);
  if (/–/.test(plain(g.body + g.answer + JSON.stringify(g.faq ?? [])))) error(slug, 'en dash: write "10 to 20 GB"');
  const absolute = plain(g.body + g.answer + JSON.stringify(g.faq ?? [])).match(/everything (goes|going) to the trash|100% safe|completely safe|perfectly safe|nothing is ever uploaded/i);
  if (absolute) error(slug, `too absolute to be true: "${absolute[0]}"`);
  if (/!(?!=)/.test(plain(g.body.replace(/<(pre|code)[\s\S]*?<\/\1>/g, "") + g.answer))) warn(slug, "exclamation mark");

  for (const m of g.body.matchAll(/<img\b([^>]*)>/g)) {
    if (!/\salt="[^"]{8,}"/.test(m[1])) error(slug, "image without a useful alt text");
    if (!/\swidth="\d+"/.test(m[1]) || !/\sheight="\d+"/.test(m[1])) error(slug, "image without width and height (the page jumps while loading)");
  }

  // Structured data parses, and says what the page says.
  for (const m of page.matchAll(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/g)) {
    try { JSON.parse(m[1]); } catch (e) { error(slug, `structured data isn't valid JSON: ${e.message}`); }
  }

  // Links: every internal one leads somewhere, and to a real #section.
  const ids = idsIn(page);
  for (const m of page.matchAll(/<(?:a|link|img)\b[^>]*?\s(?:href|src)="([^"]+)"/g)) {
    let href = m[1];
    if (href.startsWith(ORIGIN)) href = href.slice(ORIGIN.length) || "/";
    if (/^(https?:|mailto:|x-apple|kipple:)/.test(href)) { if (href.startsWith("http:")) error(slug, `not https: ${href}`); continue; }
    const [path, hash] = href.split("#");
    if (!path) { if (hash && !ids.has(hash)) error(slug, `link to a section that isn't there: #${hash}`); continue; }
    if (!path.startsWith("/")) { error(slug, `internal links start with "/": ${href}`); continue; }
    if (/^\/guides\/.+\/$|\.html$/.test(path)) error(slug, `link to the address without .html or a last slash: ${href}`);
    const file = fileFor(path);
    if (!file) { error(slug, `broken link: ${href}`); continue; }
    if (hash && file.endsWith(".html") && !idsIn(readFileSync(file, "utf8")).has(hash)) error(slug, `link to a section that isn't there: ${href}`);
  }
  // In-text links (what counts for search engines), with their words.
  const inText = [...(g.body + g.answer + (g.faq ?? []).map((f) => f.a).join(" ")).matchAll(/<a\b[^>]*href="\/guides\/([^"#]+)[^"]*"[^>]*>([\s\S]*?)<\/a>/g)];
  for (const [, to, words] of inText) {
    if (/^(here|this|click here|read more|this guide|learn more)$/i.test(plain(words))) error(slug, `link text says nothing: "${plain(words)}"`);
    if (!slugs.has(to) && !planned.has(to)) error(slug, `links to a guide that isn't written or planned: /guides/${to}`);
    if (inbound.has(to) && to !== slug) inbound.get(to).set(slug, plain(words));
  }
  if (new Set(inText.map((l) => l[1])).size < 2) error(slug, "fewer than 2 other guides linked from the text");
}

for (const [slug, from] of inbound) {
  // Early on there aren't enough guides for everyone to have three.
  const need = Math.min(3, guides.length - 1);
  if (from.size < need) warn(slug, `linked from the text of ${from.size} other guide(s); aim for ${need}`);
  const anchors = [...from.values()].map((a) => a.toLowerCase());
  if (anchors.length >= 4 && new Set(anchors).size === 1) warn(slug, `every link to it says "${anchors[0]}"`);
}

// The "What is this folder?" box: every answer is complete, no place is there twice, and its guide has that section.
const places = new Set();
for (const f of FOLDERS) {
  const name = `folders.json, ${f.at[0]}`;
  if (!["safe", "care", "keep"].includes(f.v) || !f.what || !f.then) error(name, "needs v (safe, care or keep), what and then");
  if (/[—–!]/.test(f.what + f.then)) error(name, "dash or exclamation mark");
  for (const p of f.at) { if (places.has(p.toLowerCase())) error(name, `there twice: ${p}`); places.add(p.toLowerCase()); }
  const [slug, hash] = f.to.split("#");
  if (!slugs.has(slug)) error(name, `no such guide: ${slug}`);
  else if (hash && !idsIn(readFileSync(join(SITE, "guides", `${slug}.html`), "utf8")).has(hash)) error(name, `link to a section that isn't there: ${f.to}`);
}

const built = readdirSync(join(SITE, "guides")).filter((f) => f.endsWith(".html") && f !== "index.html").length;
if (built !== guides.length) error("(all)", `site/guides has ${built} pages for ${guides.length} guides: run build-guides.mjs`);
const sitemap = readFileSync(join(SITE, "sitemap.xml"), "utf8");
const feed = readFileSync(join(SITE, "guides", "feed.xml"), "utf8");
if ((feed.match(/<item>/g) || []).length < Math.min(40, guides.length) || /&(?!(amp|lt|gt|quot|apos|#\d+);)/.test(feed)) error("(feed)", "site/guides/feed.xml is incomplete or not valid");
for (const s of slugs) if (!sitemap.includes(`<loc>${ORIGIN}/guides/${s}</loc>`)) error(s, "not in sitemap.xml");

for (const p of problems) console.log(`${p.level.padEnd(7)} ${p.slug}: ${p.text}`);
const errors = problems.filter((p) => p.level === "error").length;
console.log(`${guides.length} guides, ${errors} error(s), ${problems.length - errors} warning(s).`);
process.exit(errors ? 1 : 0);
