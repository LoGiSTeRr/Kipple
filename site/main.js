/* Kipple website v4. Vanilla JS, no dependencies, no trackers. */
(() => {
  "use strict";
  const CONFIG = { buyURL: "#pricing", downloadURL: "#pricing" }; // fill in when the store and DMG are live

  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const wait = (ms) => new Promise((r) => setTimeout(r, reduce ? 0 : ms));
  const rnd = (a, b) => a + Math.random() * (b - a);
  const gb = (n) => (n >= 100 ? Math.round(n) : +(Math.round(n * 10) / 10).toFixed(1)) + " GB";
  const ease = "cubic-bezier(.22,.8,.24,1)";

  $$("[data-buy]").forEach((a) => CONFIG.buyURL !== "#pricing" && (a.href = CONFIG.buyURL));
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
    const tick = (t) => { const p = Math.min(1, (t - t0) / (reduce ? 1 : 1400)); el.textContent = Math.round(to * (1 - Math.pow(1 - p, 3))) + suf; if (p < 1) requestAnimationFrame(tick); };
    requestAnimationFrame(tick);
  }
  function tween(from, to, ms, fn) {
    const t0 = performance.now();
    return new Promise((res) => {
      const tick = (t) => { const p = Math.min(1, (t - t0) / (reduce ? 1 : ms)); fn(from + (to - from) * (1 - Math.pow(1 - p, 3))); p < 1 ? requestAnimationFrame(tick) : res(); };
      requestAnimationFrame(tick);
    });
  }
  // Position of el inside ancestor, in unscaled CSS pixels (immune to the scale transform).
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

  // Tiny previews for the hero: mostly paper white, muted colour, like real files seen from afar.
  const INKS = ["#9aa7bd", "#c49a8f", "#9cb5a3", "#b3a4c4", "#c9ad86", "#8fa6b2"];
  const PHOTOS = ["#b9ad98", "#9fae9c", "#c7b59a", "#a3a8b4", "#d2c2a8", "#8e9a8a", "#c9b8a6", "#b5a48f", "#a9b7c0", "#cbb39b"];
  const pick = (a) => a[(Math.random() * a.length) | 0];
  function tiny(kind) {
    const el = document.createElement("span");
    let k = kind;
    if (kind === "inv") k = Math.random() < 0.7 ? "paper hdr" : "paper";
    if (kind === "trip") k = Math.random() < 0.3 ? "qr" : "paper hdr";
    if (kind === "shot") k = Math.random() < 0.3 ? "dark" : "paper";
    if (kind === "old") k = Math.random() < 0.7 ? "disk" : "dark";
    el.className = "tt " + k;
    if (k.includes("hdr") || k === "dark") el.style.setProperty("--b", pick(INKS));
    if (k === "img") el.style.setProperty("--p", pick(PHOTOS));
    return el;
  }

  // A raked sand garden: grooves, rings around stones, a little moss. Drawn once, deterministic.
  function drawGarden(svg) {
    const W = 640, H = 520, cx = 320, cy = 262;
    const j = (i, k) => Math.sin(i * 12.9898 + k * 78.233) * 0.5 + 0.5; // stable pseudo-random
    const blob = (x, y, rx, ry, amt, n, seed) => {
      const pts = [];
      for (let i = 0; i < n; i++) {
        const a = (i / n) * Math.PI * 2, r = 1 - amt / 2 + j(i, seed) * amt;
        pts.push([x + Math.cos(a) * rx * r, y + Math.sin(a) * ry * r]);
      }
      const mid = (p, q) => [(p[0] + q[0]) / 2, (p[1] + q[1]) / 2];
      let d = `M${mid(pts[n - 1], pts[0]).join(" ")}`;
      for (let i = 0; i < n; i++) { const m = mid(pts[i], pts[(i + 1) % n]); d += ` Q${pts[i][0].toFixed(1)} ${pts[i][1].toFixed(1)} ${m[0].toFixed(1)} ${m[1].toFixed(1)}`; }
      return d + "Z";
    };
    const bed = blob(cx, cy, 300, 228, 0.1, 16, 3);
    const STONES = [{ x: 150, y: 392, r: 34, s: 1 }, { x: 498, y: 132, r: 25, s: 2 }, { x: 540, y: 168, r: 12, s: 5 }];
    let grooves = "";
    for (let y = 18; y < H; y += 8.5) {
      const w = 3.6 * Math.sin(y / 41);
      grooves += `M-10 ${y.toFixed(1)} C160 ${(y + w).toFixed(1)} 480 ${(y - w).toFixed(1)} 650 ${y.toFixed(1)} `;
    }
    let masks = "", rings = "", stones = "";
    STONES.forEach((st, i) => {
      const n = st.r > 20 ? 6 : 4, R = st.r + 6;
      masks += `<circle cx="${st.x}" cy="${st.y}" r="${R + n * 8 + 3}" fill="#ece4d4"/>`;
      for (let k = 0; k <= n; k++) rings += `<circle cx="${st.x}" cy="${st.y}" r="${R + k * 8}"/>`;
      stones += `<ellipse cx="${st.x + 3}" cy="${st.y + st.r * 0.55}" rx="${st.r * 1.05}" ry="${st.r * 0.42}" fill="#5b4d36" opacity=".18" filter="url(#gblur)"/>`
        + `<path d="${blob(st.x, st.y, st.r * 1.08, st.r * 0.86, 0.22, 9, st.s)}" fill="url(#stone)"/>`
        + `<path d="${blob(st.x - st.r * 0.25, st.y - st.r * 0.3, st.r * 0.42, st.r * 0.22, 0.3, 7, st.s + 1)}" fill="#fff" opacity=".16"/>`;
    });
    const moss = [[118, 420, 18, 9], [176, 424, 13, 6], [128, 368, 9, 5], [520, 150, 8, 4]]
      .map(([x, y, rx, ry], i) => `<path d="${blob(x, y, rx, ry, 0.4, 8, i + 9)}" fill="${i % 2 ? "#8f9c6c" : "#7d8c5c"}" opacity=".85"/>`).join("");
    svg.innerHTML = `<defs>
        <clipPath id="bedClip"><path d="${bed}"/></clipPath>
        <radialGradient id="stone" cx=".38" cy=".3" r=".85"><stop offset="0" stop-color="#9b958a"/><stop offset=".55" stop-color="#77716a"/><stop offset="1" stop-color="#4f4a42"/></radialGradient>
        <radialGradient id="sandg" cx=".5" cy=".45" r=".7"><stop offset="0" stop-color="#f1eadc"/><stop offset="1" stop-color="#e6dcc8"/></radialGradient>
        <filter id="gblur" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="5"/></filter>
        <filter id="grain"><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="2" seed="7"/><feColorMatrix values="0 0 0 0 .45  0 0 0 0 .38  0 0 0 0 .28  0 0 0 .22 0"/><feComposite in2="SourceGraphic" operator="in"/></filter>
      </defs>
      <path d="${bed}" transform="translate(0 10)" fill="#6b5634" opacity=".14" filter="url(#gblur)"/>
      <path d="${bed}" fill="url(#sandg)"/>
      <g clip-path="url(#bedClip)">
        <path d="${grooves}" fill="none" stroke="#d3c6ac" stroke-width="1.3"/>
        <path d="${grooves}" transform="translate(0 1.6)" fill="none" stroke="#faf5ea" stroke-width=".8" opacity=".9"/>
        ${masks}
        <g fill="none" stroke="#d3c6ac" stroke-width="1.3">${rings}</g>
        <g fill="none" stroke="#faf5ea" stroke-width=".8" opacity=".9" transform="translate(0 1.4)">${rings}</g>
        <path d="${bed}" fill="#fff" filter="url(#grain)" opacity=".7"/>
      </g>
      <path d="${bed}" fill="none" stroke="#cbbd9f" stroke-width="2.5" opacity=".7"/>
      ${stones}${moss}`;
  }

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

  if (clip && ui && screen) heroScene();
  function heroScene() {
    const fit = () => { ui.style.transform = `scale(${screen.clientWidth / 1200})`; };
    fit(); addEventListener("resize", fit);
    drawGarden($("#sand")); drawEnso($("#enso"));

    const main = $("#main"), board = $("#board"), pond = $("#garden"), cursor = $("#cursor"), notice = $("#notice");
    const btn = $("#actBtn"), h4 = $("#h4"), status = $("#status"), dot = $("#dot");
    const sbStorage = $("#sbStorage"), sbDown = $("#sbDown");

    // ---- Act 1: storage ----
    const DISK = 256, START_FREE = 6.4, FIXED = 17.2 + 11.7 + 9.2; // apps + documents + photos, in % of the disk
    const rows = $$("#csafe .crow"), lookRows = $$(".ccard.look .crow"), safeCard = $("#csafe");
    const SAFE_GB = rows.reduce((a, r) => a + +r.dataset.gb, 0); // 41

    // ---- Act 2: sorting ----
    const FOLDERS = [
      { col: "l", name: "Invoices", kind: "inv", n: 28 }, { col: "l", name: "Receipts", kind: "paper", n: 34 },
      { col: "l", name: "Travel", kind: "trip", n: 14 }, { col: "l", name: "Bank", kind: "sheet", n: 12 },
      { col: "r", name: "Photos", kind: "img", n: 62 }, { col: "r", name: "Screenshots", kind: "shot", n: 38 },
      { col: "r", name: "Installers", kind: "disk", n: 16 }, { col: "r", name: "Old installers", kind: "old", n: 30, trash: true },
    ];
    const TOTAL = FOLDERS.reduce((a, f) => a + f.n, 0); // 234
    const TRASH_GB = 9.2;
    FOLDERS.forEach((f) => {
      const card = document.createElement("div");
      card.className = "fold" + (f.trash ? " trash" : "");
      card.innerHTML = `<div class="fh"><svg><use href="#${f.trash ? "i-bin" : "i-fold"}"/></svg><span>${f.name}</span><span class="c">Empty</span></div><div class="slots">${"<span class=\"slot\"></span>".repeat(36)}</div>`;
      $(f.col === "l" ? "#colL" : "#colR").appendChild(card);
      f.card = card; f.count = 0; f.slots = $$(".slot", card);
    });

    let act = "clean", files = [], token = 0, auto = true, free = START_FREE, cleaned = false, scanned = false, sortBase = START_FREE;

    const setFree = (v) => {
      free = v;
      const g = gb(v);
      $("#free").textContent = g + " free";
      $("#menuFree").textContent = g + " free";
      $("#sbFree").textContent = g;
      $("#cfreeN").textContent = g;
      $("#freePill").classList.toggle("low", v < 10);
      $("#cfree").classList.toggle("ok", v >= 10);
      const pct = (v / DISK) * 100;
      $("#capSys").style.flexBasis = Math.max(0, 100 - FIXED - pct) + "%";
      $("#capFree").classList.toggle("ok", v >= 10);
      $("#capFreeL").textContent = pct > 14 ? g + " free" : pct > 8 ? g : "";
    };
    const say = (title, line, busy = false) => { if (title != null) h4.innerHTML = title; status.textContent = line; dot.classList.toggle("busy", busy); };
    const setBtn = (label, enabled = true) => { $("span", btn).textContent = label; btn.disabled = !enabled; };

    function setAct(a) {
      act = a; main.dataset.act = a;
      sbStorage.classList.toggle("on", a === "clean"); sbDown.classList.toggle("on", a === "sort");
      notice.classList.remove("in");
      if (a === "clean") {
        if (cleaned) { say("Room to <span class=\"ac\">breathe</span> again", `${gb(free)} free of ${DISK} GB`); setBtn("Cleaned", false); }
        else { say("Your Mac is <span class=\"ac\">almost full</span>", `${gb(free)} free of ${DISK} GB`); setBtn(`Free up ${gb(SAFE_GB)}`); }
      } else {
        const sorted = $$(".slot.on").length > 0;
        say("Your <span class=\"ac\">Downloads</span>, ready to sort", sorted ? `Done · ${TOTAL} files in 8 folders` : `${TOTAL} files · 8 folders · ${gb(TRASH_GB)} of old installers`);
        setBtn(sorted ? "Sorted" : `Sort ${TOTAL} files`, !sorted);
      }
    }

    function resetClean() {
      cleaned = false; scanned = false;
      rows.forEach((r) => r.classList.remove("in", "done", "gone"));
      lookRows.forEach((r) => r.classList.remove("in"));
      safeCard.classList.remove("clear");
      $("#ctot").textContent = gb(SAFE_GB);
      setFree(START_FREE);
    }
    async function scan(t) {
      if (scanned) return;
      say(null, "Looking around this Mac…", true);
      for (const r of [...rows, ...lookRows]) { r.classList.add("in"); await sleep(150, t); }
      scanned = true;
      say(null, `Found ${gb(SAFE_GB)} that's safe to clean`);
    }
    async function clean(t) {
      await scan(t);
      setBtn("Cleaning…", false);
      say(null, "Moving to the Trash…", true);
      let left = SAFE_GB;
      for (const r of rows) {
        r.classList.add("done"); await sleep(260, t);
        r.classList.add("gone");
        const from = free, g = +r.dataset.gb; left -= g;
        tween(from, from + g, 650, setFree);
        tween(left + g, left, 650, (v) => ($("#ctot").textContent = gb(Math.max(0, v))));
        await sleep(380, t);
      }
      await sleep(450, t);
      safeCard.classList.add("clear");
      $("#ctot").textContent = "";
      cleaned = true;
      say("Room to <span class=\"ac\">breathe</span> again", `${gb(free)} free of ${DISK} GB · everything went to the Trash`);
      setBtn("Cleaned", false);
      $("#nT").textContent = `Freed ${gb(SAFE_GB)}`; $("#nS").textContent = `${rows.length} items moved to the Trash`;
      await sleep(300, t);
      notice.classList.add("in");
    }
    async function undoClean(t) {
      notice.classList.remove("in");
      say(null, "Putting everything back…", true);
      safeCard.classList.remove("clear");
      await sleep(250, t);
      rows.forEach((r) => r.classList.remove("gone", "done"));
      tween(0, SAFE_GB, 800, (v) => ($("#ctot").textContent = gb(v)));
      await tween(free, START_FREE, 800, setFree);
      cleaned = false;
      setAct("clean");
      say(null, `Found ${gb(SAFE_GB)} that's safe to clean`);
    }

    // ---- Act 2 ----
    function buildPile() {
      $$(".tt", board).forEach((t) => t.remove());
      FOLDERS.forEach((f) => { f.count = 0; $(".c", f.card).textContent = "Empty"; f.slots.forEach((s) => { s.getAnimations().forEach((a) => a.cancel()); s.className = "slot"; s.innerHTML = ""; }); });
      const pw = pond.offsetWidth, ph = pond.offsetHeight, px = pond.offsetLeft, py = pond.offsetTop;
      files = [];
      FOLDERS.forEach((f) => { for (let i = 0; i < f.n; i++) files.push({ f, kind: f.kind }); });
      files.sort(() => Math.random() - 0.5);
      files.forEach((file, i) => {
        // A loose heap in the middle of the sand: dense core, scattered edges.
        const a = rnd(0, Math.PI * 2), r = Math.pow(Math.random(), 0.7);
        const x = px + pw / 2 - 7 + Math.cos(a) * r * (pw * 0.3), y = py + ph * 0.47 - 9 + Math.sin(a) * r * (ph * 0.2);
        const el = tiny(file.kind);
        el.style.transform = `translate(${x}px, ${y}px) rotate(${rnd(-35, 35)}deg)`;
        el.style.zIndex = 5 + i;
        board.appendChild(el);
        Object.assign(file, { el, x, y });
      });
      $("#waitN").textContent = TOTAL;
      $("#sbCount").textContent = TOTAL;
      if (act === "sort") setAct("sort");
    }

    // Cursor
    async function moveTo(el, t) {
      const p = posIn(el, ui);
      cursor.style.opacity = "1";
      cursor.animate([{ transform: cursor.style.transform || "translate(640px, 560px)" }, { transform: `translate(${p.x + p.w * 0.6}px, ${p.y + p.h * 0.6}px)` }],
        { duration: reduce ? 1 : 1000, easing: "cubic-bezier(.45,0,.2,1)", fill: "forwards" });
      cursor.style.transform = `translate(${p.x + p.w * 0.6}px, ${p.y + p.h * 0.6}px)`;
      await sleep(1000, t);
    }
    async function click(el, t) {
      await moveTo(el, t);
      cursor.classList.remove("click"); void cursor.offsetWidth; cursor.classList.add("click");
      el.classList.add("press"); await sleep(170, t); el.classList.remove("press");
    }
    class Stop extends Error {}
    const sleep = (ms, t) => new Promise((res, rej) => setTimeout(() => (t !== token ? rej(new Stop()) : res()), reduce ? 0 : ms));

    async function sort(t) {
      setBtn("Sorting…", false);
      sortBase = free;
      say(null, `Reading ${TOTAL} files on this Mac…`, true);
      files.forEach((f) => f.el.animate([{ transform: f.el.style.transform }, { transform: f.el.style.transform + " translateY(-6px) scale(1.08)" }, { transform: f.el.style.transform }],
        { duration: 520, delay: (f.x - pond.offsetLeft) * 2.6 + rnd(0, 120), easing: ease }));
      await sleep(1500, t);
      say(null, "Sorting…", true);
      let done = 0, trashed = 0;
      FOLDERS.forEach((f) => { $(".c", f.card).dataset.n = 0; });
      const order = files.slice().sort((a, b) => a.y - b.y);
      order.forEach((file, i) => {
        const f = file.f, idx = f.count++, slot = f.slots[idx];
        // Full folders swallow the rest through their icon.
        const dest = slot ? posIn(slot, board) : (() => { const h = posIn($(".fh", f.card), board); return { x: h.x + 3, y: h.y + 3, w: 8, h: 10 }; })();
        const sc = dest.w / 14, mx = (file.x + dest.x) / 2 + rnd(-30, 30), my = Math.min(file.y, dest.y) - rnd(30, 90);
        const anim = file.el.animate([
          { transform: file.el.style.transform, opacity: 1 },
          { transform: `translate(${mx}px, ${my}px) rotate(${rnd(-14, 14)}deg) scale(${(1 + sc) / 2})`, opacity: 1, offset: 0.5 },
          { transform: `translate(${dest.x}px, ${dest.y}px) rotate(0deg) scale(${sc})`, opacity: slot ? 1 : 0 },
        ], { duration: reduce ? 1 : rnd(760, 980), delay: reduce ? 0 : i * 13, easing: "cubic-bezier(.42,0,.22,1)", fill: "forwards" });
        anim.onfinish = () => {
          if (t !== token) return;
          file.el.remove();
          if (slot) { slot.classList.add("on"); slot.appendChild(tiny(file.kind)); }
          const c = $(".c", f.card), shown = Math.min(f.n, (c.dataset.n = +c.dataset.n + 1));
          c.textContent = f.trash ? gb((shown / f.n) * TRASH_GB) : `${shown} file${shown === 1 ? "" : "s"}`;
          if (!f.card.classList.contains("pop")) { f.card.classList.add("pop"); setTimeout(() => f.card.classList.remove("pop"), 260); }
          done++;
          $("#waitN").textContent = TOTAL - done;
          $("#sbCount").textContent = TOTAL - done || "";
          if (f.trash) { trashed++; setFree(sortBase + (trashed / f.n) * TRASH_GB); }
        };
      });
      await sleep(order.length * 13 + 1100, t);
      say(null, `Done · ${TOTAL} files in 8 folders · ${gb(TRASH_GB)} to the Trash`);
      setBtn("Sorted", false);
      $("#nT").textContent = `Sorted ${TOTAL} files`; $("#nS").textContent = `8 folders · ${gb(TRASH_GB)} moved to the Trash`;
      await sleep(300, t);
      notice.classList.add("in");
    }

    async function undoSort(t) {
      notice.classList.remove("in");
      say(null, "Putting everything back…", true);
      $$(".slot.on").forEach((s, i) => s.animate([{ transform: "scale(1)", opacity: 1 }, { transform: "scale(.3)", opacity: 0 }], { duration: 300, delay: i * 2, fill: "forwards" }));
      await tween(free, sortBase, 900, setFree);
      await sleep(300, t);
      buildPile();
      $$(".tt", board).forEach((el, i) => el.animate([{ opacity: 0, transform: el.style.transform + " scale(.4)" }, { opacity: 1, transform: el.style.transform }], { duration: 500, delay: i * 2, easing: ease }));
      setAct("sort");
    }

    async function restart(t) {
      ui.classList.add("blank"); await sleep(500, t);
      cursor.style.opacity = "0";
      setAct("clean"); resetClean(); buildPile(); setAct("clean");
      ui.classList.remove("blank");
    }

    async function play() {
      const t = ++token; auto = true; setChips();
      try {
        await restart(t);
        while (true) {
          await sleep(700, t);
          await scan(t);
          await sleep(800, t);
          await click(btn, t);
          await clean(t);
          await sleep(2400, t);
          await click(sbDown, t);
          setAct("sort");
          await sleep(1300, t);
          await click(btn, t);
          await sort(t);
          await sleep(2200, t);
          await click($("#nUndo"), t);
          await undoSort(t);
          await sleep(1400, t);
          await restart(t);
        }
      } catch (e) { if (!(e instanceof Stop)) throw e; }
    }
    function takeOver() { if (!auto) return; auto = false; token++; cursor.style.opacity = "0"; ui.classList.remove("blank"); setChips(); }
    function setChips() {
      $("#playChip").classList.toggle("on", auto);
      $("span", $("#playChip")).textContent = auto ? "Playing on its own" : "Play again";
    }
    let busy = false;
    async function run(fn) { takeOver(); if (busy) return; busy = true; const t = token; try { await fn(t); } catch (e) { if (!(e instanceof Stop)) throw e; } finally { busy = false; } }
    const sorted = () => $$(".slot.on").length > 0;
    const cleanNow = () => run(async (t) => { if (act !== "clean") { setAct("clean"); await sleep(400, t); } if (cleaned) { await undoClean(t); await sleep(300, t); } await clean(t); });
    const sortNow = () => run(async (t) => { if (act !== "sort") { setAct("sort"); await sleep(400, t); } if (sorted()) { await undoSort(t); await sleep(300, t); } await sort(t); });
    const undoNow = () => run(async (t) => { if (act === "clean" && cleaned) await undoClean(t); else if (act === "sort" && sorted()) await undoSort(t); });
    const actNow = () => (act === "clean" ? cleanNow() : sortNow());
    btn.addEventListener("click", actNow);
    $("#nUndo").addEventListener("click", undoNow);
    $("#cleanChip").addEventListener("click", cleanNow);
    $("#sortChip").addEventListener("click", sortNow);
    $("#undoChip").addEventListener("click", undoNow);
    [sbStorage, sbDown].forEach((el) => el.addEventListener("click", () => run(async (t) => { setAct(el.dataset.act); if (el.dataset.act === "clean") await scan(t); })));
    $("#playChip").addEventListener("click", () => { if (!auto) play(); });
    addEventListener("keydown", (e) => {
      if (e.target.closest("input,textarea") || e.altKey) return;
      if (!e.metaKey && !e.ctrlKey && (e.key === "s" || e.key === "S")) sortNow();
      if (!e.metaKey && !e.ctrlKey && (e.key === "c" || e.key === "C")) cleanNow();
      if (e.key === "z" && (e.metaKey || e.ctrlKey)) { e.preventDefault(); undoNow(); }
    });
    resetClean(); buildPile(); setAct("clean");
    let started = false;
    new IntersectionObserver((es) => { if (es[0].isIntersecting && !started) { started = true; play(); } }, { threshold: 0.2 }).observe(clip);
  }

  // =====================================================================
  // STEPS
  // =====================================================================
  const stepsEl = $("#stepsEl");
  if (stepsEl) {
    const steps = $$(".step", stepsEl), wire = $("#wire");
    let running = false, visible = false, gen = 0;
    const reset = () => {
      gen++;
      steps.forEach((s) => s.classList.remove("on", "done"));
      $$(".fade-row", stepsEl).forEach((r) => r.classList.remove("in"));
      $$("#s1bar i").forEach((i) => (i.style.width = "0"));
      $$("[data-to]", stepsEl).forEach((r) => (r.textContent = "Empty"));
      $("#s1n").textContent = "0 files looked at"; $("#s3free").textContent = "6.4 GB free";
      wire.style.width = "0";
    };
    const cycle = async () => {
      if (running) return; running = true;
      while (visible) {
        reset(); await wait(700);
        steps[0].classList.add("on");
        [24, 18, 14, 9, 6].forEach((w, i) => setTimeout(() => ($$("#s1bar i")[i].style.width = w + "%"), i * 160));
        const g = gen;
        tween(0, 412883, 2200, (v) => g === gen && ($("#s1n").textContent = Math.round(v).toLocaleString("en-US") + " files looked at"));
        for (const r of $$(".fade-row", steps[0])) { await wait(450); r.classList.add("in"); }
        await wait(900);
        steps[0].classList.replace("on", "done"); wire.style.width = "50%"; await wait(500);
        steps[1].classList.add("on");
        for (const r of $$(".fade-row", steps[1])) { await wait(500); r.classList.add("in"); }
        await wait(900);
        steps[1].classList.replace("on", "done"); wire.style.width = "100%"; await wait(500);
        steps[2].classList.add("on"); await wait(700);
        const b = $("#s3btn"); b.classList.add("press"); setTimeout(() => b.classList.remove("press"), 180);
        $$("[data-to]", stepsEl).forEach((r, i) => setTimeout(() => tween(0, +r.dataset.to, 1200, (v) => g === gen && (r.textContent = r.dataset.unit ? gb(v) : `${Math.round(v)} files`)), i * 200));
        await tween(6.4, 180.4, 1800, (v) => g === gen && ($("#s3free").textContent = gb(v) + " free"));
        steps[2].classList.replace("on", "done");
        await wait(3000);
      }
      running = false;
    };
    new IntersectionObserver((es) => { visible = es[0].isIntersecting; if (visible) cycle(); }, { threshold: 0.3 }).observe(stepsEl);
  }

  // =====================================================================
  // FEATURE SCENES (each loops while visible)
  // =====================================================================
  const scenes = {
    map(card) {
      // System Data, 152 GB, opened up into the things inside it.
      const P = [["Video previews", 48, "#d29a55", "s"], ["iPhone backups", 41, "#9a8fd0", "l"], ["Docker disk", 22, "#6fb08f", "l"],
        ["Xcode build files", 16, "#7b9fd6", "s"], ["AI models", 12, "#d68aa8", "l"], ["App caches", 8, "#c9926e", "s"], ["macOS itself", 5, "#b4ada1", ""]];
      const total = P.reduce((a, p) => a + p[1], 0);
      const zm = $("#zm", card), big = $("#zbig", card), key = $("#zkey", card), sys = $("#zsys", card), lines = $("#zlines", card);
      big.innerHTML = P.map((p, i) => `<i style="background:${p[2]};--d:${0.35 + i * 0.09}s" data-b="${(p[1] / total) * 100}">${p[1] >= 16 ? p[1] + " GB" : ""}</i>`).join("");
      key.innerHTML = P.slice(0, 6).map((p, i) => `<div class="zk" style="--d:${0.9 + i * 0.08}s"><span class="dt" style="background:${p[2]}"></span><b>${p[0]}</b><span class="g">${p[1]} GB</span><span class="t ${p[3]}">${p[3] === "s" ? "Safe" : "Look"}</span></div>`).join("");
      const segs = $$("i", big);
      const draw = () => {
        const W = zm.offsetWidth, x1 = sys.offsetLeft, x2 = x1 + sys.offsetWidth;
        lines.setAttribute("viewBox", `0 0 ${W} 44`);
        $("path", lines).setAttribute("d", `M${x1} 0 L${x2} 0 L${W} 44 L0 44 Z`);
        big.style.setProperty("--ox", `${((x1 + x2) / 2 / W) * 100}%`);
      };
      return {
        reset() { zm.classList.remove("open"); segs.forEach((s) => (s.style.flexBasis = "0")); },
        async run() {
          draw();
          await wait(1000);
          zm.classList.add("open");
          await wait(50);
          segs.forEach((s) => (s.style.flexBasis = `calc(${s.dataset.b}% - 3px)`));
          await wait(5200);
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
      const xs = $$(".drow.x", card), saved = $("#saved", card);
      return {
        reset() { xs.forEach((r) => r.classList.remove("gone")); saved.classList.remove("in"); },
        async run() { await wait(1200); for (const r of xs) { r.classList.add("gone"); await wait(260); } saved.classList.add("in"); await wait(3200); },
      };
    },
    history(card) {
      const list = $("#hlist", card), u = $("#undoU", card);
      return {
        reset() { list.classList.remove("undone"); },
        async run() { await wait(1500); u.classList.add("press"); await wait(180); u.classList.remove("press"); list.classList.add("undone"); await wait(3400); },
      };
    },
    lighter(card) {
      const rows = $$(".row", card), freed = $("#freed", card), sizes = [14.8, 0.1, 139, 20.4];
      return {
        reset() { rows.forEach((r) => r.classList.remove("gone")); freed.textContent = "0 GB"; },
        async run() {
          await wait(1000); let total = 0;
          for (let i = 0; i < rows.length; i++) { rows[i].classList.add("gone"); const from = total; total += sizes[i]; tween(from, total, 500, (v) => (freed.textContent = gb(v))); await wait(520); }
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
  $$("[data-scene]").forEach((card) => {
    const sc = scenes[card.dataset.scene]?.(card);
    if (!sc) return;
    let visible = false, running = false;
    const loop = async () => { if (running) return; running = true; while (visible) { sc.reset(); await wait(60); await sc.run(); } running = false; };
    new IntersectionObserver((es) => { visible = es[0].isIntersecting; if (visible) loop(); }, { threshold: 0.35 }).observe(card);
  });
})();
