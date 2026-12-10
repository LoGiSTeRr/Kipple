/* Kipple design variations: shared helpers. Vanilla JS, no dependencies. */
window.K = (() => {
  "use strict";
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const rnd = (a, b) => a + Math.random() * (b - a);
  const gb = (n) => (n >= 100 ? Math.round(n) : +(Math.round(n * 10) / 10).toFixed(1)) + " GB";
  const ease = "cubic-bezier(.22,.8,.24,1)";
  const NS = "http://www.w3.org/2000/svg";

  function makeRng(seed) { let x = seed >>> 0; return () => ((x = (x * 1664525 + 1013904223) >>> 0) / 4294967296); }
  function mixHex(a, b, t) {
    const p = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
    const A = p(a), B = p(b);
    return "#" + A.map((v, i) => Math.round(v + (B[i] - v) * t).toString(16).padStart(2, "0")).join("");
  }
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
  const KIND = {
    apps: { c: "#9aabc6", d: "#7387a6", name: "Apps", icon: "i-grid" },
    docs: { c: "#dcc08c", d: "#bd9b5c", name: "Documents", icon: "i-docs" },
    pics: { c: "#a9c2aa", d: "#839f86", name: "Photos", icon: "i-photo" },
    sys: { c: "#bfb8ad", d: "#9a9388", name: "System Data" },
    video: { c: "#e0a35a", d: "#b8793a", icon: "i-film", name: "Video previews", tag: "s" },
    xcode: { c: "#82a6de", d: "#557bb8", icon: "i-hammer", name: "Xcode build files", tag: "s" },
    cache: { c: "#d99d76", d: "#b07250", icon: "i-layers", name: "App caches", tag: "s" },
    inst: { c: "#b39f84", d: "#8a765d", icon: "i-disc", name: "Old installers", tag: "s" },
    phone: { c: "#a69bda", d: "#7a6eb6", icon: "i-phone", name: "iPhone backups", tag: "l" },
    docker: { c: "#7dbc9b", d: "#539373", icon: "i-cube", name: "Docker disk", tag: "l" },
    ai: { c: "#e097b4", d: "#bb6a8c", icon: "i-sparkle", name: "AI models", tag: "l" },
    os: { c: "#c9c3b8", d: "#a39d92", name: "macOS itself" },
  };
  const SYS_KINDS = ["video", "xcode", "cache", "inst", "phone", "docker", "ai", "os"];
  const SPEC = [
    ...[5.2, 4.1, 3.6, 3.1, 2.2].map((g) => ["video", g]), ...[4.4, 3.5, 2.6, 1.9].map((g) => ["xcode", g]),
    ...[1.6, 1.3, 1.1, 0.9, 0.7, 0.5].map((g) => ["cache", g]), ...[2.1, 1.3, 0.9].map((g) => ["inst", g]),
    ["phone", 28], ["phone", 26], ["docker", 31], ["ai", 7], ["ai", 5], ...[5, 4, 3, 2].map((g) => ["os", g]),
    ...[9, 7, 6, 5, 5, 4, 3, 3, 2].map((g) => ["apps", g]), ...[6, 5, 4, 4, 3, 3, 2, 2, 1].map((g) => ["docs", g]),
    ...[6, 5, 4, 3.6, 3, 2].map((g) => ["pics", g]),
  ];
  const grads = (pre, light = 0.42) => Object.entries(KIND).map(([k, v]) =>
    `<radialGradient id="${pre}-${k}" cx=".34" cy=".28" r=".9"><stop offset="0" stop-color="${mixHex(v.c, "#ffffff", light)}"/><stop offset=".5" stop-color="${v.c}"/><stop offset="1" stop-color="${v.d}"/></radialGradient>`).join("");

  function spiralPack(items, gap = 3, seed = 1, squash = 0.92) {
    const rng = makeRng(seed), out = [];
    items.slice().sort((a, b) => b.r - a.r).forEach((it, i) => {
      if (!i) { out.push(Object.assign(it, { x: 0, y: 0 })); return; }
      const off = rng() * Math.PI * 2;
      for (let d = 0; d < 3000; d += 1.5) {
        let hit = null;
        for (let a = 0; a < Math.PI * 2; a += 0.1) {
          const x = Math.cos(a + off) * d, y = Math.sin(a + off) * d * squash;
          if (out.every((q) => Math.hypot(x - q.x, y - q.y) >= it.r + q.r + gap)) { hit = { x, y }; break; }
        }
        if (hit) { out.push(Object.assign(it, hit)); return; }
      }
    });
    return out;
  }
  // Position of el inside anc in un-scaled px (works for SVG too).
  function boxIn(el, anc) {
    const a = anc.getBoundingClientRect(), b = el.getBoundingClientRect(), k = anc.offsetWidth / a.width || 1;
    return { x: (b.left - a.left) * k, y: (b.top - a.top) * k, w: b.width * k, h: b.height * k };
  }
  // Numbers that glide toward a goal.
  function glide(values, render) {
    const live = { ...values }, goal = { ...values };
    let on = false;
    const tick = () => {
      let moving = false;
      for (const k in goal) { const d = goal[k] - live[k]; if (Math.abs(d) > 0.03) { live[k] += d * (reduce ? 1 : 0.085); moving = true; } else live[k] = goal[k]; }
      render(live);
      on = moving; if (moving) requestAnimationFrame(tick);
    };
    return {
      goal, live,
      go() { if (!on) { on = true; requestAnimationFrame(tick); } },
      set(v) { Object.assign(live, v); Object.assign(goal, v); render(live); },
    };
  }
  // Quadratic curve sampled into keyframes.
  function arc(a, c, b, n, extra = () => ({})) {
    const kf = [];
    for (let j = 0; j <= n; j++) {
      const t = j / n, x = (1 - t) * (1 - t) * a.x + 2 * (1 - t) * t * c.x + t * t * b.x, y = (1 - t) * (1 - t) * a.y + 2 * (1 - t) * t * c.y + t * t * b.y;
      kf.push({ x, y, t, ...extra(t) });
    }
    return kf;
  }

  // The Mac frame: scale the 1200px UI into whatever width we have.
  function frame() {
    const screen = $("#screen"), ui = $("#ui");
    const fit = () => (ui.style.transform = `scale(${screen.clientWidth / 1200})`);
    fit(); addEventListener("resize", fit);
    return ui;
  }

  // A little scripted cursor.
  function cursor(ui) {
    const el = $("#cursor");
    return {
      hide() { el.style.opacity = "0"; },
      async click(target, token) {
        const p = boxIn(target, ui), to = `translate(${p.x + p.w * 0.6}px, ${p.y + p.h * 0.6}px)`;
        el.style.opacity = "1";
        el.animate([{ transform: el.style.transform || "translate(640px, 600px)" }, { transform: to }], { duration: reduce ? 1 : 1000, easing: "cubic-bezier(.45,0,.2,1)", fill: "forwards" });
        el.style.transform = to;
        await token.wait(1000);
        el.classList.remove("click"); void el.offsetWidth; el.classList.add("click");
        target.classList.add("press"); await token.wait(170); target.classList.remove("press");
      },
    };
  }

  // A cancellable timeline: every wait rejects once a newer run has started.
  class Stop extends Error {}
  function runner() {
    let id = 0;
    return {
      start() {
        const me = ++id;
        return { wait: (ms) => new Promise((res, rej) => setTimeout(() => (me !== id ? rej(new Stop()) : res()), reduce ? 0 : ms)), alive: () => me === id };
      },
      Stop,
    };
  }

  return { reduce, $, $$, rnd, gb, ease, NS, makeRng, mixHex, stonePath, KIND, SYS_KINDS, SPEC, grads, spiralPack, boxIn, glide, arc, frame, cursor, runner };
})();
