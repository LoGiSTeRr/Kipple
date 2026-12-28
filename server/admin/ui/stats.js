// Adds up the dashboard's numbers in the browser, from the plain rows of /admin/api/data (worker.js). No screen code in
// here, so node can test it (stats.test.mjs).
//
// A "visitor" is one person on one day: the number behind them changes every night (count.js). So over a month the same
// person can count more than once, and there's no "new or returning".

const MIN = 60_000, HOUR = 60 * MIN, DAY = 24 * HOUR;
const SALE_NEAR = 20 * MIN; // Whop's payment time and the thank-you page are at most this far apart

export const GOALS = [
  { key: "guide", label: "Read a guide" },
  { key: "demo", label: "Played the demo" },
  { key: "download", label: "Clicked Download" },
  { key: "buy", label: "Went to checkout" },
  { key: "paid", label: "Paid" },
];

// ---- Where people come from ----

const NAMES = [
  [/^kipple app$/, "Kipple app"], [/chatgpt|openai/, "ChatGPT"], [/perplexity/, "Perplexity"], [/gemini\.google|^gemini$|bard\.google/, "Gemini"], [/claude/, "Claude"],
  [/copilot/, "Copilot"], [/grok/, "Grok"], [/deepseek/, "DeepSeek"], [/mail\.google|^gmail/, "Gmail"], [/outlook|office\.com|live\.com/, "Outlook"], [/mail\.yahoo/, "Yahoo Mail"],
  [/(^|\.)google\.|^google$|googlequicksearchbox/, "Google"], [/(^|\.)bing\.|^bing$/, "Bing"], [/duckduckgo|^ddg$/, "DuckDuckGo"], [/yahoo/, "Yahoo"], [/(^|\.)brave\./, "Brave"],
  [/ecosia/, "Ecosia"], [/kagi/, "Kagi"], [/yandex/, "Yandex"], [/baidu/, "Baidu"], [/qwant/, "Qwant"], [/startpage/, "Startpage"],
  [/reddit/, "Reddit"], [/^x$|(^|\.)x\.com$|twitter|^t\.co$/, "X"], [/facebook|^fb$|^fb\./, "Facebook"], [/instagram|^ig$/, "Instagram"], [/linkedin|lnkd\.in/, "LinkedIn"],
  [/tiktok/, "TikTok"], [/youtube|youtu\.be/, "YouTube"], [/pinterest|pin\.it/, "Pinterest"], [/threads\./, "Threads"], [/bsky|bluesky/, "Bluesky"], [/producthunt/, "Product Hunt"],
  [/news\.ycombinator|^hn$|hackernews/, "Hacker News"], [/discord/, "Discord"], [/quora/, "Quora"], [/github/, "GitHub"], [/whop\.com/, "Whop"],
];
export function sourceName(source) {
  const s = String(source || "").toLowerCase().replace(/^www\./, "");
  return s ? NAMES.find(([re]) => re.test(s))?.[1] || s : "Direct";
}
const AI = new Set(["ChatGPT", "Perplexity", "Gemini", "Claude", "Copilot", "Grok", "DeepSeek"]);
const SEARCH = new Set(["Google", "Bing", "DuckDuckGo", "Yahoo", "Brave", "Ecosia", "Kagi", "Yandex", "Baidu", "Qwant", "Startpage"]);
const SOCIAL = new Set(["Reddit", "X", "Facebook", "Instagram", "LinkedIn", "TikTok", "YouTube", "Pinterest", "Threads", "Bluesky", "Product Hunt", "Hacker News", "Discord", "Quora"]);
const MAIL = new Set(["Gmail", "Outlook", "Yahoo Mail"]);
export function channelOf(source, medium = "") {
  const name = sourceName(source);
  if (/cpc|ppc|paid|^ads?$|display/.test(medium)) return "Paid";
  if (/e-?mail|newsletter/.test(medium) || MAIL.has(name)) return "Email";
  if (name === "Direct" || name === "Kipple app") return name;
  if (AI.has(name)) return "AI assistants";
  if (SEARCH.has(name)) return "Search";
  if (SOCIAL.has(name)) return "Social";
  return "Referral";
}

export const isGuide = (path) => path.startsWith("/guides/") && path.length > 8;

// ---- Rows to people ----

/// One object per visitor, newest first, with everything they did.
export function peopleOf(raw) {
  const visits = new Map(), people = new Map();
  for (const [id, visitor, start, last, seconds, entry, source, medium, campaign, term, country, region, city, browser, os, device] of raw.visits) {
    visits.set(id, { id, visitor, start, last, seconds, entry, source, medium, campaign, term, country, region, city, browser, os, device, events: [] });
  }
  for (const [visit, at, kind, detail] of raw.events) visits.get(visit)?.events.push({ at, kind, detail });
  for (const v of [...visits.values()].sort((a, b) => a.start - b.start)) {
    let p = people.get(v.visitor);
    if (!p) {
      p = {
        id: v.visitor, first: v.start, last: v.last, seconds: 0, visits: [], events: [], reached: {}, pages: new Set(), entries: new Set(), exits: new Set(), paid: 0,
        source: sourceName(v.source), channel: channelOf(v.source, v.medium), campaign: v.campaign, keyword: v.term, entry: v.entry,
        country: v.country, region: v.region && v.country ? `${v.country}-${v.region}` : "", city: v.city ? `${v.city}, ${v.country}` : "",
        browser: v.browser, os: v.os, device: v.device,
      };
      people.set(v.visitor, p);
    }
    p.visits.push(v);
    p.last = Math.max(p.last, v.last);
    p.seconds += v.seconds;
    p.entries.add(v.entry);
    for (const e of v.events) {
      p.events.push(e);
      if (e.kind === "view") p.pages.add(e.detail);
      if (e.kind === "exit") p.exits.add(e.detail);
      const goal = e.kind === "view" ? (isGuide(e.detail) ? "guide" : null) : e.kind;
      if (goal && goal !== "exit" && !(goal in p.reached)) p.reached[goal] = e.at;
    }
  }
  const list = [...people.values()].sort((a, b) => b.last - a.last);
  list.forEach((p) => p.events.sort((a, b) => a.at - b.at));
  return list;
}

/// Gives each sale to the visitor who saw the thank-you page at that moment. Returns the sales nobody fits (bought in
/// another browser, or with the counter blocked): they count in the totals only.
export function matchSales(people, sales) {
  const thanks = people.filter((p) => "paid" in p.reached).flatMap((p) => p.events.filter((e) => e.kind === "paid").map((e) => ({ p, at: e.at, used: false })));
  const left = [];
  for (const s of [...(sales || [])].sort((a, b) => a.at - b.at)) {
    const near = thanks.filter((t) => !t.used && Math.abs(t.at - s.at) <= SALE_NEAR).sort((a, b) => Math.abs(a.at - s.at) - Math.abs(b.at - s.at))[0];
    if (!near) { left.push(s); continue; }
    thanks.forEach((t) => { if (t.p === near.p && Math.abs(t.at - near.at) <= SALE_NEAR) t.used = true; });
    near.p.paid += s.amount;
  }
  return left;
}

// ---- Filters ----

const HAS = {
  channel: (p, v) => p.channel === v, source: (p, v) => p.source === v, campaign: (p, v) => p.campaign === v, keyword: (p, v) => p.keyword === v,
  page: (p, v) => p.pages.has(v), entry: (p, v) => p.entries.has(v), exit: (p, v) => p.exits.has(v),
  country: (p, v) => p.country === v, region: (p, v) => p.region === v, city: (p, v) => p.city === v,
  browser: (p, v) => p.browser === v, os: (p, v) => p.os === v, device: (p, v) => p.device === v,
  goal: (p, v) => v in p.reached,
};
const fits = (p, filters) => Object.entries(filters).every(([dim, f]) => !HAS[dim] || HAS[dim](p, f.value));

// ---- Numbers ----

function top(people, keysOf, label = (k) => k) {
  const rows = new Map();
  for (const p of people) {
    for (const key of new Set(keysOf(p))) {
      if (!key) continue;
      let r = rows.get(key);
      if (!r) rows.set(key, (r = { key, label: label(key), visitors: 0, downloads: 0, paid: 0 }));
      r.visitors++;
      r.paid += p.paid;
      if ("download" in p.reached) r.downloads++;
    }
  }
  return [...rows.values()].sort((a, b) => b.visitors - a.visitors || (a.label < b.label ? -1 : 1));
}

/// Unmatched sales belong to nobody, so they only count while nothing is filtered.
function kpisOf(people, loose, revenueKnown) {
  const visits = people.flatMap((p) => p.visits);
  const timed = visits.filter((v) => v.seconds > 0);
  const bounced = visits.filter((v) => v.events.length <= 1);
  const buyers = people.filter((p) => "paid" in p.reached).length + loose.filter((s) => !s.refunded).length;
  const revenue = people.reduce((n, p) => n + p.paid, 0) + loose.reduce((n, s) => n + s.amount, 0);
  return {
    visitors: people.length,
    buyers,
    revenue: revenueKnown ? revenue : null,
    conversion: people.length ? buyers / people.length : 0,
    revenuePerVisitor: revenueKnown ? (people.length ? revenue / people.length : 0) : null,
    downloads: people.filter((p) => "download" in p.reached).length,
    bounceRate: visits.length ? bounced.length / visits.length : null,
    sessionSeconds: timed.length ? timed.reduce((n, v) => n + v.seconds, 0) / timed.length : null,
  };
}

export function granOf(from, to, wanted = "auto") {
  if (wanted !== "auto") return wanted;
  const days = (to - from) / DAY;
  return days <= 2 ? "hour" : days <= 120 ? "day" : "week";
}
const floorTo = (at, gran) => {
  if (gran === "hour") return Math.floor(at / HOUR) * HOUR;
  const day = Math.floor(at / DAY) * DAY;
  return gran === "week" ? day - ((new Date(day).getUTCDay() + 6) % 7) * DAY : day;
};
function seriesOf(people, loose, from, to, gran) {
  const step = gran === "hour" ? HOUR : gran === "week" ? 7 * DAY : DAY;
  const list = [], at = new Map();
  for (let t = floorTo(from, gran); t <= to; t += step) { const b = { t, visitors: 0, revenue: 0, paid: 0, downloads: 0, buys: 0, demos: 0, guides: 0, sources: new Map() }; list.push(b); at.set(t, b); }
  for (const p of people) {
    const b = at.get(floorTo(p.first, gran));
    if (!b) continue;
    b.visitors++;
    b.revenue += p.paid;
    if ("paid" in p.reached) b.paid++;
    if ("download" in p.reached) b.downloads++;
    if ("buy" in p.reached) b.buys++;
    if ("demo" in p.reached) b.demos++;
    if ("guide" in p.reached) b.guides++;
    b.sources.set(p.source, (b.sources.get(p.source) || 0) + 1);
  }
  for (const s of loose) { const b = at.get(floorTo(s.at, gran)); if (b) { b.revenue += s.amount; if (!s.refunded) b.paid++; } }
  // A day far above the usual one, mostly thanks to one place: say which.
  const usual = list.map((b) => b.visitors).sort((a, b) => a - b)[Math.floor(list.length / 2)] || 0;
  for (const b of list) {
    const [source, visitors] = [...b.sources].filter(([s]) => s !== "Direct").sort((x, y) => y[1] - x[1])[0] || [];
    if (list.length > 2 && b.visitors >= 20 && b.visitors >= 2.5 * usual && visitors >= 0.4 * b.visitors) b.spike = { source, visitors };
    delete b.sources;
  }
  return list;
}

/// Everything the page shows, for one period (and the one before it, when comparing).
/// `raw`, `before`: { from, to, visits, events, sales } as /admin/api/data gives them.
export function dashboard({ raw, before = null, gran = "auto", filters = {}, cityName = (k) => k }) {
  const filtered = Object.keys(filters).length > 0;
  const step = granOf(raw.from, raw.to, gran);
  const part = (r) => {
    const all = peopleOf(r), left = matchSales(all, r.sales);
    return { people: filtered ? all.filter((p) => fits(p, filters)) : all, loose: filtered ? [] : left, known: Array.isArray(r.sales) };
  };
  const { people, loose, known } = part(raw);
  const old = before ? part(before) : null;
  const goals = GOALS.map((g) => {
    const n = g.key === "paid" ? kpisOf(people, loose, known).buyers : people.filter((p) => g.key in p.reached).length;
    return { ...g, visitors: n, rate: people.length ? n / people.length : 0 };
  });
  const goal = (key) => goals.find((g) => g.key === key).visitors;
  return {
    range: { from: raw.from, to: raw.to, gran: step },
    kpis: kpisOf(people, loose, known),
    series: seriesOf(people, loose, raw.from, raw.to, step),
    previous: old && kpisOf(old.people, old.loose, old.known),
    previousSeries: old && seriesOf(old.people, old.loose, before.from, before.to, step),
    previousRange: before && { from: before.from, to: before.to },
    sources: { channel: top(people, (p) => [p.channel]), referrer: top(people, (p) => [p.source]), campaign: top(people, (p) => [p.campaign]), keyword: top(people, (p) => [p.keyword]) },
    pages: { page: top(people, (p) => p.pages), entry: top(people, (p) => p.entries), exit: top(people, (p) => p.exits) },
    location: { country: top(people, (p) => [p.country]), region: top(people, (p) => [p.region]), city: top(people, (p) => [p.city], cityName) },
    tech: { browser: top(people, (p) => [p.browser]), os: top(people, (p) => [p.os]), device: top(people, (p) => [p.device]) },
    goals,
    funnel: [{ key: "visit", label: "Visited", visitors: people.length }, { key: "download", label: "Clicked Download", visitors: goal("download") },
      { key: "buy", label: "Went to checkout", visitors: goal("buy") }, { key: "paid", label: "Paid", visitors: goal("paid") }],
    people,
    looseSales: loose,
  };
}

/// Visitors that match what was typed (a country, a source, a page, a device).
export function findPeople(people, text, nameOf) {
  const words = text.toLowerCase().split(/\s+/).filter(Boolean);
  if (!words.length) return people;
  return people.filter((p) => {
    const all = [nameOf(p), p.source, p.channel, p.campaign, p.keyword, p.city, p.region, p.browser, p.os, p.device, ...p.pages].join(" ").toLowerCase();
    return words.every((w) => all.includes(w));
  });
}
