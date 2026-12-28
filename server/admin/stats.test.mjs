// The dashboard's sums. Run: node --test
import { test } from "node:test";
import assert from "node:assert/strict";
import { dashboard, sourceName, channelOf, findPeople, granOf } from "./ui/stats.js";

const DAY = 86_400_000, HOUR = 3_600_000, T = Date.parse("2026-12-20T00:00:00Z");
let id = 0;
function period(list, sales = [], from = T, to = T + 7 * DAY - 1) {
  const visits = [], events = [];
  for (const v of list) {
    const n = ++id;
    visits.push([n, v.who, v.at, v.at + 60_000, v.seconds ?? 0, v.pages?.[0] ?? "/", v.source ?? "", v.medium ?? "", v.campaign ?? "", "", v.country ?? "SE", v.region ?? "AB", v.city ?? "Stockholm", "Safari", "macOS", "desktop"]);
    (v.pages ?? ["/"]).forEach((p) => events.push([n, v.at, "view", p]));
    (v.did ?? []).forEach((k) => events.push([n, v.at + 60_000, k, k === "exit" ? "github.com" : "/"]));
  }
  return { from, to, visits, events, sales };
}
const rowsOf = (list) => Object.fromEntries(list.map((r) => [r.key, r.visitors]));

test("sources and channels read like people say them", () => {
  const cases = [["", "", "Direct", "Direct"], ["www.google.co.uk", "", "Google", "Search"], ["chatgpt.com", "", "ChatGPT", "AI assistants"], ["old.reddit.com", "", "Reddit", "Social"], ["t.co", "", "X", "Social"],
    ["news.ycombinator.com", "", "Hacker News", "Social"], ["google", "cpc", "Google", "Paid"], ["mail.google.com", "", "Gmail", "Email"], ["launch", "email", "launch", "Email"], ["kipple app", "", "Kipple app", "Kipple app"],
    ["some-blog.net", "", "some-blog.net", "Referral"], ["gemini.google.com", "", "Gemini", "AI assistants"], ["dropbox.com", "", "dropbox.com", "Referral"], ["search.brave.com", "", "Brave", "Search"]];
  for (const [source, medium, name, channel] of cases) assert.deepEqual([sourceName(source), channelOf(source, medium)], [name, channel], source);
});

test("visitors, clicks, sales and the rest of the first row", () => {
  const d = dashboard({ raw: period([
    { who: "a", at: T + HOUR, source: "google.com", pages: ["/", "/guides/system-data"], did: ["demo", "download"], seconds: 100 },
    { who: "a", at: T + 3 * HOUR, source: "", pages: ["/thank-you"], did: ["buy", "paid"], seconds: 20 },
    { who: "b", at: T + DAY, source: "reddit.com", country: "US", region: "CA", city: "San Jose" },
    { who: "c", at: T + DAY, source: "reddit.com", country: "US", region: "CA", city: "San Jose", did: ["exit"] },
  ], [{ at: T + 3 * HOUR + 5 * 60_000, amount: 27, refunded: false }, { at: T + 2 * DAY, amount: 39, refunded: false }]) });
  assert.deepEqual([d.kpis.visitors, d.kpis.revenue, d.kpis.buyers, d.kpis.downloads], [3, 66, 2, 1]);
  assert.equal(d.kpis.conversion, 2 / 3);
  assert.equal(d.kpis.revenuePerVisitor, 22);
  assert.equal(d.kpis.bounceRate, 1 / 4);
  assert.equal(d.kpis.sessionSeconds, 60);
  assert.equal(d.looseSales.length, 1, "the $39 sale fits nobody");
  assert.deepEqual(rowsOf(d.sources.referrer), { Google: 1, Reddit: 2 }, "a visitor keeps the first place they came from");
  assert.equal(d.sources.referrer.find((r) => r.key === "Google").paid, 27);
  assert.deepEqual(rowsOf(d.location.region), { "US-CA": 2, "SE-AB": 1 });
  assert.deepEqual(rowsOf(d.pages.exit), { "github.com": 1 });
  assert.deepEqual(d.goals.map((g) => g.visitors), [1, 1, 1, 1, 2]);
  assert.deepEqual(d.funnel.map((f) => f.visitors), [3, 1, 1, 2]);
  assert.equal(d.series.length, 7);
  assert.deepEqual(d.series.slice(0, 3).map((b) => [b.visitors, b.revenue]), [[1, 27], [2, 0], [0, 39]]);
});

test("a filter counts only its people, and leaves out the sales nobody fits", () => {
  const raw = period([
    { who: "a", at: T, source: "google.com", did: ["paid"] }, { who: "b", at: T, source: "reddit.com" },
  ], [{ at: T + 60_000, amount: 27, refunded: false }, { at: T + 3 * DAY, amount: 39, refunded: false }]);
  const reddit = dashboard({ raw, filters: { source: { value: "Reddit" } } });
  assert.deepEqual([reddit.kpis.visitors, reddit.kpis.revenue, reddit.kpis.buyers], [1, 0, 0]);
  const paid = dashboard({ raw, filters: { goal: { value: "paid" }, country: { value: "SE" } } });
  assert.deepEqual([paid.kpis.visitors, paid.kpis.revenue], [1, 27]);
});

test("a refund brings no money and no buyer; sales unknown isn't zero", () => {
  const back = dashboard({ raw: period([{ who: "a", at: T }], [{ at: T + 3 * DAY, amount: 0, refunded: true }]) });
  assert.deepEqual([back.kpis.revenue, back.kpis.buyers], [0, 0]);
  const down = dashboard({ raw: period([{ who: "a", at: T }], null) });
  assert.deepEqual([down.kpis.revenue, down.kpis.revenuePerVisitor], [null, null]);
});

test("an empty period, one hour by hour, and a comparison", () => {
  const empty = dashboard({ raw: period([]) });
  assert.deepEqual([empty.kpis.visitors, empty.kpis.conversion, empty.kpis.bounceRate, empty.series.length], [0, 0, null, 7]);
  const day = dashboard({ raw: period([{ who: "a", at: T + 5 * HOUR }], [], T, T + DAY - 1), before: period([{ who: "x", at: T - HOUR }, { who: "y", at: T - HOUR }], [], T - DAY, T - 1) });
  assert.equal(day.range.gran, "hour");
  assert.deepEqual([day.series.length, day.series[5].visitors, day.previous.visitors, day.previousSeries[23].visitors], [24, 1, 2, 2]);
  assert.deepEqual([granOf(T, T + 30 * DAY), granOf(T, T + 300 * DAY), granOf(T, T + 30 * DAY, "week")], ["day", "week", "week"]);
});

test("a spike names the place it came from", () => {
  const list = Array.from({ length: 30 }, (_, i) => ({ who: `s${i}`, at: T + 2 * DAY, source: i < 25 ? "producthunt.com" : "" }));
  const d = dashboard({ raw: period([{ who: "a", at: T }, ...list]) });
  assert.deepEqual(d.series[2].spike, { source: "Product Hunt", visitors: 25 });
  assert.equal(d.series.filter((b) => b.spike).length, 1);
});

test("searching visitors", () => {
  const { people } = dashboard({ raw: period([{ who: "a", at: T, source: "reddit.com", pages: ["/guides/xcode"] }, { who: "b", at: T, source: "google.com" }]) });
  const find = (text) => findPeople(people, text, (p) => `teal otter ${p.country}`).map((p) => p.id);
  assert.deepEqual(find("REDDIT xcode"), ["a"]);
  assert.deepEqual(find("google"), ["b"]);
  assert.equal(find("  ").length, 2);
  assert.equal(find("nothing").length, 0);
});
