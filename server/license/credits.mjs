// AI credits by hand, for support.
//
//   npm run credits -- setup                 once: makes a password, stores it in Cloudflare and on this computer
//   npm run credits -- <license key>         what a customer has, and their last changes
//   npm run credits -- <license key> +50     gives 50 credits (-50 takes them back)
//
// The password is in ~/.kipple/support-token (only you can read it). Set up again when it's lost or got out.

import { spawnSync } from "node:child_process";
import { randomBytes } from "node:crypto";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const SERVER = process.env.KIPPLE_SERVER || "https://license.kippleclean.app";
const folder = join(homedir(), ".kipple");
const file = join(folder, "support-token");
const [key, change] = process.argv.slice(2);

function stop(message) {
  console.error(message);
  process.exit(1);
}

if (!key) stop("Usage: npm run credits -- setup   |   npm run credits -- <license key> [+50 | -50]");

if (key === "setup") {
  const token = randomBytes(32).toString("hex");
  const stored = spawnSync("npx", ["wrangler@4.172.1", "secret", "put", "AI_SUPPORT_TOKEN"], {
    cwd: fileURLToPath(new URL(".", import.meta.url)), input: `${token}\n`, stdio: ["pipe", "inherit", "inherit"], shell: true,
  });
  if (stored.status !== 0) stop("Cloudflare didn't store it. Nothing has changed.");
  mkdirSync(folder, { recursive: true, mode: 0o700 });
  writeFileSync(file, token, { mode: 0o600 });
  console.log("Ready. Look a customer up with: npm run credits -- <license key>");
  process.exit(0);
}

if (change !== undefined && !/^[+-]\d{1,5}$/.test(change)) stop("How many? Write it as +50 or -50.");
let token;
try { token = readFileSync(file, "utf8").trim(); } catch { stop("Run `npm run credits -- setup` first."); }

const answer = await fetch(`${SERVER}/v1/ai/support`, {
  method: "POST",
  headers: { "Content-Type": "application/json", Authorization: `Bearer ${token}` },
  body: JSON.stringify({ key, ...(change ? { add: Number(change) } : {}) }),
}).then(async (r) => ({ status: r.status, ...(await r.json().catch(() => ({}))) }), (error) => ({ reason: String(error) }));

if (!answer.ok) {
  const why = { unknown_key: "Whop doesn't know this license key.", not_found: "The server doesn't accept the password. Run `npm run credits -- setup` again.",
    bad_request: "The server didn't understand that (at most 10,000 credits at once).", upstream: "Whop or the credit storage didn't answer. Try again in a minute." };
  stop(why[answer.reason] ?? `The server answered ${JSON.stringify(answer)}`);
}
const { included, purchased, spent, remaining } = answer.credits;
if (change) console.log(`Done: ${change} credits.`);
console.log(`${remaining} credits left (${included} included + ${purchased} added - ${spent} used${answer.state.held ? `, ${answer.state.held} on hold for an analysis that's running` : ""}).`);
if (answer.state.codes.length) console.log(`Packs redeemed: ${answer.state.codes.join(", ")}`);
for (const { at, what, credits } of answer.state.history.toReversed()) console.log(`  ${at.slice(0, 16).replace("T", " ")}  ${credits > 0 ? "+" : ""}${credits}  ${what}`);
