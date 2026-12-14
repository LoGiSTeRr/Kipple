// End-to-end check of a deployed license server against real (sandbox) Whop.
//   node check.mjs <server URL> <license key>
// Uses two made-up Macs: binds the key to the first, checks the second is refused, then frees it again,
// so the key is left exactly as it was found (unless it was already bound to a real Mac: then it stops).
import { createHash } from "node:crypto";

const [base, key] = process.argv.slice(2);
if (!base || !key) {
  console.error("Usage: node check.mjs <server URL> <license key>");
  process.exit(2);
}
const mac = (name) => createHash("sha256").update(`kipple-check-${name}`).digest("hex");
const A = mac("a"), B = mac("b");

async function post(path, machine) {
  const res = await fetch(new URL(path, base), {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ key, machine }),
  });
  return { status: res.status, body: await res.json().catch(() => ({})) };
}

let failed = false;
function expect(label, ok, got) {
  console.log(`${ok ? "ok  " : "FAIL"}  ${label}${ok ? "" : `  (got ${JSON.stringify(got)})`}`);
  if (!ok) failed = true;
}

const first = await post("/v1/activate", A);
if (first.body.reason === "other_mac") {
  console.log("This key is already in use on a real Mac. Free it there (Settings › Remove License) or on Whop, then run again.");
  process.exit(1);
}
expect("the key is valid and binds to the first Mac", first.status === 200 && first.body.ok === true, first);
const again = await post("/v1/activate", A);
expect("the same Mac again is fine", again.status === 200 && again.body.ok === true, again);
const other = await post("/v1/activate", B);
expect("a second Mac is refused (other_mac)", other.status === 409 && other.body.reason === "other_mac", other);
const free = await post("/v1/deactivate", A);
expect("the first Mac frees the key", free.status === 200 && free.body.ok === true, free);
const moved = await post("/v1/activate", B);
expect("after that, the second Mac can use it", moved.status === 200 && moved.body.ok === true, moved);
const cleanup = await post("/v1/deactivate", B);
expect("and frees it again (the key is left unbound)", cleanup.status === 200, cleanup);
const bogus = await fetch(new URL("/v1/activate", base), {
  method: "POST", headers: { "Content-Type": "application/json" },
  body: JSON.stringify({ key: "NOT-A-REAL-KEY-000000", machine: A }),
}).then(async (r) => ({ status: r.status, body: await r.json().catch(() => ({})) }));
expect("a made-up key is unknown_key", bogus.status === 404 && bogus.body.reason === "unknown_key", bogus);

console.log(failed ? "\nSomething's off: see the FAIL lines." : "\nAll good: this server is ready for the app.");
process.exit(failed ? 1 : 0);
