// Switches AI analysis on, in one go:   npm run connect-ai
//
// Asks for the Anthropic API key (hidden while you paste it), checks with the real model that nothing people must keep
// is called removable, then stores the key in Cloudflare as a secret and puts this server online. If a check fails,
// it stops before anything online has changed. The key isn't written to a file or shown.

import { spawn } from "node:child_process";
import { createInterface } from "node:readline";
import { fileURLToPath } from "node:url";

const SERVER = "https://license.kippleclean.app";
const WRANGLER = "wrangler@4.172.1"; // a version this server was tested with; newer ones want a newer Node
const here = fileURLToPath(new URL(".", import.meta.url));

function askHidden(question) {
  return new Promise((resolve) => {
    const rl = createInterface({ input: process.stdin, output: process.stdout, terminal: Boolean(process.stdin.isTTY) });
    rl.question(question, (answer) => { rl.close(); process.stdout.write("\n"); resolve(answer.trim()); });
    rl._writeToOutput = () => {}; // what's typed or pasted isn't shown
  });
}

/// Runs a command here and gives back whether it worked and what it printed. `input` goes to its standard input.
function run(command, args, { env = {}, input, show = true } = {}) {
  return new Promise((resolve) => {
    const child = spawn(command, args, { cwd: here, env: { ...process.env, ...env }, shell: command === "npx" });
    let output = "";
    for (const stream of [child.stdout, child.stderr]) {
      stream.on("data", (data) => { output += data; if (show) process.stdout.write(data); });
    }
    child.on("error", (error) => resolve({ ok: false, output: String(error) }));
    child.on("close", (code) => resolve({ ok: code === 0, output }));
    child.stdin.on("error", () => {});
    child.stdin.end(input ?? "");
  });
}

function stop(message) {
  console.error(`\nStopped: ${message}`);
  process.exit(1);
}

const key = process.env.ANTHROPIC_API_KEY?.trim() || await askHidden("Paste your Anthropic API key and press Enter (it stays hidden): ");
if (!/^sk-ant-\S{20,}$/.test(key)) stop("that isn't an Anthropic API key. It starts with sk-ant-. Nothing was changed.");

console.log("1/4  Checking the answers, Quick and Deep (up to a few minutes, about 15 cents)…");
const [quick, deep] = await Promise.all(["quick", "deep"].map((level) =>
  run(process.execPath, ["ai-eval.mjs", level], { env: { ANTHROPIC_API_KEY: key }, show: false })));
for (const [name, result] of [["Quick", quick], ["Deep", deep]]) console.log(`\n--- ${name} ---\n${result.output.trim()}`);
if (!quick.ok || !deep.ok) stop("a check didn't pass (see above). Nothing online was changed.");

// The key first: the server from before has no use for it, and the new one has it from its first second.
console.log("\n2/4  Storing the key in Cloudflare…");
if (!(await run("npx", [WRANGLER, "secret", "put", "ANTHROPIC_API_KEY"], { input: `${key}\n` })).ok) {
  stop("the key wasn't stored. Licenses work as before. Run this again.");
}

console.log("\n3/4  Putting the license server online…");
if (!(await run("npx", [WRANGLER, "deploy"])).ok) {
  stop("the new server didn't go online. The one from before is still running, and licenses work as before. Run this again.");
}

// A made-up license key: a server that's ready looks it up and doesn't know it.
// The new version can take a minute or two to reach every place it runs.
console.log("\n4/4  Asking the server…");
for (let attempt = 1; ; attempt++) {
  const answer = await fetch(`${SERVER}/v1/ai/credits`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ key: "KIPPLE-CHECK-000000", machine: "0".repeat(64) }),
  }).then(async (r) => ({ status: r.status, ...(await r.json().catch(() => ({}))) }), (error) => ({ reason: String(error) }));
  if (answer.reason === "unknown_key") break;
  if (attempt === 24) stop(`the server answered ${JSON.stringify(answer)}. Look in Cloudflare › Workers › kipple-license › Logs.`);
  await new Promise((resolve) => setTimeout(resolve, 5_000));
}
console.log("\nAI analysis is on. Try it in Kipple with your own license key.");
