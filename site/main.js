/* Kipple website v4. Vanilla JS, no dependencies, no trackers. */
(() => {
  "use strict";
  const CONFIG = { buyURL: "#pricing", downloadURL: "#pricing" }; // fill in when the store and DMG are live

  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const wait = (ms) => new Promise((r) => setTimeout(r, reduce ? 0 : ms));
  const rnd = (a, b) => a + Math.random() * (b - a);
  const gb = (n) => (n >= 100 ? Math.round(n) : (Math.round(n * 10) / 10).toFixed(1)) + " GB";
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
  const clip = $("#scene"), ui = $("#ui");
  if (clip && ui) heroScene();

  function heroScene() {
    const fit = () => { ui.style.transform = `scale(${clip.clientWidth / 1120})`; };
    fit(); addEventListener("resize", fit);

    const board = $("#board"), pond = $("#pond"), cursor = $("#cursor"), notice = $("#notice");
    const FOLDERS = [
      { col: "l", name: "Invoices", kind: "pdf", n: 22 }, { col: "l", name: "Receipts", kind: "pdf", n: 18 },
      { col: "l", name: "Travel", kind: "pdf", n: 12 }, { col: "l", name: "Bank", kind: "xls", n: 8 },
      { col: "r", name: "Photos", kind: "img", n: 46 }, { col: "r", name: "Screenshots", kind: "shot", n: 24 },
      { col: "r", name: "Installers", kind: "zip", n: 10 }, { col: "r", name: "Trash", kind: "dmg", n: 24, trash: true },
    ];
    const TOTAL = FOLDERS.reduce((a, f) => a + f.n, 0); // 164
    const TRASH_GB = 41;
    FOLDERS.forEach((f) => {
      const card = document.createElement("div");
      card.className = "fold" + (f.trash ? " trash" : "");
      card.innerHTML = `<div class="fh"><svg><use href="#${f.trash ? "i-trash" : "i-folder"}"/></svg><span>${f.name}</span><span class="c">Empty</span></div><div class="slots">${"<span class=\"slot\"></span>".repeat(24)}</div>`;
      $(f.col === "l" ? "#colL" : "#colR").appendChild(card);
      f.card = card; f.count = 0; f.slots = $$(".slot", card);
    });

    let files = [], token = 0, auto = true, free = 6.4, trashed = 0;
    const setFree = (v) => {
      free = v;
      $("#free").textContent = gb(v) + " free";
      $("#menuFree").textContent = gb(v) + " free";
      $("#sbFree").textContent = gb(v);
      $("#freePill").classList.toggle("low", v < 10);
    };

    function buildPile() {
      $$(".th", board).forEach((t) => t.remove());
      FOLDERS.forEach((f) => { f.count = 0; $(".c", f.card).textContent = "Empty"; f.slots.forEach((s) => { s.getAnimations().forEach((a) => a.cancel()); s.className = "slot"; s.innerHTML = ""; }); });
      setFree(6.4); trashed = 0;
      const pw = pond.offsetWidth, ph = pond.offsetHeight - 40, px = pond.offsetLeft, py = pond.offsetTop;
      files = [];
      FOLDERS.forEach((f) => { for (let i = 0; i < f.n; i++) files.push({ f, kind: f.kind === "zip" && Math.random() < 0.5 ? "dmg" : f.kind }); });
      files.sort(() => Math.random() - 0.5);
      files.forEach((file, i) => {
        // Heap: denser in the middle, like a pile.
        const a = rnd(0, Math.PI * 2), r = Math.pow(Math.random(), 0.65);
        const x = px + pw / 2 - 15 + Math.cos(a) * r * (pw * 0.4), y = py + ph / 2 - 18 + Math.sin(a) * r * (ph * 0.36);
        const el = thumb(file.kind);
        el.style.transform = `translate(${x}px, ${y}px) rotate(${rnd(-24, 24)}deg)`;
        el.style.zIndex = 5 + i;
        board.appendChild(el);
        Object.assign(file, { el, x, y });
      });
      $("#waitN").textContent = TOTAL;
      $("#sbCount").textContent = TOTAL;
      $("#status").textContent = `${TOTAL} files · 8 folders · ${TRASH_GB} GB of leftovers`;
      $("#dot").classList.remove("busy");
      const btn = $("#sortBtn"); btn.disabled = false; $("span", btn).textContent = `Sort ${TOTAL} files`;
      notice.classList.remove("in");
    }

    // Cursor
    async function moveTo(el, t) {
      const p = posIn(el, ui);
      cursor.style.opacity = "1";
      cursor.animate([{ transform: cursor.style.transform || "translate(560px, 520px)" }, { transform: `translate(${p.x + p.w * 0.6}px, ${p.y + p.h * 0.6}px)` }],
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
      const btn = $("#sortBtn"); btn.disabled = true;
      // Reading: a wave passes through the pile.
      $("#dot").classList.add("busy");
      $("#status").textContent = `Reading ${TOTAL} files on this Mac…`;
      files.forEach((f, i) => f.el.animate([{ transform: f.el.style.transform }, { transform: f.el.style.transform + " translateY(-6px) scale(1.08)" }, { transform: f.el.style.transform }],
        { duration: 520, delay: (f.x - 260) * 2.4 + rnd(0, 120), easing: ease }));
      await sleep(1500, t);
      $("#status").textContent = "Sorting…";
      let done = 0;
      const order = files.slice().sort((a, b) => a.y - b.y);
      order.forEach((file, i) => {
        const f = file.f, idx = f.count++ , slot = f.slots[idx];
        const dest = slot ? posIn(slot, board) : (() => { const h = posIn($(".fh", f.card), board); return { x: h.x + h.w - 30, y: h.y - 4, w: 20, h: 24 }; })();
        const sc = dest.w / 30, mx = (file.x + dest.x) / 2 + rnd(-30, 30), my = Math.min(file.y, dest.y) - rnd(40, 110);
        const anim = file.el.animate([
          { transform: file.el.style.transform },
          { transform: `translate(${mx}px, ${my}px) rotate(${rnd(-14, 14)}deg) scale(${(1 + sc) / 2})`, offset: 0.5 },
          { transform: `translate(${dest.x}px, ${dest.y}px) rotate(0deg) scale(${sc})` },
        ], { duration: reduce ? 1 : rnd(780, 1000), delay: reduce ? 0 : i * 16, easing: "cubic-bezier(.42,0,.22,1)", fill: "forwards" });
        anim.onfinish = () => {
          if (t !== token) return;
          file.el.remove();
          if (slot) { slot.classList.add("on"); slot.appendChild(thumb(file.kind)); }
          const shown = Math.min(f.n, ($(".c", f.card).dataset.n = (+$(".c", f.card).dataset.n || 0) + 1));
          $(".c", f.card).textContent = f.trash ? gb((shown / f.n) * TRASH_GB) : `${shown} file${shown === 1 ? "" : "s"}`;
          if (!f.card.classList.contains("pop")) { f.card.classList.add("pop"); setTimeout(() => f.card.classList.remove("pop"), 260); }
          done++;
          $("#waitN").textContent = TOTAL - done;
          $("#sbCount").textContent = TOTAL - done || "";
          if (f.trash) { trashed++; setFree(6.4 + (trashed / f.n) * TRASH_GB); }
        };
      });
      FOLDERS.forEach((f) => { $(".c", f.card).dataset.n = 0; });
      await sleep(order.length * 16 + 1100, t);
      $("#dot").classList.remove("busy");
      $("#status").textContent = `Done · ${TOTAL} files in 8 folders · ${TRASH_GB} GB to the Trash`;
      await sleep(300, t);
      notice.classList.add("in");
    }

    async function undo(t) {
      notice.classList.remove("in");
      $("#status").textContent = "Putting everything back…";
      $$(".slot.on").forEach((s, i) => s.animate([{ transform: "scale(1)", opacity: 1 }, { transform: "scale(.3)", opacity: 0 }], { duration: 300, delay: i * 3, fill: "forwards" }));
      await tween(free, 6.4, 900, setFree);
      await sleep(300, t);
      buildPile();
      $$(".th", board).forEach((el, i) => el.animate([{ opacity: 0, transform: el.style.transform + " scale(.4)" }, { opacity: 1, transform: el.style.transform }], { duration: 500, delay: i * 3, easing: ease }));
    }

    async function play() {
      const t = ++token; auto = true; setChips();
      try {
        while (true) {
          buildPile();
          cursor.style.opacity = "0";
          await sleep(1600, t);
          await click($("#sortBtn"), t);
          await sort(t);
          await sleep(2200, t);
          await click($("#nUndo"), t);
          await undo(t);
          await sleep(1400, t);
        }
      } catch (e) { if (!(e instanceof Stop)) throw e; }
    }
    function takeOver() { if (!auto) return; auto = false; token++; cursor.style.opacity = "0"; setChips(); }
    function setChips() {
      $("#playChip").classList.toggle("on", auto);
      $("span", $("#playChip")).textContent = auto ? "Playing on its own" : "Play again";
    }
    let busy = false;
    async function run(fn) { takeOver(); if (busy) return; busy = true; const t = token; try { await fn(t); } catch (e) { if (!(e instanceof Stop)) throw e; } finally { busy = false; } }
    const sortNow = () => run(async (t) => { if ($$(".slot.on").length) { await undo(t); await sleep(300, t); } await sort(t); });
    const undoNow = () => run(async (t) => { if ($$(".slot.on").length) await undo(t); });
    $("#sortBtn").addEventListener("click", sortNow);
    $("#nUndo").addEventListener("click", undoNow);
    $("#sortChip").addEventListener("click", sortNow);
    $("#undoChip").addEventListener("click", undoNow);
    $("#playChip").addEventListener("click", () => { if (!auto) play(); });
    addEventListener("keydown", (e) => {
      if (e.target.closest("input,textarea")) return;
      if (e.key === "s" || e.key === "S") sortNow();
      if (e.key === "z" && (e.metaKey || e.ctrlKey)) { e.preventDefault(); undoNow(); }
    });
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
      const tm = $("#tmap", card), grey = $("#greyLbl", card), scene = $(".scene", card);
      const T = [["Adobe video previews", 139, "#e8a33d", "SAFE"], ["iPhone backups", 86, "#9b8bdc", "REVIEW"], ["Docker disk", 31, "#5cb98a", "REVIEW"],
        ["Xcode build files", 20, "#5b8def", "SAFE"], ["Old installer", 15, "#b08b63", "SAFE"], ["App caches", 13, "#ef9b54", "SAFE"],
        ["AI models", 12, "#e47fa6", "REVIEW"], ["Wallpaper videos", 8, "#93a1b5", "SAFE"], ["Logs", 3, "#7d8aa0", "SAFE"]];
      const rects = squarify(T.map((t) => t[1]), tm.offsetWidth || 500, tm.offsetHeight || 220);
      tm.innerHTML = T.map((t, i) => `<div class="tile" style="background:${t[2]};--d:${i * 0.05}s"><span class="tg">${t[3]}</span><div class="tn">${t[0]}</div><div class="tv">${t[1]} GB</div></div>`).join("");
      const tiles = $$(".tile", tm);
      const collapse = () => {
        const bar = $(".sd-bar", card), g = grey.getBoundingClientRect(), b = tm.getBoundingClientRect(), s = scene.offsetWidth / scene.getBoundingClientRect().width;
        tiles.forEach((el, i) => Object.assign(el.style, { left: (g.left - b.left) * s + (i / tiles.length) * g.width * s + "px", top: (g.top - b.top) * s + "px", width: (g.width * s) / tiles.length + "px", height: bar.offsetHeight + "px", opacity: 0 }));
        grey.style.opacity = 1; card.classList.remove("open");
      };
      return {
        reset: collapse,
        async run() {
          await wait(900); grey.style.opacity = 0;
          tiles.forEach((el, i) => { const r = rects[i]; Object.assign(el.style, { left: r.x + 2 + "px", top: r.y + 2 + "px", width: r.w - 4 + "px", height: r.h - 4 + "px", opacity: 1 }); el.classList.toggle("sm", r.w < 110 || r.h < 70); el.classList.toggle("xs", r.w < 70 || r.h < 44); });
          card.classList.add("open");
          await wait(4200);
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

  function squarify(values, W, H) {
    const total = values.reduce((a, b) => a + b, 0);
    let nodes = values.map((v, i) => ({ i, a: (v / total) * W * H }));
    const out = [], rect = { x: 0, y: 0, w: W, h: H };
    const worst = (row, side) => { const s = row.reduce((a, b) => a + b.a, 0), mx = Math.max(...row.map((r) => r.a)), mn = Math.min(...row.map((r) => r.a)); return Math.max((side * side * mx) / (s * s), (s * s) / (side * side * mn)); };
    const lay = (row) => {
      const s = row.reduce((a, b) => a + b.a, 0);
      if (rect.w >= rect.h) { const cw = s / rect.h; let y = rect.y; row.forEach((r) => { const h = r.a / cw; out[r.i] = { x: rect.x, y, w: cw, h }; y += h; }); rect.x += cw; rect.w -= cw; }
      else { const rh = s / rect.w; let x = rect.x; row.forEach((r) => { const w = r.a / rh; out[r.i] = { x, y: rect.y, w, h: rh }; x += w; }); rect.y += rh; rect.h -= rh; }
    };
    let row = [];
    while (nodes.length) { const side = Math.min(rect.w, rect.h), n = nodes[0]; if (!row.length || worst([...row, n], side) <= worst(row, side)) { row.push(n); nodes.shift(); } else { lay(row); row = []; } }
    if (row.length) lay(row);
    return out;
  }
})();
