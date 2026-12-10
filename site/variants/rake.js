/* Variation C: the rake. The disk is a sand garden; junk is leaves on the sand. One sweep clears them. */
(() => {
  "use strict";
  const { $, $$, rnd, gb, ease, NS, makeRng, mixHex, stonePath, KIND, grads, glide, arc, frame, cursor, runner, reduce } = K;
  const ui = frame(), cur = cursor(ui), run = runner();
  const svg = $("#stageSvg"), btn = $("#actBtn"), h4 = $("#h4"), status = $("#status"), dot = $("#dot"), notice = $("#notice");
  const DISK = 256, START = 6.4, SAFE = 41;
  const T = { x: 40, y: 96, w: 748, h: 446 }; // the tray
  const RIGHT = T.x + T.w;

  // ---- Stones: what you keep ----
  const STONES = [
    { k: "apps", g: 44, x: 172, y: 222 }, { k: "docs", g: 30, x: 414, y: 196 }, { k: "pics", g: 23.6, x: 628, y: 214 },
    { k: "phone", g: 54, x: 300, y: 408 }, { k: "docker", g: 31, x: 548, y: 416 }, { k: "ai", g: 12, x: 714, y: 470 }, { k: "os", g: 14, x: 104, y: 468 },
  ];
  STONES.forEach((s) => (s.r = 8.4 * Math.sqrt(s.g)));
  // ---- Leaves: what's safe to sweep away (41 GB) ----
  const LEAF_SPEC = [["video", 20, 18.2, 1.25], ["xcode", 14, 12.4, 1.05], ["cache", 14, 6.1, 0.72], ["inst", 8, 4.3, 1]];
  const rng = makeRng(31);
  const leaves = [];
  LEAF_SPEC.forEach(([k, n, total, size]) => {
    for (let i = 0; i < n; i++) {
      let x, y, tries = 0;
      do { x = T.x + 30 + rng() * (T.w - 60); y = T.y + 26 + rng() * (T.h - 52); tries++; }
      while (tries < 200 && (STONES.some((s) => Math.hypot(x - s.x, y - s.y) < s.r + 18) || leaves.some((l) => Math.hypot(x - l.x0, y - l.y0) < 15)));
      leaves.push({ k, g: total / n, x0: x, y0: y, a0: rng() * 360, s: size * (0.85 + rng() * 0.3), twig: k === "inst" });
    }
  });

  // ---- Draw ----
  let grooves = "";
  for (let y = T.y + 10; y < T.y + T.h; y += 9) {
    const w = 3 * Math.sin(y / 43);
    grooves += `M${T.x} ${y.toFixed(1)} C${T.x + 250} ${(y + w).toFixed(1)} ${T.x + 500} ${(y - w).toFixed(1)} ${RIGHT} ${y.toFixed(1)} `;
  }
  let scuffs = "";
  for (let i = 0; i < 70; i++) {
    const x = T.x + 20 + rng() * (T.w - 40), y = T.y + 20 + rng() * (T.h - 40), a = rng() * Math.PI, L = 10 + rng() * 30;
    scuffs += `M${x.toFixed(0)} ${y.toFixed(0)} q${(Math.cos(a) * L / 2).toFixed(0)} ${(Math.sin(a) * L / 2 - 6).toFixed(0)} ${(Math.cos(a) * L).toFixed(0)} ${(Math.sin(a) * L).toFixed(0)} `;
  }
  const leafPath = "M0 -9 C6.5 -5 6.5 4.5 0 9 C-6.5 4.5 -6.5 -5 0 -9Z";
  const srng = makeRng(8);
  svg.innerHTML = `<defs>${grads("sg", 0.45)}
      <linearGradient id="wood" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b48a5c"/><stop offset="1" stop-color="#8f6a42"/></linearGradient>
      <linearGradient id="woodH" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#c39a6a"/><stop offset="1" stop-color="#9a7148"/></linearGradient>
      <radialGradient id="sandR" gradientUnits="userSpaceOnUse" cx="${T.x + T.w / 2}" cy="${T.y + T.h * 0.45}" r="${T.w * 0.62}"><stop offset="0" stop-color="#f2ebdd"/><stop offset="1" stop-color="#e5dac5"/></radialGradient>
      <filter id="grain"><feTurbulence type="fractalNoise" baseFrequency=".85" numOctaves="2" seed="3"/><feColorMatrix values="0 0 0 0 .45  0 0 0 0 .38  0 0 0 0 .28  0 0 0 .2 0"/><feComposite in2="SourceGraphic" operator="in"/></filter>
      <filter id="blur6" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="6"/></filter>
      <clipPath id="trayClip"><rect x="${T.x}" y="${T.y}" width="${T.w}" height="${T.h}" rx="6"/></clipPath>
      <clipPath id="raked"><rect id="rakedRect" x="${T.x}" y="${T.y}" width="0" height="${T.h}"/></clipPath>
    </defs>
    <rect x="${T.x - 6}" y="${T.y + 14}" width="${T.w + 12}" height="${T.h}" rx="16" fill="#5b4a30" opacity=".18" filter="url(#blur6)"/>
    <g clip-path="url(#trayClip)">
      <rect x="${T.x}" y="${T.y}" width="${T.w}" height="${T.h}" fill="url(#sandR)"/>
      <path d="${scuffs}" fill="none" stroke="#cbbd9f" stroke-width="2.2" stroke-linecap="round" opacity=".55"/>
      <g clip-path="url(#raked)">
        <rect x="${T.x}" y="${T.y}" width="${T.w}" height="${T.h}" fill="url(#sandR)"/>
        <path d="${grooves}" fill="none" stroke="#d3c6ac" stroke-width="1.4"/>
        <path d="${grooves}" transform="translate(0 1.7)" fill="none" stroke="#fbf6ec" stroke-width=".9" opacity=".9"/>
        ${STONES.map((s) => `<circle cx="${s.x}" cy="${s.y}" r="${s.r + 34}" fill="url(#sandR)"/>`).join("")}
      </g>
      <g id="rings" fill="none">${STONES.map((s) => [1, 2, 3, 4].map((j) => `<circle class="ring" cx="${s.x}" cy="${s.y}" r="${s.r + 2 + j * 8}" stroke="#d3c6ac" stroke-width="1.4" style="--d:${(j * 0.08).toFixed(2)}s" pathLength="1"/>`).join("")).join("")}</g>
      <rect x="${T.x}" y="${T.y}" width="${T.w}" height="${T.h}" fill="#fff" filter="url(#grain)" opacity=".6"/>
    </g>
    <rect x="${T.x - 7}" y="${T.y - 7}" width="${T.w + 14}" height="${T.h + 14}" rx="12" fill="none" stroke="url(#wood)" stroke-width="14"/>
    <rect x="${T.x - 13}" y="${T.y - 13}" width="${T.w + 26}" height="${T.h + 26}" rx="16" fill="none" stroke="#fff" stroke-width="1" opacity=".3"/>
    <g id="stones">${STONES.map((s) => {
      const Kd = KIND[s.k], z = Math.min(26, s.r * 0.6);
      return `<g transform="translate(${s.x} ${s.y})">
        <ellipse cx="4" cy="${(s.r * 0.62).toFixed(1)}" rx="${(s.r * 1.02).toFixed(1)}" ry="${(s.r * 0.4).toFixed(1)}" fill="#5b4a30" opacity=".2" filter="url(#blur6)"/>
        <path d="${stonePath(s.r, srng, 0.16, 10)}" fill="url(#sg-${s.k})" stroke="rgba(60,48,30,.2)"/>
        <ellipse cx="${(-s.r * 0.3).toFixed(1)}" cy="${(-s.r * 0.34).toFixed(1)}" rx="${(s.r * 0.36).toFixed(1)}" ry="${(s.r * 0.18).toFixed(1)}" fill="#fff" opacity=".24"/>
        ${Kd.icon ? `<use href="#${Kd.icon}" x="${-z / 2}" y="${-z / 2 - 4}" width="${z}" height="${z}" style="color:#fff"/>` : ""}
        <text y="${(z / 2 + 10).toFixed(1)}" class="sv">${gb(s.g)}</text>
        <text y="${(s.r + 17).toFixed(1)}" class="sn">${Kd.name}</text>
        ${Kd.tag === "l" ? `<circle r="${(s.r + 5).toFixed(1)}" fill="none" stroke="#c8802a" stroke-width="1.6" stroke-dasharray="3 3.5"/>` : ""}
      </g>`;
    }).join("")}</g>
    <g id="leafLayer"></g>
    <g id="rake" opacity="0">
      <path d="M0 ${T.y + T.h / 2} L-330 ${T.y + T.h + 260}" stroke="url(#woodH)" stroke-width="11" stroke-linecap="round"/>
      <path d="M0 ${T.y + T.h / 2} L-330 ${T.y + T.h + 260}" stroke="#fff" stroke-width="2" opacity=".25" transform="translate(-2 -1)"/>
      <rect x="-6" y="${T.y + 8}" width="13" height="${T.h - 16}" rx="5" fill="url(#woodH)"/>
      <rect x="-4" y="${T.y + 10}" width="3" height="${T.h - 20}" rx="1.5" fill="#fff" opacity=".25"/>
      ${Array.from({ length: Math.floor((T.h - 30) / 13) }, (_, i) => `<path d="M-5 ${T.y + 20 + i * 13} h-11" stroke="#8f6a42" stroke-width="3.2" stroke-linecap="round"/>`).join("")}
    </g>`;
  const layer = $("#leafLayer", svg), rake = $("#rake", svg), rakedRect = $("#rakedRect", svg);
  leaves.forEach((l) => {
    const Kd = KIND[l.k], g = document.createElementNS(NS, "g");
    g.setAttribute("class", "lf");
    g.innerHTML = l.twig
      ? `<path d="M-11 2 L11 -2 M2 0 L7 -7 M-4 1 L-8 -6" stroke="${Kd.d}" stroke-width="2.4" stroke-linecap="round" fill="none"/>`
      : `<path d="${leafPath}" fill="${Kd.c}" stroke="${Kd.d}" stroke-width=".8"/><path d="M0 -8 L0 8 M0 -2 L3.5 -5 M0 2 L-3.5 -1" stroke="${Kd.d}" stroke-width=".8" opacity=".8"/>`;
    layer.appendChild(g);
    l.el = g;
  });

  const view = glide({ free: START, bin: 0 }, (v) => {
    $("#free").textContent = gb(v.free) + " free";
    $("#menuFree").textContent = gb(v.free) + " free";
    $("#sbFree").textContent = gb(v.free);
    $("#freePill").classList.toggle("low", v.free < 10);
    $("#bigN").textContent = gb(v.free);
    $("#big").classList.toggle("ok", v.free >= 10);
    $("#binN").textContent = gb(v.bin);
    const h = (v.bin / SAFE) * 78;
    $("#binSand").setAttribute("y", 132 - h); $("#binSand").setAttribute("height", h);
  });
  const say = (t, l, busy) => { if (t) h4.innerHTML = t; status.textContent = l; dot.classList.toggle("busy", !!busy); };
  const put = (l) => (l.el.style.transform = `translate(${l.x}px, ${l.y}px) rotate(${l.a}deg) scale(${l.s})`);

  function reset() {
    notice.classList.remove("in");
    leaves.forEach((l) => { l.el.getAnimations().forEach((a) => a.cancel()); Object.assign(l, { x: l.x0, y: l.y0, a: l.a0, off: null }); l.el.style.opacity = ""; put(l); });
    rakedRect.setAttribute("width", 0);
    rake.setAttribute("opacity", 0); rake.style.transform = `translate(${T.x}px, 0px)`;
    svg.classList.remove("raked", "found");
    view.set({ free: START, bin: 0 });
    say("Your Mac is <span class=\"ac\">almost full</span>", `${gb(START)} free of ${DISK} GB`);
    btn.disabled = false; $("span", btn).textContent = `Sweep away ${gb(SAFE)}`;
    $("#ui").classList.remove("blank");
  }

  async function find(tk) {
    say(null, "Looking inside System Data…", true);
    leaves.slice().sort((a, b) => a.x0 - b.x0).forEach((l, i) => setTimeout(() => {
      if (!tk.alive()) return;
      l.el.animate([{ transform: l.el.style.transform }, { transform: l.el.style.transform + " translateY(-5px) scale(1.25)" }, { transform: l.el.style.transform }], { duration: 480, easing: ease });
    }, reduce ? 0 : i * 22));
    await tk.wait(1500);
    svg.classList.add("found");
    say(null, `Found ${gb(SAFE)} of leftovers that's safe to sweep away`);
  }

  function sweep(tk) {
    return new Promise((res) => {
      rake.setAttribute("opacity", 1);
      const t0 = performance.now(), D = reduce ? 1 : 3400, x0 = T.x + 8, x1 = RIGHT - 10;
      const order = leaves.slice().sort((a, b) => a.x0 - b.x0);
      const tick = (now) => {
        if (!tk.alive()) return res();
        const p = Math.min(1, (now - t0) / D), e = p < 0.5 ? 2 * p * p : 1 - Math.pow(-2 * p + 2, 2) / 2;
        const rx = x0 + (x1 - x0) * e;
        rake.style.transform = `translate(${rx}px, 0px)`;
        rakedRect.setAttribute("width", Math.max(0, rx - T.x - 4));
        for (const l of order) {
          if (l.off == null && l.x0 <= rx + 8) l.off = 8 + Math.random() * 26;
          if (l.off != null) {
            const nx = rx + l.off;
            if (nx > l.x) { l.a += (nx - l.x) * 2.2; l.x = nx; l.y += (Math.random() - 0.5) * 0.6; }
            put(l);
          }
        }
        if (p < 1) requestAnimationFrame(tick); else res();
      };
      requestAnimationFrame(tick);
    });
  }

  async function clean(tk) {
    btn.disabled = true; $("span", btn).textContent = "Sweeping…";
    say(null, "Sweeping it away…", true);
    await sweep(tk);
    await tk.wait(250);
    const bp = K.boxIn($("#binSvg"), $("#stage")), mouth = { x: bp.x + 60, y: bp.y + 36 };
    rake.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 500, fill: "forwards" });
    const heap = leaves.slice().sort((a, b) => b.x - a.x);
    heap.forEach((l, i) => {
      const from = { x: l.x, y: l.y }, to = { x: mouth.x + rnd(-20, 20), y: mouth.y + rnd(0, 8) };
      const ctrl = { x: (from.x + to.x) / 2, y: Math.min(from.y, to.y) - rnd(60, 140) };
      const kf = arc(from, ctrl, to, 10).map((p) => ({ transform: `translate(${p.x}px, ${p.y}px) rotate(${l.a + p.t * 260}deg) scale(${l.s * (1 - p.t * 0.35)})`, opacity: p.t > 0.92 ? 0 : 1 }));
      l.el.animate(kf, { duration: reduce ? 1 : rnd(900, 1200), delay: reduce ? 0 : i * 22, easing: "cubic-bezier(.45,.05,.4,1)", fill: "forwards" }).onfinish = () => {
        if (!tk.alive()) return;
        view.goal.bin += l.g; view.goal.free += l.g; view.go();
      };
    });
    await tk.wait(heap.length * 22 + 1300);
    view.goal.bin = SAFE; view.goal.free = START + SAFE; view.go();
    svg.classList.add("raked");
    await tk.wait(900);
    say("Room to <span class=\"ac\">breathe</span> again", `${gb(START + SAFE)} free of ${DISK} GB · everything went to the Trash`);
    $("span", btn).textContent = "Swept";
    notice.classList.add("in");
  }

  async function play() {
    const tk = run.start();
    try {
      while (true) {
        reset();
        cur.hide();
        await tk.wait(900);
        await find(tk);
        await tk.wait(500);
        await cur.click(btn, tk);
        await clean(tk);
        await tk.wait(3800);
        $("#ui").classList.add("blank");
        await tk.wait(600);
      }
    } catch (e) { if (!(e instanceof run.Stop)) throw e; }
  }
  $("#replay").addEventListener("click", play);
  $("#nUndo").addEventListener("click", play);
  play();
})();
