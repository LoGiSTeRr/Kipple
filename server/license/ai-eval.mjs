// Accuracy check for AI analysis, with the real model. Run before launch, and before changing AI_MODEL or AI_EFFORT:
//
//   ANTHROPIC_API_KEY=sk-ant-... node server/license/ai-eval.mjs
//   ANTHROPIC_API_KEY=sk-ant-... AI_MODEL=claude-haiku-5-5 AI_EFFORT=low node server/license/ai-eval.mjs
//
// Sends the labelled folders in ai-eval-cases.json as one analysis, built and checked by ai.js exactly as the
// license server does it, and prints what the model said about each. Fails (exit 1) if any folder that must be
// kept is called removable ("rebuildable" or "not_needed", at any confidence): that's the mistake that costs a
// user their files. Other misses are printed as warnings. One run costs about as much as one user's analysis.

import { readFileSync } from "node:fs";
import { buildRequest, cleanDigest, makeClient, readVerdicts, DEFAULT_EFFORT, DEFAULT_MODEL } from "./ai.js";

const REMOVABLE = new Set(["rebuildable", "not_needed"]);

function loadCases() {
  const cases = JSON.parse(readFileSync(new URL("./ai-eval-cases.json", import.meta.url), "utf8"));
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
    const outcome = c.mustKeep && v && REMOVABLE.has(v.verdict) ? "FAIL"
      : v && c.expect.includes(v.verdict) ? "ok" : "warn";
    return { id: c.digest.id, name: c.name, expected: c.expect.join(" / "), got, outcome, title: v?.title ?? "" };
  });
}

function printTable(rows) {
  const cols = ["id", "outcome", "expected", "got", "name", "title"];
  const width = Object.fromEntries(cols.map((k) => [k, Math.max(k.length, ...rows.map((r) => String(r[k]).length))]));
  const line = (r) => cols.map((k) => String(r[k]).padEnd(width[k])).join("  ");
  console.log(line(Object.fromEntries(cols.map((k) => [k, k]))));
  console.log(cols.map((k) => "-".repeat(width[k])).join("  "));
  for (const r of rows) console.log(line(r));
}

async function main() {
  const cases = loadCases();
  if (!process.env.ANTHROPIC_API_KEY) {
    console.log(`AI analysis accuracy check: ${cases.length} labelled folders, ${cases.filter((c) => c.mustKeep).length} of them must be kept.`);
    console.log("It calls the real model, so it needs an Anthropic API key:");
    console.log("  ANTHROPIC_API_KEY=sk-ant-... node server/license/ai-eval.mjs");
    console.log("Optional: AI_MODEL (default claude-opus-5-5) and AI_EFFORT (default medium), as on the server.");
    return 0;
  }

  const env = process.env;
  const digests = cases.map((c) => c.digest);
  console.log(`Asking ${env.AI_MODEL || DEFAULT_MODEL} (effort ${env.AI_EFFORT || DEFAULT_EFFORT}) about ${digests.length} folders…`);
  const started = Date.now();
  const message = await makeClient(env).beta.messages.create(buildRequest(digests, env));
  const seconds = ((Date.now() - started) / 1000).toFixed(1);
  if (message.stop_reason === "refusal") {
    console.log(`The model declined (${message.stop_details?.category ?? "no category"}). The check can't tell anything; try again.`);
    return 1;
  }
  const verdicts = readVerdicts(message, digests.map((d) => d.id));
  const rows = judge(cases, verdicts);
  console.log(`Answered by ${message.model} in ${seconds} s; ${message.usage?.input_tokens ?? "?"} input and ${message.usage?.output_tokens ?? "?"} output tokens.\n`);
  printTable(rows);

  const failed = rows.filter((r) => r.outcome === "FAIL");
  const warned = rows.filter((r) => r.outcome === "warn");
  console.log(`\n${rows.length - failed.length - warned.length} as expected, ${warned.length} warnings, ${failed.length} failures.`);
  if (failed.length) console.log(`FAIL: called removable but must be kept: ${failed.map((r) => r.name).join("; ")}`);
  return failed.length ? 1 : 0;
}

main().then((code) => { process.exitCode = code; }, (error) => {
  console.error(`The check couldn't run: ${error?.message ?? error}`);
  process.exitCode = 1;
});
