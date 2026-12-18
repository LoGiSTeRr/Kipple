// Sends one sample "Your Kipple Pro license key" email, exactly as buyers get it, to see how it looks.
// The key in it is the test build's key (KIPPLE-TEST-0000-0000-0000), which really unlocks the testers' DMG.
//
//   PowerShell:  $s = Read-Host -AsSecureString "Resend key"
//                $env:RESEND_API_KEY = [Net.NetworkCredential]::new("", $s).Password
//                node send-sample.mjs you@example.com Daniel
//   bash:        RESEND_API_KEY=re_... node send-sample.mjs you@example.com Daniel
//
// The Resend key is read from the environment and never printed.
import { keyEmail } from "./keymail.js";

const [to, name = "", plan = ""] = process.argv.slice(2);
if (!to || !process.env.RESEND_API_KEY) {
  console.error("Usage: RESEND_API_KEY=... node send-sample.mjs <email> [first name] [family]");
  process.exit(1);
}
const mail = keyEmail({
  key: "KIPPLE-TEST-0000-0000-0000",
  name,
  family: plan === "family",
  downloadURL: "https://kippleclean.app/thank-you",
});
const res = await fetch("https://api.resend.com/emails", {
  method: "POST",
  headers: { authorization: `Bearer ${process.env.RESEND_API_KEY}`, "content-type": "application/json" },
  body: JSON.stringify({
    from: "Daniel from Kipple <daniel@kippleclean.app>", to: [to], reply_to: "hello@kippleclean.app",
    subject: mail.subject, text: mail.text, html: mail.html,
  }),
});
console.log(res.ok ? `Sent to ${to}.` : `Resend said ${res.status}: ${await res.text()}`);
