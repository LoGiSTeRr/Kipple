// Cloudflare's D1 for the tests and for trying the dashboard at home: the same calls, on node's own SQLite.
import { DatabaseSync } from "node:sqlite";
import { readFileSync, readdirSync } from "node:fs";

export function fakeD1() {
  const db = new DatabaseSync(":memory:");
  const dir = new URL("./migrations/", import.meta.url);
  for (const file of readdirSync(dir).sort()) db.exec(readFileSync(new URL(file, dir), "utf8"));
  const prepare = (sql, args = []) => ({
    bind: (...more) => prepare(sql, more),
    first: async () => db.prepare(sql).get(...args) ?? null,
    all: async () => ({ results: db.prepare(sql).all(...args) }),
    raw: async () => db.prepare(sql).all(...args).map((row) => Object.values(row)),
    run: async () => { db.prepare(sql).run(...args); return { success: true }; },
  });
  return { prepare, batch: async (list) => { db.exec("BEGIN"); try { for (const s of list) await s.run(); db.exec("COMMIT"); } catch (e) { db.exec("ROLLBACK"); throw e; } }, db };
}
