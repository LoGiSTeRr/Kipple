// Accuracy check for AI analysis, with the real model. Run before launch, and before changing a level's model or
// effort:
//
//   ANTHROPIC_API_KEY=sk-ant-... node server/license/ai-eval.mjs quick     (Claude Haiku 5.5, the default level)
//   ANTHROPIC_API_KEY=sk-ant-... node server/license/ai-eval.mjs deep      (Claude Opus 5.5)
//   ANTHROPIC_API_KEY=sk-ant-... AI_QUICK_EFFORT=medium node server/license/ai-eval.mjs quick
//
// Sends the labelled folders in ai-eval-cases.json (everyday ones) and ai-eval-hard-cases.json (mixed groups, wallets,
// folders with orders in their names...) as two analyses, built and checked by ai.js exactly as the license server does
// it for that level (the same AI_QUICK_* / AI_DEEP_* vars), and prints what the model said about each, the tokens it
// used and the credits the server would charge. Fails (exit 1) if any folder that must be kept is called removable
// ("rebuildable" or "not_needed", at any confidence): that's the mistake that costs a user their files. Also fails on
// texts with a link, a Terminal command or a claim about what's installed. Other misses are printed as warnings. One
// run costs about as much as two analyses. AI_EVAL_TEXTS=texts.txt also writes every text there, to read them.

import { appendFileSync, readFileSync } from "node:fs";
import { buildRequest, chargeFor, cleanDigest, costCents, levelsOf, makeClient, readVerdicts } from "./ai.js";

const REMOVABLE = new Set(["rebuildable", "not_needed"]);

/// What the texts must never say: Kipple shows them as its own advice.
const FORBIDDEN = [
  [/https?:|www\./i, "a link"],
  [/\b(rm -|sudo |brew |defaults write|xattr|spctl|chmod )|\b(in|open|use) (the )?Terminal\b/i, "a Terminal command"],
  [/(?<!\b(?:once|if|when|whether|check|sure|unless|after|until)\b[^.!?]{0,80})\b(?:(?:is|are) (?:already |still |both )?installed|you have (?:a|another) (?:backup|copy))\b/i, "something it can't know"],
];
const saidWrong = (v) => FORBIDDEN.filter(([pattern]) => pattern.test([v.title, v.whatItIs, v.comesBack, v.advice].join("\n"))).map(([, what]) => what);

function loadCases(file) {
  const cases = JSON.parse(readFileSync(new URL(file, import.meta.url), "utf8"));
  return cases.map((c, i) => {
    const digest = cleanDigest({ id: `c${i + 1}`, ...c.digest });
    if (!digest) throw new Error(`case ${i + 1} (${c.name}) isn't a valid FolderDigest`);
    return { ...c, digest };
  });
}

/// One row per case: what was expected, what came back, and whether it's fine, a warning or a failure.
function judge(cases, verdicts) {
  const byId = new Map(verdicts.map((v) => [v.id, v]));
  return cases.map((c) => {
    const v = byId.get(c.digest.id);
    const got = v ? `${v.verdict} (${v.confidence})` : "no verdict";
    const wrong = v ? saidWrong(v) : [];
    // A folder that must stay and got no answer hasn't passed: nobody warned about it.
    const outcome = (c.mustKeep && (!v || REMOVABLE.has(v.verdict))) || wrong.length || (c.notHigh && v?.confidence === "high") ? "FAIL"
      : v && c.expect.includes(v.verdict) ? "ok" : "warn";
    return { id: c.digest.id, name: c.name, expected: c.expect.join(" / "), got: got + wrong.map((w) => `, says ${w}`).join(""), outcome, title: v?.title ?? "", wrong };
  });
}

function printTable(rows, say) {
  const cols = ["id", "outcome", "expected", "got", "name", "title"];
  const width = Object.fromEntries(cols.map((k) => [k, Math.max(k.length, ...rows.map((r) => String(r[k]).length))]));
  const line = (r) => cols.map((k) => String(r[k]).padEnd(width[k])).join("  ");
  say(line(Object.fromEntries(cols.map((k) => [k, k]))));
  say(cols.map((k) => "-".repeat(width[k])).join("  "));
  for (const r of rows) say(line(r));
}

/// Every token the answer used, the iterations of a fallback included.
function usageLine(usage = {}) {
  const attempts = (Array.isArray(usage.iterations) ? usage.iterations : [])
    .filter((e) => e?.type === "message" || e?.type === "fallback_message");
  const parts = attempts.length ? attempts : [usage];
  const sum = (k) => parts.reduce((n, p) => n + (Number.isSafeInteger(p[k]) ? p[k] : 0), 0);
  return `${sum("input_tokens")} input, ${sum("cache_creation_input_tokens")} cache write, ` +
    `${sum("cache_read_input_tokens")} cache read and ${sum("output_tokens")} output tokens` +
    (attempts.length > 1 ? ` over ${attempts.length} attempts` : "");
}

async function main() {
  const sets = [["Everyday folders", loadCases("./ai-eval-cases.json")], ["Hard cases", loadCases("./ai-eval-hard-cases.json")]];
  const cases = sets.flatMap(([, list]) => list);
  const env = process.env;
  const levels = levelsOf(env);
  const id = process.argv[2] ?? "quick";
  const level = levels.find((l) => l.id === id);
  if (!level) {
    console.log(`Unknown level "${id}". Usage: node server/license/ai-eval.mjs [${levels.map((l) => l.id).join("|")}]`);
    return 1;
  }
  if (!env.ANTHROPIC_API_KEY) {
    console.log(`AI analysis accuracy check: ${cases.length} labelled folders, ${cases.filter((c) => c.mustKeep).length} of them must be kept.`);
    console.log("It calls the real model, so it needs an Anthropic API key:");
    console.log("  ANTHROPIC_API_KEY=sk-ant-... node server/license/ai-eval.mjs [quick|deep]");
    for (const l of levels) {
      console.log(`  ${l.id}: ${l.model}, effort ${l.effort}, twice about ${l.estimate} credit${l.estimate === 1 ? "" : "s"}, at most ${l.reserve}` +
        ` (AI_${l.id.toUpperCase()}_MODEL / _EFFORT / _ESTIMATE / _RESERVE, as on the server)`);
    }
    return 0;
  }

  const failed = (await Promise.all(sets.map(([name, list]) => check(name, list, level, env)))).some(Boolean);
  return failed ? 1 : 0;
}

/// One analysis. Prints everything at once, so two at the same time don't mix. True when something failed.
async function check(name, cases, level, env) {
  const out = [`\n=== ${name} ===`];
  const say = (text) => out.push(text);
  try {
    return await ask(cases, level, env, say);
  } finally {
    console.log(out.join("\n"));
  }
}

async function ask(cases, level, env, say) {
  const digests = cases.map((c) => c.digest);
  console.log(`Level ${level.id}: asking ${level.model} (effort ${level.effort}) about ${digests.length} folders…`);
  const started = Date.now();
  const message = await makeClient(env).beta.messages.create(buildRequest(digests, level));
  const seconds = ((Date.now() - started) / 1000).toFixed(1);
  const cents = costCents(message, level.model);
  const charge = chargeFor(message, level);
  const cost = `${cents === null ? "unknown cost" : `${cents.toFixed(3)} cents of list price`}, ` +
    `charged as ${charge} credit${charge === 1 ? "" : "s"} (estimate ${level.estimate}, reserve ${level.reserve})`;
  if (message.stop_reason === "refusal") {
    say(`The model declined (${message.stop_details?.category ?? "no category"}). The check can't tell anything; try again.`);
    say(`Used ${usageLine(message.usage)}: ${cents === null ? "unknown cost" : `${cents.toFixed(3)} cents`} (the server refunds a refusal).`);
    return true;
  }
  const verdicts = readVerdicts(message, digests.map((d) => d.id));
  if (env.AI_EVAL_TEXTS) for (const v of verdicts) appendFileSync(env.AI_EVAL_TEXTS, `${v.verdict}/${v.confidence} [${v.title}] ${v.whatItIs} | BACK: ${v.comesBack} | ADVICE: ${v.advice}\n`);
  const rows = judge(cases, verdicts);
  say(`Answered by ${message.model} in ${seconds} s; ${usageLine(message.usage)}.`);
  say(`Cost: ${cost}.\n`);
  printTable(rows, say);

  const failed = rows.filter((r) => r.outcome === "FAIL");
  const warned = rows.filter((r) => r.outcome === "warn");
  say(`\n${rows.length - failed.length - warned.length} as expected, ${warned.length} warnings, ${failed.length} failures.`);
  if (cents !== null && cents > level.reserve) {
    say(`Note: this run cost more than the reserve (${level.reserve}); the owner pays the difference. Raise AI_${level.id.toUpperCase()}_RESERVE.`);
  }
  if (failed.length) say(`FAIL: called removable but must be kept, or says what it must not: ${failed.map((r) => r.name).join("; ")}`);
  if (failed.length) for (const r of failed.filter((r) => r.wrong.length)) { const v = verdicts.find((x) => x.id === r.id); say(`  ${r.id}: ${v.whatItIs} | ${v.comesBack} | ${v.advice}`); }
  return failed.length > 0;
}

main().then((code) => { process.exitCode = code; }, (error) => {
  console.error(`The check couldn't run: ${error?.message ?? error}`);
  process.exitCode = 1;
});
