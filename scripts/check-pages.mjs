// Checks the facts, download, help and price pages, and that the facts are the same everywhere. Exits 1 on any error.
//   node scripts/build-pages.mjs && node scripts/check-pages.mjs
import { readFileSync, readdirSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { plain, ORIGIN } from "./build-guides.mjs";
import { FACTS, VERSIONS, readHelp, readPages } from "./build-pages.mjs";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const SITE = join(ROOT, "site");
const problems = [];
const bad = (where, what) => problems.push(`${where}: ${what}`);
const text = (p) => readFileSync(join(ROOT, p), "utf8");
const need = (p, words, what) => { if (!(words instanceof RegExp ? words.test(text(p)) : text(p).includes(words))) bad(p, `doesn't say ${what}: ${words}`); };

// The same facts everywhere.
need("scripts/site-seo.py", `"softwareVersion": "${FACTS.version}"`, "the version");
need("site/index.html", `"softwareVersion": "${FACTS.version}"`, "the version");
need("site/appcast.xml", `<sparkle:shortVersionString>${FACTS.version}<`, "the version");
if (VERSIONS[0].v !== FACTS.version || VERSIONS[0].d !== FACTS.released) bad("pages/versions.json", "the newest version isn't the one in facts.json");
need("site/index.html", `<div class="price">${FACTS.price} <small>once</small>`, "the price");
need("site/index.html", `up to ${FACTS.familyMacs} Macs, ${FACTS.family} once`, "the family price");
need("site/index.html", `${FACTS.refundDays}-day refund`, "the refund");
need("site/index.html", `first ${FACTS.freeSorts} `, "the free files");
need("site/terms.html", `${FACTS.credits} AI credits`, "the credits");
need("site/terms.html", `${FACTS.refundDays}-day refund`, "the refund");
need("site/llms.txt", `Kipple Pro is ${FACTS.price} once (Family: ${FACTS.family} for up to ${FACTS.familyMacs} Macs)`, "the prices");
need("Kipple/Model/TidyModel.swift", `freeSorts = ${FACTS.freeSorts}`, "the free files");
need("README.md", `(${FACTS.price}, once)`, "the price");
const culprits = JSON.parse(text("KippleCore/Sources/KippleCore/Resources/Culprits.json"));
const known = (culprits.culprits ?? culprits).length;
if (String(known) !== FACTS.known) bad("pages/facts.json", `the app knows ${known} kinds, not ${FACTS.known}`);

const fileFor = (path) => {
  const p = path.replace(/^\//, "");
  for (const c of [p, `${p}.html`, `${p.replace(/\/$/, "")}/index.html`, p === "" ? "index.html" : null]) if (c && /\.\w+$/.test(c) && existsSync(join(SITE, c))) return join(SITE, c);
  return null;
};
const idsIn = (html) => new Set([...html.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]));
const help = readHelp(), pages = readPages();
const files = [...readdirSync(join(SITE, "help")).map((f) => `help/${f}`), ...pages.map((p) => `${p.slug}.html`), ...["pricing", "ai-folder-test"].flatMap((s) => [`${s}.html`, `${s}-preview.html`]).filter((f) => existsSync(join(SITE, f)))];
const seen = new Map();
for (const f of files) {
  const html = readFileSync(join(SITE, f), "utf8");
  const title = html.match(/<title>([^<]*)/)[1], desc = html.match(/name="description" content="([^"]*)/)[1];
  if (plain(title).length > 60) bad(f, `title is ${plain(title).length} characters`);
  if (plain(desc).length < 90 || plain(desc).length > 160) bad(f, `description is ${plain(desc).length} characters`);
  for (const v of [title, desc]) { if (seen.has(v)) bad(f, `same title or description as ${seen.get(v)}`); seen.set(v, f); }
  if ((html.match(/<h1/g) ?? []).length !== 1) bad(f, "needs exactly one h1");
  if (/\{\{|undefined|NaN/.test(html)) bad(f, "a fact wasn't filled in");
  const words = plain(html.match(/<main[\s\S]*<\/main>/)[0].replace(/<div class="fbox[\s\S]*?<\/div>/g, ""));
  if (/[—–]/.test(words)) bad(f, "a dash: use a comma, colon or full stop");
  if (/!/.test(words)) bad(f, "exclamation mark");
  const wrong = words.match(/100% safe|completely safe|nothing is ever|seamless|effortless|powerful|comprehensive/i);
  if (wrong) bad(f, `"${wrong[0]}"`);
  for (const m of html.matchAll(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/g)) try { JSON.parse(m[1]); } catch (e) { bad(f, `structured data: ${e.message}`); }
  const ids = idsIn(html);
  for (const m of html.matchAll(/<(?:a|link|img|script)\b[^>]*?\s(?:href|src)="([^"]+)"/g)) {
    let href = m[1];
    if (href.startsWith(ORIGIN)) href = href.slice(ORIGIN.length) || "/";
    if (/^(https:|mailto:)/.test(href)) continue;
    const [path, hash] = href.split("#");
    if (!path) { if (hash && !ids.has(hash)) bad(f, `no section #${hash}`); continue; }
    if (/\.html$/.test(path)) bad(f, `link without .html: ${href}`);
    const file = path.startsWith("/") && fileFor(path.split("?")[0]);
    if (!file) { bad(f, `broken link: ${href}`); continue; }
    if (hash && file.endsWith(".html") && !idsIn(readFileSync(file, "utf8")).has(hash)) bad(f, `no such section: ${href}`);
  }
}
for (const h of help) {
  const n = plain(h.body).split(/\s+/).length, a = plain(h.answer).split(/\s+/).length;
  if (n < 140 || n > 420) bad(h.file, `${n} words in the body (200 to 400 is the aim)`);
  if (a < 15 || a > 60) bad(h.file, `the short answer is ${a} words`);
}
const sitemap = text("site/sitemap.xml"), llms = text("site/llms.txt");
// A preview is for looking at: search engines stay out, and nothing points to it.
for (const f of files.filter((f) => f.endsWith("-preview.html"))) {
  if (!/<meta name="robots" content="noindex">/.test(readFileSync(join(SITE, f), "utf8"))) bad(f, "a preview needs noindex");
  if (sitemap.includes(f.replace(".html", "")) || llms.includes(f.replace(".html", ""))) bad(f, "a preview is in the sitemap or in llms.txt");
}
// Once a page is live, a forward from the same address would hide it.
for (const f of files.filter((f) => /^(pricing|ai-folder-test)\.html$/.test(f))) if (new RegExp(`^/${f.replace(".html", "")} `, "m").test(text("site/_redirects"))) bad("site/_redirects", `forwards /${f.replace(".html", "")}, which is a page now`);
for (const u of [...help.map((h) => `help/${h.slug}`), ...pages.map((p) => p.slug), "help/"]) if (!sitemap.includes(`<loc>${ORIGIN}/${u}</loc>`)) bad(u, "not in sitemap.xml");
for (const h of help) if (!llms.includes(`/help/${h.slug})`)) bad(h.slug, "not in llms.txt");
for (const line of text("site/_redirects").split("\n")) {
  const [from, to] = line.trim().split(/\s+/);
  if (!from || from.startsWith("#")) continue;
  if (fileFor(from)) bad("_redirects", `${from} is a real page`);
  const [path, hash] = to.split("#"), file = fileFor(path);
  if (!file) bad("_redirects", `${from} leads nowhere: ${to}`);
  else if (hash && !idsIn(readFileSync(file, "utf8")).has(hash)) bad("_redirects", `${from}: no section ${to}`);
}
for (const p of problems) console.log("error  ", p);
console.log(`${files.length} pages, ${problems.length} error(s).`);
process.exit(problems.length ? 1 : 0);
