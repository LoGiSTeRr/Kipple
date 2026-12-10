/* Variation B: the collector. Bubbles float into a collector, then empty into the Trash while the free-space ring closes. */
(() => {
  "use strict";
  const { $, $$, rnd, gb, ease, NS, makeRng, KIND, SYS_KINDS, SPEC, grads, spiralPack, glide, arc, frame, cursor, runner, reduce } = K;
  const ui = frame(), cur = cursor(ui), run = runner();
  const svg = $("#stageSvg"), btn = $("#actBtn"), h4 = $("#h4"), status = $("#status"), dot = $("#dot"), notice = $("#notice");
  const DISK = 256, START = 6.4, SAFE = 41;
  const MAP = { x: 300, y: 292, R: 252 }, COL = { x: 724, y: 262, bowl: 92, ring: 124 };
  const C = 2 * Math.PI * COL.ring;

  // ---- Bubbles: everything on this Mac ----
  const items = SPEC.map(([k, g], i) => ({ k, g, i, r: Math.sqrt(g) }));
  spiralPack(items, 0.35, 7, 0.94);
  const ext = Math.max(...items.map((q) => Math.hypot(q.x, q.y) + q.r));
  const f = MAP.R / ext;
  items.forEach((q) => { q.r *= f; q.x0 = q.x * f; q.y0 = q.y * f; q.x = q.x0; q.y = q.y0; });

  // Where collected bubbles sit inside the bowl.
  const safe = items.filter((q) => KIND[q.k].tag === "s");
  const inner = safe.map((q) => ({ q, r: q.r }));
  spiralPack(inner, 1.2, 3, 1);
  const iext = Math.max(...inner.map((o) => Math.hypot(o.x, o.y) + o.r));
  const fi = (COL.bowl - 12) / iext;
  inner.forEach((o) => { o.q.ix = o.x * fi; o.q.iy = o.y * fi; o.q.is = fi; });

  svg.innerHTML = `<defs>${grads("bb", 0.5)}
      <radialGradient id="bowlG" cx=".5" cy=".42" r=".6"><stop offset="0" stop-color="#fffdf8"/><stop offset=".8" stop-color="#f4ecdf"/><stop offset="1" stop-color="#e8dcc8"/></radialGradient>
      <linearGradient id="ringG" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2fa08f"/><stop offset="1" stop-color="#0e7468"/></linearGradient>
      <filter id="soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="10"/></filter>
    </defs>
    <ellipse cx="${MAP.x}" cy="${MAP.y + MAP.R + 6}" rx="${MAP.R * 0.8}" ry="12" fill="#5b4a30" opacity=".1" filter="url(#soft)"/>
    <circle id="ripple" cx="${MAP.x}" cy="${MAP.y}" r="10" fill="none" stroke="#0e7468" stroke-width="2" opacity="0"/>
    <g id="map" transform="translate(${MAP.x} ${MAP.y})"></g>
    <g transform="translate(${COL.x} ${COL.y})">
      <circle r="${COL.ring + 24}" fill="#fff" opacity=".35" filter="url(#soft)"/>
      <circle r="${COL.ring}" fill="none" stroke="rgba(66,48,20,.08)" stroke-width="12"/>
      <circle id="freeArc" r="${COL.ring}" fill="none" stroke="url(#ringG)" stroke-width="12" stroke-linecap="round" transform="rotate(-90)" stroke-dasharray="${C}" stroke-dashoffset="${C}"/>
      <circle r="${COL.bowl}" fill="url(#bowlG)" stroke="rgba(66,48,20,.1)" stroke-width="1.5"/>
      <circle r="${COL.bowl - 1}" fill="none" stroke="#fff" stroke-width="2" opacity=".7"/>
      <circle r="${COL.bowl - 16}" fill="none" stroke="rgba(66,48,20,.16)" stroke-width="1.4" stroke-dasharray="4 6"/>
      <path d="M0 -14 V12 M-11 2 L0 13 L11 2" fill="none" stroke="rgba(66,48,20,.22)" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
    </g>
    <g id="flyLayer"></g>`;
  const map = $("#map", svg), fly = $("#flyLayer", svg), freeArc = $("#freeArc", svg);
  const rng = makeRng(4);
  items.forEach((q) => {
    const Kd = KIND[q.k], s = Math.min(24, q.r * 0.8);
    const g = document.createElementNS(NS, "g");
    g.setAttribute("class", "bb");
    g.innerHTML = `<g class="bin">
      <circle class="bf" r="${q.r.toFixed(1)}" fill="url(#bb-${q.k})"/>
      <ellipse cx="${(-q.r * 0.3).toFixed(1)}" cy="${(-q.r * 0.38).toFixed(1)}" rx="${(q.r * 0.38).toFixed(1)}" ry="${(q.r * 0.2).toFixed(1)}" fill="#fff" opacity=".42"/>
      <circle r="${(q.r - 0.8).toFixed(1)}" fill="none" stroke="#fff" stroke-width="1.2" opacity=".55"/>
      ${Kd.icon && q.r > 12 ? `<use class="ic" href="#${Kd.icon}" x="${-s / 2}" y="${-s / 2}" width="${s}" height="${s}"/>` : ""}
      ${SYS_KINDS.includes(q.k) && q.r > 11 ? `<text class="q" y="${(q.r * 0.26).toFixed(1)}" font-size="${(q.r * 0.75).toFixed(1)}">?</text>` : ""}
      ${Kd.tag === "l" ? `<circle class="lk" r="${(q.r + 3.5).toFixed(1)}"/>` : ""}
      ${Kd.tag === "s" && q.r > 10 ? `<g class="bd" transform="translate(${(q.r * 0.66).toFixed(1)} ${(-q.r * 0.6).toFixed(1)})"><circle r="6.5" fill="#0e7468" stroke="#fff" stroke-width="1.5"/><path d="M-2.6 .2 L-.7 2.1 L2.8 -1.8" stroke="#fff" stroke-width="1.6" fill="none" stroke-linecap="round" stroke-linejoin="round"/></g>` : ""}
    </g>`;
    map.appendChild(g);
    q.el = g; q.home = map; q.rnd = rng();
  });

  const view = glide({ free: START, got: 0 }, (v) => {
    $("#free").textContent = gb(v.free) + " free";
    $("#menuFree").textContent = gb(v.free) + " free";
    $("#sbFree").textContent = gb(v.free);
    $("#freePill").classList.toggle("low", v.free < 10);
    freeArc.setAttribute("stroke-dashoffset", (C * (1 - v.free / DISK)).toFixed(1));
    const mode = $("#cc").dataset.mode;
    $("#ccN").textContent = gb(mode === "got" ? v.got : v.free);
  });
  const setMode = (m) => {
    const cc = $("#cc");
    cc.dataset.mode = m;
    $("#ccL").textContent = m === "got" ? "collected" : "free";
    cc.classList.toggle("low", m === "free" && view.goal.free < 10);
    view.set({}); view.go();
  };
  const say = (t, l, busy) => { if (t) h4.innerHTML = t; status.textContent = l; dot.classList.toggle("busy", !!busy); };
  const place = (q, snap) => {
    q.el.style.transition = snap ? "none" : "";
    q.el.style.transform = `translate(${q.x}px, ${q.y}px) scale(1)`;
  };
  const reveal = (q, on) => {
    const known = on || !SYS_KINDS.includes(q.k);
    q.el.classList.toggle("known", known);
    $(".bf", q.el).setAttribute("fill", `url(#bb-${known ? q.k : "sys"})`);
  };

  function reset() {
    notice.classList.remove("in");
    items.forEach((q) => {
      q.el.getAnimations().forEach((a) => a.cancel());
      if (q.el.parentNode !== map) map.appendChild(q.el);
      q.x = q.x0; q.y = q.y0; q.el.style.opacity = "";
      reveal(q, false); place(q, true);
    });
    $("#cc").dataset.mode = "free";
    $("#cc small").textContent = "Nothing is deleted until you empty it";
    view.set({ free: START, got: 0 });
    setMode("free");
    say("Your Mac is <span class=\"ac\">almost full</span>", `${gb(START)} free of ${DISK} GB`);
    btn.disabled = false; $("span", btn).textContent = `Collect ${gb(SAFE)}`;
    $("#ui").classList.remove("blank");
  }

  async function scan(tk) {
    say(null, "Looking inside System Data…", true);
    $("#ripple", svg).animate([{ r: 10, opacity: 0.8, strokeWidth: 3 }, { r: MAP.R + 30, opacity: 0, strokeWidth: 1 }], { duration: reduce ? 1 : 1700, easing: "cubic-bezier(.3,.6,.3,1)" });
    items.filter((q) => SYS_KINDS.includes(q.k)).forEach((q) => setTimeout(() => {
      if (!tk.alive()) return;
      reveal(q, true);
      $(".bin", q.el).animate([{ transform: "scale(1)" }, { transform: "scale(1.15)" }, { transform: "scale(1)" }], { duration: 420, easing: ease });
    }, reduce ? 0 : (Math.hypot(q.x, q.y) / MAP.R) * 1500));
    await tk.wait(1800);
    say(null, `Found ${gb(SAFE)} that's safe to clean`);
  }

  async function collect(tk) {
    btn.disabled = true; $("span", btn).textContent = "Collecting…";
    say(null, "Collecting what's safe to clean…", true);
    setMode("got");
    const order = safe.slice().sort((a, b) => (b.x - a.x) || (a.y - b.y));
    for (const q of order) {
      const from = { x: MAP.x + q.x, y: MAP.y + q.y }, to = { x: COL.x + q.ix, y: COL.y + q.iy };
      const ctrl = { x: (from.x + to.x) / 2, y: Math.min(from.y, to.y) - rnd(80, 150) };
      fly.appendChild(q.el);
      q.el.style.transition = "none";
      const kf = arc(from, ctrl, to, 12).map((p) => ({ transform: `translate(${p.x}px, ${p.y}px) scale(${1 + (q.is - 1) * p.t + Math.sin(p.t * Math.PI) * 0.12})` }));
      q.el.style.transform = kf[kf.length - 1].transform;
      q.el.animate(kf, { duration: reduce ? 1 : 1050, easing: "cubic-bezier(.45,.05,.3,1)" }).onfinish = () => {
        if (!tk.alive()) return;
        view.goal.got += q.g; view.go();
      };
      await tk.wait(130);
    }
    await tk.wait(1100);
    // The map closes its gaps.
    const rest = items.filter((q) => KIND[q.k].tag !== "s").map((q) => ({ q, r: q.r }));
    spiralPack(rest, 0.35 * f, 7, 0.94);
    rest.forEach((o, i) => { o.q.x = o.x; o.q.y = o.y; o.q.el.style.transitionDelay = i * 0.012 + "s"; place(o.q); });
    view.goal.got = SAFE; view.go();
    say(null, `${gb(SAFE)} collected · nothing is deleted yet`);
    $("span", btn).textContent = `Empty ${gb(SAFE)} into the Trash`; btn.disabled = false;
    await tk.wait(1000);
    items.forEach((q) => (q.el.style.transitionDelay = ""));
  }

  async function empty(tk) {
    btn.disabled = true; $("span", btn).textContent = "Emptying…";
    say(null, "Moving to the Trash…", true);
    safe.forEach((q, i) => {
      const d = Math.hypot(q.ix, q.iy) || 1, ang = Math.atan2(q.iy, q.ix);
      const kf = [];
      for (let j = 0; j <= 10; j++) {
        const t = j / 10, rr = d * (1 - t), a = ang + t * 4.2;
        kf.push({ transform: `translate(${COL.x + Math.cos(a) * rr}px, ${COL.y + Math.sin(a) * rr}px) scale(${q.is * (1 - t * 0.9)})`, opacity: 1 - t * t });
      }
      q.el.animate(kf, { duration: reduce ? 1 : 1300, delay: reduce ? 0 : i * 20, easing: "cubic-bezier(.5,0,.6,1)", fill: "forwards" });
    });
    await tk.wait(700);
    setMode("free");
    $("#cc small").textContent = "It's in the Trash, if you change your mind";
    view.goal.free = START + SAFE; view.go();
    $("#cc").classList.remove("low");
    $("#ccRing").animate([{ opacity: 0, transform: "scale(.9)" }, { opacity: 1, transform: "scale(1.08)", offset: 0.4 }, { opacity: 0, transform: "scale(1.25)" }], { duration: 1200, easing: ease });
    await tk.wait(1300);
    say("Room to <span class=\"ac\">breathe</span> again", `${gb(START + SAFE)} free of ${DISK} GB · everything went to the Trash`);
    $("span", btn).textContent = "Cleaned";
    notice.classList.add("in");
  }

  async function play() {
    const tk = run.start();
    try {
      while (true) {
        reset();
        cur.hide();
        await tk.wait(900);
        await scan(tk);
        await tk.wait(500);
        await cur.click(btn, tk);
        await collect(tk);
        await tk.wait(700);
        await cur.click(btn, tk);
        await empty(tk);
        await tk.wait(3600);
        $("#ui").classList.add("blank");
        await tk.wait(600);
      }
    } catch (e) { if (!(e instanceof run.Stop)) throw e; }
  }
  $("#replay").addEventListener("click", play);
  $("#nUndo").addEventListener("click", play);
  play();
})();
