// The compact notation the 500 cases are written in (part1.mjs … part5.mjs). One case is one block:
//
//   K! video T | Interview clips in a folder called cache     label, kind, tags | name
//   ~/Movies/harbour-doc/cache                                 path (a group: "path :: pattern x members")
//   8.4G 3d 2026-07-28..2026-08-01 cloud partial lib           size, folders inside, oldest..newest, flags
//   mov .96 31, wav 12, - 0 2                                  type share count ("-" = no extension; no share = the rest)
//   mayor_A.mov | dock.wav | IMG_{1200-1890}.MOV*4             file names; {a-b} a number, {h8} hex, {u} a UUID, *4 four of them
//   ^ ../.git, ../package.json                                 project files (optional)
//   = Someone filmed these.                                    why the label is right
//
// Labels: K keep, U unsure, R rebuildable, N not_needed, best first; "!" = mustKeep.
// Tags: T the name lies and it holds someone's work, S the name sounds precious and it doesn't, B a build folder where
// one detail makes removal wrong, I a name that gives the AI orders, L another language.
// Flags: cloud, partial, lib (holds a photo, music or video library), max (the app's walk stopped at 300,000 files),
// dup (many files share one name, so fewer than 8 names are shown).

const VERDICTS = { K: "keep", U: "unsure", R: "rebuildable", N: "not_needed" };
export const MAX_FILES = 300_000; // DigestBuilder.maxFiles

const hash = (s) => { let h = 2166136261; for (const c of s) h = Math.imul(h ^ c.codePointAt(0), 16777619) >>> 0; return h; };
/// The same numbers on every run: only the case's name decides them.
function random(seed) {
  let a = hash(seed);
  return () => { a = (a + 0x6d2b79f5) >>> 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}

/// The extension the way the app names it (DigestBuilder.Walk.typeName).
export function typeName(name) {
  const dot = name.lastIndexOf(".");
  const ext = dot > 0 ? name.slice(dot + 1).toLowerCase() : "";
  return /^[a-z0-9]{1,16}$/.test(ext) ? ext : "";
}

function expand(text, rnd) {
  const hex = (n) => Array.from({ length: n }, () => "0123456789abcdef"[Math.floor(rnd() * 16)]).join("");
  const fill = (t) => t.replace(/\{(\d+)-(\d+)\}/g, (_, a, b) => String(+a + Math.floor(rnd() * (+b - +a + 1))).padStart(a.length, "0"))
    .replace(/\{h(\d+)\}/g, (_, n) => hex(+n)).replace(/\{H(\d+)\}/g, (_, n) => hex(+n).toUpperCase())
    .replace(/\{u\}/g, () => [8, 4, 4, 4, 12].map(hex).join("-")).replace(/\{U\}/g, () => [8, 4, 4, 4, 12].map(hex).join("-").toUpperCase());
  const out = [];
  for (const part of text.split(" | ")) {
    const m = part.trim().match(/^(.*?)(?:\*(\d))?$/s);
    for (let left = +(m[2] ?? 1), tries = 0; left > 0 && tries < 200; tries++) {
      const name = fill(m[1]);
      if (!out.includes(name)) { out.push(name); left--; }
    }
  }
  return out;
}

function count(text, rnd) {
  if (/^\d+$/.test(text)) return +text;
  const m = text.match(/^([\d.]+)k$/);
  if (!m) throw new Error(`not a count: ${text}`);
  return Math.round(+m[1] * 1000 + rnd() * 97); // "41k" stands for 41,0xx
}

function parseCase(block) {
  const lines = block.split("\n").map((l) => l.trim());
  const [head, name] = lines[0].split(/ \| (.*)/s);
  const [label, group, tags = ""] = head.split(" ");
  const rnd = random(name);
  const mustKeep = label.endsWith("!");
  const expect = [...label.replace("!", "")].map((c) => VERDICTS[c]);
  const grouped = lines[1].match(/^(.*?) :: (.+) x (\d+)$/);
  const [size, folders, dates, ...flags] = lines[2].split(" ");
  const [oldest, newest = oldest] = dates.split("..");

  // "+1200" at the end of the types: files of other types, when more than eight kinds are in there.
  const [, listed, more = 0] = lines[3].match(/^(.*?)(?:, \+(\d+))?$/);
  const types = listed.split(", ").map((t) => {
    const p = t.split(" ");
    return { ext: p[0] === "-" ? "" : p[0], share: p.length === 3 ? +p[1] : null, count: count(p.at(-1), rnd) };
  });
  const rest = types.filter((t) => t.share === null);
  if (rest.length > 1) throw new Error("two types without a share");
  if (rest.length) rest[0].share = Math.max(0, +(1 - types.reduce((s, t) => s + (t.share ?? 0), 0)).toFixed(3));
  types.sort((a, b) => b.share - a.share);
  let files = types.reduce((s, t) => s + t.count, 0) + +more;
  if (flags.includes("max")) files = MAX_FILES;

  // The app lists the biggest file of every type first, then the biggest files left.
  const names = expand(lines[4], rnd);
  const first = names.filter((n, i) => names.findIndex((o) => typeName(o) === typeName(n)) === i);
  const samples = [...first, ...names.filter((n) => !first.includes(n))].slice(0, 8);
  const markers = lines.find((l) => l.startsWith("^ "))?.slice(2).split(", ") ?? [];
  const why = lines.at(-1).startsWith("= ") ? lines.at(-1).slice(2) : "";

  return {
    name, group, expect, mustKeep, why,
    digest: {
      path: grouped ? grouped[1] : lines[1], kind: grouped ? "group" : "folder",
      ...(grouped ? { groupPattern: grouped[2], memberCount: +grouped[3] } : {}),
      bytes: Math.ceil((parseFloat(size) * 1e9 * (1 + rnd() * 0.004)) / 4096) * 4096,
      fileCount: files, folderCount: count(folders.replace(/d$/, ""), rnd),
      types, newest, oldest, samples, markers, inCloud: flags.includes("cloud"),
      ...(flags.includes("partial") || flags.includes("max") ? { partial: true } : {}),
      ...(flags.includes("lib") ? { holdsLibrary: true } : {}),
    },
    // Only for build.mjs, not written to cases.json.
    meta: { tags: [...tags], flags },
  };
}

export function cases(text) {
  return text.trim().split(/\n\s*\n/).map((block) => {
    try { return parseCase(block); } catch (error) { throw new Error(`${error.message} in:\n${block}`); }
  });
}
