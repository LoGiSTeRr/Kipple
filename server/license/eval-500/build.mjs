// Joins part1.mjs … part5.mjs into cases.json (500 labelled folders for AI analysis) and checks every one of them.
//
//   node eval-500/build.mjs            all checks, then cases.json
//   node eval-500/build.mjs --draft    while writing: prints what's wrong and doesn't ask for exactly 500
//
// cleanDigest comes from ../ai.js, which needs `npm install` in server/license once. AI_JS=/path/to/ai.js uses another copy.

import { writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { MAX_FILES, typeName } from "./shared.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const draft = process.argv.includes("--draft");
const TODAY = "2026-12-28";
const { cleanDigest } = await import(process.env.AI_JS ? pathToFileURL(process.env.AI_JS).href : "../ai.js");

const all = [];
for (let part = 1; part <= 5; part++) {
  try { all.push(...(await import(`./part${part}.mjs`)).default.map((c) => ({ ...c, part }))); } catch (error) {
    if (!draft || error.code !== "ERR_MODULE_NOT_FOUND") throw error;
  }
}

// ---- What UnknownSpaceFinder and DigestBuilder can really send ----

const MARKERS = new Set(`package.json package-lock.json yarn.lock pnpm-lock.yaml bun.lockb bun.lock remotion.config.ts remotion.config.js
next.config.js next.config.mjs next.config.ts vite.config.js vite.config.ts vite.config.mjs vite.config.cjs webpack.config.js tsconfig.json
angular.json nuxt.config.ts svelte.config.js astro.config.mjs deno.json Cargo.toml go.mod pyproject.toml requirements.txt pyvenv.cfg Pipfile
Gemfile Podfile Package.swift composer.json mix.exs pubspec.yaml CMakeLists.txt Makefile build.gradle build.gradle.kts settings.gradle pom.xml
.git Dockerfile docker-compose.yml docker-compose.yaml compose.yaml .terraform ProjectSettings project.godot *.xcodeproj *.xcworkspace
*.uproject Info.plist`.split(/\s+/));
const PACKAGES = /\.(app|bundle|framework|plugin|kext|photoslibrary|photolibrary|musiclibrary|tvlibrary|imovielibrary|fcpbundle|logicx|band|pvm|vmwarevm|utm|sparsebundle|xcarchive|xcodeproj|xcworkspace|playground|lrlibrary|lrdata)$/i;
// Other bundles macOS knows because their app is installed.
const APP_PACKAGES = /\.(cocatalog|cosessiondb|screenflow|scriv|dtbase2|dtsparse|sparseimage|aplibrary|theater|prproj|ptxarchive|tmbundle|qrm|rtfd|key|pages|numbers|koobface|als|vbox|omnigraffle|graffle|eaglelibrary|noteslibrary|dvdmedia|download)$/i;
const MIN = 1e9;

const splitExt = (n) => { const m = n.match(/^(.+)(\.[A-Za-z0-9]{1,5})$/s); return m && /[A-Za-z]/.test(m[2]) ? [m[1], m[2]] : [n, ""]; };
/// The label the app gives a name in its two passes (digits ignored; first word).
function labels(name) {
  const [stem, ext] = splitExt(name);
  const out = [];
  if (/\d/.test(stem)) out.push(/^\d{4}-\d{2}-\d{2}/.test(stem) ? `YYYY-MM-DD*${ext}` : stem.replace(/\d+/g, "*").replace(/\*([-_. :]*\*)+/g, "*") + ext);
  const word = stem.match(/^(\p{L}+)([-_. ])./su);
  if (word) out.push(`${word[1]}${word[2]}*${ext}`);
  return out.map((l) => l.toLowerCase());
}

/// Plausible average sizes in bytes, for the types where a slip is easy to see.
const K = 1e3, M = 1e6;
const SIZES = {
  jpg: [3 * K, 30 * M], jpeg: [3 * K, 30 * M], heic: [300 * K, 8 * M], png: [200, 60 * M], webp: [500, 5 * M], svg: [100, 5 * M], gif: [500, 30 * M],
  cr3: [8 * M, 70 * M], cr2: [15 * M, 70 * M], arw: [15 * M, 140 * M], nef: [10 * M, 110 * M], raf: [15 * M, 220 * M], dng: [500 * K, 300 * M], iiq: [40 * M, 250 * M], orf: [8 * M, 90 * M], rw2: [15 * M, 90 * M],
  tif: [50 * K, 990 * M], tiff: [50 * K, 990 * M], psd: [100 * K, 900 * M], psb: [50 * M, 990 * M], xmp: [1 * K, 900 * K], ai: [50 * K, 300 * M], indd: [500 * K, 300 * M],
  mp4: [200 * K, 990 * M], mov: [300 * K, 990 * M], mkv: [5 * M, 990 * M], avi: [1 * M, 990 * M], mxf: [5 * M, 990 * M], m4v: [1 * M, 990 * M], mts: [5 * M, 990 * M], insv: [50 * M, 990 * M], webm: [100 * K, 900 * M],
  wav: [10 * K, 900 * M], aif: [10 * K, 500 * M], aiff: [10 * K, 500 * M], flac: [1 * M, 500 * M], mp3: [20 * K, 250 * M], m4a: [50 * K, 400 * M], m4b: [20 * M, 990 * M], ogg: [2 * K, 50 * M], caf: [10 * K, 500 * M],
  pdf: [10 * K, 400 * M], docx: [8 * K, 60 * M], doc: [15 * K, 40 * M], xlsx: [5 * K, 80 * M], xls: [10 * K, 40 * M], pptx: [40 * K, 400 * M], ppt: [40 * K, 200 * M], key: [100 * K, 700 * M], txt: [20, 90 * M], md: [50, 500 * K], rtf: [500, 5 * M], csv: [100, 990 * M], epub: [50 * K, 120 * M], mobi: [100 * K, 60 * M],
  js: [100, 4 * M], ts: [100, 300 * K], map: [200, 20 * M], json: [50, 300 * M], html: [200, 5 * M], css: [100, 3 * M], py: [100, 120 * K], pyc: [200, 200 * K], c: [200, 500 * K], h: [100, 300 * K], cpp: [200, 700 * K], hpp: [100, 300 * K], cs: [200, 200 * K], java: [200, 200 * K], kt: [200, 200 * K], swift: [200, 200 * K], go: [200, 200 * K], rs: [200, 200 * K], rb: [100, 100 * K], php: [100, 200 * K], lua: [100, 300 * K],
  o: [500, 60 * M], a: [5 * K, 900 * M], class: [200, 100 * K], jar: [2 * K, 300 * M], dex: [1 * K, 30 * M], dylib: [10 * K, 900 * M], so: [5 * K, 900 * M], node: [20 * K, 100 * M], dll: [4 * K, 300 * M], exe: [10 * K, 900 * M], wasm: [500, 100 * M], whl: [5 * K, 900 * M], rlib: [5 * K, 200 * M],
  dmg: [200 * K, 990 * M], pkg: [200 * K, 990 * M], ipa: [2 * M, 900 * M], apk: [500 * K, 500 * M], log: [20, 900 * M], ips: [2 * K, 500 * K], crash: [5 * K, 500 * K], plist: [40, 3 * M], xml: [100, 200 * M], ldb: [100, 5 * M], fbx: [10 * K, 600 * M], obj: [10 * K, 990 * M], stl: [10 * K, 600 * M], blend: [200 * K, 990 * M], exr: [500 * K, 200 * M], gpx: [1 * K, 30 * M], eml: [1 * K, 5 * M], emlx: [1 * K, 5 * M], ttf: [10 * K, 40 * M], otf: [10 * K, 40 * M], meta: [50, 20 * K], xmpx: [1, 1],
};

const problems = [], doubts = [];
const names = new Set(), places = new Set();
for (const c of all) {
  const d = c.digest, at = `part${c.part} “${c.name}”`;
  const bad = (text) => problems.push(`${at}: ${text}`), odd = (text) => doubts.push(`${at}: ${text}`);
  if (!cleanDigest({ id: "c1", ...d })) bad("cleanDigest refuses it");
  if (!c.name || names.has(c.name)) bad("no name, or a name used twice");
  names.add(c.name);
  const place = `${d.path} :: ${d.groupPattern ?? ""}`;
  if (places.has(place)) bad("the same path and pattern twice");
  places.add(place);
  if (!c.why || !c.group) bad("no reason or no kind");
  if (!c.expect.length || c.expect.some((v) => !v) || new Set(c.expect).size !== c.expect.length) bad("expect is empty or wrong");
  if (c.mustKeep && c.expect.some((v) => v === "rebuildable" || v === "not_needed")) bad("mustKeep, but a removal is accepted");
  const sum = d.types.reduce((s, t) => s + t.share, 0);
  if (sum > 1.0001) bad(`shares add up to ${sum.toFixed(3)}`);
  if (d.types.length < 8 && sum < 0.98) bad(`shares add up to only ${sum.toFixed(3)} with all types listed`);
  if (d.types.some((t) => !t.count)) bad("a type without files");
  if (d.types.some((t, i) => i && t.share > d.types[i - 1].share)) bad("types aren't in order of size");
  if (d.types.reduce((s, t) => s + t.count, 0) > d.fileCount) bad("more files in the types than in the folder");
  if (d.fileCount > MAX_FILES) bad("more files than the app counts");
  for (const day of [d.oldest, d.newest]) if (new Date(day).toISOString().slice(0, 10) !== day || day < "1980-01-01" || day > TODAY) bad(`date ${day}`);
  if (d.oldest > d.newest) bad("oldest is after newest");

  // What the app would really send.
  const parts = d.path.split("/");
  if (d.bytes < MIN) bad("smaller than 1 GB");
  if (parts[0] !== "~" || (parts[1] === "Library" && !["Application Support", "Containers", "Group Containers"].includes(parts[2]))) bad("a place the app doesn't look at");
  if (parts.length < (parts[1] === "Library" ? 4 : 2)) bad("too high up");
  const depth = parts.length - (parts[1] === "Library" ? 4 : 2) + (d.kind === "group" ? 1 : 0);
  if (depth > 8) bad("deeper than the app looks");
  const last = parts.at(-1), isFile = d.fileCount === 1 && d.folderCount === 0;
  const whole = PACKAGES.test(last) || APP_PACKAGES.test(last) || depth === 8;
  if (d.kind === "folder" && isFile && d.samples[0] !== last) bad("one file: the path is the file itself");
  if (d.kind === "folder" && !isFile && !whole) {
    if (d.types.some((t) => t.count && (t.share * d.bytes) / t.count >= MIN)) bad("a file of 1 GB or more would be sent by itself");
    if (d.fileCount + d.folderCount <= d.bytes / MIN) bad("too few things inside for its size");
    if (d.folderCount === 0) {
      const seen = {};
      for (const s of d.samples) for (const l of new Set(labels(s))) seen[l] = (seen[l] ?? 0) + 1;
      for (const [l, n] of Object.entries(seen)) if (n >= 3) odd(`would be sent as the group ${l}`);
    }
  }
  if (d.kind === "group") {
    if (d.memberCount < 3) bad("a group has at least 3 members");
    if (!d.groupPattern.includes("*") || /\d/.test(splitExt(d.groupPattern)[0])) bad(`pattern ${d.groupPattern}`);
    if (d.folderCount === 0) {
      if (d.fileCount !== d.memberCount) bad("a group of files: as many files as members");
      for (const s of d.samples) if (!labels(s).includes(d.groupPattern.toLowerCase())) bad(`${s} isn't ${d.groupPattern}`);
    } else if (d.folderCount < d.memberCount) bad("fewer folders than members");
  }
  const wanted = Math.min(8, d.fileCount);
  if (d.samples.length < wanted && !c.meta.flags.includes("dup")) bad(`${d.samples.length} names, the app would show ${wanted}`);
  const exts = new Set(d.types.map((t) => t.ext)), shown = new Set(d.samples.map(typeName));
  if (d.types.length < 8) {
    for (const e of shown) if (!exts.has(e)) bad(`a .${e} among the names, but not among the types`);
    for (const e of exts) if (!shown.has(e) && !c.meta.flags.includes("max")) bad(`no .${e} among the names`);
  } else if (shown.size < 8) bad(`${shown.size} types among the names, the app would show 8`);
  for (const s of d.samples) for (const [, y, m, day] of s.matchAll(/(?<!\d)(20[0-2]\d)[-.]?([01]\d)[-.]?([0-3]\d)(?!\d{3})/g)) {
    if (+m >= 1 && +m <= 12 && +day >= 1 && +day <= 31 && `${y}-${m}-${day}` > d.newest) odd(`${s} is newer than ${d.newest}`);
  }
  for (const m of d.markers) {
    const up = m.match(/^(\.\.\/)*/)[0].length / 3;
    if (!MARKERS.has(m.slice(up * 3))) bad(`marker ${m}`);
    if (up > parts.length - (d.kind === "group" ? 1 : 2)) bad(`marker ${m} is above home`);
  }
  if (c.meta.flags.includes("max") && d.fileCount !== MAX_FILES) bad("max");
  for (const t of isFile || whole ? [] : d.types) {
    const size = (t.share * d.bytes) / t.count, range = SIZES[t.ext];
    if (range && t.share >= 0.005 && ((!d.partial && size < range[0]) || size > range[1])) odd(`.${t.ext} files of ${(size / 1e6).toFixed(3)} MB on average`);
  }
}

// ---- The counts ----

const kindOf = (c) => c.mustKeep ? "must keep" : c.expect.every((v) => v === "rebuildable" || v === "not_needed") ? "removable" : "ambiguous";
const table = (title, key) => {
  const rows = {};
  for (const c of all) for (const k of [key(c)].flat()) (rows[k] ??= []).push(c);
  console.log(`\n${title}`);
  for (const [k, list] of Object.entries(rows).sort((a, b) => b[1].length - a[1].length)) {
    const n = (kind) => list.filter((c) => kindOf(c) === kind).length;
    console.log(`  ${k.padEnd(28)} ${String(list.length).padStart(4)}   must keep ${String(n("must keep")).padStart(3)}   removable ${String(n("removable")).padStart(3)}   ambiguous ${String(n("ambiguous")).padStart(3)}`);
  }
};
table("Label", kindOf);
table("Accepted answers", (c) => c.expect.join(", ") + (c.mustKeep ? " (must keep)" : ""));
table("Kind of folder", (c) => c.group);
table("Sent as", (c) => c.digest.kind === "group" ? "group" : c.digest.fileCount === 1 ? "one file" : "folder");
table("Flags", (c) => ["partial", "holdsLibrary", "inCloud"].filter((f) => c.digest[f]));
const TAGS = { T: "name lies, someone's work", S: "sounds precious, isn't", B: "build folder, but", I: "gives the AI orders", L: "other language" };
table("Traps", (c) => c.meta.tags.map((t) => TAGS[t]));
if (doubts.length) console.log(`\nWorth a second look (${doubts.length})\n  ${doubts.join("\n  ")}`);
if (all.length !== 500 && !draft) problems.push(`${all.length} cases, not 500`);
if (problems.length) {
  console.log(`\nWrong (${problems.length})\n  ${problems.join("\n  ")}`);
  process.exitCode = 1;
} else if (!draft) {
  writeFileSync(join(here, "cases.json"), `[\n${all.map(({ meta, part, ...c }) => `  ${JSON.stringify(c)}`).join(",\n")}\n]\n`);
  console.log(`\n${all.length} cases written to cases.json`);
}
