// Sparkle update-signing keys (EdDSA / Ed25519) made with Node's own crypto: no Mac, no installs.
// CI proves Sparkle's sign_update accepts these keys (ci.yml › "Sparkle keys from Windows").
//
//   node scripts/sparkle-keys.mjs [private-key-file]
//       Makes the real pair. Writes the PRIVATE key to the file (default: ~/kipple-secrets/sparkle-private-key.txt,
//       never inside the repo, never overwritten) and prints the PUBLIC key for Kipple/Info.plist › SUPublicEDKey.
//       Keep the private key safe and backed up: every future update must be signed with it, and a lost key
//       means existing copies of Kipple can't update any more.
//
//   node scripts/sparkle-keys.mjs --test-pair <dir>              (CI) throwaway pair: <dir>/private.txt, public.txt
//   node scripts/sparkle-keys.mjs --verify <public> <file> <sig> (CI) checks an edSignature from sign_update
import { generateKeyPairSync, createPublicKey, verify } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { homedir } from "node:os";
import { fileURLToPath } from "node:url";

const b64 = (b64url) => Buffer.from(b64url, "base64url").toString("base64");

/// Sparkle's format: the private key is the base64 32-byte Ed25519 seed, the public key the base64 32 raw bytes.
function makePair() {
  const { privateKey, publicKey } = generateKeyPairSync("ed25519");
  return { secret: b64(privateKey.export({ format: "jwk" }).d), pub: b64(publicKey.export({ format: "jwk" }).x) };
}

const [mode, ...rest] = process.argv.slice(2);

if (mode === "--test-pair") {
  const dir = rest[0] ?? ".";
  mkdirSync(dir, { recursive: true });
  const { secret, pub } = makePair();
  writeFileSync(join(dir, "private.txt"), secret);
  writeFileSync(join(dir, "public.txt"), pub);
  console.log(`Throwaway pair in ${dir}`);
} else if (mode === "--verify") {
  const [pub, file, sig] = rest;
  const key = createPublicKey({
    key: { kty: "OKP", crv: "Ed25519", x: Buffer.from(pub, "base64").toString("base64url") }, format: "jwk",
  });
  const ok = verify(null, readFileSync(file), key, Buffer.from(sig, "base64"));
  console.log(ok ? "Signature verifies with the public key." : "Signature does NOT verify.");
  process.exit(ok ? 0 : 1);
} else {
  const target = resolve(mode ?? join(homedir(), "kipple-secrets", "sparkle-private-key.txt"));
  const repo = resolve(dirname(fileURLToPath(import.meta.url)), "..");
  if (target.toLowerCase().startsWith(repo.toLowerCase())) {
    console.error("Refusing to write the private key inside the repository. Pick a path outside it.");
    process.exit(1);
  }
  if (existsSync(target)) {
    console.error(`${target} already exists. Kipple already has keys: reuse them (a new pair would break updates).`);
    process.exit(1);
  }
  mkdirSync(dirname(target), { recursive: true });
  const { secret, pub } = makePair();
  writeFileSync(target, secret, { mode: 0o600 });
  console.log(`Private key written to ${target}`);
  console.log("  → back it up, and paste its contents into the GitHub secret SPARKLE_ED_PRIVATE_KEY.");
  console.log(`Public key (for Kipple/Info.plist › SUPublicEDKey):\n${pub}`);
}
