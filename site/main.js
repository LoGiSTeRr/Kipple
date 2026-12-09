/* Kipple website v2. Vanilla JS. No trackers, no cookies, no dependencies. */
(() => {
  "use strict";

  // ---- Fill in when the store and the download are live ----
  const CONFIG = { buyURL: "#pricing", downloadURL: "#pricing" };

  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
  const gb = (n) => (n >= 100 ? Math.round(n) : Math.round(n * 10) / 10) + " GB";
  const rand = (a, b) => a + Math.random() * (b - a);

  $$("[data-buy]").forEach((a) => CONFIG.buyURL !== "#pricing" && (a.href = CONFIG.buyURL));
  $$("[data-download]").forEach((a) => CONFIG.downloadURL !== "#pricing" && (a.href = CONFIG.downloadURL));

  // ---------- Paper files drifting across the sky ----------
  const flock = $("#flock");
  if (flock && !reduce) {
    for (let i = 0; i < 9; i++) {
      const b = document.createElement("i");
      b.className = "bird";
      b.style.top = rand(8, 62) + "%";
      b.style.animationDuration = rand(26, 46) + "s";
      b.style.animationDelay = -rand(0, 40) + "s";
      b.style.scale = rand(0.6, 1.1).toFixed(2);
      flock.appendChild(b);
    }
  }

  // ---------- Reveal on scroll ----------
  const io = new IntersectionObserver((es) => es.forEach((e) => {
    if (!e.isIntersecting) return;
    e.target.classList.add("in");
    io.unobserve(e.target);
    if (e.target.id === "proPlan") setTimeout(() => e.target.classList.add("lift"), reduce ? 0 : 500);
  }), { threshold: 0.15 });
  $$(".reveal").forEach((el) => io.observe(el));

  // ---------- Strip of things Kipple finds (from the app's own list) ----------
  const catColor = { developer: "#3b82f6", caches: "#f59e0b", appData: "#22c55e", backups: "#a855f7", aiModels: "#ec4899",
    games: "#ef4444", cloud: "#06b6d4", leftovers: "#a16207", photosAndMessages: "#eab308", system: "#9ca3af" };
  const culprits = window.KIPPLE_CATALOG?.culprits ?? [];
  const pill = (c) => `<span class="pill"><i style="background:${catColor[c.category] || "#888"}"></i>${esc(c.name)}</span>`;
  const half = Math.ceil(culprits.length / 2);
  const lane1 = $("#lane1"), lane2 = $("#lane2");
  if (lane1) {
    const a = culprits.slice(0, half).map(pill).join(""), b = culprits.slice(half).map(pill).join("");
    lane1.innerHTML = a + a;
    lane2.innerHTML = b + b;
  }

  // =====================================================================
  // THE SELF-PLAYING WINDOW
  // =====================================================================
  const win = $(".window"), stage = $("#stage");
  if (!win || !stage) return;
  const cursor = $("#cursor"), notif = $("#notif");
  win.appendChild(cursor); // the cursor can travel over the sidebar too

  const views = { space: $("#vSpace"), tidy: $("#vTidy"), history: $("#vHistory") };
  const TOTAL = 494;
  const CATS = [
    { id: "caches", gb: 154, color: "#f59e0b" }, { id: "photos", gb: 112, color: "#eab308" }, { id: "backups", gb: 86, color: "#a855f7" },
    { id: "apps", gb: 45, color: "#22c55e" }, { id: "dev", gb: 44, color: "#3b82f6" }, { id: "other", gb: 41, color: "#6366f1" },
  ];
  const TILES = [
    { n: "Adobe video previews", v: 139, c: "#f59e0b", t: "Safe", safe: true },
    { n: "Photos library", v: 88, c: "#eab308", t: "Guide" },
    { n: "iPhone backups", v: 86, c: "#a855f7", t: "Review" },
    { n: "Docker disk", v: 31, c: "#22c55e", t: "Review" },
    { n: "Xcode build files", v: 20.4, c: "#3b82f6", t: "Safe", safe: true },
    { n: "Old macOS installer", v: 14.8, c: "#a16207", t: "Safe", safe: true },
    { n: "App caches", v: 13.4, c: "#fb923c", t: "Safe", safe: true },
    { n: "AI models", v: 12, c: "#ec4899", t: "Review" },
    { n: "Wallpaper videos", v: 8, c: "#94a3b8", t: "Safe", safe: true },
    { n: "Logs", v: 3, c: "#64748b", t: "Safe", safe: true },
  ];
  const FILES = [
    ["168623.pdf", "Kitepost invoice $1,511.52 2026-10-09.pdf", "Invoices", "PDF"],
    ["document (20).pdf", "Western Power bill £84.20 2026-10-29.pdf", "Invoices", "PDF"],
    ["Receipt_9217889.pdf", "ZipRide receipt €27.75 2026-11-02.pdf", "Receipts", "PDF"],
    ["document.pdf", "Indus Airways ticket 2026-11-16.pdf", "Travel", "PDF"],
    ["IMG_4240.HEIC", "Photo 2026-11-04 at 19.22.HEIC", "Pictures", "HEIC"],
    ["scan0004.pdf", "Booking.com hotel 2026-12-01.pdf", "Travel", "PDF"],
    ["Notion-3.12.0.dmg", null, "Installers", "DMG"],
    ["Screenshot 2026-11-28.png", null, "Screenshots", "PNG"],
    ["IMG_4251.JPG", "Photo 2026-11-05 at 08.10.JPG", "Pictures", "JPG"],
  ];
  const FOLDERS = ["Invoices", "Receipts", "Travel", "Pictures", "Installers", "Screenshots"];

  // ---- Run control: any user click stops the autoplay ("take over") ----
  let token = 0, auto = true;
  class Abort extends Error {}
  const sleep = (ms, t) => new Promise((res, rej) => setTimeout(() => (t !== token ? rej(new Abort()) : res()), reduce ? Math.min(ms, 60) : ms));

  // ---- Cursor ----
  function point(el) {
    const w = win.getBoundingClientRect(), r = el.getBoundingClientRect();
    return [r.left - w.left + r.width * 0.55, r.top - w.top + r.height * 0.55];
  }
  async function moveTo(el, t) {
    const [x, y] = point(el);
    cursor.style.opacity = "1";
    cursor.style.transform = `translate(${x}px, ${y}px)`;
    await sleep(950, t);
  }
  async function click(el, t) {
    await moveTo(el, t);
    cursor.classList.remove("click"); void cursor.offsetWidth; cursor.classList.add("click");
    el.classList.add("press");
    await sleep(160, t);
    el.classList.remove("press");
  }

  function show(view) {
    Object.entries(views).forEach(([k, v]) => v.classList.toggle("off", k !== view));
    $$(".side .it").forEach((it) => it.classList.toggle("on", it.dataset.view === view));
    $$(".controls [data-jump]").forEach((k) => k.classList.toggle("on", !auto && k.dataset.jump === view));
  }

  // ---- Storage: bar + treemap ----
  const bar = $("#bar"), map = $("#map"), freeEl = $("#free"), trash = $("#trash");
  let free = 6.4;
  function setFree(v) {
    free = v;
    freeEl.textContent = gb(v) + " free";
    freeEl.classList.toggle("low", v < 10);
  }
  function countFree(to, ms) {
    const from = free, start = performance.now();
    return new Promise((res) => {
      const tick = (now) => {
        const p = Math.min(1, (now - start) / (reduce ? 1 : ms));
        setFree(from + (to - from) * (1 - Math.pow(1 - p, 3)));
        p < 1 ? requestAnimationFrame(tick) : res();
      };
      requestAnimationFrame(tick);
    });
  }

  function squarify(items, W, H) {
    const total = items.reduce((a, b) => a + b.v, 0);
    let nodes = items.map((it) => ({ ...it, a: (it.v / total) * W * H }));
    const rect = { x: 0, y: 0, w: W, h: H }, out = [];
    const worst = (row, side) => {
      const s = row.reduce((a, b) => a + b.a, 0), mx = Math.max(...row.map((r) => r.a)), mn = Math.min(...row.map((r) => r.a));
      return Math.max((side * side * mx) / (s * s), (s * s) / (side * side * mn));
    };
    const lay = (row) => {
      const s = row.reduce((a, b) => a + b.a, 0);
      if (rect.w >= rect.h) {
        const cw = s / rect.h; let y = rect.y;
        row.forEach((r) => { const h = r.a / cw; out.push({ ...r, x: rect.x, y, w: cw, h }); y += h; });
        rect.x += cw; rect.w -= cw;
      } else {
        const rh = s / rect.w; let x = rect.x;
        row.forEach((r) => { const w = r.a / rh; out.push({ ...r, x, y: rect.y, w, h: rh }); x += w; });
        rect.y += rh; rect.h -= rh;
      }
    };
    let row = [];
    while (nodes.length) {
      const side = Math.min(rect.w, rect.h), n = nodes[0];
      if (!row.length || worst([...row, n], side) <= worst(row, side)) { row.push(n); nodes.shift(); }
      else { lay(row); row = []; }
    }
    if (row.length) lay(row);
    return out;
  }
  function placeTiles(list, els) {
    const rects = squarify(list, map.clientWidth, map.clientHeight);
    rects.forEach((r) => {
      const el = els.get(r.n);
      Object.assign(el.style, { left: r.x + 3 + "px", top: r.y + 3 + "px", width: Math.max(0, r.w - 6) + "px", height: Math.max(0, r.h - 6) + "px" });
      el.classList.toggle("small", r.w < 120 || r.h < 64);
      el.classList.toggle("narrow", r.w < 175);
    });
  }
  let tileEls = new Map();
  function resetSpace() {
    setFree(6.4);
    $("#sideFree").textContent = "198 GB";
    $("#cleanBtn").style.opacity = "1";
    bar.innerHTML = CATS.map((c) => `<div class="seg" data-c="${c.id}" style="background:${c.color}"></div>`).join("") +
      `<div class="seg sys" style="flex-basis:${(360 / TOTAL) * 100}%"></div><div class="q">System Data · 152 GB ?</div>`;
    // Settings-style start: a little colour, a lot of grey.
    $$(".seg[data-c]", bar).forEach((s, i) => (s.style.flexBasis = i < 2 ? "7%" : "3%"));
    map.innerHTML = "";
    tileEls = new Map();
    TILES.forEach((t) => {
      const el = document.createElement("div");
      el.className = "tile";
      el.style.background = `linear-gradient(160deg, ${t.c}, color-mix(in srgb, ${t.c} 78%, #000))`;
      el.innerHTML = `<span class="tag">${t.t}</span><span class="nm">${esc(t.n)}</span><span class="gb">${gb(t.v)}</span>`;
      map.appendChild(el);
      tileEls.set(t.n, el);
    });
    placeTiles(TILES, tileEls);
  }
  async function explain(t) {
    $(".sys", bar).style.flexBasis = "0%";
    $(".q", bar).style.opacity = "0";
    $$(".seg[data-c]", bar).forEach((s) => {
      const c = CATS.find((x) => x.id === s.dataset.c);
      s.style.flexBasis = (c.gb / TOTAL) * 100 + "%";
    });
    for (const t2 of TILES) { tileEls.get(t2.n).classList.add("in"); await sleep(90, t); }
  }
  async function clean(t) {
    $("#cleanBtn").style.opacity = ".4";
    const m = map.getBoundingClientRect(), tr = trash.getBoundingClientRect();
    const safe = TILES.filter((x) => x.safe);
    safe.forEach((s, i) => {
      const el = tileEls.get(s.n), r = el.getBoundingClientRect();
      el.style.setProperty("--tx", tr.left + tr.width / 2 - (r.left + r.width / 2) + "px");
      el.style.setProperty("--ty", tr.top + tr.height / 2 - (r.top + r.height / 2) + "px");
      setTimeout(() => el.classList.add("gone"), i * 90);
    });
    setTimeout(() => { trash.classList.add("gulp"); setTimeout(() => trash.classList.remove("gulp"), 300); }, 500);
    $(".seg[data-c='caches']", bar).style.flexBasis = (9 / TOTAL) * 100 + "%";
    $(".seg[data-c='dev']", bar).style.flexBasis = (12 / TOTAL) * 100 + "%";
    void m;
    await sleep(700, t);
    const rest = TILES.filter((x) => !x.safe);
    placeTiles(rest, tileEls);
    $("#sideFree").textContent = "";
    await countFree(204.6, 1400);
  }

  // ---- Tidy board ----
  const board = $("#board"), beam = $("#beam");
  let fileEls = [], folderEls = {};
  function resetTidy() {
    $$(".file, .folder", board).forEach((e) => e.remove());
    const W = board.clientWidth || 800, H = board.clientHeight || 480;
    folderEls = {};
    FOLDERS.forEach((name, i) => {
      const el = document.createElement("div");
      el.className = "folder";
      el.innerHTML = `<span class="ic"></span><div><b>${name}</b><small>0 files</small></div>`;
      const left = i < 3, row = i % 3;
      el.style.left = (left ? 0 : W - 150) + "px";
      el.style.top = 18 + row * ((H - 80) / 2) + "px";
      board.appendChild(el);
      folderEls[name] = el;
    });
    fileEls = FILES.map(([old, , , ext], i) => {
      const el = document.createElement("div");
      el.className = "file";
      el.innerHTML = `<span class="doc" data-ext="${ext}"></span><span class="nm old">${esc(old)}</span>`;
      const x = W / 2 - 105 + rand(-34, 34), y = H / 2 - 40 + rand(-46, 46);
      el.style.transform = `translate(${x}px, ${y}px) rotate(${rand(-10, 10)}deg)`;
      el.style.zIndex = 10 + i;
      board.appendChild(el);
      return el;
    });
    $("#sideDl").textContent = "9";
    $("#sortBtn").style.opacity = "1";
  }
  function scramble(el, target, ms) {
    const chars = "abcdefghijklmnopqrstuvwxyz0123456789$€£-";
    const start = performance.now();
    el.classList.remove("old");
    return new Promise((res) => {
      const tick = (now) => {
        const p = Math.min(1, (now - start) / (reduce ? 1 : ms)), n = Math.floor(target.length * p);
        el.textContent = target.slice(0, n) + Array.from({ length: Math.min(8, target.length - n) }, () => chars[(Math.random() * chars.length) | 0]).join("");
        p < 1 ? requestAnimationFrame(tick) : (el.textContent = target, res());
      };
      requestAnimationFrame(tick);
    });
  }
  async function readAndSort(t) {
    $("#sortBtn").style.opacity = ".4";
    const W = board.clientWidth, H = board.clientHeight;
    // Line them up
    fileEls.forEach((el, i) => {
      el.style.transition = "transform .7s cubic-bezier(.34,1.56,.64,1), box-shadow .3s";
      el.style.transform = `translate(${W / 2 - 115}px, ${14 + i * 50}px)`;
      el.style.width = "230px";
    });
    await sleep(700, t);
    // Read each one: a beam passes, the name rewrites itself
    beam.style.opacity = "1";
    for (let i = 0; i < fileEls.length; i++) {
      beam.style.transform = `translateY(${i * 50 - 14}px)`;
      const el = fileEls[i], [, neu] = FILES[i];
      el.classList.add("reading");
      if (neu) await scramble($(".nm", el), neu, 420); else await sleep(220, t);
      el.classList.remove("reading");
      if (t !== token) throw new Abort();
    }
    beam.style.opacity = "0";
    await sleep(300, t);
    // Fly into folders
    for (let i = 0; i < fileEls.length; i++) {
      const el = fileEls[i], f = folderEls[FILES[i][2]];
      const from = el.style.transform;
      const tx = parseFloat(f.style.left) + 20, ty = parseFloat(f.style.top) + 6;
      const mx = (W / 2 - 115 + tx) / 2, my = Math.min(14 + i * 50, ty) - 60;
      el.style.transition = "none";
      el.animate([
        { transform: from, opacity: 1 },
        { transform: `translate(${mx}px, ${my}px) scale(.8) rotate(${tx < W / 2 ? -12 : 12}deg)`, opacity: 1, offset: 0.55 },
        { transform: `translate(${tx}px, ${ty}px) scale(.25)`, opacity: 0 },
      ], { duration: reduce ? 1 : 650, easing: "cubic-bezier(.45,0,.2,1)", fill: "forwards" });
      setTimeout(() => {
        const s = $("small", f), n = (parseInt(s.textContent) || 0) + 1;
        s.textContent = `${n} file${n === 1 ? "" : "s"}`;
        f.classList.add("pulse");
        setTimeout(() => f.classList.remove("pulse"), 260);
      }, reduce ? 0 : 600);
      await sleep(170, t);
    }
    $("#sideDl").textContent = "";
    await sleep(600, t);
    notif.classList.add("in");
  }

  // ---- History ----
  const hist = $("#hist");
  function resetHistory() {
    hist.innerHTML = FILES.slice(0, 7).map(([old, neu, folder]) =>
      `<div class="row"><span><span class="from">${esc(old)}</span>${neu ? ` → <span class="to">${esc(neu)}</span>` : ""}</span><span class="chip">📁 ${folder}</span></div>`).join("");
  }
  async function showHistory(t) {
    for (const r of $$(".row", hist)) { r.classList.add("in"); await sleep(60, t); }
  }
  async function undoAll(t) {
    notif.classList.remove("in");
    for (const r of $$(".row", hist)) { r.classList.add("undone"); await sleep(110, t); }
  }

  // ---- Script ----
  function resetAll() {
    notif.classList.remove("in");
    resetSpace(); resetTidy(); resetHistory();
    show("space");
  }
  async function play() {
    const t = ++token;
    auto = true;
    $("#playKey").classList.add("on");
    $("#playKey").textContent = "▶ Playing on its own";
    try {
      while (true) {
        resetAll();
        cursor.style.opacity = "0";
        await sleep(1300, t);
        await explain(t);
        await sleep(1200, t);
        await click($("#cleanBtn"), t);
        await clean(t);
        await sleep(1100, t);
        await click($(".side [data-view='tidy']"), t);
        show("tidy");
        await sleep(900, t);
        await click($("#sortBtn"), t);
        await readAndSort(t);
        await sleep(1600, t);
        await click($(".side [data-view='history']"), t);
        show("history");
        await showHistory(t);
        await sleep(900, t);
        await click($("#undoBtn"), t);
        await undoAll(t);
        await sleep(2600, t);
      }
    } catch (e) { if (!(e instanceof Abort)) throw e; }
  }

  // ---- Take over ----
  function takeOver() {
    if (!auto) return;
    auto = false;
    token++;
    cursor.style.opacity = "0";
    $("#playKey").classList.remove("on");
    $("#playKey").textContent = "▶ Play again";
  }
  let busy = false;
  async function manual(fn) {
    takeOver();
    if (busy) return;
    busy = true;
    const t = token;
    try { await fn(t); } catch (e) { if (!(e instanceof Abort)) throw e; } finally { busy = false; }
  }
  function goto(view) {
    takeOver();
    show(view);
    if (view === "history") $$(".row", hist).forEach((r) => r.classList.add("in"));
  }
  $("#playKey").addEventListener("click", () => { if (!auto) play(); });
  $$(".controls [data-jump]").forEach((k) => k.addEventListener("click", () => goto(k.dataset.jump)));
  $$(".side [data-view]").forEach((it) => it.addEventListener("click", () => goto(it.dataset.view)));
  $("#cleanBtn").addEventListener("click", () => manual(async (t) => {
    if (!$(".tile.in", map)) await explain(t);
    if (!$(".tile.gone", map)) await clean(t);
  }));
  $("#sortBtn").addEventListener("click", () => manual(async (t) => {
    if (!$("small", folderEls.Invoices).textContent.startsWith("0")) resetTidy();
    await readAndSort(t);
  }));
  $("#undoBtn").addEventListener("click", () => manual(async (t) => { $$(".row", hist).forEach((r) => r.classList.add("in")); await undoAll(t); }));
  $(".undo-btn", notif).addEventListener("click", () => { goto("history"); manual(undoAll); });
  document.addEventListener("keydown", (e) => {
    if (e.target.closest("input, textarea")) return;
    const map2 = { "1": "space", "2": "tidy", "3": "history" };
    if (map2[e.key]) goto(map2[e.key]);
  });

  // Start when visible
  let started = false;
  new IntersectionObserver((es) => { if (es[0].isIntersecting && !started) { started = true; play(); } }, { threshold: 0.25 }).observe(win);
  addEventListener("resize", () => { if (!auto) return; placeTiles(TILES.filter((x) => !$(".tile.gone", map) || !x.safe), tileEls); });

  // =====================================================================
  // FEATURE CARD LOOPS (only run while visible)
  // =====================================================================
  const loops = {
    shatter(card) {
      const grid = $("#shatter", card);
      const colors = ["#f59e0b", "#f59e0b", "#f59e0b", "#a855f7", "#a855f7", "#22c55e", "#3b82f6", "#3b82f6", "#ec4899", "#eab308", "#94a3b8", "#fb923c"];
      for (let i = 0; i < 32; i++) {
        const c = document.createElement("i");
        c.style.setProperty("--c", colors[(Math.random() * colors.length) | 0]);
        c.style.setProperty("--d", (Math.random() * 0.6).toFixed(2) + "s");
        grid.insertBefore(c, grid.firstChild);
      }
      return [1200, 4200];
    },
    names(card) {
      const box = $("#names", card);
      const rows = [["168623.pdf", "Kitepost invoice $1,511.52", "Invoices"], ["IMG_4240.HEIC", "Photo 2026-11-04 at 19.22", "Pictures"],
        ["document.pdf", "Indus Airways ticket 2026-11-16", "Travel"], ["scan0004.pdf", "Lease agreement 2026-09-01", "Contracts"]];
      box.innerHTML = rows.map(([o, , f]) => `<div class="nline"><span class="doc"></span><span class="t old">${esc(o)}</span><span class="chip">📁 ${f}</span></div>`).join("");
      card._run = async () => {
        const lines = $$(".nline", box);
        lines.forEach((l, i) => { l.classList.remove("done"); const t = $(".t", l); t.className = "t old"; t.textContent = rows[i][0]; });
        await new Promise((r) => setTimeout(r, 900));
        for (let i = 0; i < lines.length; i++) { await scramble($(".t", lines[i]), rows[i][1], 520); lines[i].classList.add("done"); }
      };
      return [0, 4200];
    },
    dupes() { return [900, 2600]; },
    undo() { return [1000, 2400]; },
    auto(card) {
      card._reset = () => { const f = $(".dlfile", card); f.style.animation = "none"; void f.offsetWidth; f.style.animation = ""; };
      return [600, 4200];
    },
    emerg(card) {
      const label = $("#emergFree", card);
      card._run = () => new Promise((res) => {
        const start = performance.now();
        const tick = (now) => {
          const p = Math.min(1, Math.max(0, (now - start - 1000) / 1600));
          label.textContent = gb(6.4 + 174 * (1 - Math.pow(1 - p, 3))) + " free";
          p < 1 ? requestAnimationFrame(tick) : res();
        };
        requestAnimationFrame(tick);
      });
      card._reset = () => (label.textContent = "6.4 GB free");
      return [500, 3800];
    },
    vault(card) {
      const z = $("#zero", card);
      card._run = () => new Promise((res) => {
        const start = performance.now();
        const tick = (now) => {
          const p = Math.min(1, (now - start) / 1400);
          z.textContent = Math.round(9999 * Math.pow(1 - p, 3)).toLocaleString("en-US");
          p < 1 ? requestAnimationFrame(tick) : res();
        };
        requestAnimationFrame(tick);
      });
      card._once = true;
      return [200, 0];
    },
  };
  $$("[data-loop]").forEach((card) => {
    const [delay, hold] = loops[card.dataset.loop](card);
    const vis = $(".vis", card);
    let visible = false, running = false;
    const cycle = async () => {
      if (running) return;
      running = true;
      while (visible) {
        card._reset?.();
        vis.classList.remove("go");
        await new Promise((r) => setTimeout(r, reduce ? 0 : delay));
        if (!visible) break;
        vis.classList.add("go");
        await card._run?.();
        if (card._once) break;
        await new Promise((r) => setTimeout(r, reduce ? 0 : hold));
      }
      running = false;
    };
    new IntersectionObserver((es) => { visible = es[0].isIntersecting; if (visible) cycle(); }, { threshold: 0.35 }).observe(card);
  });
})();
