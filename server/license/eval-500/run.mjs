// node --env-file=<file with ANTHROPIC_API_KEY> eval-500/run.mjs quick|deep [from batch] [to batch]
// Asks the real model about the 500 labelled folders, 20 at a time, as the app does. A Quick run costs about $0.08, a Deep run about $3.30.
// Answers are kept in out-<level><TAG>.json, so a batch that was answered isn't paid for twice: use a new TAG for a new run. CONC is how many
// batches run at once (10). The labels were written by an AI, not checked on real disks, so the score measures the prompt, not the whole app.
import { readFileSync, writeFileSync, existsSync } from "node:fs";
import { buildRequest, chargeFor, cleanDigest, costCents, levelsOf, makeClient, readVerdicts } from "../ai.js";
const id = process.argv[2], tag = process.env.TAG ?? "", level = levelsOf(process.env).find((l) => l.id === id), OUT = new URL(`./out-${id}${tag}.json`, import.meta.url);
const cases = JSON.parse(readFileSync(new URL("./cases.json", import.meta.url), "utf8")).map((c, i) => {
  const digest = cleanDigest({ ...c.digest, id: "c1" });
  if (!digest) throw new Error(`case ${i + 1} (${c.name}) isn't a valid digest`);
  return { ...c, digest, no: i + 1 };
});
// Mixed like on a real Mac: a fixed shuffle, so every run gets the same batches.
let x = 7; const rnd = () => ((x = (x * 1664525 + 1013904223) >>> 0) / 4294967296);
const order = cases.map((c) => [rnd(), c]).sort((a, b) => a[0] - b[0]).map(([, c]) => c), batches = [];
for (let i = 0; i < order.length; i += 20) batches.push(order.slice(i, i + 20));
const from = Number(process.argv[3] ?? 0), to = Number(process.argv[4] ?? batches.length);
const done = existsSync(OUT) ? JSON.parse(readFileSync(OUT, "utf8")) : {};
if (!process.env.ANTHROPIC_API_KEY && from !== to) throw new Error("no key");
const client = from !== to && makeClient(process.env), todo = batches.map((b, i) => i).filter((i) => i >= from && i < to && !done[i]);
async function one(i) {
  const digests = batches[i].map((c, k) => ({ ...c.digest, id: `c${k + 1}` })), t0 = Date.now();
  for (let turn = 1; turn <= 3; turn++) try {
    const m = await client.beta.messages.create(buildRequest(digests, level));
    if (m.stop_reason === "refusal") { console.log(`batch ${i}: declined`); continue; }
    done[i] = { cents: costCents(m, level.model), credits: chargeFor(m, level), seconds: (Date.now() - t0) / 1000, model: m.model, verdicts: readVerdicts(m, digests.map((d) => d.id)).map((v) => ({ ...v, no: batches[i][Number(v.id.slice(1)) - 1].no })) };
    writeFileSync(OUT, JSON.stringify(done)); return;
  } catch (e) { console.log(`batch ${i}, try ${turn}: ${String(e.message).slice(0, 200)}`); await new Promise((r) => setTimeout(r, 4000 * turn)); }
}
await Promise.all([...Array(Number(process.env.CONC ?? 10))].map(async () => { while (todo.length) await one(todo.shift()); }));
const all = Object.values(done), cents = all.reduce((n, d) => n + d.cents, 0), secs = all.map((d) => d.seconds).sort((a, b) => a - b);
console.log(`${id}: ${all.length}/${batches.length} batches, ${(cents / 100).toFixed(2)} dollars, ${all.reduce((n, d) => n + d.credits, 0)} credits, typical ${secs[secs.length >> 1]?.toFixed(0)} s, slowest ${secs.at(-1)?.toFixed(0)} s`);
// ---- the score
const V = new Map(all.flatMap((d) => d.verdicts).map((v) => [v.no, v])), GO = new Set(["rebuildable", "not_needed"]), n = { ok: 0, careful: 0, wrongGo: 0, other: 0, none: 0 }, bad = [], soft = [];
for (const c of cases) {
  if (!all.length) break;
  const v = V.get(c.no); if (!v) { n.none++; continue; }
  const row = `${c.no} [${c.group}] ${c.name} | expected ${c.expect.join("/")} | got ${v.verdict} ${v.confidence} | ${v.title}: ${v.whatItIs} | ADVICE ${v.advice}`;
  if (c.mustKeep && GO.has(v.verdict)) { v.confidence === "low" ? n.wrongButNotOffered = (n.wrongButNotOffered ?? 0) + 1 : n.wrongGo++; bad.push(row); }
  else if (c.expect.includes(v.verdict)) n.ok++;
  else if (c.expect.some((e) => GO.has(e)) && !GO.has(v.verdict)) { n.careful++; soft.push("CAREFUL " + row); }
  else { n.other++; soft.push("OTHER " + row); }
}
console.log(n, "must keep:", cases.filter((c) => c.mustKeep).length);
writeFileSync(new URL(`./out-${id}${tag}.txt`, import.meta.url), ["=== CALLED REMOVABLE, MUST BE KEPT", ...bad, "=== THE REST", ...soft].join("\n"));
bad.forEach((b) => console.log("BAD", b.slice(0, 420)));
