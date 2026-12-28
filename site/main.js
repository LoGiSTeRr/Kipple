/* Kipple website v5. Vanilla JS, no dependencies, no trackers. */
(() => {
  "use strict";
  const CONFIG = window.KIPPLE_CONFIG || { buyURL: "#pricing", downloadURL: "#pricing" }; // set in config.js

  document.documentElement.classList.add("js"); // reveal animations only when this script runs
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const wait = (ms) => new Promise((r) => setTimeout(r, reduce ? 0 : ms));
  const rnd = (a, b) => a + Math.random() * (b - a);
  const gb = (n) => (n >= 100 ? Math.round(n) : +(Math.round(n * 10) / 10).toFixed(1)) + " GB";
  const ease = "cubic-bezier(.22,.8,.24,1)";
  // Opening the page should never freeze a phone: the big job waits for the first picture,
  // and what's further down is built shortly before you scroll to it.
  const breath = () => new Promise((r) => { requestAnimationFrame(() => setTimeout(r, 0)); setTimeout(r, 120); });
  const nearby = (el, fn) => new IntersectionObserver((es, o) => { if (es.some((e) => e.isIntersecting)) { o.disconnect(); fn(); } }, { rootMargin: "1000px 0px" }).observe(el);

  // Before launch there's nothing to download or unlock yet: say so plainly, instead of selling a key
  // that only works in a release or handing out the testers' build.
  if (CONFIG.launched === false) {
    // A status, not a button: a pill with a live dot, so it never looks like a button that's broken.
    const soon = () => {
      const s = document.createElement("span");
      s.className = "soon-pill soon";
      s.setAttribute("role", "status");
      s.textContent = "Launching soon";
      return s;
    };
    $$("[data-download]").forEach((a) => a.replaceWith(soon("btn-line")));
    $$("[data-buy]").forEach((a) => {
      if (a.closest(".nav") || a.parentElement.querySelector(".soon")) a.replaceWith(document.createTextNode(""));
      else a.replaceWith(soon("btn-ink"));
    });
    $$("[data-buy-family]").forEach((a) => a.replaceWith(document.createTextNode(a.textContent)));
    // Something to do while it's not out: a one-click "tell me" email (the address shown too) and the maker on X.
    const notify = () => {
      const p = document.createElement("p");
      p.className = "micro notify";
      p.append("Kipple 1.0 is almost ready. ");
      const mail = document.createElement("a");
      mail.href = "mailto:hello@kippleclean.app?subject=Tell%20me%20when%20Kipple%20is%20out&body=Hi%20Daniel%2C%20please%20let%20me%20know%20the%20day%20Kipple%20comes%20out.";
      mail.textContent = "Email hello@kippleclean.app";
      p.append(mail, " and you'll hear the day it's out, or follow ");
      const x = document.createElement("a");
      x.href = "https://x.com/danielborodin_";
      x.textContent = "@danielborodin_";
      p.append(x, ".");
      return p;
    };
    const micro = $(".hero .micro");
    if (micro) micro.replaceWith(notify());
    $$(".plans").forEach((plans) => plans.after(notify()));
  }
  $$("[data-buy]").forEach((a) => CONFIG.buyURL !== "#pricing" && (a.href = CONFIG.buyURL));
  $$("[data-buy-family]").forEach((a) => CONFIG.familyBuyURL && CONFIG.familyBuyURL !== "#pricing" && (a.href = CONFIG.familyBuyURL));
  $$("[data-download]").forEach((a) => CONFIG.downloadURL !== "#pricing" && (a.href = CONFIG.downloadURL));

  // ---------- Nav: plain at the top, floating pill once you scroll ----------
  const nav = $(".nav");
  const navState = () => nav && nav.classList.toggle("top", scrollY < 40);
  navState(); addEventListener("scroll", navState, { passive: true });

  // ---------- Reveal + counters ----------
  const io = new IntersectionObserver((es) => es.forEach((e) => {
    if (!e.isIntersecting) return;
    e.target.classList.add("in");
    io.unobserve(e.target);
    if (e.target.id === "proPlan") setTimeout(() => e.target.classList.add("lift"), reduce ? 0 : 550);
    $$("[data-count]", e.target).forEach(countUp);
  }), { threshold: 0.15 });
  $$(".rv").forEach((el) => io.observe(el));
  function countUp(el) {
    const to = +el.dataset.count, suf = el.dataset.suffix || "", t0 = performance.now();
    const tick = (t) => { const p = Math.max(0, Math.min(1, (t - t0) / (reduce ? 1 : 1400))); el.textContent = Math.round(to * (1 - Math.pow(1 - p, 3))) + suf; if (p < 1) requestAnimationFrame(tick); };
    requestAnimationFrame(tick);
  }
  function tween(from, to, ms, fn) {
    const t0 = performance.now();
    return new Promise((res) => {
      const tick = (t) => { const p = Math.max(0, Math.min(1, (t - t0) / (reduce ? 1 : ms))); fn(from + (to - from) * (1 - Math.pow(1 - p, 3))); p < 1 ? requestAnimationFrame(tick) : res(); };
      requestAnimationFrame(tick);
    });
  }
  // Position of el inside ancestor, in unscaled CSS pixels (immune to the scale transform).
  // Same, for any element (SVG included): measured on screen, then un-scaled.
  function boxIn(el, anc) {
    const a = anc.getBoundingClientRect(), b = el.getBoundingClientRect(), k = anc.offsetWidth / a.width || 1;
    return { x: (b.left - a.left) * k, y: (b.top - a.top) * k, w: b.width * k, h: b.height * k };
  }
  function posIn(el, anc) {
    let x = 0, y = 0, n = el;
    while (n && n !== anc) { x += n.offsetLeft; y += n.offsetTop; n = n.offsetParent; }
    return { x, y, w: el.offsetWidth, h: el.offsetHeight };
  }

  // ---------- Thumbnails ----------
  const BRANDS = ["#3f6fd6", "#d9534f", "#2f9e6e", "#7b61d1", "#e0873b", "#1b7fa3", "#c0457a"];
  const SKIES = [["#a5d6f1", "#6fa96f"], ["#f6c9a0", "#c98a5c"], ["#b9c7f0", "#59739e"], ["#cfe8f5", "#e8d9b0"], ["#f3b6a8", "#8b5e83"], ["#9fd7cf", "#3f8f7d"]];
  const SHOTS = ["#c8e6df", "#e9d7c3", "#d7d4f1", "#f1e0b0"];
  function thumb(kind) {
    const el = document.createElement("span");
    el.className = "th " + kind;
    if (kind === "pdf") el.style.setProperty("--b", BRANDS[(Math.random() * BRANDS.length) | 0]);
    if (kind === "img") { const s = SKIES[(Math.random() * SKIES.length) | 0]; el.style.setProperty("--s1", s[0]); el.style.setProperty("--s2", s[1]); }
    if (kind === "shot") el.style.setProperty("--b", SHOTS[(Math.random() * SHOTS.length) | 0]);
    return el;
  }

  // =====================================================================
  // HERO SCENE
  // =====================================================================
  const clip = $("#scene"), ui = $("#ui"), screen = $("#screen");

  // A brush ensō with a small red seal.
  function drawEnso(svg) {
    const cx = 60, cy = 56, r = 44;
    const P = (deg, rr = r) => { const a = (deg * Math.PI) / 180; return `${(cx + Math.cos(a) * rr).toFixed(1)} ${(cy + Math.sin(a) * rr).toFixed(1)}`; };
    const arc = (a0, a1, rr = r) => `M${P(a0, rr)} A${rr} ${rr} 0 ${a1 - a0 > 180 ? 1 : 0} 1 ${P(a1, rr)}`;
    svg.innerHTML = `<defs><filter id="brush" x="-10%" y="-10%" width="120%" height="120%"><feTurbulence type="fractalNoise" baseFrequency=".7" numOctaves="2" seed="11"/><feDisplacementMap in="SourceGraphic" scale="3.2"/></filter></defs>
      <g filter="url(#brush)" fill="none" stroke="#2b2620" stroke-linecap="round">
        <path d="${arc(118, 300)}" stroke-width="8.5" opacity=".9"/>
        <path d="${arc(290, 380)}" stroke-width="6" opacity=".85"/>
        <path d="${arc(372, 432, r - 0.6)}" stroke-width="3" opacity=".75"/>
        <path d="${arc(130, 290, r + 3.2)}" stroke-width="1.1" opacity=".45"/>
        <path d="${arc(160, 330, r - 3.4)}" stroke-width=".9" opacity=".4"/>
        <path d="${arc(420, 446, r - 1.5)}" stroke-width="1.2" opacity=".5"/>
      </g>
      <rect x="104" y="92" width="17" height="17" rx="2" fill="#b4472f" opacity=".92"/>
      <text x="112.5" y="104.6" text-anchor="middle" font-family="Shippori Mincho, serif" font-weight="600" font-size="12" fill="#f8efe4">K</text>`;
  }


  // ---------- Stones: shared by the hero jar and the System Data card ----------
  const NS = "http://www.w3.org/2000/svg";
  function makeRng(seed) { let x = seed >>> 0; return () => ((x = (x * 1664525 + 1013904223) >>> 0) / 4294967296); }
  function mixHex(a, b, t) {
    const p = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
    const A = p(a), B = p(b);
    return "#" + A.map((v, i) => Math.round(v + (B[i] - v) * t).toString(16).padStart(2, "0")).join("");
  }
  // A smooth, slightly irregular pebble outline centred on 0,0.
  function stonePath(r, rng, amt = 0.13, n = 9) {
    const pts = [], rot = rng() * Math.PI * 2, squash = 0.86 + rng() * 0.12;
    for (let i = 0; i < n; i++) {
      const a = rot + (i / n) * Math.PI * 2, rr = r * (1 - amt / 2 + rng() * amt);
      pts.push([Math.cos(a) * rr, Math.sin(a) * rr * squash]);
    }
    const mid = (p, q) => [(p[0] + q[0]) / 2, (p[1] + q[1]) / 2];
    let d = `M${mid(pts[n - 1], pts[0]).map((v) => v.toFixed(1)).join(" ")}`;
    for (let i = 0; i < n; i++) { const m = mid(pts[i], pts[(i + 1) % n]); d += `Q${pts[i][0].toFixed(1)} ${pts[i][1].toFixed(1)} ${m[0].toFixed(1)} ${m[1].toFixed(1)}`; }
    return d + "Z";
  }
  // What really fills a Mac. Names follow Kipple's own catalog. Colours are muted nods to each app; icons are our own.
  // c/d: stone colours. ac: icon colour on the sticker. s: short name painted on the stone. t: one plain sentence.
  const TINT = { a: ["#9aabc6", "#7387a6"], d: ["#dcc08c", "#bd9b5c"], p: ["#a9c2aa", "#839f86"] };
  const mk = (c, d, ac, icon, name, s, t, extra = {}) => ({ c, d, ac, icon, name, s, t, ...extra });
  const own = (g, ac, icon, name, s, t) => mk(TINT[g][0], TINT[g][1], ac, icon, name, s, t, { grp: g });
  const KIND = {
    sys: mk("#bfb8ad", "#9a9388", "#8a8378", null, "System Data", "", "macOS lumps this together. Kipple looks inside."),
    // safe to clean
    adobe: mk("#a493ec", "#7462c9", "#6a55d6", "i-film", "Adobe media cache", "Adobe", "Premiere and After Effects make these while you edit. They rebuild when needed.", { tag: "s" }),
    xb: mk("#78a9e6", "#4579c0", "#2f72d0", "i-hammer", "Xcode build files", "Xcode", "Leftovers from building apps. Xcode makes them again next build.", { tag: "s" }),
    ios: mk("#9fb5cf", "#6f87a6", "#5b7aa3", "i-devices", "Old iPhone & iPad support files", "iOS files", "Saved when you once plugged in a phone. Made again if needed.", { tag: "s" }),
    simc: mk("#8fc3e0", "#5c95b8", "#3f8bbd", "i-stack", "Simulator caches", "Simulators", "Caches from Xcode's iPhone simulators. Rebuilt automatically.", { tag: "s" }),
    spot: mk("#79c995", "#47a066", "#2e9a57", "i-music", "Spotify cache", "Spotify", "Songs kept for quick playback. Spotify streams them again.", { tag: "s" }),
    chr: mk("#e8bf5a", "#c4952c", "#c88a14", "i-globe", "Chrome cache", "Chrome", "Pages saved to load faster. Chrome fetches them again.", { tag: "s" }),
    slk: mk("#ad7fae", "#7f507f", "#7a3f7b", "i-hash", "Slack cache", "Slack", "Pictures and files Slack kept. Still in your chats.", { tag: "s" }),
    tg: mk("#73b9e6", "#4590c2", "#2a8bd0", "i-plane", "Telegram cache", "Telegram", "Media Telegram kept. Still in your chats.", { tag: "s" }),
    dev: mk("#de817a", "#b5544d", "#c0443b", "i-box", "npm & Homebrew downloads", "npm", "Package downloads. Fetched again when a project needs them.", { tag: "s" }),
    mac: mk("#c4b098", "#9a8468", "#8a7252", "i-disc", "Old macOS installer", "Installer", "A macOS installer you already used.", { tag: "s" }),
    wall: mk("#e6a983", "#c27c55", "#c06a3d", "i-play", "Moving wallpaper videos", "Wallpapers", "Downloaded moving wallpapers. They come back if you pick one.", { tag: "s" }),
    // yours to decide
    phone: mk("#a69bda", "#7a6eb6", "#6a5cc0", "i-phone", "iPhone & iPad backups", "iPhone", "Backups of an old phone. Delete only if you have a newer one.", { tag: "l" }),
    docker: mk("#6ea9dc", "#3d7cb5", "#2577c4", "i-cube", "Docker disk image", "Docker", "Space Docker reserves for containers. Clean it inside Docker.", { tag: "l" }),
    wa: mk("#7fd3a0", "#45a872", "#21a458", "i-chat", "WhatsApp photos & videos", "WhatsApp", "Every photo and video people sent you. Keep the ones you love.", { tag: "l" }),
    // what no list knows: only AI analysis can say (the app's own olive)
    renders: mk("#a9c25a", "#7d9836", "#6e8c2a", "i-film", "Leftover video renders", "Renders", "Working copies a video tool made before each render. It makes fresh ones next time.", { tag: "l", by: "ai", raw: "render-a1f3c2", v: "back" }),
    game: mk("#a9c25a", "#7d9836", "#6e8c2a", "i-play", "Saves of a removed game", "Old game", "The game is gone from this Mac, its folder stayed behind.", { tag: "l", by: "ai", raw: "com.nk.data", v: "look" }),
    web: mk("#a9c25a", "#7d9836", "#6e8c2a", "i-stack", "Game engine cache", "Game cache", "Files a game engine prepared from your project. It makes them again when it needs them.", { tag: "l", by: "ai", raw: "DerivedDataCache", v: "back" }),
    site: mk("#a9c25a", "#7d9836", "#6e8c2a", "i-globe", "Copy of an old website", "Website", "A full copy of a site from 2021. It may be the only one.", { tag: "l", by: "ai", raw: "backup_final_2", v: "look" }),
    os: mk("#c9c3b8", "#a39d92", "#7d776c", "i-gear", "macOS itself", "macOS", "Your Mac needs these. Kipple never touches them.", { grp: "o" }),
    // your own stuff
    xcodeapp: own("a", "#2f72d0", "i-hammer", "Xcode", "Xcode", "An app you installed."),
    office: own("a", "#d0532f", "i-docs", "Microsoft Office", "Office", "An app you installed."),
    fcp: own("a", "#6f52c8", "i-clapper", "Final Cut Pro", "Final Cut", "An app you installed."),
    ps: own("a", "#2f86d0", "i-brush", "Photoshop", "Photoshop", "An app you installed."),
    logic: own("a", "#5f6e78", "i-wave", "Logic Pro", "Logic", "An app you installed."),
    apps: own("a", "#6a7fa0", "i-grid", "Other apps", "Apps", "Everything else in Applications."),
    proj: own("d", "#b0822a", "i-fold", "Projects", "Projects", "Your files."),
    zrec: own("d", "#2d84e0", "i-video", "Zoom recordings", "Zoom", "Meetings you recorded."),
    pdf: own("d", "#c8473f", "i-docs", "PDFs", "PDFs", "Your files."),
    desk: own("d", "#8a7652", "i-desk", "Desktop", "Desktop", "Your files."),
    key: own("d", "#d9822a", "i-docs", "Keynote & Pages", "Keynote", "Your files."),
    dl: own("d", "#3f84c8", "i-down", "Downloads", "Downloads", "Your files."),
    lib: own("p", "#d8664f", "i-photo", "Photos library", "Photos", "Your photos."),
    vid: own("p", "#4f8a64", "i-video", "Videos", "Videos", "Your videos."),
    shots: own("p", "#6f8794", "i-photo", "Screenshots", "Screens", "Your screenshots."),
  };
  const SYS_KINDS = Object.keys(KIND).filter((k) => KIND[k].tag || KIND[k].grp === "o");
  // 256 GB Mac, 6.4 GB free. System Data (152 GB) hides 41 GB that is safe to clean.
  const SPEC = [
    ["adobe", 6.4], ["adobe", 4.6], ["xb", 4.6], ["xb", 3.4], ["ios", 4.4], ["simc", 2.6], ["spot", 2.2], ["chr", 1.6],
    ["slk", 1.2], ["tg", 1.0], ["dev", 2.4], ["mac", 3.6], ["wall", 3.0],
    ["phone", 28], ["renders", 14], ["game", 8], ["docker", 31], ["wa", 7], ["web", 5], ["site", 4],
    ["os", 8], ["os", 6],
    ["xcodeapp", 11], ["office", 5], ["fcp", 5], ["ps", 4], ["logic", 3], ["apps", 6], ["apps", 5], ["apps", 5],
    ["proj", 8], ["zrec", 6], ["pdf", 5], ["desk", 4], ["key", 4], ["dl", 3],
    ["lib", 12], ["vid", 6.6], ["shots", 5],
  ];
  // Stones grow a little less than their size so small ones stay readable.
  const pebbleR = (g, k) => Math.max(8, k * Math.pow(g, 0.43));
  const stoneDefs = (pre) => Object.entries(KIND).map(([k, v]) =>
    `<radialGradient id="${pre}-${k}" cx=".34" cy=".28" r=".9"><stop offset="0" stop-color="${mixHex(v.c, "#ffffff", 0.42)}"/><stop offset=".5" stop-color="${v.c}"/><stop offset="1" stop-color="${v.d}"/></radialGradient>`).join("");
  // A stone with its sticker (or a grey "?"), for the smaller drawings below the demo.
  function miniStone(k, r, x, y, rng, o = {}) {
    const K = KIND[k], d = stonePath(r, rng), T = Math.max(13, Math.min(28, r * 0.62)), fs = Math.max(8.5, Math.min(12.5, r * 0.26));
    const lab = o.label && K.s, ty = lab ? -r * 0.18 : 0, gl = T * 0.64;
    const hl = `<ellipse cx="${(-r * 0.32).toFixed(1)}" cy="${(-r * 0.38).toFixed(1)}" rx="${(r * 0.36).toFixed(1)}" ry="${(r * 0.18).toFixed(1)}" fill="#fff" opacity=".26"/>`;
    const q = `<text class="q" y="${(r * 0.24).toFixed(1)}" font-size="${(r * 0.7).toFixed(1)}">?</text>`;
    const stk = K.icon ? `<g class="stk"><rect x="${-T / 2}" y="${ty - T / 2 + 1.2}" width="${T}" height="${T}" rx="${T * 0.27}" fill="#2a1d0a" opacity=".16"/><rect x="${-T / 2}" y="${ty - T / 2}" width="${T}" height="${T}" rx="${T * 0.27}" fill="#fff" opacity=".95"/>
      <use href="#${K.icon}" x="${-gl / 2}" y="${ty - gl / 2}" width="${gl}" height="${gl}" style="color:${K.ac}"/>${lab ? `<text class="nm" y="${(ty + T / 2 + fs + 1.5).toFixed(1)}" font-size="${fs.toFixed(1)}" style="stroke:${K.d}">${K.s}</text>` : ""}</g>` : "";
    return `<g class="ms" transform="translate(${x} ${y})" style="--d:${o.d || 0}s"><ellipse cx="0" cy="${(r * 0.5).toFixed(1)}" rx="${(r * 1.02).toFixed(1)}" ry="${(r * 0.56).toFixed(1)}" fill="url(#pshadow)"/>
      <path d="${d}" fill="url(#pg-${k})"/><path d="${d}" fill="url(#grain)" opacity=".5"/><path d="${d}" fill="url(#shade)"/>${hl}
      ${o.q ? q : stk}
      ${o.badge === "s" ? `<g class="bd" transform="translate(${(r * 0.7).toFixed(1)} ${(-r * 0.62).toFixed(1)})"><circle r="6.5" fill="#0e7468" stroke="#fff" stroke-width="1.5"/><path d="M-2.6 0.2 L-0.7 2.1 L2.8 -1.8" stroke="#fff" stroke-width="1.6" fill="none" stroke-linecap="round" stroke-linejoin="round"/></g>` : ""}
      ${o.badge === "l" ? `<circle class="lk" r="${(r + 3).toFixed(1)}" fill="none" stroke="#c8802a" stroke-width="1.6" stroke-dasharray="3 3.5"/>` : ""}
      ${o.reveal ? `<g class="gr"><path d="${d}" fill="url(#pg-sys)"/><path d="${d}" fill="url(#grain)" opacity=".5"/>${hl}${q}</g>` : ""}</g>`;
  }
  // Pack circles as tightly as possible around a centre (largest first).
  function spiralPack(items, gap = 3, seed = 1) {
    const rng = makeRng(seed), out = [];
    items.slice().sort((a, b) => b.r - a.r).forEach((it, i) => {
      if (!i) { out.push(Object.assign(it, { x: 0, y: 0 })); return; }
      const off = rng() * Math.PI * 2;
      for (let d = 0; d < 2000; d += 1.5) {
        let hit = null;
        for (let a = 0; a < Math.PI * 2; a += 0.12) {
          const x = Math.cos(a + off) * d, y = Math.sin(a + off) * d * 0.92;
          if (out.every((q) => Math.hypot(x - q.x, y - q.y) >= it.r + q.r + gap)) { hit = { x, y }; break; }
        }
        if (hit) { out.push(Object.assign(it, hit)); return; }
      }
    });
    return out;
  }

  // ---------- A tiny, deterministic physics world for the jar (Verlet circles, fixed 240 Hz steps) ----------
  const JAR_GEO = { L: 33, R: 347, floor: 475, neckY: 78, neckL: 103, neckR: 277, mid: 190 };
  class World {
    constructor(list) { this.list = list; this.alive = list.map(() => false); this.s = 0; this.events = []; this.calm = 0; this.maxV = 0; }
    at(delay, fn) { this.events.push([this.s + delay, fn]); }
    drop(i) {
      const b = this.list[i];
      if (b.gone) return;
      b.x = JAR_GEO.mid + b.sx * (84 - b.r); b.y = -b.r - 8; b.px = b.x - b.svx / 240; b.py = b.y - 340 / 240;
      this.alive[i] = true; this.calm = 0;
    }
    put(i, x, y) { const b = this.list[i]; b.x = b.px = x; b.y = b.py = y; this.alive[i] = true; this.calm = 0; }
    kill(i) { this.alive[i] = false; this.calm = 0; }
    get quiet() { return !this.events.length && this.maxV < 0.25; }
    get settled() { return !this.events.length && this.calm > 48; }
    step() {
      const list = this.list, n = list.length, alive = this.alive, G = 2600 / 57600;
      if (this.events.length) {
        const due = this.events.filter((e) => e[0] <= this.s);
        if (due.length) { this.events = this.events.filter((e) => e[0] > this.s); due.forEach((e) => e[1]()); }
      }
      let maxV = 0;
      for (let i = 0; i < n; i++) {
        if (!alive[i]) continue;
        const b = list[i];
        let vx = (b.x - b.px) * 0.988, vy = (b.y - b.py) * 0.988;
        if (vx * vx + vy * vy < 0.0016) { vx = 0; vy = 0; }
        b.px = b.x; b.py = b.y; b.x += vx; b.y += vy + G;
        const v = Math.abs(vx) + Math.abs(vy); if (v > maxV) maxV = v;
      }
      for (let it = 0; it < 7; it++) {
        for (let i = 0; i < n; i++) {
          if (!alive[i]) continue;
          const a = list[i];
          for (let j = i + 1; j < n; j++) {
            if (!alive[j]) continue;
            const b = list[j], dx = b.x - a.x, dy = b.y - a.y, R = a.r + b.r;
            if (dx > R || dx < -R || dy > R || dy < -R) continue;
            const d2 = dx * dx + dy * dy;
            if (d2 >= R * R || d2 < 1e-9) continue;
            const d = Math.sqrt(d2), o = (R - d) / d, ma = a.r * a.r, mb = b.r * b.r, wa = mb / (ma + mb), wb = ma / (ma + mb);
            a.x -= dx * o * wa; a.y -= dy * o * wa; b.x += dx * o * wb; b.y += dy * o * wb;
          }
        }
        for (let i = 0; i < n; i++) {
          if (!alive[i]) continue;
          const b = list[i];
          if (b.y > JAR_GEO.floor - b.r) { b.y = JAR_GEO.floor - b.r; b.px = b.x - (b.x - b.px) * 0.85; }
          if (b.y > -12) {
            // Below the neck the jar is straight-sided: pebbles never rest up in the shoulders.
            const L = b.y <= JAR_GEO.neckY ? JAR_GEO.neckL : JAR_GEO.L, R = b.y <= JAR_GEO.neckY ? JAR_GEO.neckR : JAR_GEO.R;
            if (b.x < L + b.r) { b.x = L + b.r; b.py = b.y - (b.y - b.py) * 0.9; }
            if (b.x > R - b.r) { b.x = R - b.r; b.py = b.y - (b.y - b.py) * 0.9; }
          }
        }
      }
      this.maxV = maxV;
      this.calm = maxV < 0.06 ? this.calm + 1 : 0;
      this.s++;
    }
  }

  if (clip && ui && screen) heroScene();
  async function heroScene() {
    // Phones get a compact app window (no laptop, no sidebar); everything else the full Mac.
    let compact = null, deskReady = false, fitCam = null;
    const fit = () => {
      const c = clip.clientWidth < 700;
      if (c !== compact) { compact = c; clip.classList.toggle("compact", c); relayout(); }
      ui.style.transform = fitCam ? fitCam() : `scale(${screen.clientWidth / (c ? 640 : 1200)})`;
    };
    fit(); addEventListener("resize", fit);
    drawEnso($("#enso"));
    await breath();

    const main = $("#main"), board = $("#board"), cursor = $("#cursor"), notice = $("#notice");
    const btn = $("#actBtn"), h4 = $("#h4"), status = $("#status"), dot = $("#dot");
    const sbStorage = $("#sbStorage"), sbDown = $("#sbDown");

    // ---- Act 1: the jar ----
    const DISK = 256, START_FREE = 6.4, SAFE_GB = 41, PEBBLE = 11.45;
    const cboard = $("#cboard"), jarSvg = $("#jarSvg"), jarBox = $("#jar"), tip = $("#ptip"), jkey = $("#jkey");
    const lvl = $("#lvl"), lvlLine = $("#lvlLine");
    const OUTER = "M96 40 L96 58 C96 74 26 78 26 112 L26 448 Q26 482 60 482 L320 482 Q354 482 354 448 L354 112 C354 78 284 74 284 58 L284 40 Z";
    const INNER = "M102 44 L102 60 C102 80 32 82 32 114 L32 446 Q32 476 62 476 L318 476 Q348 476 348 446 L348 114 C348 82 278 80 278 60 L278 44 Z";
    const pebs = buildJar();
    let world = new World(pebs), raf = 0, last = 0, acc = 0, speed = 1, waiters = [], snapped = false;

    function grainURL() {
      const c = document.createElement("canvas"); c.width = c.height = 96;
      const x = c.getContext("2d"), img = x.createImageData(96, 96), r = makeRng(17);
      for (let i = 0; i < img.data.length; i += 4) {
        const v = r(), dark = v < 0.55;
        img.data[i] = dark ? 62 : 255; img.data[i + 1] = dark ? 48 : 252; img.data[i + 2] = dark ? 30 : 244;
        img.data[i + 3] = Math.floor(Math.pow(Math.abs(v - 0.5) * 2, 2.2) * 120);
      }
      x.putImageData(img, 0, 0);
      return c.toDataURL();
    }
    function buildJar() {
      // Same order and sizes as the calibrated pour: the jar always ends up "almost full".
      const rng = makeRng(11);
      const list = SPEC.map(([k, g], i) => ({ k, g, i, key: g * (0.35 + rng() * 1.3), sx: rng() * 2 - 1, svx: (rng() * 2 - 1) * 60 }))
        .sort((a, b) => b.key - a.key);
      list.forEach((b) => (b.r = pebbleR(b.g, PEBBLE)));
      const specks = Array.from({ length: 70 }, (_, i) => { const q = makeRng(40 + i); return `<circle cx="${(92 + q() * 196).toFixed(1)}" cy="${(16 + q() * 28).toFixed(1)}" r="${(0.5 + q() * 1.1).toFixed(1)}"/>`; }).join("");
      jarSvg.innerHTML = `<defs>${stoneDefs("pg")}
          <pattern id="grain" patternUnits="userSpaceOnUse" width="96" height="96"><image href="${grainURL()}" width="96" height="96"/></pattern>
          <radialGradient id="pshadow"><stop offset="0" stop-color="#3a2810" stop-opacity=".3"/><stop offset="1" stop-color="#3a2810" stop-opacity="0"/></radialGradient>
          <clipPath id="jarOut"><path d="${OUTER}"/></clipPath>
          <linearGradient id="shade" x1="0" y1="0" x2="0" y2="1"><stop offset=".42" stop-color="#3c2c14" stop-opacity="0"/><stop offset="1" stop-color="#3c2c14" stop-opacity=".24"/></linearGradient>
          <clipPath id="jarIn"><path d="${INNER}"/></clipPath>
          <linearGradient id="glassBody" x1="0" x2="1"><stop offset="0" stop-color="#fff" stop-opacity=".62"/><stop offset=".1" stop-color="#fff" stop-opacity=".2"/><stop offset=".45" stop-color="#fff" stop-opacity=".04"/><stop offset=".82" stop-color="#e6efe9" stop-opacity=".12"/><stop offset="1" stop-color="#5f5240" stop-opacity=".2"/></linearGradient>
          <linearGradient id="glint" x1="0" x2="1"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".5" stop-color="#fff" stop-opacity=".5"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
          <linearGradient id="scanFill" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2fa08f" stop-opacity="0"/><stop offset=".5" stop-color="#2fa08f" stop-opacity=".22"/><stop offset="1" stop-color="#2fa08f" stop-opacity="0"/></linearGradient>
          <linearGradient id="cork" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#dcbb8c"/><stop offset=".55" stop-color="#c49a68"/><stop offset="1" stop-color="#9c754a"/></linearGradient>
          <linearGradient id="kraft" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#e6cfa6"/><stop offset="1" stop-color="#cfb084"/></linearGradient>
          <radialGradient id="caustic"><stop offset="0" stop-color="#fffaf0" stop-opacity="1"/><stop offset="1" stop-color="#fffaf0" stop-opacity="0"/></radialGradient>
          <filter id="jshadow" x="-30%" y="-80%" width="160%" height="260%"><feGaussianBlur stdDeviation="9"/></filter>
          <filter id="soft4" x="-50%" y="-200%" width="200%" height="500%"><feGaussianBlur stdDeviation="4"/></filter>
        </defs>
        <ellipse cx="208" cy="487" rx="178" ry="13" fill="#4d3c22" opacity=".22" filter="url(#jshadow)"/>
        <ellipse cx="232" cy="487" rx="74" ry="5" fill="url(#caustic)" opacity=".95" filter="url(#soft4)"/>
        <path d="${OUTER}" fill="rgba(238,244,240,.42)"/>
        <path d="${INNER}" fill="none" stroke="#fff" stroke-width="1" opacity=".55"/>
        <g clip-path="url(#jarIn)">
          <g id="pebLayer"></g>
          <g id="fx"></g>
          <g id="scanG" opacity="0"><rect x="20" y="-44" width="340" height="88" fill="url(#scanFill)"/><rect x="20" y="-.8" width="340" height="1.6" fill="#8fdccd"/></g>
          <g class="glint" opacity=".45"><rect x="-110" y="-20" width="64" height="540" fill="url(#glint)"/></g>
          <g id="room"><text class="r1" x="190" y="0">41 GB</text><text class="r2" x="190" y="19">cleaned</text></g>
        </g>
        <path d="${OUTER}" fill="url(#glassBody)" stroke="rgba(70,58,40,.34)" stroke-width="2" pointer-events="none"/>
        <path d="${INNER}" fill="none" stroke="rgba(70,58,40,.13)" stroke-width="1.2" pointer-events="none"/>
        <g pointer-events="none" fill="none" stroke-linecap="round">
          <path d="M44 134 Q39 300 45 440" stroke="#fff" stroke-width="9" opacity=".42"/>
          <path d="M61 150 Q58 230 61 302" stroke="#fff" stroke-width="3.5" opacity=".42"/>
          <path d="M112 66 C76 74 46 88 39 112" stroke="#fff" stroke-width="4" opacity=".5"/>
          <path d="M338 140 Q342 300 336 452" stroke="#5f5240" stroke-width="2.2" opacity=".14"/>
          <path d="M44 470 Q190 492 336 470" stroke="#fff" stroke-width="3" opacity=".55"/>
          <path d="M62 478 Q190 491 318 478" stroke="#5f5240" stroke-width="1.4" opacity=".14"/>
        </g>
        <g class="scale" pointer-events="none">${[32, 64, 96, 128, 160, 192, 224, 256].map((v) => {
          const y = (475 - (v / 256) * 357).toFixed(1), big = v % 64 === 0;
          return `<path d="M${big ? 322 : 330} ${y} H341"/>${big && v < 256 ? `<text x="318" y="${(+y + 3.8).toFixed(1)}">${v} GB</text>` : ""}`;
        }).join("")}</g>
        <g clip-path="url(#jarOut)" pointer-events="none" opacity=".2"><g transform="skewY(-8)"><rect x="268" y="178" width="26" height="104" rx="5" fill="#fff"/><rect x="298" y="178" width="26" height="104" rx="5" fill="#fff"/></g></g>
        <rect x="91" y="40" width="198" height="13" rx="6.5" fill="rgba(255,255,255,.4)" stroke="rgba(70,58,40,.3)" stroke-width="1.5" pointer-events="none"/>
        <g id="lid" class="off"><rect x="86" y="10" width="208" height="36" rx="10" fill="url(#cork)"/>
          <g fill="#7d5a35" opacity=".32">${specks}</g>
          <rect x="90" y="12" width="200" height="6" rx="3" fill="#fff" opacity=".28"/>
          <rect x="86" y="40" width="208" height="6" rx="3" fill="#6d4e2c" opacity=".22"/></g>
        <g id="twine" pointer-events="none">
          <path d="M95 63 Q190 71 285 63" fill="none" stroke="#a8875a" stroke-width="2.4" stroke-dasharray="3.2 1.4"/>
          <path d="M98 64 C62 72 30 96 8 146" fill="none" stroke="#a8875a" stroke-width="1.6"/>
        </g>
        <g id="tag"><rect x="-40" y="140" width="94" height="56" rx="7" fill="url(#kraft)" stroke="#b49064" stroke-width="1"/>
          <rect x="-35" y="145" width="84" height="46" rx="5" fill="none" stroke="#a88457" stroke-width=".8" stroke-dasharray="2.5 2" opacity=".7"/>
          <circle cx="7" cy="150" r="3.2" fill="#f3ede2" stroke="#a88457" stroke-width="1"/>
          <text class="t1" x="7" y="172">Macintosh HD</text><text class="t2" x="7" y="185">256 GB</text></g>`;
      const layer = $("#pebLayer", jarSvg), shape = makeRng(5);
      list.forEach((p, i) => {
        const K = KIND[p.k], hidden = SYS_KINDS.includes(p.k), d = stonePath(p.r, shape);
        const cls = K.by || K.tag || K.grp;
        const g = document.createElementNS(NS, "g");
        g.setAttribute("class", `pb ${cls}`);
        g.style.display = "none";
        g.style.setProperty("--glow", K.c);
        g.innerHTML = `<g class="pin"><ellipse cx="0" cy="${(p.r * 0.5).toFixed(1)}" rx="${(p.r * 1.02).toFixed(1)}" ry="${(p.r * 0.56).toFixed(1)}" fill="url(#pshadow)"/><path class="st" d="${d}" fill="url(#pg-${hidden ? "sys" : p.k})"/>
          <path d="${d}" fill="url(#grain)" opacity=".5"/><path d="${d}" fill="url(#shade)"/>
          <ellipse cx="${(-p.r * 0.32).toFixed(1)}" cy="${(-p.r * 0.38).toFixed(1)}" rx="${(p.r * 0.36).toFixed(1)}" ry="${(p.r * 0.18).toFixed(1)}" fill="#fff" opacity=".26"/>
          <path class="fl" d="${d}" fill="#fff" opacity="0"/>
          ${sticker(p, K)}
          ${hidden && p.r > 11 ? `<text class="q" y="${(p.r * 0.24).toFixed(1)}" font-size="${(p.r * 0.7).toFixed(1)}">?</text>` : ""}
          ${K.tag === "s" && p.r > 9 ? `<g class="bd" transform="translate(${(p.r * 0.7).toFixed(1)} ${(-p.r * 0.62).toFixed(1)})"><circle r="6.5" fill="#0e7468" stroke="#fff" stroke-width="1.5"/><path d="M-2.6 0.2 L-0.7 2.1 L2.8 -1.8" stroke="#fff" stroke-width="1.6" fill="none" stroke-linecap="round" stroke-linejoin="round"/></g>` : ""}
          ${K.tag === "l" ? `<circle class="lk" r="${(p.r + 3).toFixed(1)}" fill="none" stroke="#c8802a" stroke-width="1.6" stroke-dasharray="3 3.5"/>` : ""}
          ${K.by ? `<circle class="ring" r="${(p.r + 2).toFixed(1)}"/>` : ""}</g>`;
        layer.appendChild(g);
        Object.assign(p, { el: g, pin: $(".pin", g), known: !hidden, gone: false, vis: false, x: 190, y: -100 });
        g.addEventListener("pointerenter", () => hoverOn(p));
        g.addEventListener("pointerleave", () => hoverOff(p));
        g.addEventListener("pointerdown", (e) => grab(e, p, i));
      });
      return list;
    }

    // An app-icon-like sticker on the stone, with its short name painted underneath.
    function sticker(p, K) {
      if (!K.icon) return "";
      const r = p.r, big = r >= 36;
      const fs = Math.max(8.5, Math.min(13, r * 0.25));
      const label = r >= 17 && K.s.length * fs * 0.6 <= r * 1.78;
      const T = label ? Math.max(14, Math.min(30, r * 0.62)) : Math.max(12, Math.min(26, r * 1.05));
      const ty = label ? -r * 0.2 - (big ? fs * 0.45 : 0) : 0, gl = T * 0.64;
      return `<g class="stk">
        <rect x="${(-T / 2).toFixed(1)}" y="${(ty - T / 2 + 1.2).toFixed(1)}" width="${T.toFixed(1)}" height="${T.toFixed(1)}" rx="${(T * 0.27).toFixed(1)}" fill="#2a1d0a" opacity=".16"/>
        <rect x="${(-T / 2).toFixed(1)}" y="${(ty - T / 2).toFixed(1)}" width="${T.toFixed(1)}" height="${T.toFixed(1)}" rx="${(T * 0.27).toFixed(1)}" fill="#fff" opacity=".95"/>
        <use href="#${K.icon}" x="${(-gl / 2).toFixed(1)}" y="${(ty - gl / 2).toFixed(1)}" width="${gl.toFixed(1)}" height="${gl.toFixed(1)}" style="color:${K.ac}"/>
        ${label ? `<text class="nm" y="${(ty + T / 2 + fs + 1.5).toFixed(1)}" font-size="${fs.toFixed(1)}" style="stroke:${K.d}">${K.s}</text>` : ""}
        ${label && big ? `<text class="gbv" y="${(ty + T / 2 + fs * 2.15 + 2).toFixed(1)}" font-size="${(fs * 0.82).toFixed(1)}" style="stroke:${K.d}">${gb(p.g)}</text>` : ""}
      </g>`;
    }

    // ---- the live world ----
    function draw() {
      for (let i = 0; i < pebs.length; i++) {
        const b = pebs[i], on = world.alive[i];
        if (on !== b.vis) { b.vis = on; b.el.style.display = on ? "" : "none"; }
        if (on) b.el.setAttribute("transform", `translate(${b.x.toFixed(1)} ${b.y.toFixed(1)})`);
      }
    }
    function tick(now) {
      const el = Math.max(0, Math.min(1000, now - last)); last = now;  // time-based: a slow frame rate never slows the story down
      acc += el * 0.24 * speed;
      // At most 10 ms of sums per picture: a slow phone pours a little slower instead of freezing.
      const t0 = performance.now();
      while (acc >= 1 && performance.now() - t0 < 10) { world.step(); acc -= 1; }
      if (acc > 60) acc = 60;
      draw();
      if (waiters.length) waiters = waiters.filter((w) => (w.test() ? (w.res(), false) : true));
      if (world.settled && !waiters.length) { raf = 0; acc = 0; return; }
      raf = requestAnimationFrame(tick);
    }
    function runWorld(sp) { if (sp) speed = sp; if (!raf) { last = performance.now(); raf = requestAnimationFrame(tick); } }
    function stopWorld() { if (raf) cancelAnimationFrame(raf); raf = 0; acc = 0; waiters = []; }
    const until = (t, test) => new Promise((res) => { waiters.push({ test, res }); runWorld(); }).then(() => sleep(0, t));
    const fastForward = () => { while (!world.settled && world.s < 6000) world.step(); draw(); };

    function reveal(p, on) {
      p.known = on || !SYS_KINDS.includes(p.k);
      p.el.classList.toggle("known", p.known);
      $(".st", p.el).setAttribute("fill", `url(#pg-${p.known ? p.k : "sys"})`);
    }
    function flash(p, a = 0.7, lift = false) {
      $(".fl", p.el).animate([{ opacity: 0 }, { opacity: a }, { opacity: 0 }], { duration: lift ? 300 : 460, easing: "ease-out" });
      if (lift) p.pin.animate([{ transform: "scale(1)" }, { transform: "scale(1.16)" }], { duration: 260, easing: "cubic-bezier(.3,1.4,.5,1)", fill: "forwards" });
      else p.pin.animate([{ transform: "scale(1)" }, { transform: "scale(1.12)" }, { transform: "scale(1)" }], { duration: 420, easing: ease });
    }
    function focus(f) {
      jarSvg.dataset.focus = f || "";
      $$(".kr[data-f]", jkey).forEach((r) => r.classList.toggle("on", r.dataset.f === f));
    }
    const CLICK = matchMedia("(hover: none)").matches ? "Tap" : "Click";
    function showTip(p, msg) {
      const known = p.known, K = KIND[known ? p.k : "sys"], jp = boxIn(jarSvg, cboard);
      const same = pebs.filter((q, i) => q.k === p.k && !q.gone && world.alive[i]), total = same.reduce((a, q) => a + q.g, 0);
      const mystery = !known && scanned && KIND[p.k].by;
      const tag = !known ? "" : K.by ? `<span class="tg ai">Explained by AI · yours to decide</span>` : K.tag === "s" ? `<span class="tg s">Safe to clean</span>` : K.tag === "l" ? `<span class="tg l">Yours to decide</span>` : K.grp === "o" ? `<span class="tg o">macOS</span>` : `<span class="tg y">Yours</span>`;
      const hint = msg || (!known ? `${CLICK} it to ask.` : K.tag === "s" ? `Drag it to the Trash, or ${CLICK.toLowerCase()} it.` : K.tag === "l" ? "Drag it to the Trash if you're sure." : "");
      tip.innerHTML = `${known && K.icon ? `<span class="tl" style="--ac:${K.ac};--bg:${K.c}"><svg><use href="#${K.icon}"/></svg></span>` : `<span class="tl q">?</span>`}
        <span class="tx"><b>${mystery ? "A folder nobody recognises" : K.name}</b><small>${known ? gb(total) + (same.length > 1 ? ` · ${same.length} pebbles` : "") : mystery ? gb(p.g) : "152 GB, unexplained"}</small>${tag}<em>${known ? K.t : mystery ? "Press AI analysis and Kipple asks what it is." : "macOS lumps this together. Kipple looks inside."}</em>${hint ? `<i>${hint}</i>` : ""}</span>`;
      const x = Math.max(150, Math.min(cboard.offsetWidth - 150, jp.x + p.x));
      tip.style.left = x + "px"; tip.style.top = jp.y + p.y - p.r - 10 + "px";
      tip.classList.add("on");
    }
    function hoverOn(p) {
      if (hold || p.gone) return;
      jarSvg.classList.add("hovering");
      pebs.forEach((q) => q.el.classList.toggle("hot", q.k === p.k && (q.known || q === p)));
      showTip(p);
    }
    function hoverOff() {
      if (hold) return;
      jarSvg.classList.remove("hovering");
      pebs.forEach((q) => q.el.classList.remove("hot"));
      tip.classList.remove("on");
    }
    function level() {
      const live = pebs.filter((p, i) => world.alive[i]);
      if (!live.length) { lvl.classList.add("hide"); lvlLine.classList.add("hide"); return 476; }
      const top = Math.min(...live.map((p) => p.y - p.r)), y = top - 3;
      [lvl, lvlLine].forEach((el) => { el.classList.remove("hide"); el.style.transform = `translateY(${y}px)`; });
      return top;
    }
    function room(top, on) {
      const r = $("#room", jarSvg);
      if (on) r.setAttribute("transform", `translate(0 ${Math.max(122, top - 34).toFixed(1)})`);
      $(".r1", r).textContent = gb(freed()); // what was cleaned, as the app writes it (the free number sits beside the jar)
      r.classList.toggle("on", on);
      lvl.classList.toggle("quiet", on);
    }
    const freed = () => pebs.reduce((a, p) => a + (p.gone ? p.g : 0), 0);
    // Free space is simply the disk minus whatever is in the jar right now.
    const jarFree = () => Math.max(START_FREE, DISK - pebs.reduce((a, p, i) => a + (world.alive[i] || p.held ? p.g : 0), 0));
    const safeGB = () => pebs.reduce((a, p) => a + (KIND[p.k].tag === "s" && !p.gone ? p.g : 0), 0);
    const safeLeft = () => pebs.filter((p) => KIND[p.k].tag === "s" && !p.gone);
    function snapshot() { pebs.forEach((p) => { p.hx = p.x; p.hy = p.y; }); snapped = true; }

    // Numbers glide toward their goal, so overlapping updates stay smooth.
    const live = { free: START_FREE, bin: 0 }, goal = { free: START_FREE, bin: 0 };
    let pumping = false, pumpT = 0;
    function pump(now = performance.now()) {
      // Time-based easing, so the numbers move at the same speed at 30 fps or 120 fps.
      const dt = Math.min(1000, Math.max(1, now - (pumpT || now - 16.7))), f = reduce ? 1 : 1 - Math.pow(0.91, dt / 16.7);
      pumpT = now;
      let moving = false;
      for (const k in goal) { const d = goal[k] - live[k]; if (Math.abs(d) > 0.04) { live[k] += d * f; moving = true; } else live[k] = goal[k]; }
      setFree(live.free);
      $("#binN").textContent = gb(live.bin);
      const h = Math.min(1, live.bin / 64) * 82, top = 140 - h;
      $("#binSand").setAttribute("d", h < 0.5 ? "" : `M18 ${(top + 9).toFixed(1)} Q60 ${(top - 9).toFixed(1)} 102 ${(top + 9).toFixed(1)} L102 150 L18 150 Z`);
      pumping = moving; if (moving) requestAnimationFrame(pump);
    }
    const push = () => { if (!pumping) { pumping = true; pumpT = 0; requestAnimationFrame(pump); } };
    const jump = (f, b) => { live.free = goal.free = f; live.bin = goal.bin = b; pumping = false; pump(); };

    // ---- Act 2: sorting ----
    // Real-looking files with the names they really arrive with, and what Kipple reads inside them.
    const FOLDERS = [
      { id: "inv", name: "Invoices", c: "#86a9da", d: "#5a83bf" }, { id: "rec", name: "Receipts", c: "#e0bb73", d: "#bb924a" },
      { id: "trv", name: "Travel", c: "#6dbaa9", d: "#3f9282" }, { id: "bank", name: "Bank statements", c: "#97bb93", d: "#6c956d" },
      { id: "pho", name: "Pictures", c: "#e8a387", d: "#c4785d" }, { id: "shot", name: "Screenshots", c: "#b0a3dd", d: "#8475bd" },
      { id: "inst", name: "Installers", c: "#c3b8a6", d: "#978b78" },
    ];
    // Every new name follows the app's own rules (Namer in KippleCore), so the demo promises nothing Kipple doesn't do.
    const FILES = [
      ["inv", "invoice", "#3f6fd6", "document (3).pdf", "Kitepost invoice $1,511.52 2026-10-09.pdf", "Invoice · Kitepost Hosting · $1,511.52", "$1,511"],
      ["inv", "invoice", "#2f9e6e", "INV-20931.pdf", "Fernhill Studio invoice €840.00 2026-09-14.pdf", "Invoice · Fernhill Studio · €840.00", "€840"],
      ["inv", "invoice", "#7b61d1", "download.pdf", "Northwind Hosting invoice $96.00 2026-11-12.pdf", "Invoice · Northwind Hosting · $96.00", "$96"],
      ["inv", "invoice", "#e0873b", "invoice_final_v2.pdf", "Atlas Print invoice $312.40 2026-08-21.pdf", "Invoice · Atlas Print · $312.40", "$312"],
      ["rec", "receipt", "", "receipt.pdf", "Corner Café receipt €14.80 2026-11-12.pdf", "Receipt · Corner Café · €14.80"],
      ["rec", "receiptimg", "", "Scan 14.jpeg", "Leroy Hardware receipt €62.15 2026-11-03.jpeg", "Receipt · Leroy Hardware · €62.15"],
      ["rec", "receipt", "", "IMG_8812.HEIC", "Airport Taxi receipt €23.00 2026-10-28.HEIC", "Receipt · Airport Taxi · €23.00"],
      ["trv", "pass", "#c0457a", "boarding_pass.pdf", "Indus Airways ticket 2026-11-16.pdf", "Boarding pass · Flight IA 482 · 16 Nov"],
      ["trv", "ticket", "#2f9e6e", "e-ticket(1).pdf", "Atlantic Rail ticket 2026-11-18.pdf", "Train ticket · Lisbon to Porto"],
      ["trv", "booking", "", "confirmation.pdf", "Hotel Mirante booking 2026-11-16.pdf", "Booking · Hotel Mirante · 3 nights"],
      ["bank", "statement", "#1b7fa3", "statement.pdf", "Harbour Bank statement 2026-10-31.pdf", "Bank statement · Harbour Bank · October 2026"],
      ["bank", "statement", "#2f9e6e", "document (20).pdf", "Northbank bank statement 2026-10-31.pdf", "Bank statement · Northbank · October 2026"],
      ["pho", "photo", "beach", "IMG_4240.HEIC", "Beach 2026-11-04 at 18.22.05.HEIC", "Photo · 4 Nov 2026"],
      ["pho", "photo", "dinner", "IMG_4251.HEIC", "Food 2026-11-05 at 20.41.17.HEIC", "Photo · 5 Nov 2026"],
      ["pho", "photo", "hills", "DSC0021.JPG", "Mountains 2026-10-21 at 11.05.48.JPG", "Photo · 21 Oct 2026"],
      ["pho", "photo", "city", "photo (2).jpg", "City 2026-11-18 at 17.48.30.jpg", "Photo · 18 Nov 2026"],
      ["pho", "photo", "party", "IMG_4302.HEIC", "Birthday cake 2026-11-09 at 21.03.12.HEIC", "Photo · 9 Nov 2026"],
      ["pho", "photo", "flower", "IMG_4317.HEIC", "Flowers 2026-11-11 at 10.14.26.HEIC", "Photo · 11 Nov 2026"],
      ["shot", "shot", "flight", "Screenshot 2026-11-13 at 09.12.41.png", "Flight status screenshot 2026-11-13 at 09.12.41.png", "Screenshot · 13 Nov 2026"],
      ["shot", "shot", "order", "Screenshot 2026-11-09 at 22.10.03.png", "Order confirmed screenshot 2026-11-09 at 22.10.03.png", "Screenshot · 9 Nov 2026"],
      ["shot", "shot", "map", "Screen Shot (4).png", "Concert venue screenshot 2026-10-12 at 16.05.33.png", "Screenshot · 12 Oct 2026"],
      ["shot", "shot", "flight", "Screenshot 2026-10-30 at 18.44.10.png", "Ferry timetable screenshot 2026-10-30 at 18.44.10.png", "Screenshot · 30 Oct 2026"],
      ["inst", "dmg", "", "GoogleChrome.dmg", "GoogleChrome.dmg", "Installer · 230 MB"],
      ["inst", "dmg", "", "Figma-124.1.dmg", "Figma-124.1.dmg", "Installer · 410 MB"],
      ["inst", "zipf", "", "Xcode_16.2.xip", "Xcode_16.2.xip", "Installer · 7.2 GB", 7.2],
      ["inst", "pkg", "", "Zoom.pkg", "Zoom.pkg", "Installer · 120 MB"],
      ["inst", "dmg", "", "Slack-4.41.dmg", "Slack-4.41.dmg", "Installer · 340 MB"],
      ["inst", "dmg", "", "Spotify.dmg", "Spotify.dmg", "Installer · 900 MB"],
      ["inv", "invoice", "#d9534f", "Invoice-0042.pdf", "Brightline Design invoice $1,200.00 2026-07-30.pdf", "Invoice · Brightline Design · $1,200.00", "$1,200"],
      ["rec", "receipt", "", "receipt (1).pdf", "Farmácia Central receipt €9.40 2026-11-06.pdf", "Receipt · Farmácia Central · €9.40"],
      ["trv", "pass", "#3f6fd6", "BoardingPass_LH.pdf", "Lufthansa ticket 2026-12-02.pdf", "Boarding pass · LH 1173 · 2 Dec"],
      ["bank", "statement", "#6b4fbf", "statement (2).pdf", "Harbour Bank statement 2026-09-30.pdf", "Bank statement · Harbour Bank · September 2026"],
      ["pho", "photo", "beach", "IMG_4241.HEIC", "Beach 2026-11-04 at 18.23.41.HEIC", "Photo · 4 Nov 2026"],
      ["pho", "photo", "city", "IMG_4388.HEIC", "City 2026-11-14 at 08.57.02.HEIC", "Photo · 14 Nov 2026"],
      ["pho", "photo", "hills", "IMG_4390.HEIC", "Mountains 2026-10-21 at 12.31.09.HEIC", "Photo · 21 Oct 2026"],
      ["pho", "photo", "dinner", "IMG_4412.HEIC", "Food 2026-11-16 at 13.20.55.HEIC", "Photo · 16 Nov 2026"],
      ["shot", "shot", "order", "Screenshot 2026-11-02 at 11.03.55.png", "Parcel tracking screenshot 2026-11-02 at 11.03.55.png", "Screenshot · 2 Nov 2026"],
      ["shot", "shot", "order", "Screenshot 2026-11-15 at 20.21.09.png", "Table for four screenshot 2026-11-15 at 20.21.09.png", "Screenshot · 15 Nov 2026"],
      ["inst", "dmg", "", "Discord.dmg", "Discord.dmg", "Installer · 110 MB"],
      ["inst", "pkg", "", "Notion-3.2.pkg", "Notion-3.2.pkg", "Installer · 190 MB"],
    ].map(([f, k, v, o, n, m, x], i) => ({ f, k, v, o, n, m, x, i }));
    const TOTAL = FILES.length;
    const desk = $("#desk"), folderRow = $("#folders"), stip = $("#stip");
    const FID = Object.fromEntries(FOLDERS.map((f) => [f.id, f]));
    let sortedNow = false;

    function thumb(f) {
      const v = f.v;
      const inner = {
        invoice: `<i class="bar"></i><i class="ln l1"></i><i class="ln l2"></i><i class="ln l3"></i><i class="tb"></i><i class="amt">${f.x}</i>`,
        receipt: `<i class="rh"></i><i class="rl"></i><i class="rt"></i>`,
        receiptimg: `<i class="slip"></i>`,
        pass: `<i class="stub"></i><i class="cc">LIS <b>›</b> OPO</i><i class="pl"></i><i class="perf"></i><i class="qr"></i>`,
        ticket: `<i class="stub"></i><i class="cc">LISBOA › PORTO</i><i class="bc"></i>`,
        booking: `<i class="img"></i><i class="ln l1"></i><i class="ln l2"></i><i class="ln l3"></i>`,
        statement: `<i class="bar"></i><i class="rows"></i><i class="amt">Oct</i>`,
        csv: `<i class="bar"></i><i class="grid"></i>`,
        photo: ``,
        shot: `<i class="chrome"></i><i class="b1"></i><i class="b2"></i><i class="b3"></i>`,
        dmg: `<i class="hub"></i>`,
        zipf: `<i class="z"></i><i class="tag">${f.x >= 1 ? gb(f.x) : ""}</i>`,
        pkg: `<i class="tp"></i>`,
      }[f.k];
      return `<div class="dt ${f.k}${v && !v.startsWith("#") ? " " + f.k + "-" + v : ""}" style="${v && v.startsWith("#") ? `--b:${v}` : ""}">${inner}</div>`;
    }
    FOLDERS.forEach((fo) => {
      const el = document.createElement("div");
      el.className = "fd";
      el.innerHTML = `<svg class="fback" viewBox="0 0 96 80"><path d="M6 16 Q6 9 13 9 H33 Q37.5 9 40 12.5 L42.5 16 H83 Q90 16 90 23 V73 Q90 78 85 78 H11 Q6 78 6 73 Z" fill="${fo.d}"/></svg>
           <div class="in"></div>
           <svg class="ffront" viewBox="0 0 96 80"><defs><linearGradient id="fg-${fo.id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${mixHex(fo.c, "#ffffff", 0.18)}"/><stop offset="1" stop-color="${fo.c}"/></linearGradient></defs>
             <path d="M2.5 29 Q2.5 25.5 6 25.5 H90 Q93.5 25.5 93.5 29 L90.5 74.5 Q90 78 86.5 78 H9.5 Q6 78 5.5 74.5 Z" fill="url(#fg-${fo.id})"/>
             <path d="M6 27 H90" stroke="#fff" stroke-opacity=".55" stroke-width="1.2"/><path d="M6.5 76.5 H89.5" stroke="#000" stroke-opacity=".08"/></svg>
           <div class="fl"><b>${fo.name}</b><span class="fc">Empty</span></div>`;
      folderRow.appendChild(el);
      fo.el = el; fo.in = $(".in", el); fo.items = [];
      el.addEventListener("pointerenter", () => folderTip(fo, true));
      el.addEventListener("pointerleave", () => folderTip(fo, false));
    });
    FILES.forEach((f) => {
      const el = document.createElement("div");
      el.className = "df";
      el.innerHTML = `<div class="tbx">${thumb(f)}</div><div class="dn"><span class="o">${f.o}</span><span class="n">${f.n}</span></div>`;
      desk.appendChild(el);
      f.el = el; f.dt = $(".dt", el);
      el.addEventListener("pointerenter", () => fileTip(f, true));
      el.addEventListener("pointerleave", () => fileTip(f, false));
    });
    // A real mess: a few piles, overlaps, tilts. Seeded, so it is the same mess every time; it reflows with the desk's width.
    function layoutDesk() {
      const W = desk.offsetWidth || 934, H = desk.offsetHeight || 322, k = W / 934;
      const rng = makeRng(21), piles = [{ x: 150 * k, y: 96 }, { x: 420 * k, y: 120 }, { x: 690 * k, y: 92 }];
      FILES.forEach((f) => {
        let x, y;
        if (rng() < 0.62) { const p = piles[Math.floor(rng() * piles.length)]; x = p.x + (rng() - 0.5) * 250 * k; y = p.y + (rng() - 0.5) * 150; }
        else { x = 10 + rng() * (W - 114); y = 26 + rng() * 200; }
        f.x0 = Math.max(4, Math.min(W - 98, x));
        f.y0 = Math.max(22, Math.min(H - 98, y));
        f.r0 = (rng() - 0.5) * 46;
        f.z = 1 + Math.floor(rng() * 60);
        f.el.style.zIndex = f.z;
        f.order = -f.z;
      });
    }
    layoutDesk();
    deskReady = true;
    function relayout() {
      if (!deskReady) return;
      layoutDesk();
      if (!sortedNow) FILES.forEach((f) => { if (!f.el.classList.contains("fly")) f.el.style.transform = `translate(${f.x0.toFixed(1)}px, ${f.y0.toFixed(1)}px) rotate(${f.r0.toFixed(1)}deg) scale(1)`; });
    }

    let act = "clean", files = [], token = 0, auto = true, free = START_FREE, cleaned = false, scanned = false, asked = false, sortBase = START_FREE;

    const setFree = (v) => {
      free = v;
      const g = gb(v);
      $("#free").textContent = g + " free";
      $("#menuFree").textContent = g + " free";
      $("#sbFree").textContent = g;
      $("#cfreeN").textContent = g;
      $("#lvlT").textContent = g + " free";
      $("#freePill").classList.toggle("low", v < 10);
      $("#cfree").classList.toggle("ok", v >= 10);
      lvl.classList.toggle("ok", v >= 10);
    };
    const say = (title, line, busy = false) => { if (title != null) h4.innerHTML = title; status.textContent = line; dot.classList.toggle("busy", busy); };
    const aiBtn = $("#aiBtn");
    const setAi = (label = "AI analysis", enabled = true) => { $("span", aiBtn).textContent = label; aiBtn.disabled = !enabled; };
    const setBtn = (label, enabled = true) => { $("span", btn).textContent = label; btn.disabled = !enabled; };

    function setAct(a) {
      if (a === "sort" && act !== "sort") jump(snapped ? jarFree() : START_FREE, goal.bin);
      if (a === "clean" && act === "sort") jump(jarFree(), goal.bin);
      act = a; main.dataset.act = a;
      sbStorage.classList.toggle("on", a === "clean"); sbDown.classList.toggle("on", a === "sort");
      notice.classList.remove("in");
      if (a === "clean") {
        if (cleaned) { say("Room to <span class=\"ac\">breathe</span> again", `${gb(free)} free of ${DISK} GB`); setBtn("Cleaned", false); }
        else if (freed()) { say("Your Mac is <span class=\"ac\">almost full</span>", `${gb(free)} free of ${DISK} GB`); setBtn(`Free up ${gb(safeGB())}`); }
        else { say("Your Mac is <span class=\"ac\">almost full</span>", `${gb(free)} free of ${DISK} GB`); setBtn(`Free up ${gb(SAFE_GB)}`); }
      } else {
        say(sortedNow ? "Your <span class=\"ac\">Downloads</span>, put away" : "Your <span class=\"ac\">Downloads</span>, ready to sort",
          sortedNow ? `${TOTAL} files, each with a clear name in the right folder` : `${TOTAL} files with names like IMG_4240.HEIC and document (3).pdf`);
        setBtn(sortedNow ? "Sorted" : `Sort ${TOTAL} files`, !sortedNow);
      }
    }

    function emptyJar() {
      stopWorld();
      if (hold) { hold.el.remove(); hold = null; }
      down = null; heldSvg.replaceChildren();
      pebs.forEach((p) => { p.gone = p.counted = false; p.vis = null; p.pin.getAnimations().forEach((an) => an.cancel()); reveal(p, false); });
      world = new World(pebs); draw();
      scanned = asked = cleaned = snapped = false; setAi();
      jkey.classList.remove("scanned", "asked"); jarSvg.classList.remove("scanned"); focus(null);
      $("#lid", jarSvg).setAttribute("class", "off");
      room(476, false); level();
      const rm = $("#room", jarSvg); rm.style.transition = "none"; requestAnimationFrame(() => requestAnimationFrame(() => (rm.style.transition = "")));
      $$(".dust", cboard).forEach((d) => d.remove());
      jump(DISK, 0);
    }
    function closeJar() {
      if (!snapped) snapshot();
      const lid = $("#lid", jarSvg);
      if (lid.classList.contains("off") || lid.classList.contains("open")) {
        lid.setAttribute("class", "");
        if (!reduce) {
          jarBox.animate([{ transform: "translateY(0)" }, { transform: "translateY(2.5px)", offset: 0.35 }, { transform: "translateY(0)" }], { duration: 420, delay: 380, easing: "ease-out" });
          $("#tag", jarSvg).animate([{ rotate: "0deg" }, { rotate: "9deg", offset: 0.3 }, { rotate: "-5deg", offset: 0.6 }, { rotate: "2deg", offset: 0.8 }, { rotate: "0deg" }], { duration: 1600, delay: 380, easing: "ease-out", composite: "add" });
        }
      }
    }
    function dust(p, jp, mouth) {
      const K = KIND[p.k], n = Math.min(44, Math.round(12 + p.r * 1.15));
      const cx = jp.x + p.x, cy = jp.y + p.y;
      const q = (a, c, b, t) => ({ x: (1 - t) * (1 - t) * a.x + 2 * (1 - t) * t * c.x + t * t * b.x, y: (1 - t) * (1 - t) * a.y + 2 * (1 - t) * t * c.y + t * t * b.y });
      for (let i = 0; i < n; i++) {
        const d = document.createElement("i");
        d.className = "dust" + (Math.random() < 0.12 ? " glow" : "");
        const sz = rnd(2, 4.8);
        d.style.width = d.style.height = sz + "px";
        d.style.background = Math.random() < 0.5 ? K.c : K.d;
        cboard.appendChild(d);
        const a = rnd(0, Math.PI * 2), rr = Math.sqrt(Math.random()) * p.r * 0.85;
        const s0 = { x: cx + Math.cos(a) * rr, y: cy + Math.sin(a) * rr };
        const b0 = { x: s0.x + Math.cos(a) * rnd(4, 12), y: s0.y + Math.sin(a) * rnd(4, 12) - 5 };
        const neck = { x: jp.x + 190 + rnd(-44, 44), y: jp.y + rnd(16, 36) };
        const end = { x: mouth.x + rnd(-22, 22), y: mouth.y + rnd(-2, 8) };
        const c1 = { x: b0.x + (neck.x - b0.x) * 0.3, y: neck.y + 40 };
        const c2 = { x: (neck.x + end.x) / 2 + rnd(-24, 24), y: Math.min(neck.y, end.y) - rnd(10, 44) };
        const kf = [{ transform: `translate(${s0.x}px, ${s0.y}px)`, opacity: 0 }, { transform: `translate(${b0.x}px, ${b0.y}px)`, opacity: 1 }];
        for (let j = 1; j <= 5; j++) { const pt = q(b0, c1, neck, j / 5); kf.push({ transform: `translate(${pt.x}px, ${pt.y}px)` }); }
        for (let j = 1; j <= 6; j++) { const pt = q(neck, c2, end, j / 6); kf.push({ transform: `translate(${pt.x}px, ${pt.y}px) scale(${1 - j * 0.06})` }); }
        kf.forEach((k, j) => (k.offset = j === 0 ? 0 : j === kf.length - 1 ? 1 : Math.min(0.99, +(j === 1 ? 0.08 : j <= 6 ? 0.08 + (j - 1) * 0.07 : 0.43 + (j - 6) * 0.095).toFixed(3))));
        kf[kf.length - 1].opacity = 0.85;
        const an = d.animate(kf, { duration: reduce ? 1 : rnd(1450, 1850), delay: reduce ? 0 : rnd(0, 300), easing: "cubic-bezier(.4,.1,.4,1)", fill: "both" });
        an.onfinish = () => d.remove();
      }
    }
    // Each pebble adds to the counters exactly once, whether its dust has landed yet or not.
    function count(p) { if (p.counted || !p.gone) return; p.counted = true; goal.bin += p.g; goal.free += p.g; push(); }
    function poof(p) {
      if (reduce) return;
      const c = document.createElementNS(NS, "circle");
      c.setAttribute("cx", p.x); c.setAttribute("cy", p.y); c.setAttribute("r", p.r);
      c.setAttribute("class", "poof");
      $("#fx", jarSvg).appendChild(c);
      c.animate([{ transform: "scale(.9)", opacity: 0.75 }, { transform: "scale(1.7)", opacity: 0 }], { duration: 620, easing: "cubic-bezier(.2,.7,.3,1)" }).onfinish = () => c.remove();
    }
    function vanish(p, i, t, jp, mouth) {
      p.gone = true;
      poof(p);
      dust(p, jp, mouth);
      world.kill(i);
      $("#binLid").classList.add("open");
      setTimeout(() => { if (t !== token && auto) return; count(p); }, reduce ? 0 : 1450);
    }
    async function finish(t) {
      await sleep(reduce ? 0 : 900, t);
      closeJar();
      $("#binLid").classList.remove("open");
      focus(null);
      const top = level(), all = !safeLeft().length, got = freed();
      pebs.forEach(count);
      room(top, got > 0);
      if (all) {
        cleaned = true;
        say("Room to <span class=\"ac\">breathe</span> again", `${gb(START_FREE + got)} free of ${DISK} GB · everything went to the Trash`);
        setBtn("Cleaned", false);
        $("#nT").textContent = `Freed ${gb(got)}`; $("#nS").textContent = `${pebs.filter((p) => p.gone).length} things moved to the Trash`;
        await sleep(300, t);
        notice.classList.add("in");
      } else if (got) {
        say("Your Mac is <span class=\"ac\">almost full</span>", `${gb(got)} in the Trash · ${gb(safeGB())} more is safe to clean`);
        setBtn(`Free up ${gb(safeGB())}`);
      } else {
        say(null, `Found ${gb(SAFE_GB)} that's safe to clean · drag anything else to the Trash yourself`);
        setBtn(`Free up ${gb(SAFE_GB)}`);
      }
    }
    function scheduleFinish(t) {
      clearTimeout(scheduleFinish.timer);
      scheduleFinish.timer = setTimeout(() => { if (t === token && !busy && !hold) until(t, () => world.quiet).then(() => finish(t)).catch(() => {}); }, 400);
    }

    // ---- Grab a pebble: drag it to the Trash, or drop it back into the jar ----
    const heldSvg = $("#heldSvg");
    let down = null, hold = null;
    const cbPt = (e) => { const r = cboard.getBoundingClientRect(), k = cboard.offsetWidth / r.width; return { x: (e.clientX - r.left) * k, y: (e.clientY - r.top) * k }; };
    const binBox = () => boxIn($("#binSvg"), cboard);
    const overBin = (x, y) => { const b = binBox(); return x > b.x - 24 && x < b.x + b.w + 24 && y > b.y - 40 && y < b.y + b.h; };
    const movable = (p) => !!KIND[p.k].tag && p.known;
    function refuse(p) {
      p.pin.animate([{ transform: "rotate(0)" }, { transform: "rotate(-8deg)" }, { transform: "rotate(7deg)" }, { transform: "rotate(-4deg)" }, { transform: "rotate(0)" }], { duration: 480, easing: "ease-in-out" });
      showTip(p, !p.known ? "Ask what it is first." : KIND[p.k].grp === "o" ? "Kipple never touches these." : "This is yours. Kipple leaves it alone.");
      clearTimeout(refuse.timer); refuse.timer = setTimeout(() => tip.classList.remove("on"), 2200);
    }
    function grab(e, p, i) {
      if (act !== "clean" || p.gone || !world.alive[i] || (e.button || 0) > 0) return;
      e.preventDefault();
      if (!auto && cam.z > 1) back(420);
      down = { p, i, x: e.clientX, y: e.clientY };
    }
    function beginHold(p, i, pt) {
      if (!snapped) snapshot();
      tip.classList.remove("on"); notice.classList.remove("in");
      jarSvg.classList.remove("hovering"); pebs.forEach((q) => q.el.classList.remove("hot"));
      const el = p.el.cloneNode(true);
      el.classList.add("hot");
      el.removeAttribute("transform"); el.style.display = ""; el.classList.add("lifted");
      heldSvg.appendChild(el);
      hold = { p, i, el, x: pt.x, y: pt.y };
      p.held = true;
      world.kill(i); runWorld(1.3);
      $("#lid", jarSvg).setAttribute("class", "open");
      $("#binLid").classList.add("open");
      moveHold(pt.x, pt.y);
    }
    function moveHold(x, y) {
      hold.x = x; hold.y = y;
      hold.el.setAttribute("transform", `translate(${x.toFixed(1)} ${y.toFixed(1)})`);
      $("#binSvg").classList.toggle("target", overBin(x, y));
    }
    function dropHold(t) {
      const { p, i, el, x, y } = hold;
      hold = null; p.held = false;
      $("#binSvg").classList.remove("target");
      if (overBin(x, y)) {
        el.remove();
        p.gone = true;
        const b = binBox(), mouth = { x: b.x + 60, y: b.y + 44 };
        crumble(p, x, y, mouth);
        setTimeout(() => count(p), reduce ? 0 : 650);
      } else {
        // Missed: it falls back in through the neck.
        const jp = boxIn(jarSvg, cboard), nx = Math.min(277 - p.r, Math.max(103 + p.r, x - jp.x));
        el.animate([{ transform: `translate(${x}px, ${y}px)` }, { transform: `translate(${jp.x + nx}px, ${jp.y + 10}px)` }], { duration: 260, easing: "ease-in" }).onfinish = () => {
          el.remove();
          world.put(i, nx, 10); world.list[i].py = 10 - 2; runWorld(1.3);
        };
      }
      scheduleFinish(t);
    }
    // Pebble crumbles straight down into the bin.
    function crumble(p, x, y, mouth) {
      const K = KIND[p.k], n = Math.min(44, Math.round(14 + p.r * 1.1));
      for (let j = 0; j < n; j++) {
        const d = document.createElement("i");
        d.className = "dust" + (Math.random() < 0.12 ? " glow" : "");
        const sz = rnd(2, 4.8);
        d.style.width = d.style.height = sz + "px";
        d.style.background = Math.random() < 0.5 ? K.c : K.d;
        cboard.appendChild(d);
        const a = rnd(0, Math.PI * 2), rr = Math.sqrt(Math.random()) * p.r * 0.85;
        const s0 = { x: x + Math.cos(a) * rr, y: y + Math.sin(a) * rr }, end = { x: mouth.x + rnd(-20, 20), y: mouth.y + rnd(0, 10) };
        const mid = { x: (s0.x + end.x) / 2 + Math.cos(a) * 14, y: Math.min(s0.y, end.y) - rnd(6, 24) };
        d.animate([{ transform: `translate(${s0.x}px, ${s0.y}px)`, opacity: 1 }, { transform: `translate(${mid.x}px, ${mid.y}px)`, offset: 0.45 }, { transform: `translate(${end.x}px, ${end.y}px) scale(.6)`, opacity: 0.85 }],
          { duration: reduce ? 1 : rnd(520, 820), delay: reduce ? 0 : rnd(0, 120), easing: "cubic-bezier(.45,.05,.55,1)", fill: "both" }).onfinish = () => d.remove();
      }
    }
    addEventListener("pointermove", (e) => {
      if (!down) return;
      if (!hold) {
        if (Math.hypot(e.clientX - down.x, e.clientY - down.y) < 5) return;
        if (!movable(down.p)) { refuse(down.p); down = null; return; }
        takeOver();
        beginHold(down.p, down.i, cbPt(e));
      }
      const pt = cbPt(e);
      moveHold(pt.x, pt.y);
    });
    addEventListener("pointerup", () => {
      if (!down) return;
      const d = down; down = null;
      if (hold) { dropHold(token); return; }
      if (!d.p.known) askOne(d.p);
      else if (KIND[d.p.k].tag === "s") pick(d.p, d.i);
      else if (KIND[d.p.k].tag === "l") { showTip(d.p); clearTimeout(refuse.timer); refuse.timer = setTimeout(() => tip.classList.remove("on"), 2600); }
      else refuse(d.p);
    });

    // Click a safe pebble to clean just that one.
    function pick(p, i) {
      if (act !== "clean" || !p.known || KIND[p.k].tag !== "s" || p.gone || !world.alive[i]) return;
      takeOver();
      const t = token, jp = boxIn(jarSvg, cboard), bp = boxIn($("#binSvg"), cboard), mouth = { x: bp.x + 60, y: bp.y + 44 };
      if (!snapped) snapshot();
      tip.classList.remove("on");
      notice.classList.remove("in");
      flash(p, 0.95, true);
      setTimeout(() => {
        if (t !== token) return;
        vanish(p, i, t, jp, mouth);
        runWorld(1.45);
        scheduleFinish(t);
      }, reduce ? 0 : 240);
    }
    async function undoClean(t) {
      notice.classList.remove("in");
      say(null, "Putting everything back…", true);
      room(476, false);
      goal.free = START_FREE; goal.bin = 0; push();
      stopWorld();
      if (!snapped) snapshot();
      const from = pebs.map((p) => [p.x, p.y]), back = new Set();
      pebs.forEach((p, i) => {
        if (!p.gone) return;
        p.gone = p.counted = false; back.add(p); p.x = p.hx; p.y = p.hy; world.put(i, p.hx, p.hy);
        p.pin.getAnimations().forEach((an) => an.cancel());
        p.pin.animate([{ transform: "scale(.2)", opacity: 0 }, { transform: "scale(1)", opacity: 1 }], { duration: 560, delay: rnd(150, 520), easing: "cubic-bezier(.3,1.4,.5,1)", fill: "backwards" });
      });
      await tween(0, 1, reduce ? 1 : 820, (k) => {
        pebs.forEach((p, i) => { if (!back.has(p) && world.alive[i]) { p.x = from[i][0] + (p.hx - from[i][0]) * k; p.y = from[i][1] + (p.hy - from[i][1]) * k; } });
        draw();
      });
      pebs.forEach((p, i) => world.put(i, p.hx, p.hy));
      draw(); level();
      cleaned = false;
      setAct("clean");
      say(null, `Found ${gb(SAFE_GB)} that's safe to clean · drag anything else to the Trash yourself`);
    }

    // ---- Act 2 ----
    const placeFile = (f, x, y, r = 0, sc = 1) => (f.el.style.transform = `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px) rotate(${r.toFixed(1)}deg) scale(${sc})`);
    function buildPile() {
      sortedNow = false;
      FILES.forEach((f) => {
        f.el.getAnimations().forEach((an) => an.cancel());
        f.el.className = "df"; f.el.style.display = ""; f.home = null;
        placeFile(f, f.x0, f.y0, f.r0);
      });
      FOLDERS.forEach((fo) => { fo.items = []; if (fo.in) fo.in.replaceChildren(); $(".fc", fo.el).textContent = "Empty"; fo.el.classList.remove("has", "open"); });
      $("#deskDone").classList.remove("in");
      $("#sbCount").textContent = TOTAL;
      stip.classList.remove("on");
      if (act === "sort") setAct("sort");
    }
    // Tooltips: what Kipple read, and where it goes.
    function tipAt(x, y, html) {
      stip.innerHTML = html;
      stip.style.left = Math.max(140, Math.min(board.offsetWidth - 140, x)) + "px"; stip.style.top = y + "px";
      stip.classList.add("on");
    }
    function fileTip(f, on) {
      if (!on || f.el.classList.contains("fly")) return stip.classList.remove("on");
      const fo = FID[f.f], read = f.el.classList.contains("read");
      tipAt(f.x0 + 46, f.y0 + 2, `<span class="tl" style="--ac:${fo.d};--bg:${fo.c}"><svg><use href="#i-fold"/></svg></span>
        <span class="tx"><b>${read ? f.n : f.o}</b><small>${f.m}</small><span class="tg s">Goes to ${fo.name}</span><em>${!read ? "Kipple reads it on your Mac, then names it and puts it away." : f.n === f.o ? "Its name was already clear." : `Was ${f.o}`}</em></span>`);
    }
    function folderTip(fo, on) {
      fo.el.classList.toggle("open", on && fo.items.length > 0);
      if (!on || !fo.items.length) return stip.classList.remove("on");
      const p = boxIn(fo.el, board), list = fo.items.slice(0, 4).map((f) => f.n.replace(/\.(\w+)$/, "")).join("<br>") + (fo.items.length > 4 ? `<br>and ${fo.items.length - 4} more` : "");
      tipAt(p.x + p.w / 2, p.y - 18, `<span class="tl" style="--ac:${fo.d};--bg:${fo.c}"><svg><use href="#i-fold"/></svg></span>
        <span class="tx"><b>${fo.name}</b><small>${fo.items.length} files</small><em>${list}</em></span>`);
    }
    // A file lands in its folder: a little copy drops in behind the front, its top peeking out.
    function file(f, fo) {
      fo.items.push(f); f.home = fo;
      $(".fc", fo.el).textContent = `${fo.items.length} file${fo.items.length > 1 ? "s" : ""}`;
      fo.el.classList.add("has");
      fo.el.animate([{ transform: "none" }, { transform: "translateY(-3px) scale(1.06)" }, { transform: "none" }], { duration: 420, easing: "cubic-bezier(.3,1.5,.5,1)" });
      const n = fo.items.length - 1, w = f.dt.offsetWidth, h = f.dt.offsetHeight, sc = Math.min(0.62, 52 / w);
      const pp = document.createElement("div");
      pp.className = "pp";
      pp.style.left = (48 - (w * sc) / 2 + ((n % 3) - 1) * 9).toFixed(1) + "px";
      pp.style.top = (8 + (n % 2) * 3 + Math.max(0, 3 - n) * 2).toFixed(1) + "px";
      pp.style.setProperty("--r", ((n % 2 ? 1 : -1) * (2 + (n % 3) * 2)) + "deg");
      pp.style.setProperty("--d", (n * 0.03).toFixed(2) + "s");
      pp.style.width = w * sc + "px"; pp.style.height = h * sc + "px";
      const dt = f.dt.cloneNode(true);
      dt.style.transform = `scale(${sc})`;
      pp.appendChild(dt);
      fo.in.appendChild(pp);
      pp.animate([{ transform: "translateY(-26px) rotate(var(--r))", opacity: 0.6 }, { transform: "translateY(0) rotate(var(--r))", opacity: 1 }], { duration: 380, easing: "cubic-bezier(.3,1.3,.5,1)" });
    }
    function flight(f, from, to, ms, delay, endScale) {
      const c = { x: (from.x + to.x) / 2 + rnd(-30, 30), y: Math.min(from.y, to.y) - rnd(50, 110) };
      const kf = [];
      for (let j = 0; j <= 10; j++) {
        const t = j / 10, x = (1 - t) * (1 - t) * from.x + 2 * (1 - t) * t * c.x + t * t * to.x, y = (1 - t) * (1 - t) * from.y + 2 * (1 - t) * t * c.y + t * t * to.y;
        kf.push({ transform: `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px) rotate(${(from.r * (1 - t) + to.r * t).toFixed(1)}deg) scale(${(from.s + (to.s - from.s) * t + Math.sin(t * Math.PI) * 0.08).toFixed(3)})` });
      }
      return f.el.animate(kf, { duration: reduce ? 1 : ms, delay: reduce ? 0 : delay, easing: "cubic-bezier(.45,.05,.35,1)", fill: "both" });
    }
    async function undoSort(t) {
      notice.classList.remove("in");
      say(null, "Putting everything back…", true);
      $("#deskDone").classList.remove("in");
      FOLDERS.forEach((fo) => { fo.el.classList.remove("open"); if (fo.in) $$(".pp", fo.in).forEach((pp, i) => pp.animate([{ opacity: 1 }, { opacity: 0, transform: "translateY(-20px)" }], { duration: 260, delay: i * 30, fill: "forwards" })); });
      tween(free, sortBase, 900, setFree);
      FILES.slice().sort((a, b) => a.order - b.order).forEach((f, i) => {
        const fo = f.home || FID[f.f], p = boxIn(fo.el, board), k = p.w / 96;
        f.el.style.display = "";
        f.el.classList.remove("read", "lift");
        flight(f, { x: p.x + p.w / 2 - 46, y: p.y + 12 * k - 34, r: 0, s: 0.5 * k }, { x: f.x0, y: f.y0, r: f.r0, s: 1 }, 760, 200 + i * 28, 1).onfinish = () => { if (t === token) f.el.classList.remove("fly"); };
      });
      await sleep(200 + TOTAL * 28 + 900, t);
      buildPile();
      setAct("sort");
    }

    // Cursor
    const ring = () => { cursor.classList.remove("click"); void cursor.offsetWidth; cursor.classList.add("click"); };
    class Stop extends Error {}
    const sleep = (ms, t) => new Promise((res, rej) => setTimeout(() => (t !== token ? rej(new Stop()) : res()), reduce ? 0 : ms));

    // ---- The demo: a jar nobody understands, the camera goes in, Kipple's AI names it, what's safe flies out. ----
    const jarAt = () => boxIn(jarSvg, cboard), aiStones = () => pebs.filter((p, i) => KIND[p.k].by && world.alive[i]);
    const SPARK = `<svg class="sp"><use href="#i-sparkle"/></svg>`;
    // The headline: old words leave, new ones rise. While the camera is close it stands big above the jar.
    const cap = document.createElement("div");
    cap.className = "cap"; cap.setAttribute("aria-hidden", "true"); ui.after(cap);
    function title(html, line, busy = false) {
      if (h4.innerHTML !== html) {
        h4.innerHTML = html;
        h4.animate([{ opacity: 0, transform: "translateY(9px)" }, { opacity: 1, transform: "none" }], { duration: 340, easing: ease });
        const s = document.createElement("span"); s.innerHTML = html;
        [...cap.children].forEach((o) => { o.animate([{ opacity: 1, transform: "none" }, { opacity: 0, transform: "translateY(-12px)" }], { duration: 170, fill: "forwards", easing: "ease-in" }).onfinish = () => o.remove(); });
        cap.append(s);
        s.animate([{ opacity: 0, transform: "translateY(14px) scale(.98)" }, { opacity: 1, transform: "none" }], { duration: 420, delay: 90, fill: "backwards", easing: "cubic-bezier(.2,1.1,.3,1)" });
      }
      status.textContent = line; dot.classList.toggle("busy", busy);
    }
    const T_MAC = `This is <span class="ac">your Mac</span>`, T_THIS = `What is <span class="ac">all this?</span>`, T_AI = `Kipple's <span class="ai">AI</span> knows.`, T_SAFE = () => `<span class="ac">${gb(safeGB())}</span> can safely go.`, T_ROOM = `Room to <span class="ac">breathe</span> again`;

    // ---- the camera ----
    const cam = { z: 1, x: 0, y: 0 };
    function camTf(z, cx, cy) {
      const W = compact ? 640 : 1200, H = compact ? 720 : 760, k = screen.clientWidth / W;
      const x = Math.max(W / 2 / z, Math.min(W - W / 2 / z, cx)), y = Math.max(H / 2 / z, Math.min(H - H / 2 / z, cy));
      return `translate(${((W / 2 - x * z) * k).toFixed(2)}px, ${((H / 2 - y * z) * k).toFixed(2)}px) scale(${(k * z).toFixed(5)})`;
    }
    function look(z, cx = 600, cy = 380, ms = 900, curve = "cubic-bezier(.5,.02,.14,1)") {
      const from = camTf(cam.z, cam.x, cam.y), to = camTf(z, cx, cy);
      Object.assign(cam, { z, x: cx, y: cy });
      ui.style.transform = to;
      clip.classList.toggle("close", z > 1.05);
      if (ms && !reduce) ui.animate([{ transform: from }, { transform: to }], { duration: ms, easing: curve });
    }
    fitCam = () => camTf(cam.z, cam.x, cam.y);
    const jarView = (z, dy = 0, ms, dx = 0) => { const p = posIn(jarBox, ui); if (compact) look(z < 1.3 ? 1 : 1 + (z - 1) * 0.17, 640, p.y + 250 + dy, ms); else look(z, p.x + 190 + dx, p.y + 250 + dy, ms); }; // phones: a small step in, names stay whole

    // ---- the light: one ring that goes over everything; what it touches gets its colour ----
    function shine(from, ms = 820) {
      const w = document.createElement("i");
      w.className = "wave"; w.style.left = from.x + "px"; w.style.top = from.y + "px";
      cboard.append(w);
      w.animate([{ transform: "translate(-50%,-50%) scale(.02)", opacity: 1 }, { opacity: 1, offset: 0.6 }, { transform: "translate(-50%,-50%) scale(1)", opacity: 0 }], { duration: reduce ? 1 : ms, easing: "linear" }).onfinish = () => w.remove();
      return (x, y) => (Math.hypot(x - from.x, y - from.y) / 1000) * ms; // when the light gets there
    }
    function pop(p, k = 1.24) {
      p.pin.animate([{ transform: "scale(1)" }, { transform: `scale(${k})`, offset: 0.3 }, { transform: "scale(.96)", offset: 0.62 }, { transform: "scale(1)" }], { duration: 480, easing: "ease-out" });
    }
    function learn(p, k) { reveal(p, true); $(".fl", p.el).animate([{ opacity: 0.85 }, { opacity: 0 }], { duration: 420, easing: "ease-out" }); pop(p, k); }

    // ---- name tags beside the jar: first the raw name, then what it is ----
    const tags = document.createElement("div"); tags.className = "aitags"; cboard.append(tags);
    let TAGS = [];
    function tagsIn() {
      const jp = jarAt(), list = aiStones().sort((a, b) => a.y - b.y), GAP = 58, LOW = compact ? 452 : 420;
      const ys = list.map((p) => Math.min(LOW, jp.y + p.y));
      for (let j = ys.length - 2; j >= 0; j--) ys[j] = Math.min(ys[j], ys[j + 1] - GAP);
      tags.replaceChildren(); tags.classList.remove("out");
      TAGS = list.map((p, j) => {
        const K = KIND[p.k], el = document.createElement("div"); el.className = "aitag";
        el.style.top = ys[j] + "px"; el.style.left = jp.x + (compact ? 268 : 394) + "px";
        el.innerHTML = `<span class="raw">${K.raw}</span><span class="ans">${SPARK}<b>${K.name}</b><small>${gb(p.g)}</small></span>`;
        el.style.setProperty("--d", (j * 0.06).toFixed(2) + "s");
        tags.append(el);
        return { p, el };
      });
      requestAnimationFrame(() => requestAnimationFrame(() => tags.classList.add("in")));
    }
    const tagsOut = () => { tags.classList.remove("in"); tags.classList.add("out"); if (jarSvg.dataset.focus === "ai") focus(null); };
    // The lid comes back from just above the jar, never across the headline.
    const shutJar = () => { const lid = $("#lid", jarSvg); if (lid.classList.contains("blown")) { lid.style.transition = "none"; lid.setAttribute("class", "off"); void lid.getBoundingClientRect(); lid.style.transition = ""; } closeJar(); };

    /** The AI looks at everything. */
    async function know(t) {
      if (asked) return;
      if (!snapped) snapshot();
      if (!TAGS.length || !tags.classList.contains("in")) tagsIn();
      const jp = jarAt(), at = shine({ x: jp.x + 190, y: jp.y + 270 });
      title(T_AI, "It only gets a short description of each folder, never your files", true);
      setAi("Asking…", false);
      let end = 0;
      pebs.forEach((p, i) => {
        if (!world.alive[i]) return;
        const ms = at(jp.x + p.x, jp.y + p.y); end = Math.max(end, ms);
        const tag = TAGS.find((q) => q.p === p);
        setTimeout(() => {
          if (t !== token) return;
          if (p.known) pop(p, 1.05); else learn(p, KIND[p.k].by ? 1.34 : 1.2);
          if (tag) tag.el.classList.add("on");
        }, reduce ? 0 : ms);
      });
      await sleep(end + 60, t);
      pebs.forEach((p) => reveal(p, true));
      TAGS.forEach((q) => q.el.classList.add("on"));
      scanned = asked = true; setAi("AI analysis", false);
      jkey.classList.add("scanned", "asked"); jarSvg.classList.add("scanned");
      dot.classList.remove("busy");
      setTimeout(() => { if (t === token && tags.classList.contains("in")) focus("ai"); }, 260);
    }

    // ---- stones that can go fly out of the jar, over the rim, into the Trash ----
    const mouthAt = () => { const b = boxIn($("#binSvg"), cboard), k = b.w / 120; return { x: b.x + 60 * k, y: b.y + 50 * k }; };
    function flyOut(p, i, end) {
      const jp = jarAt(), r = p.r + 6, a = { x: jp.x + p.x, y: jp.y + p.y }, neck = { x: jp.x + 190 + Math.max(-60, Math.min(60, (p.x - 190) * 0.5)), y: jp.y + 2 - rnd(0, 20) };
      const el = document.createElement("div"); el.className = "fs"; el.style.width = el.style.height = r * 2 + "px"; el.style.margin = `${-r}px 0 0 ${-r}px`;
      el.innerHTML = `<svg viewBox="${-r} ${-r} ${r * 2} ${r * 2}" width="${r * 2}" height="${r * 2}"><g class="pb known"></g></svg>`;
      const c = p.pin.cloneNode(true); c.getAnimations?.().forEach((x) => x.cancel()); $("g", el).append(c); cboard.append(el);
      p.gone = true; world.kill(i);
      const kf = [], N = 14, s1 = Math.min(0.62, 15 / p.r), turn = rnd(-1, 1) * 200, up = 0.42;
      const over = { x: (neck.x + end.x) / 2, y: Math.min(neck.y, end.y) - 34 };
      for (let j = 0; j <= N; j++) {
        const u = j / N; let x, y;
        if (u < up) { const v = u / up, e = v * v * (3 - 2 * v); x = a.x + (neck.x - a.x) * e; y = a.y + (neck.y - a.y) * e; }
        else { const v = (u - up) / (1 - up); x = (1 - v) * (1 - v) * neck.x + 2 * (1 - v) * v * over.x + v * v * end.x; y = (1 - v) * (1 - v) * neck.y + 2 * (1 - v) * v * over.y + v * v * end.y; }
        const sc = u < up ? 1 : 1 + (s1 - 1) * Math.pow((u - up) / (1 - up), 1.4);
        kf.push({ transform: `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px) rotate(${(turn * u).toFixed(1)}deg) scale(${sc.toFixed(3)})` });
      }
      $("#binLid").classList.add("open");
      el.animate(kf, { duration: reduce ? 1 : 640, easing: "cubic-bezier(.4,.12,.6,.95)", fill: "both" }).onfinish = () => {
        el.remove(); count(p);
        const bin = $("#binSvg"); bin.animate([{ transform: "scale(1)" }, { transform: "scale(1.05,.93)", offset: 0.3 }, { transform: "scale(.98,1.03)", offset: 0.65 }, { transform: "scale(1)" }], { duration: 240, easing: "ease-out" });
      };
    }
    async function openJar(t) {
      if (!reduce) jarBox.animate([0, -3, 3.5, -4, 4, -3, 0].map((x) => ({ transform: `translateX(${x}px) rotate(${x * 0.25}deg)` })), { duration: 260, easing: "linear" });
      await sleep(210, t);
      const lid = $("#lid", jarSvg); lid.setAttribute("class", "off blown");
      jarBox.animate([{ transform: "none" }, { transform: "translateY(5px) scale(1.025,.97)", offset: 0.3 }, { transform: "none" }], { duration: 320, easing: "ease-out" });
    }
    async function letGo(t) {
      if (!asked) { await know(t); await sleep(900, t); }
      const safe = pebs.map((p, i) => [p, i]).filter(([p, i]) => KIND[p.k].tag === "s" && !p.gone && world.alive[i]).sort((a, b) => a[0].y - b[0].y);
      if (!safe.length) return;
      if (!snapped) snapshot();
      tip.classList.remove("on"); tagsOut();
      title(T_SAFE(), "Everything goes to the Trash first, with Put Back", true); setBtn("Cleaning…", false); focus("s");
      await openJar(t);
      const end = mouthAt(), STEP = 52;
      safe.forEach(([p, i], n) => setTimeout(() => { if (t !== token && !p.gone) return; if (!p.gone) flyOut(p, i, { x: end.x + rnd(-10, 10), y: end.y }); }, reduce ? 0 : n * STEP));
      await sleep(180, t); runWorld(1.7);
      await sleep(safe.length * STEP + 560, t);
      if (!reduce) await until(t, () => world.quiet); else fastForward();
      pebs.forEach(count);
      shutJar(); $("#binLid").classList.remove("open"); focus(null);
      cleaned = true;
      title(T_ROOM, `${gb(START_FREE + freed())} free of ${DISK} GB`);
      setBtn("Cleaned", false);
      $("#cfree").animate([{ transform: "scale(1)" }, { transform: "scale(1.09)", offset: 0.35 }, { transform: "scale(1)" }], { duration: 520, easing: "ease-out" });
      $("#nT").textContent = `Freed ${gb(freed())}`; $("#nS").textContent = `${pebs.filter((p) => p.gone).length} things moved to the Trash`;
    }

    // ---- Downloads: the light goes over the pile, every file gets its name, then all go home at once ----
    async function tidy(t) {
      if (sortedNow) return;
      stip.classList.remove("on"); setBtn("Sorting…", false);
      sortBase = snapped ? jarFree() : START_FREE; setFree(sortBase);
      title(`Kipple's <span class="ai">AI</span> reads them.`, "On your Mac. Your files never leave it.", true);
      const from = { x: 467, y: 150 }, w = document.createElement("i");
      w.className = "wave"; w.style.left = from.x + "px"; w.style.top = from.y + "px"; board.append(w);
      w.animate([{ transform: "translate(-50%,-50%) scale(.02)", opacity: 1 }, { opacity: 1, offset: 0.55 }, { transform: "translate(-50%,-50%) scale(1)", opacity: 0 }], { duration: reduce ? 1 : 900, easing: "linear" }).onfinish = () => w.remove();
      const PAIR = [["IMG_4240.HEIC", "Beach, 4 November"], ["document (3).pdf", "Lisbon rental contract"], ["Screenshot 2026-11-13…", "Flight status"]];
      const box = document.createElement("div"); box.className = "pairs"; box.innerHTML = PAIR.map(([a, b], i) => `<div class="pair" style="--i:${i}"><s>${a}</s><span>${SPARK}<b>${b}</b></span></div>`).join(""); board.append(box);
      requestAnimationFrame(() => requestAnimationFrame(() => box.classList.add("in")));
      try {
        FILES.forEach((f) => setTimeout(() => { if (t === token) f.el.classList.add("read"); }, reduce ? 0 : (Math.hypot(f.x0 + 46 - from.x, f.y0 + 40 - from.y) / 1000) * 900));
        await sleep(1750, t);
      } finally { box.classList.remove("in"); setTimeout(() => box.remove(), 260); }
      const order = FILES.slice().sort((a, b) => a.order - b.order), STEP = 24;
      title(`Every file, <span class="ac">in its place</span>`, `${TOTAL} files, each with a clear name in the right folder`);
      order.forEach((f, i) => {
        const fo = FID[f.f], p = boxIn(fo.el, board), k = p.w / 96, to = { x: p.x + p.w / 2 - 46, y: p.y + 12 * k - 34, r: 0, s: 0.5 * k };
        setTimeout(() => { if (t === token) f.el.classList.add("fly"); }, reduce ? 0 : i * STEP);
        flight(f, { x: f.x0, y: f.y0, r: f.r0, s: 1 }, to, rnd(520, 620), i * STEP, 0.5).onfinish = () => {
          if (t !== token) return;
          file(f, fo); f.el.style.display = "none";
          $("#sbCount").textContent = TOTAL - FILES.filter((q) => q.home).length || "";
        };
      });
      await sleep(TOTAL * STEP + 680, t);
      sortedNow = true; setBtn("Sorted", false); $("#deskDone").classList.add("in");
      $("#nT").textContent = `Sorted ${TOTAL} files`; $("#nS").textContent = "Named and filed by what's inside";
    }

    /** One grey stone, clicked: only that one gets its name. */
    const askOne = (p) => run(async (t) => {
      await filled(t);
      if (p.known || p.gone) return;
      if (!snapped) snapshot();
      const K = KIND[p.k];
      clearTimeout(refuse.timer); hoverOff(); tab("ask");
      title(K.by ? `Asking <span class="ai">Kipple's AI</span>…` : `Let's <span class="ac">look inside</span>…`, K.by ? "It only gets a short description of the folder, never your files" : "Kipple knows this kind by heart", true);
      if (!reduce) p.pin.animate([{ transform: "scale(1)" }, { transform: "scale(1.1) rotate(-4deg)" }, { transform: "scale(1) rotate(0)" }, { transform: "scale(1.1) rotate(4deg)" }, { transform: "scale(1)" }], { duration: 640, easing: "ease-in-out" });
      await sleep(660, t);
      learn(p, 1.3);
      title(`${K.by ? '<span class="ai">' : '<span class="ac">'}${K.name}</span>`, `${gb(p.g)} · ${K.tag === "s" ? "safe to clean" : K.grp === "o" ? "Kipple never touches these" : "yours to decide"}`);
      showTip(p);
      clearTimeout(refuse.timer); refuse.timer = setTimeout(() => tip.classList.remove("on"), 5200);
      if (!pebs.some((q) => !q.known)) { scanned = asked = true; jkey.classList.add("scanned", "asked"); jarSvg.classList.add("scanned"); }
    });

    // ---- The three steps above the screen: where the story is, and the buttons to jump there. ----
    const TABS = { ask: $("#askChip"), clean: $("#cleanChip"), sort: $("#sortChip") };
    function tab(k, ms) {
      const order = Object.keys(TABS), at = order.indexOf(k);
      order.forEach((n, i) => {
        const b = TABS[n]; b.classList.remove("run"); void b.offsetWidth;
        b.classList.toggle("on", n === k); b.classList.toggle("done", !!ms && i < at); b.setAttribute("aria-pressed", String(n === k));
        if (n === k && ms) { b.style.setProperty("--t", ms + "ms"); b.classList.add("run"); }
      });
    }

    // ---- What the buttons do. A visitor who touches the demo sees the whole window: camera back, list and Trash there. ----
    const phase = (p) => (clip.dataset.phase = p);
    // Asked by hand, the camera goes in just like in the story, and comes back by itself.
    const back = (ms = 700) => { tagsOut(); phase("list"); if (cam.z > 1) look(1, 600, 380, ms); };
    async function ask(t) {
      tab("ask"); await filled(t);
      if (cleaned || asked) { if (!cleaned) { focus("ai"); setTimeout(() => { if (t === token) focus(null); }, 2600); } return; }
      phase("ask"); jarView(1.58, 34, 800, 142); tagsIn();
      await sleep(760, t);
      await know(t);
      setTimeout(() => { if (t === token && cam.z > 1 && !cleaned && act === "clean") back(); }, 3400);
    }
    async function clean(t) { tab("clean"); phase("list"); look(1, 600, 380, 700); await filled(t); await letGo(t); }
    async function sort(t) { tab("sort"); phase("sort"); look(1, 600, 380, 500); await tidy(t); }

    // ---- the loop ----
    async function quick(el, t, ms = 420) {
      const p = posIn(el, ui), to = `translate(${p.x + p.w * 0.6}px, ${p.y + p.h * 0.6}px)`;
      cursor.style.opacity = "1";
      cursor.animate([{ transform: cursor.style.transform || "translate(760px, 420px)" }, { transform: to }], { duration: reduce ? 1 : ms, easing: "cubic-bezier(.4,0,.1,1)", fill: "forwards" });
      cursor.style.transform = to;
      await sleep(ms, t); ring(); el.classList.add("press"); await sleep(110, t); el.classList.remove("press");
    }
    const ASK_MS = 5200, CLEAN_MS = 5000, SORT_MS = 6600; // about how long each part of the story takes
    let filling = false, waiting = false; // waiting: the jar is empty and its stones haven't started to fall
    function pour() {
      waiting = false; filling = true;
      pebs.forEach((p, i) => world.at(i * 7, () => { world.drop(i); if (act === "clean") { goal.free = jarFree(); push(); } }));
      if (reduce) fastForward(); else runWorld(3.1);
    }
    async function fill(t) {
      title(T_MAC, `${DISK} GB, and it fills up`);
      setBtn(`Free up ${gb(SAFE_GB)}`, false);
      pour();
      if (!reduce) { await sleep(700, t); title(T_THIS, "152 GB of it is called System Data"); await until(t, () => world.quiet); }
      full();
    }
    function full() { filling = false; goal.free = START_FREE; push(); closeJar(); level(); setBtn(`Free up ${gb(SAFE_GB)}`); }
    // A button pressed before the stones fall, or while they do: the jar fills up first, then the button does its job.
    async function filled(t) { if (waiting) pour(); if (!filling) return; await until(t, () => world.quiet); full(); }
    async function begin(t, first) {
      tab("ask", ASK_MS);
      if (!first) { ui.classList.add("blank"); cap.classList.add("blank"); await sleep(260, t); }
      cursor.style.opacity = "0"; tags.replaceChildren(); TAGS = [];
      $$(".fs, .wave, .pairs", ui).forEach((e) => e.remove());
      ui.classList.add("snap"); setAct("clean"); emptyJar(); waiting = true; buildPile(); setAct("clean"); clip.dataset.phase = "fill";
      title(T_MAC, `${DISK} GB, and it fills up`); h4.getAnimations().forEach((a) => a.finish());
      jarView(1.2, -52, 0);
      void ui.offsetWidth; ui.classList.remove("snap", "blank"); cap.classList.remove("blank");
      if (!first) await sleep(120, t);
      await fill(t);
    }
    async function story(t) {
      phase("ask"); jarView(1.58, 34, 1000, 142); tagsIn();
      await sleep(900, t);
      await know(t);
      await sleep(1900, t);
      tab("clean", CLEAN_MS);
      tagsOut(); title(T_SAFE(), "The rest is yours to decide"); focus("s"); jarView(1.24, -56, 800);
      await sleep(820, t);
      phase("list"); look(1, 600, 380, 1150);
      await sleep(180, t);
      await letGo(t);
      await sleep(1900, t);
    }
    let first = true;
    async function play() {
      const t = ++token; auto = true; setChips();
      try {
        while (true) {
          await begin(t, first); first = false;
          await story(t);
          if (!compact) await quick(sbDown, t, 420);
          tab("sort", SORT_MS);
          setAct("sort"); phase("sort");
          title(`And <span class="ac">these names?</span>`, `${TOTAL} files called things like IMG_4240.HEIC and document (3).pdf`);
          await sleep(1000, t);
          cursor.style.opacity = "0";
          await tidy(t);
          await sleep(2200, t);
        }
      } catch (e) { if (!(e instanceof Stop)) throw e; }
    }
    function takeOver() {
      if (!auto) return;
      auto = false; token++;
      if (act === "clean") { phase("list"); tagsOut(); }
      if (cam.z > 1) look(1, 600, 380, 520);
      cursor.style.opacity = "0"; ui.classList.remove("blank"); setChips(); tab(act === "sort" ? "sort" : asked ? "clean" : "ask");
    }
    function setChips() {
      $("#playChip").classList.toggle("on", auto);
      $("span", $("#playChip")).textContent = auto ? "Playing on its own" : "Play again";
    }
    let busy = false;
    async function run(fn) { takeOver(); if (busy) return; busy = true; const t = token; try { await fn(t); } catch (e) { if (!(e instanceof Stop)) throw e; } finally { busy = false; } }
    const sorted = () => sortedNow;
    const cleanNow = () => run(async (t) => { if (act !== "clean") { setAct("clean"); await sleep(400, t); } if (cleaned) { await undoClean(t); await sleep(300, t); } await clean(t); });
    const askNow = () => run(async (t) => { if (act !== "clean") { setAct("clean"); await sleep(400, t); } await ask(t); });
    const undoable = () => pebs.some((p) => p.gone);
    const sortNow = () => run(async (t) => { if (act !== "sort") { setAct("sort"); await sleep(400, t); } if (sorted()) { await undoSort(t); await sleep(300, t); } await sort(t); });
    const undoNow = () => run(async (t) => { if (act === "clean" && undoable()) await undoClean(t); else if (act === "sort" && sorted()) await undoSort(t); });
    const actNow = () => (act === "clean" ? cleanNow() : sortNow());
    btn.addEventListener("click", actNow);
    $("#nUndo").addEventListener("click", undoNow);
    aiBtn.addEventListener("click", askNow);
    $("#askChip").addEventListener("click", askNow);
    $("#cleanChip").addEventListener("click", cleanNow);
    $("#sortChip").addEventListener("click", sortNow);
    $("#undoChip").addEventListener("click", undoNow);
    [sbStorage, sbDown].forEach((el) => el.addEventListener("click", () => run(async (t) => { setAct(el.dataset.act); if (el.dataset.act === "clean") await ask(t); })));
    $("#playChip").addEventListener("click", () => { if (reduce) cleanNow(); else if (!auto) play(); }); // reduced motion: before and after, no loop
    // The demo's keys (A, S, C, ⌘Z) only while it's on screen, never while reading the rest of the page.
    let demoVisible = false;
    new IntersectionObserver((es) => { demoVisible = es[0].isIntersecting; }, { threshold: 0.5 }).observe(clip);
    addEventListener("keydown", (e) => {
      if (!demoVisible || e.target.closest("input,textarea,a,button,summary") || e.altKey) return;
      if (!e.metaKey && !e.ctrlKey && (e.key === "s" || e.key === "S")) sortNow();
      if (!e.metaKey && !e.ctrlKey && (e.key === "c" || e.key === "C")) cleanNow();
      if (!e.metaKey && !e.ctrlKey && (e.key === "a" || e.key === "A")) askNow();
      if (e.key === "z" && (e.metaKey || e.ctrlKey)) { e.preventDefault(); undoNow(); }
    });
    emptyJar(); waiting = !reduce; buildPile(); setAct("clean");
    if (reduce) { pebs.forEach((p, i) => world.at(i * 8, () => world.drop(i))); fastForward(); jump(START_FREE, 0); closeJar(); level(); setAct("clean"); }
    $$(".kr[data-f]", jkey).forEach((r) => {
      r.addEventListener("mouseenter", () => scanned && focus(r.dataset.f));
      r.addEventListener("mouseleave", () => focus(null));
    });
    let started = false;
    // Reduced motion: no self-playing loop. The demo waits, finished, until someone presses a chip.
    if (reduce) { auto = false; setChips(); }
    new IntersectionObserver((es) => { if (es[0].isIntersecting && !started) { started = true; if (auto) play(); } }, { threshold: 0.2 }).observe(clip);
  }

  // =====================================================================
  // STEPS
  // =====================================================================
  const stepsEl = $("#stepsEl");
  if (stepsEl) nearby(stepsEl, () => {
    // 1: a small jar of grey "?" stones with a scan band.
    (() => {
      const OUT = "M96 40 L96 58 C96 74 26 78 26 112 L26 448 Q26 482 60 482 L320 482 Q354 482 354 448 L354 112 C354 78 284 74 284 58 L284 40 Z";
      const IN = "M102 44 L102 60 C102 80 32 82 32 114 L32 446 Q32 476 62 476 L318 476 Q348 476 348 446 L348 114 C348 82 278 80 278 60 L278 44 Z";
      const rng = makeRng(33), shape = makeRng(34);
      let stones = "", y = 475, row = 0;
      while (y > 190) {
        let x = 36 + (row % 2) * 18, maxR = 0;
        const rowY = y;
        while (x < 330) { const r = 30 + rng() * 18; if (x + r > 346) break; stones += miniStone("sys", r, x + r, rowY - r, shape, { q: true }); x += r * 2 + 3; maxR = Math.max(maxR, r); }
        y -= maxR * 1.7; row++;
      }
      $("#art1").innerHTML = `<defs><clipPath id="a1clip"><path d="${IN}"/></clipPath></defs><g transform="translate(61 2) scale(.36)">
        <ellipse cx="208" cy="487" rx="178" ry="13" fill="#4d3c22" opacity=".2"/>
        <path d="${OUT}" fill="rgba(238,244,240,.5)"/><g clip-path="url(#a1clip)">${stones}<rect class="scanb" x="20" y="-44" width="340" height="88" fill="url(#scanFill)"/><rect class="scanb" x="20" y="-1.5" width="340" height="3" fill="#8fdccd"/></g>
        <path d="${OUT}" fill="url(#glassBody)" stroke="rgba(70,58,40,.34)" stroke-width="4"/>
        <path d="M44 134 Q39 300 45 440" stroke="#fff" stroke-width="12" opacity=".4" fill="none" stroke-linecap="round"/>
        <rect x="86" y="10" width="208" height="36" rx="10" fill="url(#cork)"/></g>`;
    })();
    // 2: grey stones turn into what they really are.
    (() => {
      const shape = makeRng(51);
      $("#art2").innerHTML = miniStone("docker", 44, 78, 92, shape, { label: true, badge: "l", reveal: true, d: 0.2 })
        + miniStone("adobe", 36, 170, 66, shape, { label: true, badge: "s", reveal: true, d: 0.65 })
        + miniStone("wa", 31, 192, 136, shape, { label: true, badge: "l", reveal: true, d: 1.1 });
    })();
    // 3: folders on the shelf, a photo dropping in, space won back.
    (() => {
      const fold = (c, d, name, papers, drop) => `<div class="mfold">
        <svg viewBox="0 0 96 80"><path d="M6 16 Q6 9 13 9 H33 Q37.5 9 40 12.5 L42.5 16 H83 Q90 16 90 23 V73 Q90 78 85 78 H11 Q6 78 6 73 Z" fill="${d}"/></svg>
        <div class="in">${papers.map((p, i) => `<div class="pp" style="left:${20 + i * 14}px;top:${8 + (i % 2) * 3}px;--r:${i % 2 ? 4 : -5}deg">${p}</div>`).join("")}${drop || ""}</div>
        <svg viewBox="0 0 96 80"><path d="M2.5 29 Q2.5 25.5 6 25.5 H90 Q93.5 25.5 93.5 29 L90.5 74.5 Q90 78 86.5 78 H9.5 Q6 78 5.5 74.5 Z" fill="${c}"/><path d="M6 27 H90" stroke="#fff" stroke-opacity=".55" stroke-width="1.2"/></svg><em>${name}</em></div>`;
      const sm = (cls, inner = "") => `<div class="dt ${cls}" style="transform:scale(.55);transform-origin:0 0">${inner}</div>`;
      $("#art3").innerHTML = `<div class="gain"><b id="s3g">+0 GB</b><span>40 files put away · 41 GB to the Trash</span></div>
        <div class="row3">${fold("#eeb497", "#c4785d", "Pictures", [sm("photo photo-beach"), sm("photo photo-city")], `<div class="drop">${sm("photo photo-hills")}</div>`)}
          ${fold("#97b6e0", "#5a83bf", "Invoices", [sm("invoice", '<i class="bar" style="background:#3f6fd6"></i>'), sm("invoice", '<i class="bar" style="background:#e0873b"></i>')])}
          <div class="mbin"><svg viewBox="0 0 96 84"><path d="M22 24 L27 76 Q28 80 32 80 H64 Q68 80 69 76 L74 24 Z" fill="rgba(255,255,255,.6)" stroke="#8b8377" stroke-width="2.4" stroke-linejoin="round"/><path d="M39 34 L40 70 M48 34 V70 M57 34 L56 70" stroke="#8b8377" stroke-width="2" stroke-linecap="round" opacity=".26"/><ellipse cx="48" cy="24" rx="26" ry="4" fill="rgba(255,255,255,.7)" stroke="#8b8377" stroke-width="2.2"/><path d="M18 15 H78" stroke="#8b8377" stroke-width="3.2" stroke-linecap="round"/></svg><em>Trash</em></div></div>
        <div class="mshelf"></div>`;
    })();
    const steps = $$(".st2", stepsEl);
    let running = false, visible = false, gen = 0;
    const cycle = async () => {
      if (running) return; running = true;
      while (visible) {
        const g = ++gen;
        steps.forEach((st) => st.classList.remove("on", "done"));
        $("#s1n").textContent = "0"; $("#s3g").textContent = "+0 GB";
        await wait(500);
        steps[0].classList.add("on");
        tween(0, 412883, 2200, (v) => g === gen && ($("#s1n").textContent = Math.round(v).toLocaleString("en-US")));
        await wait(2700);
        steps[0].classList.replace("on", "done"); steps[1].classList.add("on");
        await wait(3000);
        steps[1].classList.replace("on", "done"); steps[2].classList.add("on");
        await wait(500);
        await tween(0, 41, 1300, (v) => g === gen && ($("#s3g").textContent = `+${Math.round(v)} GB`));
        await wait(2600);
        steps[2].classList.replace("on", "done");
        await wait(1800);
      }
      running = false;
    };
    new IntersectionObserver((es) => { visible = es[0].isIntersecting; if (visible) cycle(); }, { threshold: 0.3 }).observe(stepsEl);
  });

  // =====================================================================
  // FEATURE SCENES (each loops while visible)
  // =====================================================================
  const scenes = {
    ask(card) {
      // The list of folders Kipple doesn't know, then the AI's answers, one row at a time. The button works too.
      const rows = $$(".ar", card), b = $("#askBtn", card), lab = $("span", b);
      let pressed = null;
      b.addEventListener("click", () => pressed?.());
      return {
        reset() { card.classList.add("ask0"); rows.forEach((r) => r.classList.remove("on", "wait")); b.disabled = false; lab.textContent = "Ask AI about these"; },
        async run() {
          await Promise.race([wait(2400), new Promise((res) => (pressed = res))]);
          pressed = null;
          b.classList.add("press"); await wait(170); b.classList.remove("press");
          b.disabled = true; lab.textContent = "Asking…"; rows.forEach((r) => r.classList.add("wait"));
          await wait(1200);
          for (const r of rows) { r.classList.remove("wait"); r.classList.add("on"); await wait(620); }
          card.classList.remove("ask0"); lab.textContent = "Asked";
          await wait(8000);
        },
      };
    },
    map(card) {
      // One grey stone ("System Data, 152 GB, ?") cracks into the named things inside it.
      const P = [["docker", 31], ["phone", 28], ["renders", 14], ["os", 14], ["adobe", 11], ["xb", 8], ["wa", 7], ["mac", 3.6]];
      const wrap = $("#crack", card), svg = $("#crackSvg", card), key = $("#crackKey", card), rng = makeRng(23);
      const items = spiralPack(P.map(([k, g]) => ({ k, g, r: 8.6 * Math.sqrt(g) })), 4, 9);
      // Fit the cluster into the stage.
      const ext = Math.max(...items.map((q) => Math.max(Math.abs(q.x) + q.r, (Math.abs(q.y) + q.r) * 1.08)));
      const f = 146 / ext;
      items.forEach((q) => { q.x *= f; q.y *= f; q.r *= f; });
      const crackLines = ["M-4 -12 L-22 -40 L-14 -62 L-30 -92", "M2 -6 L30 -20 L44 -6 L78 -18", "M-2 6 L-26 22 L-34 50 L-62 64", "M4 8 L18 36 L44 50 L52 82", "M-6 -2 L-48 -4 L-70 12 L-96 8"];
      svg.innerHTML = `<defs>${stoneDefs("cg")}</defs>
        <ellipse cx="0" cy="122" rx="118" ry="9" fill="#5b4a30" opacity=".1"/>
        ${items.map((q, i) => {
          const K = KIND[q.k], s = Math.min(24, q.r * 0.72);
          return `<g class="fr" transform="translate(0 0) scale(.25)" data-x="${q.x.toFixed(1)}" data-y="${q.y.toFixed(1)}">
            <path d="${stonePath(q.r, rng)}" fill="url(#cg-${q.k})" stroke="rgba(60,48,30,.18)"/>
            <ellipse cx="${(-q.r * 0.32).toFixed(1)}" cy="${(-q.r * 0.36).toFixed(1)}" rx="${(q.r * 0.34).toFixed(1)}" ry="${(q.r * 0.18).toFixed(1)}" fill="#fff" opacity=".24"/>
            ${K.icon ? `<use class="ic" href="#${K.icon}" x="${-s / 2}" y="${-s / 2}" width="${s}" height="${s}"/>` : ""}
            ${K.tag === "l" ? `<circle class="lk" r="${(q.r + 3.5).toFixed(1)}"/>` : ""}</g>`;
        }).join("")}
        <g class="big"><path d="${stonePath(104, makeRng(4), 0.08, 11)}" fill="url(#cg-sys)" stroke="rgba(60,48,30,.2)"/>
          <ellipse cx="-34" cy="-40" rx="36" ry="18" fill="#fff" opacity=".2"/>
          <text class="t1" y="-20">System Data</text><text class="t2" y="16">152 GB</text><text class="t3" y="46">?</text>
          <g class="cracks">${crackLines.map((d) => `<path d="${d}"/>`).join("")}</g></g>`;
      key.innerHTML = items.slice().sort((a, b) => b.g - a.g).map((q, i) => {
        const K = KIND[q.k], t = K.by || K.tag || "o";
        return `<div class="cr" style="--d:${(0.45 + i * 0.07).toFixed(2)}s"><span class="kd" style="background:radial-gradient(circle at 35% 30%, ${mixHex(K.c, "#ffffff", 0.45)}, ${K.c} 60%)"></span><b>${K.name}</b><span class="g">${gb(q.g)}</span><span class="t ${t}">${t === "s" ? "Safe" : t === "ai" ? "AI" : t === "l" ? "Look" : "macOS"}</span></div>`;
      }).join("");
      const big = $(".big", svg), frs = $$(".fr", svg);
      // SVG moves use the transform attribute: CSS transforms on SVG misdraw inside a zoomed card (phones).
      const frame = (ms, fn) => new Promise((res) => { const t0 = performance.now(); const f = (now) => { const p = reduce ? 1 : Math.max(0, Math.min(1, (now - t0) / ms)); fn(p); p < 1 ? requestAnimationFrame(f) : res(); }; requestAnimationFrame(f); });
      const back = (p) => 1 + 3.04 * Math.pow(p - 1, 3) + 2.04 * Math.pow(p - 1, 2);
      let gen = 0;
      return {
        reset() {
          gen++;
          wrap.classList.remove("open", "cracking");
          big.removeAttribute("transform");
          frs.forEach((g) => g.setAttribute("transform", "translate(0 0) scale(.25)"));
        },
        async run() {
          const my = gen;
          await wait(900);
          await frame(480, (p) => my === gen && big.setAttribute("transform", `rotate(${(Math.sin(p * Math.PI * 3) * 2.6 * (1 - p)).toFixed(2)})`));
          big.removeAttribute("transform");
          wrap.classList.add("cracking");
          await wait(650);
          wrap.classList.add("open");
          frs.forEach((g, i) => setTimeout(() => frame(950, (p) => {
            if (my !== gen) return;
            const e = back(p);
            g.setAttribute("transform", `translate(${(g.dataset.x * e).toFixed(1)} ${(g.dataset.y * e).toFixed(1)}) scale(${(0.25 + 0.75 * e).toFixed(3)})`);
          }), reduce ? 0 : 50 + i * 60));
          await wait(5600);
        },
      };
    },
    invoice(card) {
      const hls = $$(".hl", card), fields = $$(".field", card), res = $(".result", card);
      return {
        reset() { hls.forEach((h) => h.classList.remove("on")); fields.forEach((f) => f.classList.remove("on")); res.classList.remove("in"); },
        async run() {
          await wait(700);
          for (let i = 0; i < 4; i++) { $$(`.hl[data-f="${i}"]`, card).forEach((h) => h.classList.add("on")); fields[i].classList.add("on"); await wait(650); }
          res.classList.add("in"); await wait(3600);
        },
      };
    },
    dups(card) {
      const wrap = $("#dups2", card), copies = $$(".vc:not(.keep)", wrap), saved = $("#saved", card), bin = $(".dbin", wrap), lid = $(".blid", bin);
      return {
        reset() { wrap.classList.remove("done"); lid.removeAttribute("transform"); copies.forEach((c) => c.getAnimations().forEach((an) => an.cancel())); saved.textContent = "+0 GB"; },
        async run() {
          await wait(1100);
          lid.setAttribute("transform", "rotate(-26 18 15)");
          const k = wrap.offsetWidth / wrap.getBoundingClientRect().width, b = bin.getBoundingClientRect();
          for (const [i, c] of [...copies].reverse().entries()) {
            const r = c.getBoundingClientRect(), base = getComputedStyle(c).transform;
            const dx = (b.left + b.width / 2 - (r.left + r.width / 2)) * k, dy = (b.top + b.height * 0.25 - (r.top + r.height / 2)) * k;
            c.animate([{ transform: base }, { transform: `translate(${dx * 0.5}px, ${dy * 0.5 - 70}px) ${base} scale(.6)`, offset: 0.5 }, { transform: `translate(${dx}px, ${dy}px) ${base} scale(.12)`, opacity: 0 }],
              { duration: 820, easing: "cubic-bezier(.45,.05,.35,1)", fill: "forwards" });
            await wait(420);
            const from = 1.8 * i;
            tween(from, from + 1.8, 500, (v) => (saved.textContent = "+" + gb(v)));
          }
          await wait(700);
          lid.removeAttribute("transform");
          wrap.classList.add("done");
          await wait(3400);
        },
      };
    },
    history(card) {
      const list = $("#hlist", card), u = $("#undoU", card);
      return {
        reset() { list.classList.remove("undone"); },
        async run() { await wait(1500); u.classList.add("press"); await wait(180); u.classList.remove("press"); list.classList.add("undone"); await wait(3400); },
      };
    },
    watch(card) {
      const f = $("#wfree", card), bar = $("#wbarI", card), btn = $("#wbtn", card), kic = $("#kic", card), panel = $("#wpanel", card);
      const set = (v) => { f.textContent = gb(v); bar.style.width = (((256 - v) / 256) * 100).toFixed(1) + "%"; const low = v < 10; panel.classList.toggle("low", low); kic.classList.toggle("low", low); };
      return {
        reset() { panel.classList.remove("ok", "warn"); set(14.2); },
        async run() {
          await wait(800);
          await tween(14.2, 6.4, 1700, set);
          panel.classList.add("warn");
          await wait(1500);
          btn.classList.add("press"); await wait(180); btn.classList.remove("press");
          panel.classList.replace("warn", "ok");
          await tween(6.4, 47.4, 1500, set);
          await wait(3200);
        },
      };
    },
    vault(card) {
      const z = $("#zero", card); let once = false;
      return { reset() {}, async run() { if (once) return wait(100000); once = true; await tween(9999, 0, 1600, (v) => (z.textContent = Math.round(v).toLocaleString("en-US"))); } };
    },
    auto(card) {
      const fly = $("#fly", card), n = $("#autoNotice", card);
      return {
        reset() { n.classList.remove("in"); fly.getAnimations().forEach((a) => a.cancel()); },
        async run() {
          await wait(700);
          fly.animate([{ opacity: 0, transform: "translate(0,-30px) rotate(-8deg)" }, { opacity: 1, transform: "translate(0,40px) rotate(-3deg)", offset: 0.3 },
            { opacity: 1, transform: "translate(0,230px) scale(.85)", offset: 0.8 }, { opacity: 0, transform: "translate(0,250px) scale(.5)" }], { duration: reduce ? 1 : 1500, easing: ease, fill: "forwards" });
          await wait(1500); n.classList.add("in"); await wait(3600);
        },
      };
    },
  };

  const fitScenes = () => {
    // Measure everything first, then change it: one layout instead of one per card.
    [...$$(".fcard .scene").map((el) => [el, (el.parentElement.clientWidth - 24) / 560]), ...$$(".desk-card").map((el) => [el, el.parentElement.clientWidth / 540])]
      .forEach(([el, k]) => el.style.setProperty("--k", Math.min(1, k).toFixed(4)));
  };
  fitScenes(); addEventListener("resize", fitScenes);
  $$("[data-scene]").forEach((card) => nearby(card, () => {
    const sc = scenes[card.dataset.scene]?.(card);
    if (!sc) return;
    let visible = false, running = false;
    const loop = async () => { if (running) return; running = true; while (visible) { sc.reset(); await wait(60); await sc.run(); } running = false; };
    new IntersectionObserver((es) => { visible = es[0].isIntersecting; if (visible) loop(); }, { threshold: 0.35 }).observe(card);
  }));
})();
