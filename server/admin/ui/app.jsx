// Kipple's analytics, laid out like airender's dashboard (one place for the same habits) in Kipple's own look: cream
// paper, ink, one green. The numbers come from ui/stats.js; charts are plain SVG with one axis and one colour.
// Built into public/admin/app.js and app.css by build.mjs.

import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from "react";
import { createRoot } from "react-dom/client";
import {
  MdChevronLeft, MdChevronRight, MdRefresh, MdClose, MdSearch, MdExpandMore, MdFilterList, MdOpenInFull, MdSmartphone, MdDesktopWindows, MdTablet, MdLink, MdPublic,
  MdMail, MdAutoAwesome, MdArrowBack, MdSwapVert, MdCalendarToday, MdPlace, MdSchedule, MdDownload, MdShoppingCart, MdPlayArrow, MdMenuBook, MdOpenInNew, MdFavorite,
} from "react-icons/md";
import { FaChrome, FaSafari, FaFirefoxBrowser, FaEdge, FaOpera, FaApple, FaWindows, FaAndroid, FaLinux, FaLinkedin, FaMicrosoft } from "react-icons/fa";
import { FaXTwitter } from "react-icons/fa6";
import { SiOpenai, SiPerplexity, SiGooglegemini, SiDuckduckgo, SiBrave, SiReddit, SiProducthunt, SiPinterest, SiInstagram, SiFacebook, SiYoutube, SiTiktok, SiClaude, SiGoogle, SiGithub, SiYcombinator } from "react-icons/si";
import { dashboard, findPeople, isGuide } from "./stats.js";

const INK = "#221f1b", MUTED = "#6b6458", LINE = "rgba(66,48,20,0.13)", ACCENT = "#0e7468", CARD = "#fcfaf6", PAPER = "#f3ede2", TINT = "#e5f0ec";
const WARM = "#a9692e";       // money: the marker for a day with a sale
const RED = "#a8402f";
const HEAD = { fontFamily: "'Shippori Mincho', Georgia, serif", fontSynthesis: "none" };
const BAR = "#d9e9e4";        // list bars: one light hue for magnitude
const CREAM = "#ebe3d4";
const PREV = "#968c7c";       // the previous period in Compare (neutral, dashed)
const DAY = 24 * 60 * 60 * 1000;

let regionNames = null;
function countryName(code) {
  if (!code) return "";
  try { regionNames ||= new Intl.DisplayNames(["en"], { type: "region" }); return regionNames.of(code) || code; } catch { return code; }
}
function timeAgo(at) {
  const m = Math.round((Date.now() - at) / 60000);
  if (m < 1) return "just now";
  if (m < 60) return `${m}m ago`;
  const h = Math.round(m / 60);
  if (h < 24) return `${h}h ago`;
  const d = Math.round(h / 24);
  return d === 1 ? "yesterday" : `${d}d ago`;
}
const fmtTime = (at) => new Date(at).toLocaleString(undefined, { month: "short", day: "numeric", hour: "numeric", minute: "2-digit" });
const money = (n) => (n == null ? "n/a" : `$${(Math.round(n * 100) / 100).toLocaleString(undefined, { maximumFractionDigits: 2 })}`);

// ── Formatting ──────────────────────────────────────────────────────────────
const int = (n) => (Number(n) || 0).toLocaleString();
const pct = (n, d = 2) => (n == null ? "n/a" : `${(n * 100).toFixed(d)}%`);
const dur = (s) => (s == null ? "n/a" : `${Math.floor(s / 60)}m ${Math.round(s % 60)}s`);
const span = (s) => (s < 60 ? "a few seconds" : s < 3600 ? `${Math.round(s / 60)} min` : s < 86400 ? `${Math.round(s / 3600)} h` : `${Math.round(s / 86400)} days`);
const ymd = (d) => d.toISOString().slice(0, 10);
const shortDate = (d) => new Date(d).toLocaleDateString(undefined, { month: "short", day: "numeric", timeZone: "UTC" });

// ── Motion and smoothing (the "number pop" / fade-up feel, in CSS and rAF) ──
// Monotone cubic curve through the points (no overshoot below zero), like DataFast's line.
function smoothPath(pts) {
  const n = pts.length;
  if (!n) return "";
  if (n < 3) return pts.map(([x, y], i) => `${i ? "L" : "M"}${x.toFixed(1)},${y.toFixed(1)}`).join("");
  const dx = [], m = [], t = new Array(n).fill(0);
  for (let i = 0; i < n - 1; i++) { dx[i] = pts[i + 1][0] - pts[i][0]; m[i] = dx[i] ? (pts[i + 1][1] - pts[i][1]) / dx[i] : 0; }
  t[0] = m[0]; t[n - 1] = m[n - 2];
  for (let i = 1; i < n - 1; i++) t[i] = m[i - 1] * m[i] <= 0 ? 0 : (m[i - 1] + m[i]) / 2;
  for (let i = 0; i < n - 1; i++) {
    if (!m[i]) { t[i] = 0; t[i + 1] = 0; continue; }
    const a = t[i] / m[i], b = t[i + 1] / m[i], h = a * a + b * b;
    if (h > 9) { const k = 3 / Math.sqrt(h); t[i] = k * a * m[i]; t[i + 1] = k * b * m[i]; }
  }
  let d = `M${pts[0][0].toFixed(1)},${pts[0][1].toFixed(1)}`;
  for (let i = 0; i < n - 1; i++) {
    const h = dx[i] / 3;
    d += `C${(pts[i][0] + h).toFixed(1)},${(pts[i][1] + t[i] * h).toFixed(1)} ${(pts[i + 1][0] - h).toFixed(1)},${(pts[i + 1][1] - t[i + 1] * h).toFixed(1)} ${pts[i + 1][0].toFixed(1)},${pts[i + 1][1].toFixed(1)}`;
  }
  return d;
}
const reducedMotion = () => { try { return window.matchMedia("(prefers-reduced-motion: reduce)").matches; } catch { return false; } };
// Count from the last shown value to the new one (ease-out); on first show it counts up from zero.
function useTween(target, ms = 550) {
  const [v, setV] = useState(0);
  const last = useRef(0);
  useEffect(() => {
    if (target == null) return undefined;
    const a = last.current, b = target;
    if (a === b) return undefined;
    if (reducedMotion()) { last.current = b; const r = requestAnimationFrame(() => setV(b)); return () => cancelAnimationFrame(r); }
    const start = performance.now();
    let raf;
    const step = (now) => {
      const p = Math.min(1, (now - start) / ms), e = 1 - Math.pow(1 - p, 3), cur = a + (b - a) * e;
      last.current = cur; setV(cur);
      if (p < 1) raf = requestAnimationFrame(step);
    };
    raf = requestAnimationFrame(step);
    return () => cancelAnimationFrame(raf);
  }, [target, ms]);
  return target == null ? null : v;
}
const MOTION_CSS = `
.an-root{font-variant-numeric:tabular-nums}
@keyframes an-grow{from{transform:scaleX(0)}to{transform:scaleX(1)}}
@keyframes an-up{from{opacity:0;transform:translateY(6px)}to{opacity:1;transform:none}}
@keyframes an-load{0%{transform:translateX(-100%)}100%{transform:translateX(350%)}}
@keyframes an-shimmer{0%{background-position:-600px 0}100%{background-position:600px 0}}
@keyframes an-pulse{0%{box-shadow:0 0 0 0 rgba(14,116,104,.45)}70%{box-shadow:0 0 0 7px rgba(14,116,104,0)}100%{box-shadow:0 0 0 0 rgba(14,116,104,0)}}
.an-bar{transform-origin:left;animation:an-grow .55s cubic-bezier(.2,.8,.2,1) both;transition:width .45s cubic-bezier(.2,.8,.2,1),background-color .15s}
.an-row{animation:an-up .35s ease both}
.an-path{transition:d .45s cubic-bezier(.2,.8,.2,1)}
.an-skel{background:linear-gradient(90deg,#ebe3d4 0,#f7f2e8 45%,#ebe3d4 90%);background-size:1200px 100%;animation:an-shimmer 1.3s linear infinite;border-radius:10px}
.an-live{animation:an-pulse 2s ease-out infinite}
@keyframes an-draw{from{stroke-dashoffset:1}to{stroke-dashoffset:0}}
@keyframes an-fade{from{opacity:0}to{opacity:1}}
@keyframes an-pop{from{opacity:0;transform:translateY(-6px) scale(.97)}to{opacity:1;transform:none}}
@keyframes an-zoom{from{opacity:0;transform:translateY(10px) scale(.97)}to{opacity:1;transform:none}}
@keyframes an-chip{from{opacity:0;transform:scale(.9)}to{opacity:1;transform:none}}
.an-draw{stroke-dasharray:1 1;animation:an-draw 1s cubic-bezier(.4,0,.2,1) both}
.an-fadein{animation:an-fade .7s ease .25s both}
.an-pop{transform-origin:top left;animation:an-pop .18s cubic-bezier(.2,.8,.2,1) both}
.an-zoom{animation:an-zoom .22s cubic-bezier(.2,.8,.2,1) both}
.an-backdrop{animation:an-fade .18s ease both}
.an-chip{animation:an-chip .2s cubic-bezier(.2,.8,.2,1) both}
@keyframes an-drawer{from{opacity:0;transform:translateX(24px)}to{opacity:1;transform:none}}
.an-drawer{animation:an-drawer .22s ease both}
.an-press{transition:transform .12s ease,background-color .15s ease,color .15s ease,border-color .15s ease,box-shadow .2s ease}
.an-press:active{transform:scale(.97)}
.an-pill{position:absolute;top:3px;bottom:3px;left:0;border-radius:9px;background:#fcfaf6;box-shadow:0 1px 2px rgba(0,0,0,.07),0 1px 1px rgba(0,0,0,.03)}
.an-pill.an-ready{transition:transform .28s cubic-bezier(.2,.8,.2,1),width .28s cubic-bezier(.2,.8,.2,1)}
.an-country{transition:fill .35s ease,opacity .15s ease}
.an-map:hover .an-country{opacity:.75}
.an-map .an-country:hover{opacity:1;stroke:#221f1b;stroke-width:.9}
.an-tile{transition:background-color .2s ease,box-shadow .25s ease}
@media (prefers-reduced-motion: reduce){.an-bar,.an-row,.an-skel,.an-live,.an-draw,.an-fadein,.an-pop,.an-zoom,.an-backdrop,.an-chip,.an-drawer{animation:none}.an-path,.an-bar,.an-pill.an-ready,.an-press,.an-country,.an-tile{transition:none}.an-draw{stroke-dasharray:none}}
`;
// The hover card and dot glide between points instead of jumping.
const GLIDE = "transform 160ms cubic-bezier(.2,.8,.2,1)";
// Answers by period, so going back to one is instant (asked again after 30 s).
const RESPONSES = new Map();

// ── Date ranges (UTC days, like the server) ─────────────────────────────────
const MAIN_PRESETS = [
  { key: "today", label: "Today", days: 1 },
  { key: "yesterday", label: "Yesterday", days: 1, back: 1 },
  { key: "24h", label: "Last 24 hours", hours: 24 },
  { key: "7d", label: "Last 7 days", days: 7 },
  { key: "30d", label: "Last 30 days", days: 30 },
];
const MORE_PRESETS = [
  { key: "90d", label: "Last 3 months", days: 90 },
  { key: "180d", label: "Last 6 months", days: 180 },
  { key: "365d", label: "Last 12 months", days: 365 },
  { key: "wtd", label: "Week to date", to: "week" },
  { key: "mtd", label: "Month to date", to: "month" },
  { key: "ytd", label: "Year to date", to: "year" },
  { key: "all", label: "All time", all: true },
];
const ALL_PRESETS = [...MAIN_PRESETS, ...MORE_PRESETS];
function todayUTC() { const d = new Date(); d.setUTCHours(0, 0, 0, 0); return d; }
function rangeOf(preset, shift, custom) {
  const today = todayUTC();
  if (preset === "custom" && custom?.from && custom?.to) {
    const f = new Date(`${custom.from}T00:00:00Z`), t = new Date(`${custom.to}T00:00:00Z`);
    const len = Math.max(DAY, t - f + DAY);
    const from = new Date(f.getTime() - shift * len), to = new Date(t.getTime() - shift * len);
    return { from: ymd(from), to: ymd(to), label: `${shortDate(from)} to ${shortDate(to)}`, canShift: true };
  }
  const p = ALL_PRESETS.find((x) => x.key === preset) || MAIN_PRESETS[4];
  if (p.hours) return { hours: p.hours, label: p.label, canShift: false };
  if (p.all) return { from: "2026-12-01", to: ymd(today), label: p.label, canShift: false };
  if (p.to) {
    let from = new Date(today), to = new Date(today);
    if (p.to === "week") { from.setUTCDate(from.getUTCDate() - ((from.getUTCDay() + 6) % 7) - 7 * shift); if (shift) { to = new Date(from); to.setUTCDate(to.getUTCDate() + 6); } }
    if (p.to === "month") { from = new Date(Date.UTC(today.getUTCFullYear(), today.getUTCMonth() - shift, 1)); if (shift) to = new Date(Date.UTC(today.getUTCFullYear(), today.getUTCMonth() - shift + 1, 0)); }
    if (p.to === "year") { from = new Date(Date.UTC(today.getUTCFullYear() - shift, 0, 1)); if (shift) to = new Date(Date.UTC(today.getUTCFullYear() - shift, 11, 31)); }
    return { from: ymd(from), to: ymd(to), label: shift ? `${shortDate(from)} to ${shortDate(to)}` : p.label, canShift: true };
  }
  const to = new Date(today.getTime() - ((p.back || 0) + shift * p.days) * DAY);
  const from = new Date(to.getTime() - (p.days - 1) * DAY);
  return { from: ymd(from), to: ymd(to), label: shift ? (p.days === 1 ? shortDate(from) : `${shortDate(from)} to ${shortDate(to)}`) : p.label, canShift: true };
}

/// The period in milliseconds, and the one just as long before it.
function spanOf(range) {
  const now = Date.now();
  const from = range.hours ? now - range.hours * 3_600_000 : Date.parse(`${range.from}T00:00:00Z`);
  const to = range.hours ? now : Math.min(now, Date.parse(`${range.to}T00:00:00Z`) + DAY - 1);
  const full = range.hours ? to - from : Date.parse(`${range.to}T00:00:00Z`) + DAY - from;
  // Today until 3 pm is compared with yesterday until 3 pm, not with all of it.
  return { from, to, before: { from: from - full, to: Math.min(from - 1, to - full) } };
}

// ── Visitor names and avatars (deterministic from the visitor ID) ───────────
const ADJ = ["tomato", "scarlet", "sapphire", "silver", "coral", "indigo", "fuchsia", "magenta", "purple", "amber", "teal", "olive", "crimson", "jade", "gold", "ivory", "lime", "navy", "plum", "rose", "ruby", "salmon", "sky", "slate"];
const ANIMAL = ["tiglon", "squid", "python", "wolverine", "meerkat", "starfish", "bat", "perch", "tapir", "sturgeon", "bandicoot", "piranha", "loon", "trout", "cardinal", "otter", "lynx", "heron", "gecko", "walrus", "koala", "panda", "falcon", "badger", "moose", "orca", "ibis", "yak", "zebra", "fox"];
const SKIN = ["#f2c9a0", "#e0ac7e", "#c68a5e", "#8d5a3b", "#f6d5b8"];
const HAIR = ["#2b2118", "#5a3a22", "#a0522d", "#d9a441", "#1a1a1a", "#7a7a7a"];
const SHIRT = ["#2f6db5", "#e8622a", "#057642", "#7c3aed", "#c43e3e", "#0f766e"];
function hash(s) { let h = 2166136261; for (const c of String(s)) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); } return h >>> 0; }
const nameOf = (id) => { const h = hash(id); return `${ADJ[h % ADJ.length]} ${ANIMAL[(h >>> 8) % ANIMAL.length]}`; };
function Avatar({ id, size = 40 }) {
  const h = hash(id);
  const skin = SKIN[h % SKIN.length], hair = HAIR[(h >>> 3) % HAIR.length], shirt = SHIRT[(h >>> 6) % SHIRT.length];
  const style = (h >>> 9) % 3, glasses = (h >>> 12) % 4 === 0;
  return (
    <svg width={size} height={size} viewBox="0 0 40 40" aria-hidden="true" style={{ flex: "none", borderRadius: "50%", background: PAPER }}>
      <path d="M8 40c0-7 5.5-11 12-11s12 4 12 11z" fill={shirt} />
      <circle cx="20" cy="18" r="9" fill={skin} />
      {style === 0 && <path d="M11 17c0-6 4-9.5 9-9.5s9 3.5 9 9.5c-2-3-5-4.5-9-4.5s-7 1.5-9 4.5z" fill={hair} />}
      {style === 1 && <path d="M10.5 19c-1-8 3.5-12 9.5-12s10.5 4 9.5 12c-1-4-4-6-9.5-6.5-5.5.5-8.5 2.5-9.5 6.5z" fill={hair} />}
      {style === 2 && <path d="M11 15c1-4.5 4.5-7 9-7s8 2.5 9 7c-3-1.5-6-2-9-2s-6 .5-9 2z" fill={hair} />}
      <circle cx="16.8" cy="19" r="1.1" fill="#1a1916" /><circle cx="23.2" cy="19" r="1.1" fill="#1a1916" />
      {glasses && <g fill="none" stroke="#1a1916" strokeWidth="0.9"><circle cx="16.8" cy="19" r="2.6" /><circle cx="23.2" cy="19" r="2.6" /><path d="M19.4 19h1.2" /></g>}
      <path d="M17.5 22.6c1.5 1.3 3.5 1.3 5 0" fill="none" stroke="#1a1916" strokeWidth="0.9" strokeLinecap="round" />
    </svg>
  );
}

// ── Icons for sources, browsers, OS, devices, flags ─────────────────────────
const SOURCE_ICON = [
  [/chatgpt|openai/i, SiOpenai], [/perplexity/i, SiPerplexity], [/gemini/i, SiGooglegemini], [/claude/i, SiClaude], [/copilot|bing/i, FaMicrosoft],
  [/google/i, SiGoogle], [/duckduckgo/i, SiDuckduckgo], [/brave/i, SiBrave], [/reddit/i, SiReddit], [/^x$|twitter|t\.co/i, FaXTwitter],
  [/product ?hunt/i, SiProducthunt], [/pinterest/i, SiPinterest], [/instagram/i, SiInstagram], [/facebook/i, SiFacebook], [/youtube/i, SiYoutube],
  [/tiktok/i, SiTiktok], [/linkedin/i, FaLinkedin], [/github/i, SiGithub], [/hacker news/i, SiYcombinator],
];
const CHANNEL_ICON = { Direct: MdLink, Search: MdSearch, "AI assistants": MdAutoAwesome, Social: MdPublic, "Kipple app": MdDesktopWindows, Email: MdMail, Referral: MdLink, Paid: MdPublic };
function SourceIcon({ name, channel }) {
  const hit = SOURCE_ICON.find(([re]) => re.test(name || ""));
  const Icon = hit ? hit[1] : CHANNEL_ICON[channel] || CHANNEL_ICON[name] || MdLink;
  return <Icon className="shrink-0" style={{ fontSize: 15, color: INK }} aria-hidden="true" />;
}
const BROWSER_ICON = { Chrome: FaChrome, Safari: FaSafari, Firefox: FaFirefoxBrowser, Edge: FaEdge, Opera: FaOpera, Samsung: MdSmartphone };
const OS_ICON = { iOS: FaApple, macOS: FaApple, Windows: FaWindows, Android: FaAndroid, Linux: FaLinux, ChromeOS: FaChrome };
const DEVICE_ICON = { mobile: MdSmartphone, desktop: MdDesktopWindows, tablet: MdTablet };
function Flag({ code }) {
  if (!code || !/^[A-Z]{2}$/.test(code)) return <MdPublic style={{ fontSize: 15, color: MUTED }} aria-hidden="true" />;
  return <img src={`https://flagcdn.com/w40/${code.toLowerCase()}.png`} alt="" width={20} height={14} className="shrink-0 rounded-[3px] object-cover" style={{ width: 20, height: 14 }} />;
}
const regionLabel = (key) => `${key.slice(3)}, ${countryName(key.slice(0, 2))}`;

// How each dimension's values look and read (rows, filter chips, filter menu).
const DIMS = {
  channel: { name: "Channel", group: "Source", render: (r) => <><SourceIcon name="" channel={r.key} /><span className="truncate">{r.label}</span></> },
  source: { name: "Referrer", group: "Source", render: (r) => <><SourceIcon name={r.key} /><span className="truncate">{r.label}</span></> },
  campaign: { name: "Campaign", group: "Source" },
  keyword: { name: "Keyword", group: "Source" },
  page: { name: "Page", group: "URL" },
  entry: { name: "Entry page", group: "URL" },
  exit: { name: "Exit link", group: "URL", render: (r) => <><MdOpenInNew className="shrink-0" size={14} style={{ color: MUTED }} /><span className="truncate">{r.label}</span></> },
  country: { name: "Country", group: "Location", render: (r) => <><Flag code={r.key} /><span className="truncate">{countryName(r.key)}</span></>, text: (r) => countryName(r.key) },
  region: { name: "Region", group: "Location", render: (r) => <><Flag code={r.key.slice(0, 2)} /><span className="truncate">{regionLabel(r.key)}</span></>, text: (r) => regionLabel(r.key) },
  city: { name: "City", group: "Location", render: (r) => <><Flag code={r.key.slice(-2)} /><span className="truncate">{r.key.slice(0, -4)}</span></>, text: (r) => r.key.slice(0, -4) },
  browser: { name: "Browser", group: "System", render: (r) => { const I = BROWSER_ICON[r.key]; return <>{I && <I className="shrink-0" size={15} />}<span className="truncate">{r.label}</span></>; } },
  os: { name: "OS", group: "System", render: (r) => { const I = OS_ICON[r.key]; return <>{I && <I className="shrink-0" size={15} />}<span className="truncate">{r.label}</span></>; } },
  device: { name: "Device", group: "System", render: (r) => { const I = DEVICE_ICON[r.key] || MdDesktopWindows; return <><I className="shrink-0" size={16} /><span className="truncate capitalize">{r.label}</span></>; } },
  goal: { name: "Goal", group: "Goal" },
};
const textOf = (dim, r) => (DIMS[dim]?.text ? DIMS[dim].text(r) : r.label);
function valuesOf(dim, data) {
  if (!data) return [];
  return { channel: data.sources.channel, source: data.sources.referrer, campaign: data.sources.campaign, keyword: data.sources.keyword, ...data.pages, ...data.location, ...data.tech, goal: data.goals }[dim] || [];
}

// ── Small building blocks ───────────────────────────────────────────────────
function Card({ children, className = "", style }) {
  return <div className={`flex flex-col rounded-2xl border bg-[#fcfaf6] ${className}`} style={{ borderColor: LINE, ...style }}>{children}</div>;
}
// Segmented control with a white pill that slides to the picked option.
function Segmented({ items, value, onChange, small }) {
  const wrap = useRef(null);
  const pill = useRef(null);
  const sig = items.map((it) => `${it.key}:${it.label}:${it.count ?? ""}`).join("|");
  useLayoutEffect(() => {
    const place = () => {
      const el = wrap.current?.querySelector(`[data-seg="${CSS.escape(String(value))}"]`);
      const p = pill.current;
      if (!el || !p) return;
      p.style.width = `${el.offsetWidth}px`;
      p.style.transform = `translateX(${el.offsetLeft}px)`;
      p.style.opacity = "1";
      if (!p.classList.contains("an-ready")) requestAnimationFrame(() => p.classList.add("an-ready"));
    };
    place();
    const ro = new ResizeObserver(place);
    if (wrap.current) ro.observe(wrap.current);
    return () => ro.disconnect();
  }, [value, sig, small]);
  return (
    <div ref={wrap} className="relative inline-flex max-w-full items-center gap-[2px] overflow-x-auto rounded-xl p-[3px] [&::-webkit-scrollbar]:hidden" style={{ background: CREAM, scrollbarWidth: "none" }}>
      <span ref={pill} className="an-pill" style={{ opacity: 0 }} aria-hidden="true" />
      {items.map((it) => (
        <button key={it.key} type="button" data-seg={it.key} onClick={() => onChange(it.key)} aria-pressed={value === it.key}
          className={`an-press relative shrink-0 whitespace-nowrap rounded-[9px] font-bold ${small ? "px-2.5 py-1 text-[12px]" : "px-3 py-1.5 text-[12.5px]"}`}
          style={{ color: value === it.key ? INK : MUTED }}>
          {it.label}{it.count != null && <span className="ml-1 font-semibold" style={{ color: MUTED }}>{int(it.count)}</span>}
        </button>
      ))}
    </div>
  );
}
function Tip({ children }) {
  return <span className="text-[11.5px]" style={{ color: MUTED }}>{children}</span>;
}
// Closes a popover on outside click or Escape.
function usePopover(open, setOpen) {
  const ref = useRef(null);
  useEffect(() => {
    if (!open) return;
    const down = (e) => { if (ref.current && !ref.current.contains(e.target)) setOpen(false); };
    const key = (e) => { if (e.key === "Escape") setOpen(false); };
    document.addEventListener("mousedown", down); document.addEventListener("keydown", key);
    return () => { document.removeEventListener("mousedown", down); document.removeEventListener("keydown", key); };
  }, [open, setOpen]);
  return ref;
}

// ── Date menu ───────────────────────────────────────────────────────────────
function DateMenu({ preset, setPreset, shift, setShift, range, custom, setCustom }) {
  const [open, setOpen] = useState(false);
  const [more, setMore] = useState(MORE_PRESETS.some((p) => p.key === preset));
  const [draft, setDraft] = useState(() => custom || { from: ymd(new Date(todayUTC().getTime() - 13 * DAY)), to: ymd(todayUTC()) });
  const ref = usePopover(open, setOpen);
  const pick = (key) => { setPreset(key); setShift(0); setOpen(false); };
  const item = (p) => (
    <button key={p.key} type="button" onClick={() => pick(p.key)} className="flex items-center justify-between rounded-lg px-3 py-2 text-left text-[13.5px] font-semibold hover:bg-[#f3ede2]" style={{ color: preset === p.key ? ACCENT : INK }}>{p.label}</button>
  );
  return (
    <div ref={ref} className="relative flex items-center rounded-xl border bg-[#fcfaf6]" style={{ borderColor: LINE }}>
      <button type="button" aria-label="Previous period" disabled={!range.canShift} onClick={() => setShift(shift + 1)} className="an-press flex h-10 w-9 items-center justify-center rounded-l-xl hover:bg-[#f3ede2] disabled:opacity-30"><MdChevronLeft size={20} /></button>
      <button type="button" onClick={() => setOpen(!open)} aria-expanded={open} className="an-press flex h-10 items-center gap-1 whitespace-nowrap px-2 text-[14px] font-bold" style={{ color: INK }}>
        {range.label} <MdExpandMore size={18} style={{ color: MUTED, transform: open ? "rotate(180deg)" : "none", transition: "transform .2s ease" }} />
      </button>
      <button type="button" aria-label="Next period" disabled={!range.canShift || shift === 0} onClick={() => setShift(Math.max(0, shift - 1))} className="an-press flex h-10 w-9 items-center justify-center rounded-r-xl hover:bg-[#f3ede2] disabled:opacity-30"><MdChevronRight size={20} /></button>
      {open && (
        <div className="an-pop absolute left-0 top-11 z-30 flex w-60 flex-col rounded-xl border bg-[#fcfaf6] p-1 shadow-lg" style={{ borderColor: LINE }}>
          <span className="px-3 pb-1 pt-2 text-[11px] font-semibold" style={{ color: MUTED }}>Times are UTC</span>
          {MAIN_PRESETS.map(item)}
          <button type="button" onClick={() => setMore(!more)} className="flex items-center justify-between rounded-lg px-3 py-2 text-[12px] font-bold uppercase tracking-wider hover:bg-[#f3ede2]" style={{ color: MUTED }}>
            More periods <MdExpandMore size={16} style={{ transform: more ? "rotate(180deg)" : "none", transition: "transform .2s ease" }} />
          </button>
          {more && MORE_PRESETS.map(item)}
          <div className="mt-1 flex flex-col gap-2 border-t px-3 pb-2 pt-2" style={{ borderColor: LINE }}>
            <span className="flex items-center gap-1.5 text-[13px] font-bold" style={{ color: INK }}><MdCalendarToday size={14} />Custom</span>
            <div className="flex items-center gap-1.5">
              <label className="sr-only" htmlFor="an-from">From</label>
              <input id="an-from" type="date" value={draft.from} max={draft.to} onChange={(e) => setDraft({ ...draft, from: e.target.value })} className="min-w-0 flex-1 rounded-lg border px-1.5 py-1 text-[12px]" style={{ borderColor: LINE }} />
              <label className="sr-only" htmlFor="an-to">To</label>
              <input id="an-to" type="date" value={draft.to} min={draft.from} onChange={(e) => setDraft({ ...draft, to: e.target.value })} className="min-w-0 flex-1 rounded-lg border px-1.5 py-1 text-[12px]" style={{ borderColor: LINE }} />
            </div>
            <button type="button" disabled={!draft.from || !draft.to} onClick={() => { setCustom(draft); pick("custom"); }} className="an-press h-9 rounded-lg text-[13px] font-bold text-white hover:brightness-95 disabled:opacity-40" style={{ background: ACCENT }}>Apply</button>
          </div>
        </div>
      )}
    </div>
  );
}

// ── Filter menu: every dimension, like DataFast ─────────────────────────────
function FilterMenu({ data, addFilter }) {
  const [open, setOpen] = useState(false);
  const [dim, setDim] = useState("");
  const [find, setFind] = useState("");
  const ref = usePopover(open, (v) => { setOpen(v); if (!v) { setDim(""); setFind(""); } });
  const groups = ["Source", "URL", "Location", "System", "Goal"];
  const values = valuesOf(dim, data).filter((r) => !find || textOf(dim, r).toLowerCase().includes(find.toLowerCase())).slice(0, 60);
  return (
    <div ref={ref} className="relative">
      <button type="button" aria-label="Add a filter" aria-expanded={open} onClick={() => setOpen(!open)} className="an-press flex h-10 items-center gap-1.5 rounded-xl border bg-[#fcfaf6] px-3 text-[13.5px] font-bold hover:bg-[#f3ede2]" style={{ borderColor: LINE, color: INK }}>
        <MdFilterList size={18} />Filter
      </button>
      {open && (
        <div className="an-pop absolute left-0 top-11 z-30 flex w-80 flex-col rounded-xl border bg-[#fcfaf6] p-2 shadow-lg max-md:fixed max-md:inset-x-4 max-md:top-28 max-md:w-auto" style={{ borderColor: LINE }}>
          {!dim && (
            <div className="an-backdrop flex flex-wrap gap-y-2">
              {groups.map((g) => (
                <div key={g} className="flex w-1/2 flex-col">
                  <span className="px-2 pb-1 text-[10.5px] font-bold uppercase tracking-widest" style={{ color: MUTED }}>{g}</span>
                  {Object.entries(DIMS).filter(([, d]) => d.group === g).map(([k, d]) => (
                    <button key={k} type="button" onClick={() => setDim(k)} className="rounded-lg px-2 py-1.5 text-left text-[13.5px] font-semibold hover:bg-[#f3ede2]" style={{ color: INK }}>{d.name}</button>
                  ))}
                </div>
              ))}
            </div>
          )}
          {dim && (
            <div className="an-backdrop flex flex-col gap-2">
              <div className="flex items-center gap-1">
                <button type="button" aria-label="Back to dimensions" onClick={() => { setDim(""); setFind(""); }} className="flex h-8 w-8 items-center justify-center rounded-lg hover:bg-[#f3ede2]"><MdArrowBack size={17} /></button>
                <span className="text-[13.5px] font-bold" style={{ color: INK }}>{DIMS[dim].name}</span>
              </div>
              <label className="flex h-9 items-center gap-1.5 rounded-lg border px-2" style={{ borderColor: LINE }}>
                <MdSearch size={16} style={{ color: MUTED }} /><span className="sr-only">Search values</span>
                <input autoFocus value={find} onChange={(e) => setFind(e.target.value)} placeholder="Search" className="w-full border-none bg-transparent text-[13px] outline-none" />
              </label>
              <div className="flex max-h-72 flex-col overflow-y-auto">
                {!values.length && <span className="px-2 py-3 text-[12.5px]" style={{ color: MUTED }}>No values in this period</span>}
                {values.map((r) => (
                  <button key={r.key} type="button" onClick={() => { addFilter(dim, r.key, textOf(dim, r)); setOpen(false); setDim(""); setFind(""); }}
                    className="flex items-center justify-between gap-2 rounded-lg px-2 py-1.5 text-left text-[13px] font-semibold hover:bg-[#f3ede2]" style={{ color: INK }}>
                    <span className="flex min-w-0 items-center gap-2">{DIMS[dim].render ? DIMS[dim].render(r) : <span className="truncate">{r.label}</span>}</span>
                    <span className="text-[12px]" style={{ color: MUTED }}>{int(r.visitors)}</span>
                  </button>
                ))}
              </div>
            </div>
          )}
        </div>
      )}
    </div>
  );
}

// ── KPI tiles ───────────────────────────────────────────────────────────────
function TweenValue({ n, fmt }) {
  const v = useTween(n);
  return <>{v == null ? fmt(null) : fmt(v)}</>;
}
const intRound = (v) => int(Math.round(v));
function Kpis({ k, prev, measure, setMeasure, compare, online }) {
  const tiles = [
    { key: "visitors", label: "Visitors", fmt: intRound, n: k.visitors, p: prev?.visitors, pv: int(prev?.visitors), chart: true },
    { key: "revenue", label: "Revenue", fmt: money, n: k.revenue, p: prev?.revenue, pv: money(prev?.revenue), chart: true },
    { key: "conversion", label: "Conversion rate", fmt: (v) => pct(v), n: k.conversion, p: prev?.conversion, pv: pct(prev?.conversion), chart: true },
    { key: "rpv", label: "Revenue/visitor", fmt: money, n: k.revenuePerVisitor, p: prev?.revenuePerVisitor, pv: money(prev?.revenuePerVisitor), chart: true },
    { key: "downloads", label: "Downloads", fmt: intRound, n: k.downloads, p: prev?.downloads, pv: int(prev?.downloads), chart: true },
    { key: "bounce", label: "Bounce rate", fmt: (v) => pct(v, 0), n: k.bounceRate, p: prev?.bounceRate, pv: pct(prev?.bounceRate, 0), invert: true },
    { key: "session", label: "Session time", fmt: dur, n: k.sessionSeconds, p: prev?.sessionSeconds, pv: dur(prev?.sessionSeconds) },
    { key: "online", label: "Online", fmt: intRound, n: online, live: true },
  ];
  return (
    <div className="flex flex-wrap items-stretch gap-1 px-2 pt-2">
      {tiles.map((t) => {
        const d = compare && t.p != null && t.n != null && t.p !== 0 ? (t.n - t.p) / t.p : null;
        const good = d != null && (t.invert ? d < 0 : d > 0);
        const active = measure === t.key;
        const Tag = t.chart ? "button" : "div";
        return (
          <Tag key={t.key} {...(t.chart ? { type: "button", onClick: () => setMeasure(t.key), "aria-pressed": active } : {})}
            className={`an-tile flex min-w-[118px] flex-1 flex-col items-start gap-1 rounded-xl px-3 py-2.5 text-left ${t.chart ? "an-press" : ""} ${active ? "bg-[#e5f0ec]" : t.chart ? "hover:bg-[#f6f1e7]" : ""}`}
            style={{ boxShadow: active ? `inset 0 -2px 0 ${ACCENT}` : "inset 0 0 0 transparent", cursor: t.chart ? "pointer" : "default" }}>
            <span className="flex items-center gap-1.5 text-[12.5px] font-semibold" style={{ color: MUTED }}>
              {t.label}{t.live && <span className="an-live inline-block h-2 w-2 rounded-full" style={{ background: ACCENT }} />}
            </span>
            <span className="text-[24px] font-semibold leading-none" style={{ ...HEAD, color: INK }}><TweenValue n={t.n} fmt={t.fmt} /></span>
            {compare && !t.live && (
              <span className="flex items-center gap-1.5 text-[12px] font-semibold" style={{ color: PREV }}>
                {t.pv}
                {d != null && <span className="font-bold" style={{ color: good ? ACCENT : RED }}>{d > 0 ? "+" : ""}{(d * 100).toFixed(0)}%</span>}
              </span>
            )}
          </Tag>
        );
      })}
    </div>
  );
}

// ── Main chart: one measure, one axis, hover crosshair + tooltip ────────────
const MEASURE = {
  visitors: { label: "Visitors", of: (b) => b.visitors, fmt: int },
  revenue: { label: "Revenue", of: (b) => b.revenue, fmt: money },
  conversion: { label: "Conversion rate", of: (b) => (b.visitors ? b.paid / b.visitors : 0), fmt: (v) => pct(v) },
  rpv: { label: "Revenue/visitor", of: (b) => (b.visitors ? b.revenue / b.visitors : 0), fmt: money },
  downloads: { label: "Downloads", of: (b) => b.downloads, fmt: int },
};
function niceMax(v) {
  if (v <= 0) return 1;
  const p = Math.pow(10, Math.floor(Math.log10(v)));
  for (const m of [1, 2, 2.5, 5, 10]) if (m * p >= v) return m * p;
  return 10 * p;
}
function bucketLabel(t, gran, long) {
  const d = new Date(t);
  if (gran === "hour") return d.toLocaleString(undefined, long ? { weekday: "short", month: "short", day: "numeric", hour: "numeric", timeZone: "UTC" } : { hour: "numeric", timeZone: "UTC" });
  if (gran === "week") return `${long ? "Week of " : ""}${d.toLocaleDateString(undefined, { month: "short", day: "numeric", timeZone: "UTC" })}`;
  return d.toLocaleDateString(undefined, long ? { weekday: "long", month: "long", day: "numeric", timeZone: "UTC" } : { month: "short", day: "2-digit", timeZone: "UTC" });
}
function useWidth(min = 320) {
  const ref = useRef(null);
  const [w, setW] = useState(900);
  useEffect(() => {
    if (!ref.current) return;
    const ro = new ResizeObserver(([e]) => setW(Math.max(min, Math.round(e.contentRect.width))));
    ro.observe(ref.current);
    return () => ro.disconnect();
  }, [min]);
  return [ref, w];
}
function MainChart({ series, prevSeries, measure, gran }) {
  const [ref, w] = useWidth();
  // The last hovered point stays put while the card fades out, so it never jumps on leave.
  const [tip, setTip] = useState(null);
  const [mx, setMx] = useState(0); // cursor x inside the chart
  const [on, setOn] = useState(false);
  const m = MEASURE[measure] || MEASURE.visitors;
  const H = 280, L = 52, R = 16, T = 28, B = 30;
  const vals = series.map(m.of);
  const pvals = prevSeries ? prevSeries.slice(0, series.length).map(m.of) : null;
  const max = niceMax(Math.max(...vals, ...(pvals || []), 0));
  const x = (i) => L + (series.length <= 1 ? (w - L - R) / 2 : (i * (w - L - R)) / (series.length - 1));
  const y = (v) => T + (H - T - B) * (1 - v / max);
  const pathOf = (vs) => smoothPath(vs.map((v, i) => [x(i), y(v)]));
  const line = pathOf(vals);
  const area = `${line}L${x(vals.length - 1).toFixed(1)},${y(0)}L${x(0).toFixed(1)},${y(0)}Z`;
  const ticks = [0, 0.25, 0.5, 0.75, 1].map((f) => max * f);
  const every = Math.max(1, Math.ceil(series.length / Math.max(2, Math.floor((w - L - R) / 90))));
  const onMove = (e) => {
    const r = e.currentTarget.getBoundingClientRect();
    const i = Math.round(((e.clientX - r.left - L) / (w - L - R)) * (series.length - 1));
    setTip(Math.max(0, Math.min(series.length - 1, i)));
    setMx(e.clientX - r.left);
    setOn(true);
  };
  // On phones the card stays after the finger lifts; a tap outside the chart hides it.
  useEffect(() => {
    if (!on) return undefined;
    const away = (e) => { if (ref.current && !ref.current.contains(e.target)) setOn(false); };
    document.addEventListener("pointerdown", away);
    return () => document.removeEventListener("pointerdown", away);
  }, [on, ref]);
  const ti = tip == null || !series.length ? null : Math.min(tip, series.length - 1);
  const hb = ti != null ? series[ti] : null;
  const pb = ti != null && prevSeries ? prevSeries[ti] : null;
  // The card sits to the left of the cursor so it never covers the point being read;
  // only near the left edge, where there is no room, it moves to the right.
  const TW = w < 480 ? 224 : 256, GAP = 22;
  const px = mx + 8; // the cursor itself (not the snapped point); + 8: the chart's own left padding
  const cardX = px - GAP - TW >= 4 ? px - GAP - TW : Math.min(px + GAP, w - TW - 4);
  return (
    <div ref={ref} className="relative w-full select-none px-2 pb-2">
      <svg width={w} height={H} role="img" aria-label={`${m.label} over time`} onPointerMove={onMove} onPointerDown={onMove}
        onPointerLeave={(e) => { if (e.pointerType === "mouse") setOn(false); }} style={{ display: "block", maxWidth: "100%", cursor: "crosshair", touchAction: "pan-y" }}>
        <defs>
          <linearGradient id="an-area" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stopColor={ACCENT} stopOpacity="0.16" /><stop offset="1" stopColor={ACCENT} stopOpacity="0" /></linearGradient>
        </defs>
        {ticks.map((t) => (
          <g key={t}>
            <line x1={L} x2={w - R} y1={y(t)} y2={y(t)} stroke={LINE} strokeDasharray={t ? "3 4" : "0"} />
            <text x={L - 8} y={y(t) + 4} textAnchor="end" fontSize="11" fill={MUTED}>{m.fmt(t).replace(/\.00(?=%|$)/, "")}</text>
          </g>
        ))}
        {series.map((b, i) => (i % every === 0 ? <text key={b.t} x={x(i)} y={H - 8} textAnchor={i === 0 && series.length > 1 ? "start" : i === series.length - 1 && i > 0 ? "end" : "middle"} fontSize="11" fill={MUTED}>{bucketLabel(b.t, gran)}</text> : null))}
        {pvals && <path className="an-path" d={pathOf(pvals)} fill="none" stroke={PREV} strokeWidth="2" strokeDasharray="5 5" strokeLinejoin="round" />}
        <path className="an-path an-fadein" d={area} fill="url(#an-area)" />
        <path className="an-path an-draw" pathLength="1" d={line} fill="none" stroke={ACCENT} strokeWidth="2.25" strokeLinejoin="round" strokeLinecap="round" />
        {measure !== "revenue" && series.map((b, i) => (b.revenue > 0 ? <rect key={`r${b.t}`} x={x(i) - 4} y={y(0) - 4} width="8" height="8" rx="2" fill={WARM} stroke={CARD} strokeWidth="2" /> : null))}
        {series.map((b, i) => (b.spike ? (
          <g key={`s${b.t}`}>
            <circle cx={x(i)} cy={y(vals[i])} r="4.5" fill={CARD} stroke={ACCENT} strokeWidth="2" />
            <text x={Math.min(w - R - 30, Math.max(L + 30, x(i)))} y={Math.max(12, y(vals[i]) - 10)} textAnchor="middle" fontSize="11" fontWeight="700" fill={INK}>{b.spike.source}</text>
          </g>
        ) : null))}
        {hb && (
          <g pointerEvents="none" style={{ opacity: on ? 1 : 0, transition: "opacity 150ms ease" }}>
            <line x1="0" x2="0" y1={T} y2={y(0)} stroke={INK} strokeOpacity="0.22" strokeDasharray="3 3" style={{ transform: `translateX(${x(ti)}px)`, transition: GLIDE }} />
            {pvals && <circle cx="0" cy="0" r="4" fill={CARD} stroke={PREV} strokeWidth="2" style={{ transform: `translate(${x(ti)}px, ${y(pvals[ti] || 0)}px)`, transition: GLIDE }} />}
            <circle cx="0" cy="0" r="9" fill={ACCENT} fillOpacity="0.15" style={{ transform: `translate(${x(ti)}px, ${y(vals[ti])}px)`, transition: GLIDE }} />
            <circle cx="0" cy="0" r="5" fill={ACCENT} stroke={CARD} strokeWidth="2" style={{ transform: `translate(${x(ti)}px, ${y(vals[ti])}px)`, transition: GLIDE }} />
          </g>
        )}
        <rect x={L} y={T} width={Math.max(0, w - L - R)} height={H - T - B} fill="transparent" />
      </svg>
      {hb && (
        <div className="pointer-events-none absolute left-0 top-6 z-20 flex flex-col gap-2 rounded-xl border bg-[#fcfaf6] p-3"
          style={{ width: TW, borderColor: LINE, boxShadow: "0 12px 32px -8px rgba(34,31,27,0.18), 0 2px 6px rgba(34,31,27,0.06)", transform: `translateX(${cardX}px) translateY(${on ? 0 : 4}px)`, opacity: on ? 1 : 0, transition: `${GLIDE}, opacity 150ms ease` }}>
          <span className="text-[14px] font-semibold" style={{ ...HEAD, color: INK }}>{bucketLabel(hb.t, gran, true)}</span>
          <div className="flex flex-col gap-1">
            <div className="flex justify-between text-[12.5px] font-bold" style={{ color: INK }}><span>Visitors</span><span>{int(hb.visitors)}</span></div>
          </div>
          {pb && (
            <div className="flex justify-between text-[12px]" style={{ color: PREV }}>
              <span>{m.label}, {bucketLabel(pb.t, gran)}</span><span className="font-bold">{m.fmt(m.of(pb))}</span>
            </div>
          )}
          <div className="flex flex-col gap-1 border-t pt-2 text-[12px]" style={{ borderColor: LINE, color: INK }}>
            {[["Revenue", money(hb.revenue)], ["Conversion rate", pct(hb.visitors ? hb.paid / hb.visitors : 0)], ["Read a guide", int(hb.guides)], ["Played the demo", int(hb.demos)], ["Clicked Download", int(hb.downloads)], ["Went to checkout", int(hb.buys)]].map(([a, b]) => (
              <div key={a} className="flex justify-between"><span style={{ color: MUTED }}>{a}</span><span className="font-bold">{b}</span></div>
            ))}
          </div>
          {hb.spike && <div className="border-t pt-2 text-[12px] font-bold" style={{ borderColor: LINE, color: INK }}>Traffic spike from {hb.spike.source} ({int(hb.spike.visitors)})</div>}
        </div>
      )}
    </div>
  );
}

// ── World map (Location > Map): one hue, lighter = fewer visitors ───────────
// Country shapes: world-atlas 110m TopoJSON from jsDelivr, loaded once per session.
const WORLD_URL = "https://cdn.jsdelivr.net/npm/world-atlas@2.0.2/countries-110m.json";
const ATLAS_NAMES = {
  "United States of America": "US", "Dem. Rep. Congo": "CD", Congo: "CG", "Bosnia and Herz.": "BA", "Dominican Rep.": "DO", "Central African Rep.": "CF",
  "S. Sudan": "SS", "Eq. Guinea": "GQ", "Solomon Is.": "SB", "Falkland Is.": "FK", "W. Sahara": "EH", eSwatini: "SZ", Macedonia: "MK", "North Macedonia": "MK",
  "Côte d'Ivoire": "CI", Myanmar: "MM", "South Korea": "KR", "North Korea": "KP", Laos: "LA", Turkey: "TR", Palestine: "PS", Taiwan: "TW", Czechia: "CZ",
  Russia: "RU", Vietnam: "VN", Iran: "IR", Syria: "SY", Bolivia: "BO", Venezuela: "VE", Tanzania: "TZ", Moldova: "MD", Brunei: "BN", Kosovo: "XK",
  "Timor-Leste": "TL", "Fr. S. Antarctic Lands": "TF", "Puerto Rico": "PR", Greenland: "GL",
};
let worldPromise = null;
function loadWorld() {
  worldPromise ||= fetch(WORLD_URL).then((r) => r.json()).then((topo) => {
    const [sx, sy] = topo.transform.scale, [tx, ty] = topo.transform.translate;
    const arcs = topo.arcs.map((arc) => { let ax = 0, ay = 0; return arc.map(([dx, dy]) => { ax += dx; ay += dy; return [ax * sx + tx, ay * sy + ty]; }); });
    const ring = (ids) => { const pts = []; ids.forEach((i) => { const a = i < 0 ? arcs[~i].slice().reverse() : arcs[i]; a.forEach((p, j) => { if (j === 0 && pts.length) return; pts.push(p); }); }); return pts; };
    const byName = {};
    try { const dn = new Intl.DisplayNames(["en"], { type: "region" }); for (let a = 65; a <= 90; a++) for (let b = 65; b <= 90; b++) { const c = String.fromCharCode(a, b); const n = dn.of(c); if (n && n !== c && new Intl.Locale(`und-${c}`).region === c) byName[n.toLowerCase()] = c; /* not old codes: UK is GB */ } } catch { /* names map stays empty */ }
    return topo.objects.countries.geometries.filter((g) => g.properties?.name !== "Antarctica").map((g) => {
      const name = g.properties?.name || "";
      const polys = g.type === "Polygon" ? [g.arcs] : g.type === "MultiPolygon" ? g.arcs : [];
      return { name, code: ATLAS_NAMES[name] || byName[name.toLowerCase()] || "", rings: polys.flatMap((p) => p.map(ring)) };
    });
  }).catch(() => { worldPromise = null; return null; });
  return worldPromise;
}
function WorldMap({ rows, onPick }) {
  const [ref, w] = useWidth(280);
  const [world, setWorld] = useState(null);
  const [failed, setFailed] = useState(false);
  const [hover, setHover] = useState(null);
  const [pos, setPos] = useState(null);
  useEffect(() => { let live = true; loadWorld().then((d) => { if (!live) return; if (d) setWorld(d); else setFailed(true); }); return () => { live = false; }; }, []);
  const H = Math.round(w * 0.5);
  const byCode = useMemo(() => Object.fromEntries(rows.map((r) => [r.key, r.visitors])), [rows]);
  const max = Math.max(1, ...rows.map((r) => r.visitors));
  const px = (lon) => ((lon + 180) / 360) * w;
  const py = (lat) => ((84 - lat) / (84 + 58)) * H;
  const fill = (n) => (n ? `color-mix(in srgb, ${ACCENT} ${Math.round(18 + 82 * Math.sqrt(n / max))}%, ${CREAM})` : CREAM);
  if (failed) return <div className="flex flex-1 items-center justify-center text-[13px]" style={{ color: MUTED }}>The map could not load. Country, Region and City still work.</div>;
  return (
    <div ref={ref} className="relative flex w-full flex-col">
      {!world && <div className="flex items-center justify-center" style={{ height: H, color: MUTED }}><span className="text-[13px]">Loading map…</span></div>}
      {world && (
        <svg width={w} height={H} role="img" aria-label="Visitors by country, world map" className="an-map an-backdrop" style={{ display: "block", maxWidth: "100%" }}
          onMouseMove={(e) => { const r = e.currentTarget.getBoundingClientRect(); setPos({ x: e.clientX - r.left, y: e.clientY - r.top }); }}
          onMouseLeave={() => { setHover(null); setPos(null); }}>
          {world.map((c, i) => {
            const n = byCode[c.code] || 0;
            const d = c.rings.map((r) => r.map(([lon, lat], j) => `${j === 0 || Math.abs(lon - r[j - 1][0]) > 180 ? "M" : "L"}${px(lon).toFixed(1)},${py(lat).toFixed(1)}`).join("") + "Z").join(""); // a jump over 180 degrees starts a new segment (Fiji, Russia)
            return (
              <path key={i} d={d} fill={fill(n)} stroke={CARD} strokeWidth="0.6" className="an-country"
                onMouseEnter={() => setHover({ name: c.code ? countryName(c.code) : c.name, n })}
                onClick={() => n && c.code && onPick(c.code)} style={{ cursor: n ? "pointer" : "default" }} />
            );
          })}
        </svg>
      )}
      {world && hover && pos && (
        // Label next to the cursor: above it, and to its left near the right edge, so it never sits under the pointer.
        <div className="an-chip pointer-events-none absolute z-10 flex items-center gap-2 whitespace-nowrap rounded-lg border bg-[#fcfaf6] px-2.5 py-1.5 text-[12.5px] shadow-md"
          style={{ borderColor: LINE, color: INK, top: Math.max(0, pos.y - 44), left: pos.x > w - 170 ? undefined : pos.x + 14, right: pos.x > w - 170 ? w - pos.x + 14 : undefined }}>
          <b>{hover.name}</b><span style={{ color: MUTED }}>{int(hover.n)} {hover.n === 1 ? "visitor" : "visitors"}</span>
        </div>
      )}
      <div className="flex h-6 items-center justify-between px-1 text-[12px]" style={{ color: MUTED }}>
        <span>{hover ? <><b style={{ color: INK }}>{hover.name}</b>: {int(hover.n)} visitors</> : "Hover a country"}</span>
        <span className="flex items-center gap-1.5">0<span className="h-2 w-16 rounded-full" style={{ background: `linear-gradient(90deg, ${fill(1e-9 * max) || CREAM}, ${ACCENT})` }} />{int(max)}</span>
      </div>
    </div>
  );
}

// ── Breakdown panels with sort toggle and a Details modal ───────────────────
function DetailsModal({ title, dim, rows, onClose, onFilter }) {
  const [find, setFind] = useState("");
  const [sort, setSort] = useState("visitors");
  useEffect(() => { const k = (e) => { if (e.key === "Escape") onClose(); }; document.addEventListener("keydown", k); return () => document.removeEventListener("keydown", k); }, [onClose]);
  const list = rows.filter((r) => !find || textOf(dim, r).toLowerCase().includes(find.toLowerCase()))
    .sort((a, b) => (sort === "visitors" ? b.visitors - a.visitors : sort === "downloads" ? b.downloads - a.downloads : b.paid - a.paid));
  const th = (k, children) => (
    <button key={k} type="button" onClick={() => setSort(k)} className="w-20 shrink-0 text-right text-[12px] font-bold" style={{ color: sort === k ? INK : MUTED }}>{children}{sort === k ? " ↓" : ""}</button>
  );
  return (
    <div className="an-backdrop fixed inset-0 z-50 flex items-center justify-center p-4" style={{ background: "rgba(34,31,27,0.35)" }} onMouseDown={(e) => { if (e.target === e.currentTarget) onClose(); }}>
      <div role="dialog" aria-modal="true" aria-label={title} className="an-zoom flex max-h-[80vh] w-full max-w-2xl flex-col rounded-2xl bg-[#fcfaf6] shadow-xl">
        <div className="flex items-center gap-3 border-b px-4 py-3" style={{ borderColor: LINE }}>
          <span className="text-[17px] font-semibold" style={{ ...HEAD, color: INK }}>{title}</span>
          <label className="flex h-9 flex-1 items-center gap-1.5 rounded-lg border px-2" style={{ borderColor: LINE }}>
            <MdSearch size={16} style={{ color: MUTED }} /><span className="sr-only">Search</span>
            <input autoFocus value={find} onChange={(e) => setFind(e.target.value)} placeholder="Search" className="w-full border-none bg-transparent text-[13px] outline-none" />
          </label>
          <button type="button" aria-label="Close" onClick={onClose} className="flex h-9 w-9 items-center justify-center rounded-lg hover:bg-[#f3ede2]"><MdClose size={19} /></button>
        </div>
        <div className="flex items-center gap-2 px-4 pb-1 pt-3">
          <span className="flex-1 text-[12px] font-bold" style={{ color: MUTED }}>{title}</span>
          {th("visitors", "Visitors")}{th("downloads", "Downloads")}{th("paid", "Revenue")}
        </div>
        <div className="flex flex-col overflow-y-auto px-2 pb-3">
          {!list.length && <span className="px-2 py-6 text-center text-[13px]" style={{ color: MUTED }}>Nothing matches</span>}
          {list.map((r) => (
            <button key={r.key} type="button" disabled={!dim} onClick={() => { onFilter(dim, r.key, textOf(dim, r)); onClose(); }}
              className="flex h-10 shrink-0 items-center gap-2 rounded-lg px-2 text-left transition-colors hover:bg-[#f6f1e7] disabled:hover:bg-transparent">
              <span className="flex min-w-0 flex-1 items-center gap-2 text-[13.5px] font-semibold" style={{ color: INK }}>{DIMS[dim]?.render ? DIMS[dim].render(r) : <span className="truncate">{r.label}</span>}</span>
              <span className="w-20 shrink-0 text-right text-[13px] font-bold" style={{ color: INK }}>{int(r.visitors)}</span>
              <span className="w-20 shrink-0 text-right text-[13px]" style={{ color: INK }}>{int(r.downloads)}</span>
              <span className="w-20 shrink-0 text-right text-[13px]" style={{ color: INK }}>{money(r.paid)}</span>
            </button>
          ))}
        </div>
      </div>
    </div>
  );
}

function ListPanel({ tabs, data, onFilter, note, mapRows }) {
  const [tab, setTab] = useState(tabs.find((t) => t.default)?.key || tabs[0].key);
  const [sort, setSort] = useState("visitors");
  const [details, setDetails] = useState(false);
  const t = tabs.find((x) => x.key === tab) || tabs[0];
  const dim = t.dim || "";
  const rows = [...(data?.[t.key] || [])].sort((a, b) => (sort === "revenue" ? b.paid - a.paid || b.visitors - a.visitors : b.visitors - a.visitors));
  const max = Math.max(1, ...rows.map((r) => (sort === "revenue" ? r.paid : r.visitors)));
  const shown = rows.slice(0, 9);
  const isMap = t.key === "map";
  return (
    <Card className="min-w-[320px] flex-1">
      <div className="flex items-center justify-between gap-2 px-3 pt-3">
        <Segmented small value={tab} onChange={setTab} items={tabs.map((x) => ({ key: x.key, label: x.label }))} />
        {!isMap && (
          <button type="button" onClick={() => setSort(sort === "visitors" ? "revenue" : "visitors")} className="flex shrink-0 items-center gap-0.5 rounded-lg px-1.5 py-1 text-[12px] font-bold hover:bg-[#f3ede2]" style={{ color: MUTED }} aria-label={`Sorted by ${sort}, switch`}>
            {sort === "visitors" ? "Visitors" : "Revenue"}<MdSwapVert size={15} />
          </button>
        )}
      </div>
      <div key={tab} className="an-backdrop flex min-h-[340px] flex-1 flex-col gap-1 px-2 py-3">
        {isMap && <WorldMap rows={mapRows || []} onPick={(code) => onFilter("country", code, countryName(code))} />}
        {!isMap && !rows.length && <div className="flex flex-1 items-center justify-center px-6 text-center text-[13px]" style={{ color: MUTED }}>{t.empty || "No data in this period"}</div>}
        {!isMap && shown.map((r, i) => {
          const value = sort === "revenue" ? r.paid : r.visitors;
          const click = dim ? () => onFilter(dim, r.key, textOf(dim, r)) : null;
          const Tag = click ? "button" : "div";
          return (
            <Tag key={`${tab}:${sort}:${r.key}`} type={click ? "button" : undefined} onClick={click || undefined}
              className="an-row group relative flex h-9 w-full shrink-0 items-center justify-between gap-2 overflow-hidden rounded-lg px-2 text-left" style={{ cursor: click ? "pointer" : "default", animationDelay: `${i * 28}ms` }}>
              <span className="an-bar absolute inset-y-0 left-0 rounded-lg group-hover:bg-[#c6ddd6]" style={{ width: `${(value / max) * 100}%`, background: BAR, animationDelay: `${i * 28}ms` }} />
              <span className="relative flex min-w-0 items-center gap-2 text-[13.5px] font-semibold" style={{ color: INK }}>
                {DIMS[dim]?.render ? DIMS[dim].render(r) : <span className="truncate">{r.label}</span>}
              </span>
              <span className="relative text-[13.5px] font-bold" style={{ color: INK }}>{sort === "revenue" ? money(r.paid) : int(r.visitors)}</span>
            </Tag>
          );
        })}
      </div>
      <div className="flex items-center justify-between border-t px-3 py-2" style={{ borderColor: LINE }}>
        <Tip>{note || ""}</Tip>
        {!isMap && !!rows.length && (
          <button type="button" onClick={() => setDetails(true)} className="an-press flex items-center gap-1 text-[12px] font-bold uppercase tracking-wider hover:text-[#221f1b]" style={{ color: MUTED }}>
            <MdOpenInFull size={13} />Details{rows.length > 9 ? ` (${rows.length})` : ""}
          </button>
        )}
      </div>
      {details && <DetailsModal title={t.label} dim={dim} rows={rows} onClose={() => setDetails(false)} onFilter={onFilter} />}
    </Card>
  );
}

// ── Goals / Funnel / Visitors / Journey ─────────────────────────────────────
function Funnel({ steps }) {
  const [ref, w] = useWidth();
  const H = 230, max = Math.max(1, steps[0]?.visitors || 1), colW = w / steps.length;
  const h = (v) => Math.max(4, ((H - 20) * v) / max);
  return (
    <div ref={ref} className="flex w-full flex-col">
      <svg width={w} height={H} role="img" aria-label="Funnel from visit to paid" style={{ display: "block", maxWidth: "100%" }}>
        {steps.map((s, i) => {
          const x0 = i * colW, hv = h(s.visitors), next = steps[i + 1];
          const y0 = (H - hv) / 2;
          return (
            <g key={s.key}>
              <rect x={x0 + 2} y={y0} width={colW * 0.55} height={hv} rx="4" fill={i ? BAR : "#c6ddd6"} />
              {next && <path d={`M${x0 + 2 + colW * 0.55},${y0} L${x0 + colW + 2},${(H - h(next.visitors)) / 2} L${x0 + colW + 2},${(H + h(next.visitors)) / 2} L${x0 + 2 + colW * 0.55},${y0 + hv} Z`} fill={BAR} opacity="0.45" />}
              {next && <text x={x0 + colW * 0.78} y={H / 2 + 4} textAnchor="middle" fontSize="11.5" fontWeight="700" fill={INK}>{s.visitors ? `${next.visitors > s.visitors ? "+" : "-"}${Math.abs(((s.visitors - next.visitors) / s.visitors) * 100).toFixed(1)}%` : "n/a"}</text>}
            </g>
          );
        })}
      </svg>
      <div className="flex w-full">
        {steps.map((s) => (
          <div key={s.key} className="flex flex-col px-1" style={{ width: `${100 / steps.length}%` }}>
            <span className="text-[16px] font-semibold max-md:text-[13px]" style={{ ...HEAD, color: INK }}>{int(s.visitors)} {s.visitors === 1 ? "visitor" : "visitors"}</span>
            <span className="text-[12.5px]" style={{ color: MUTED }}>{s.label}</span>
          </div>
        ))}
      </div>
    </div>
  );
}

function PersonRow({ p, right, onOpen }) {
  const Dev = DEVICE_ICON[p.device] || MdDesktopWindows;
  const OsI = OS_ICON[p.os];
  const BrI = BROWSER_ICON[p.browser];
  return (
    <button type="button" onClick={() => onOpen(p)} className="flex w-full shrink-0 items-center gap-3 rounded-xl px-2 py-2.5 text-left transition-colors hover:bg-[#f6f1e7]">
      <Avatar id={p.id} />
      <div className="flex min-w-0 flex-1 flex-col gap-0.5">
        <span className="truncate text-[14px] font-bold capitalize" style={{ color: INK }}>{nameOf(p.id)}{p.paid > 0 && <span className="ml-2 rounded-md px-1.5 py-0.5 text-[11px] font-bold normal-case text-white" style={{ background: WARM }}>{money(p.paid)}</span>}</span>
        <span className="flex flex-wrap items-center gap-x-2.5 gap-y-0.5 text-[12px]" style={{ color: MUTED }}>
          <span className="flex items-center gap-1"><Flag code={p.country} />{p.country ? countryName(p.country) : "Unknown"}</span>
          <span className="flex items-center gap-1"><Dev size={14} />{p.device ? p.device[0].toUpperCase() + p.device.slice(1) : ""}</span>
          {p.os && <span className="flex items-center gap-1">{OsI && <OsI size={12} />}{p.os}</span>}
          {p.browser && <span className="flex items-center gap-1">{BrI && <BrI size={12} />}{p.browser}</span>}
        </span>
      </div>
      <span className="hidden w-40 items-center gap-1.5 text-[13px] font-semibold md:flex" style={{ color: INK }}><SourceIcon name={p.source} channel={p.channel} /><span className="truncate">{p.source}</span></span>
      {right}
    </button>
  );
}

function PeopleCard({ data, onOpen, onFilter }) {
  const [tab, setTab] = useState("goal");
  const [goal, setGoal] = useState("download");
  const [text, setText] = useState("");
  const found = useMemo(() => findPeople(data.people, text, (p) => `${nameOf(p.id)} ${countryName(p.country)}`), [data.people, text]);
  const jlist = useMemo(() => data.people.filter((p) => goal in p.reached).slice(0, 100), [data.people, goal]);
  const goalMax = Math.max(1, data.kpis.visitors);
  return (
    <Card>
      <div className="flex flex-wrap items-center justify-between gap-2 px-3 pt-3">
        <Segmented small value={tab} onChange={setTab} items={[{ key: "goal", label: "Goal" }, { key: "funnel", label: "Funnel" }, { key: "user", label: "Visitors" }, { key: "journey", label: "Journey" }]} />
        {tab === "user" && (
          <label className="flex h-9 items-center gap-1.5 rounded-xl border px-2.5" style={{ borderColor: LINE }}>
            <MdSearch size={17} style={{ color: MUTED }} />
            <span className="sr-only">Search visitors</span>
            <input value={text} onChange={(e) => setText(e.target.value)} placeholder="Search country, source, page" className="w-52 border-none bg-transparent text-[13px] outline-none" />
          </label>
        )}
        {tab === "journey" && (
          <Segmented small value={goal} onChange={setGoal} items={[{ key: "demo", label: "Played the demo" }, { key: "download", label: "Downloaded" }, { key: "buy", label: "Checkout" }, { key: "paid", label: "Paid" }]} />
        )}
      </div>
      <div key={tab === "journey" ? `j:${goal}` : tab} className="an-backdrop flex max-h-[520px] min-h-[300px] flex-col gap-1 overflow-y-auto px-2 py-3">
        {tab === "goal" && data.goals.map((g, i) => (
          <button key={g.key} type="button" onClick={() => onFilter("goal", g.key, g.label)} className="an-row group relative flex h-11 w-full shrink-0 items-center justify-between overflow-hidden rounded-lg px-3 text-left" style={{ animationDelay: `${i * 35}ms` }}>
            <span className="an-bar absolute inset-y-0 left-0 rounded-lg group-hover:bg-[#c6ddd6]" style={{ width: `${(g.visitors / goalMax) * 100}%`, background: BAR, animationDelay: `${i * 35}ms` }} />
            <span className="relative text-[14px] font-semibold" style={{ color: INK }}>{g.label}</span>
            <span className="relative flex items-center gap-4 text-[13.5px]" style={{ color: INK }}><span style={{ color: MUTED }}>{pct(g.rate, 1)}</span><span className="w-12 text-right font-bold">{int(g.visitors)}</span></span>
          </button>
        ))}
        {tab === "funnel" && <div className="px-2 pt-2"><Funnel steps={data.funnel} /></div>}
        {tab === "user" && (
          <>
            <div className="hidden px-2 pb-1 text-[12px] font-bold md:flex" style={{ color: MUTED }}><span className="flex-1 pl-[52px]">Visitor</span><span className="w-40">Source</span><span className="w-44">Last seen</span></div>
            {!found.length && <div className="flex flex-1 items-center justify-center text-[13px]" style={{ color: MUTED }}>No visitors match</div>}
            {found.slice(0, 100).map((p) => (
              <PersonRow key={p.id} p={p} onOpen={onOpen} right={(
                <span className="flex w-44 flex-col items-start gap-1 max-md:w-24">
                  <span className="text-[13px] font-semibold" style={{ color: INK }}>{timeAgo(p.last)}</span>
                  <span className="text-[11.5px]" style={{ color: MUTED }}>{p.pages.size} {p.pages.size === 1 ? "page" : "pages"}{p.seconds ? `, ${dur(p.seconds)}` : ""}</span>
                </span>
              )} />
            ))}
            {found.length > 100 && <span className="px-2 pt-2"><Tip>The 100 most recent of {int(found.length)} visitors. Search to find anyone.</Tip></span>}
          </>
        )}
        {tab === "journey" && (
          <>
            {!jlist.length && <div className="flex flex-1 items-center justify-center text-[13px]" style={{ color: MUTED }}>Nobody reached this goal in the period</div>}
            {jlist.map((p) => (
              <PersonRow key={p.id} p={p} onOpen={onOpen} right={(
                <span className="flex w-44 flex-col items-start max-md:w-24">
                  <span className="text-[13px] font-bold" style={{ color: INK }}>{span(Math.max(0, p.reached[goal] - p.first) / 1000)}</span>
                  <span className="text-[11.5px]" style={{ color: MUTED }}>to get there, {timeAgo(p.reached[goal])}</span>
                </span>
              )} />
            ))}
          </>
        )}
      </div>
    </Card>
  );
}

const STEP = {
  view: { icon: MdPublic, tone: MUTED, text: (e) => (isGuide(e.detail) ? "Read a guide" : "Looked at") }, demo: { icon: MdPlayArrow, tone: ACCENT, text: () => "Played the demo" },
  download: { icon: MdDownload, tone: ACCENT, text: () => "Clicked Download" }, buy: { icon: MdShoppingCart, tone: WARM, text: () => "Went to checkout" },
  paid: { icon: MdFavorite, tone: WARM, text: () => "Paid" }, exit: { icon: MdOpenInNew, tone: MUTED, text: () => "Left for" },
};
// The side panel: who, where from, how far, then every step.
function VisitorDrawer({ p, onClose }) {
  useEffect(() => { const k = (e) => { if (e.key === "Escape") onClose(); }; window.addEventListener("keydown", k); return () => window.removeEventListener("keydown", k); }, [onClose]);
  const stages = [["Visited", true], ["Demo", "demo" in p.reached], ["Download", "download" in p.reached], ["Checkout", "buy" in p.reached], ["Paid", "paid" in p.reached]];
  const facts = [
    { icon: MdPlace, k: "Location", v: [p.city.slice(0, -4), countryName(p.country)].filter(Boolean).join(", ") || "Unknown" },
    { icon: MdSmartphone, k: "Device", v: [p.device, p.os, p.browser].filter(Boolean).join(" · ") || "Unknown" },
    { icon: MdPublic, k: "Came from", v: [p.source, p.campaign].filter(Boolean).join(" · ") },
    { icon: MdLink, k: "First page", v: p.entry || "/" },
    { icon: MdSchedule, k: "First seen", v: fmtTime(p.first) },
    { icon: MdSchedule, k: "Time on the site", v: p.seconds ? dur(p.seconds) : "Not measured" },
  ];
  return (
    <div className="fixed inset-0 z-[60] flex justify-end" role="dialog" aria-modal="true" aria-label="Visitor details">
      <button type="button" aria-label="Close" onClick={onClose} className="an-backdrop absolute inset-0 cursor-default" style={{ background: "rgba(34,31,27,0.3)" }} />
      <aside className="an-drawer relative flex h-full w-[440px] max-w-full flex-col shadow-2xl" style={{ background: CARD }}>
        <div className="flex items-center gap-3 border-b px-5 py-4" style={{ borderColor: LINE }}>
          <Avatar id={p.id} size={44} />
          <div className="flex min-w-0 flex-1 flex-col">
            <span className="truncate text-[19px] font-semibold capitalize" style={{ ...HEAD, color: INK }}>{nameOf(p.id)}</span>
            <span className="text-[12px]" style={{ color: MUTED }}>Last seen {timeAgo(p.last)}{p.paid > 0 ? ` · paid ${money(p.paid)}` : ""}</span>
          </div>
          <button type="button" onClick={onClose} aria-label="Close panel" className="flex h-9 w-9 items-center justify-center rounded-lg hover:bg-[#f3ede2]" style={{ color: MUTED }}><MdClose size={20} /></button>
        </div>
        <div className="flex flex-1 flex-col gap-6 overflow-y-auto px-5 py-5">
          <div className="flex gap-1.5">
            {stages.map(([label, on]) => (
              <div key={label} className="flex min-w-0 flex-1 flex-col gap-1.5">
                <div className="h-[6px] rounded-full" style={{ background: on ? (label === "Paid" ? WARM : ACCENT) : CREAM }} />
                <span className="truncate text-[11px] font-semibold" style={{ color: on ? INK : PREV }}>{label}</span>
              </div>
            ))}
          </div>
          <div className="flex flex-wrap gap-x-4 gap-y-3.5">
            {facts.map((f) => (
              <div key={f.k} className="flex min-w-[44%] flex-1 flex-col gap-0.5">
                <span className="flex items-center gap-1 text-[11.5px]" style={{ color: MUTED }}><f.icon size={13} />{f.k}</span>
                <span className="break-words text-[13.5px] font-semibold" style={{ color: INK }}>{f.v}</span>
              </div>
            ))}
          </div>
          <div className="flex flex-col">
            {p.visits.map((v, i) => (
              <div key={v.id} className="flex flex-col">
                <span className="pb-2 pt-1 text-[12px] font-bold" style={{ color: MUTED }}>{p.visits.length > 1 ? `Visit ${i + 1}, ` : ""}{fmtTime(v.start)}</span>
                {v.events.map((e, j) => {
                  const s = STEP[e.kind] || STEP.view;
                  const Icon = e.kind === "view" && isGuide(e.detail) ? MdMenuBook : s.icon;
                  return (
                    <div key={j} className="relative flex gap-3 pb-4 last:pb-5">
                      {j < v.events.length - 1 && <span className="absolute left-[13px] top-7 bottom-0 w-px" style={{ background: LINE }} />}
                      <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full" style={{ background: s.tone === MUTED ? PAPER : s.tone === WARM ? "#f5e6d6" : TINT, color: s.tone }}><Icon size={15} /></span>
                      <div className="flex min-w-0 flex-1 items-baseline justify-between gap-3 pt-1">
                        <span className="min-w-0 break-words text-[13.5px]" style={{ color: INK }}><b className="font-semibold">{s.text(e)}</b> <span style={{ color: MUTED }}>{e.kind === "view" || e.kind === "exit" ? e.detail : ""}</span></span>
                        <span className="shrink-0 text-[12px]" style={{ color: MUTED }}>{new Date(e.at).toLocaleTimeString(undefined, { hour: "numeric", minute: "2-digit" })}</span>
                      </div>
                    </div>
                  );
                })}
              </div>
            ))}
          </div>
        </div>
      </aside>
    </div>
  );
}

function Skeleton() {
  const block = (h, w = "100%") => <div className="an-skel" style={{ height: h, width: w }} />;
  const panel = (
    <Card className="min-w-[320px] flex-1 gap-3 p-4">
      {block(28, "55%")}
      {[90, 70, 55, 40, 30, 22].map((w, i) => <div key={i}>{block(30, `${w}%`)}</div>)}
    </Card>
  );
  return (
    <div className="flex flex-col gap-4" aria-label="Loading analytics">
      <Card className="gap-4 p-4">
        <div className="flex flex-wrap gap-4">{[0, 1, 2, 3, 4, 5].map((i) => <div key={i} className="flex min-w-[110px] flex-1 flex-col gap-2">{block(12, "60%")}{block(26, "75%")}</div>)}</div>
        {block(250)}
      </Card>
      <div className="flex flex-wrap gap-4">{panel}{panel}</div>
    </div>
  );
}

// ── The page ────────────────────────────────────────────────────────────────
/// A few buttons depend on the time (today, last 24 hours): a period is asked for again when it's older than this.
const FRESH = 30_000;
async function loadPeriod(key, { from, to }) {
  const hit = RESPONSES.get(key);
  if (hit && Date.now() - hit.at < FRESH) return hit.data;
  const r = await fetch(`/admin/api/data?from=${from}&to=${to}`);
  if (r.status === 401) { location.reload(); throw new Error("Signing in again…"); }
  const j = await r.json();
  if (!r.ok) throw new Error(j.error || `Error ${r.status}`);
  const data = { from, to, ...j };
  RESPONSES.set(key, { at: Date.now(), data });
  if (RESPONSES.size > 24) RESPONSES.delete(RESPONSES.keys().next().value);
  return data;
}

function Analytics() {
  const [preset, setPreset] = useState("30d");
  const [shift, setShift] = useState(0);
  const [custom, setCustom] = useState(null);
  const [compare, setCompare] = useState(false);
  const [gran, setGran] = useState("auto");
  const [measure, setMeasure] = useState("visitors");
  const [filters, setFilters] = useState({}); // dimension -> { value, label }
  const [loaded, setLoaded] = useState(null); // { raw, before }
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);
  const [open, setOpen] = useState(null);
  const [tick, setTick] = useState(0);
  const [online, setOnline] = useState(null);
  const range = useMemo(() => rangeOf(preset, shift, custom), [preset, shift, custom]);

  // Online: every 30 s, only while someone looks at the page.
  useEffect(() => {
    let live = true;
    const poll = () => { if (document.visibilityState === "visible") fetch("/admin/api/online").then((r) => r.json()).then((j) => { if (live && typeof j.online === "number") setOnline(j.online); }).catch(() => {}); };
    poll();
    const id = setInterval(poll, 30000);
    return () => { live = false; clearInterval(id); };
  }, []);

  useEffect(() => {
    let live = true;
    setLoading(true); setError("");
    const span = spanOf(range), key = JSON.stringify(range);
    (async () => {
      const raw = await loadPeriod(key, span);
      const before = compare ? await loadPeriod(`${key} before`, span.before) : null;
      if (live) setLoaded({ raw, before });
    })().catch((e) => { if (live) setError(e.message || "Could not load"); }).finally(() => { if (live) setLoading(false); });
    return () => { live = false; };
  }, [range, compare, tick]);

  const data = useMemo(() => loaded && dashboard({ ...loaded, gran, filters }), [loaded, gran, filters]);
  const addFilter = useCallback((key, value, label) => setFilters((f) => ({ ...f, [key]: { value, label } })), []);
  const removeFilter = useCallback((key) => setFilters((f) => { const n = { ...f }; delete n[key]; return n; }), []);
  const compareLabel = compare && data?.previousRange ? `vs ${shortDate(data.previousRange.from)} to ${shortDate(data.previousRange.to)}` : "Compare";
  const loose = data?.looseSales.filter((s) => !s.refunded).length || 0;

  return (
    <div className="an-root mx-auto flex max-w-[1240px] flex-col gap-4 px-4 pb-16 pt-6 md:px-6">
      <style dangerouslySetInnerHTML={{ __html: MOTION_CSS }} />
      <div className="flex items-center gap-3">
        <img src="/assets/icon.png" alt="" width="44" height="44" />
        <div className="flex min-w-0 flex-1 flex-col gap-0.5">
          <h1 className="text-[27px] font-semibold leading-none" style={{ ...HEAD, color: INK }}>Analytics</h1>
          <span className="text-[13.5px]" style={{ color: MUTED }}>kippleclean.app, people only (bots and your own visits left out)</span>
        </div>
        <form method="post" action="/admin/logout"><button className="an-press h-9 rounded-xl px-3 text-[13px] font-bold hover:bg-[#fcfaf6]" style={{ color: MUTED }}>Sign out</button></form>
      </div>

      <div className="flex flex-wrap items-center gap-2">
        <DateMenu preset={preset} setPreset={setPreset} shift={shift} setShift={setShift} range={range} custom={custom} setCustom={setCustom} />
        <button type="button" onClick={() => setCompare(!compare)} aria-pressed={compare}
          className="an-press flex h-10 items-center gap-1.5 whitespace-nowrap rounded-xl border px-3 text-[13.5px] font-bold hover:bg-[#f3ede2]" style={{ borderColor: compare ? ACCENT : LINE, color: compare ? ACCENT : INK, background: compare ? TINT : CARD }}>
          {compareLabel}
        </button>
        <Segmented value={gran} onChange={setGran} items={[{ key: "auto", label: "Auto" }, { key: "hour", label: "Hourly" }, { key: "day", label: "Daily" }, { key: "week", label: "Weekly" }]} />
        <FilterMenu data={data} addFilter={addFilter} />
        <button type="button" aria-label="Refresh" onClick={() => { RESPONSES.clear(); setTick((t) => t + 1); }} className="an-press flex h-10 w-10 items-center justify-center rounded-xl border bg-[#fcfaf6] hover:bg-[#f3ede2]" style={{ borderColor: LINE }}>
          <MdRefresh size={19} className={loading ? "animate-spin" : ""} />
        </button>
      </div>
      {!!Object.keys(filters).length && (
        <div className="flex flex-wrap items-center gap-2">
          {Object.entries(filters).map(([key, f]) => (
            <span key={key} className="an-chip flex h-9 items-center gap-1.5 rounded-xl px-3 text-[13px] font-bold" style={{ background: TINT, color: INK, border: `1px solid ${ACCENT}40` }}>
              <span style={{ color: MUTED }}>{DIMS[key]?.name || key} is</span> {f.label}
              <button type="button" aria-label={`Remove ${DIMS[key]?.name || key} filter`} onClick={() => removeFilter(key)} className="flex h-6 w-6 items-center justify-center rounded-full hover:bg-[#fcfaf6]"><MdClose size={15} /></button>
            </span>
          ))}
          <button type="button" onClick={() => setFilters({})} className="text-[12.5px] font-bold underline" style={{ color: MUTED }}>Clear all</button>
        </div>
      )}

      {error && <Card className="p-4"><span className="text-[13.5px] font-bold" style={{ color: RED }}>{error}</span></Card>}
      <div className="relative -mb-3 h-[3px] overflow-hidden rounded-full" aria-hidden="true">
        {loading && <div className="absolute inset-y-0 left-0 w-1/3 rounded-full" style={{ background: ACCENT, animation: "an-load 1s ease-in-out infinite" }} />}
      </div>
      {!data && !error && <Skeleton />}
      {data && (
        <div className="flex flex-col gap-4">
          <Card>
            <Kpis k={data.kpis} prev={data.previous} measure={measure} setMeasure={setMeasure} compare={compare} online={online} />
            <MainChart series={data.series} prevSeries={compare ? data.previousSeries : null} measure={measure} gran={data.range.gran} />
            <div className="flex flex-wrap items-center gap-x-4 gap-y-1 border-t px-4 py-2.5" style={{ borderColor: LINE }}>
              <span className="flex items-center gap-1.5 text-[11.5px]" style={{ color: MUTED }}><span className="h-0.5 w-4 rounded" style={{ background: ACCENT }} />This period</span>
              {compare && <span className="flex items-center gap-1.5 text-[11.5px]" style={{ color: MUTED }}><span className="w-4 border-t-2 border-dashed" style={{ borderColor: PREV }} />Previous period</span>}
              <span className="flex items-center gap-1.5 text-[11.5px]" style={{ color: MUTED }}><span className="h-2.5 w-2.5 rounded-[3px]" style={{ background: WARM }} />A sale</span>
              <Tip>
                One person counts once a day.{loaded.raw.since ? ` Counting since ${shortDate(loaded.raw.since)}.` : " Nobody counted yet."}
                {loaded.raw.sales == null ? " Whop didn't answer, so sales are missing right now." : loose ? ` ${loose} ${loose === 1 ? "sale" : "sales"} couldn't be tied to a visitor, so ${loose === 1 ? "it counts" : "they count"} in the totals only.` : ""}
                {loaded.raw.cut ? " Too many visits for one page: only the newest 40,000 are shown." : ""}
              </Tip>
            </div>
          </Card>

          <div className="flex flex-wrap gap-4">
            <ListPanel data={data.sources} onFilter={addFilter} tabs={[
              { key: "channel", label: "Channel", dim: "channel" },
              { key: "referrer", label: "Referrer", dim: "source", default: true },
              { key: "campaign", label: "Campaign", dim: "campaign", empty: "No links with utm_campaign in this period" },
              { key: "keyword", label: "Keyword", dim: "keyword", empty: "No links with utm_term in this period" },
            ]} />
            <ListPanel data={data.pages} onFilter={addFilter} tabs={[
              { key: "page", label: "Page", dim: "page", default: true },
              { key: "entry", label: "Entry page", dim: "entry" },
              { key: "exit", label: "Exit link", dim: "exit", empty: "Nobody left through a link in this period" },
            ]} />
          </div>
          <div className="flex flex-wrap gap-4">
            <ListPanel data={data.location} mapRows={data.location.country} onFilter={addFilter} tabs={[
              { key: "map", label: "Map" },
              { key: "country", label: "Country", dim: "country", default: true },
              { key: "region", label: "Region", dim: "region" },
              { key: "city", label: "City", dim: "city" },
            ]} />
            <ListPanel data={data.tech} onFilter={addFilter} tabs={[
              { key: "browser", label: "Browser", dim: "browser" },
              { key: "os", label: "OS", dim: "os", default: true },
              { key: "device", label: "Device", dim: "device" },
            ]} />
          </div>

          <PeopleCard data={data} onOpen={setOpen} onFilter={addFilter} />
        </div>
      )}
      {open && <VisitorDrawer key={open.id} p={open} onClose={() => setOpen(null)} />}
    </div>
  );
}

// This browser is ours: the counter on the website (site/count.js) leaves it out from now on.
try { localStorage.setItem("kippleMe", "1"); } catch { /* storage is off */ }
createRoot(document.getElementById("app")).render(<Analytics />);
