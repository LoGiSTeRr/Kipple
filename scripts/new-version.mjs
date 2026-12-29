// node scripts/new-version.mjs <version> <notes.md> <Kipple.dmg>: writes a new release into pages/facts.json and pages/versions.json, so the
// download, facts and help pages show it. The release job runs it; then node scripts/build-pages.mjs builds the pages.
import { readFileSync, writeFileSync, statSync, existsSync } from "node:fs";
const [version, notes, dmg] = process.argv.slice(2), P = new URL("../pages/", import.meta.url);
if (!/^\d+\.\d+\.\d+$/.test(version ?? "")) throw new Error(`not a version: ${version}`);
const read = (f) => JSON.parse(readFileSync(new URL(f, P), "utf8")), save = (f, o) => writeFileSync(new URL(f, P), JSON.stringify(o, null, 2) + "\n");
const today = new Date().toISOString().slice(0, 10), facts = read("facts.json"), versions = read("versions.json").filter((v) => v.v !== version);
Object.assign(facts, { version, released: today });
if (dmg && existsSync(dmg)) facts.size = `${Math.round(statSync(dmg).size / 1e6)} MB`;
// The points of the release notes, without Markdown. Pages use no dashes between words.
const points = (notes && existsSync(notes) ? readFileSync(notes, "utf8") : "").split(/\r?\n/).filter((l) => /^\s*[-*] /.test(l))
  .map((l) => l.replace(/^\s*[-*] /, "").replace(/\*\*|`/g, "").replace(/\[([^\]]+)\]\([^)]*\)/g, "$1").replace(/ [—–] /g, ": ").trim()).slice(0, 6);
save("facts.json", facts);
save("versions.json", [{ v: version, d: today, new: points.length ? points : ["Improvements and fixes."] }, ...versions]);
console.log(`Kipple ${version}, ${facts.size}, ${points.length} point(s)`);
