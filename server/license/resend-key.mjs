// Sends a buyer's key email again, for a purchase whose email couldn't go out (you got
// "a purchase needs its key sent by hand (mem_...)"). Fix what that email says first (usually: Whop's
// Software app on the product), then:
//
//   PowerShell:  $s = Read-Host -AsSecureString "Whop webhook secret (ws_...)"
//                $env:WHOP_WEBHOOK_SECRET = [Net.NetworkCredential]::new("", $s).Password
//                node resend-key.mjs mem_XXXXXXXX
//
// It signs a membership.activated notice with the webhook's secret, as Whop does, and sends it to the
// license server, which looks up the key and the buyer and emails them. Nothing is sent twice: a purchase
// that already got its email is skipped by the server.
import { readFileSync } from "node:fs";

const membership = process.argv[2];
const server = process.argv[3] ?? "https://license.kippleclean.app";
const secret = process.env.WHOP_WEBHOOK_SECRET;
if (!/^mem_\w+$/.test(membership ?? "") || !secret) {
  console.error("Usage: WHOP_WEBHOOK_SECRET=ws_... node resend-key.mjs mem_XXXXXXXX [server]");
  process.exit(1);
}
const product = readFileSync(new URL("./wrangler.toml", import.meta.url), "utf8").match(/WHOP_PRODUCT_ID = "(prod_\w+)"/)?.[1];

const body = JSON.stringify({ type: "membership.activated", data: { id: membership, product: { id: product } } });
const id = `msg_resend_${Date.now()}`, ts = String(Math.floor(Date.now() / 1000));
const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`${id}.${ts}.${body}`)));

const res = await fetch(`${server}/v1/whop-webhook`, {
  method: "POST", body,
  headers: { "content-type": "application/json", "webhook-id": id, "webhook-timestamp": ts,
             "webhook-signature": `v1,${Buffer.from(mac).toString("base64")}` },
});
console.log(res.ok
  ? `Sent to the server. The buyer gets the email within about 15 seconds (or you get another "sent by hand" email saying what's still missing).`
  : `The server said ${res.status}: ${await res.text()}`);
