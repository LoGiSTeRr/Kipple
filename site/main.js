/* Kipple website. Vanilla JS, no trackers, no cookies. */
(() => {
  "use strict";

  // ---- Fill these in when the store and the download are live. ----
  const CONFIG = {
    buyURL: "#pricing",        // e.g. your Lemon Squeezy / Paddle checkout link
    downloadURL: "#pricing",   // e.g. https://github.com/<you>/Kipple/releases/latest/download/Kipple.dmg
  };

  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const wait = (ms) => new Promise((r) => setTimeout(r, reduce ? 0 : ms));
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
  const gb = (n) => (n >= 100 ? Math.round(n) : Math.round(n * 10) / 10).toLocaleString("en-US") + " GB";

  $$("[data-buy]").forEach((a) => { if (CONFIG.buyURL !== "#pricing") a.href = CONFIG.buyURL; });
  $$("[data-download]").forEach((a) => { if (CONFIG.downloadURL !== "#pricing") a.href = CONFIG.downloadURL; });

  // ---- Reveal on scroll ----
  const io = new IntersectionObserver((entries) => {
    entries.forEach((e) => {
      if (!e.isIntersecting) return;
      e.target.classList.add("in");
      io.unobserve(e.target);
      e.target.dispatchEvent(new CustomEvent("revealed"));
    });
  }, { threshold: 0.18 });
  $$(".reveal").forEach((el) => io.observe(el));

  // ---- Count-ups ----
  function countUp(el) {
    const target = +el.dataset.count, suffix = el.dataset.suffix || "";
    const start = performance.now(), dur = reduce ? 1 : 1200;
    const tick = (t) => {
      const p = Math.min(1, (t - start) / dur), e = 1 - Math.pow(1 - p, 3);
      el.textContent = Math.round(target * e) + suffix;
      if (p < 1) requestAnimationFrame(tick);
    };
    requestAnimationFrame(tick);
  }
  const statsRow = $(".stats .grid");
  statsRow?.addEventListener("revealed", () => $$("[data-count]", statsRow).forEach(countUp));

  // ---- System Data explained, line by line ----
  const explain = $("#explain");
  if (explain) {
    const obs = new IntersectionObserver(async (entries) => {
      if (!entries[0].isIntersecting) return;
      obs.disconnect();
      for (const li of $$("li", explain)) { li.classList.add("in"); await wait(140); }
    }, { threshold: 0.3 });
    obs.observe(explain);
  }

  // ---- Pro plan lifts ----
  const pro = $("#proPlan");
  pro?.addEventListener("revealed", () => setTimeout(() => pro.classList.add("lift"), reduce ? 0 : 450));

  // ======================================================================
  // HERO: the grey "System Data" splits into explained pieces.
  // ======================================================================
  const TOTAL = 494;
  const heroSegments = [
    { name: "Caches & logs", gb: 154, color: "#f59e0b" },
    { name: "Photos & Messages", gb: 112, color: "#eab308" },
    { name: "Backups", gb: 86, color: "#a855f7" },
    { name: "App downloads", gb: 45, color: "#22c55e" },
    { name: "Developer files", gb: 44, color: "#3b82f6" },
    { name: "Apps", gb: 41, color: "#6366f1" },
  ];
  const heroRows = [
    { icon: "🎞️", tint: "#f59e0b", name: "Adobe video previews", sum: "Preview copies of every video you edited.", size: "139 GB", risk: "safe" },
    { icon: "📱", tint: "#a855f7", name: "iPhone & iPad backups", sum: "Including an iPad you sold in 2022.", size: "85.9 GB", risk: "review" },
    { icon: "🐳", tint: "#22c55e", name: "Docker disk image", sum: "One big file that rarely shrinks by itself.", size: "31.4 GB", risk: "review" },
    { icon: "🔨", tint: "#3b82f6", name: "Xcode build files", sum: "Rebuilt automatically the next time you build.", size: "20.4 GB", risk: "safe" },
  ];
  const riskLabel = { safe: "✓ Safe to remove", review: "👁 Have a look first", guide: "📖 Use Apple's tools" };

  async function hero() {
    const bar = $("#heroBar"), legend = $("#heroLegend"), rows = $("#heroRows");
    if (!bar) return;
    // Start like System Settings: one big mystery.
    const sys = document.createElement("div");
    sys.className = "seg sys";
    bar.appendChild(sys);
    const label = document.createElement("span");
    label.className = "mystery";
    label.textContent = "System Data · 152 GB ?";
    bar.appendChild(label);
    const segs = heroSegments.map((s) => {
      const d = document.createElement("div");
      d.className = "seg";
      d.style.background = s.color;
      d.title = `${s.name}: ${s.gb} GB`;
      bar.insertBefore(d, sys);
      return d;
    });
    await wait(300);
    sys.style.flexBasis = (430 / TOTAL) * 100 + "%";
    label.style.left = "44%";
    await wait(1500);
    // Explain it.
    label.style.opacity = "0";
    sys.style.flexBasis = "0%";
    sys.style.opacity = "0";
    segs.forEach((d, i) => (d.style.flexBasis = (heroSegments[i].gb / TOTAL) * 100 + "%"));
    legend.innerHTML = heroSegments.map((s) => `<span><i style="background:${s.color}"></i>${esc(s.name)} <em>${s.gb} GB</em></span>`).join("");
    for (const span of $$("span", legend)) { span.classList.add("in"); await wait(70); }
    $("#heroCan").style.opacity = "1";
    rows.innerHTML = heroRows.map((r) => `
      <div class="row">
        <div class="tile" style="background:${r.tint}22">${r.icon}</div>
        <div><div class="n">${esc(r.name)} <span class="badge ${r.risk}">${riskLabel[r.risk]}</span></div><div class="s">${esc(r.sum)}</div></div>
        <div class="sz">${r.size}</div>
      </div>`).join("");
    for (const row of $$(".row", rows)) { row.classList.add("in"); await wait(110); }
    await wait(700);
    // And a messy file names itself.
    const toast = $("#heroToast");
    toast.classList.add("in");
    await wait(600);
    $("#toastOld").classList.add("strike");
    const target = "Kitepost invoice $1,511.52 2026-10-09.pdf";
    const out = $("#toastNew");
    for (let i = 1; i <= target.length; i++) { out.textContent = target.slice(0, i); await wait(24); }
  }
  hero();

  // ======================================================================
  // WHAT IT FINDS: the real list from the app (culprits.js).
  // ======================================================================
  const grid = $("#finds-grid");
  if (grid && window.KIPPLE_CATALOG) {
    const map = { safe: ["safe", "✓ Safe to remove"], review: ["review", "👁 Have a look first"], guideOnly: ["guide", "📖 Apple's tools"] };
    grid.innerHTML = window.KIPPLE_CATALOG.culprits.map((c, i) => `
      <div class="card find reveal ${["d1", "d2", "d3"][i % 3]}">
        <div class="t"><b>${esc(c.name)}</b><span class="badge ${map[c.risk][0]}">${map[c.risk][1]}</span></div>
        <p>${esc(c.summary)}</p>
      </div>`).join("");
    $$(".find", grid).forEach((el) => io.observe(el));
  }

  // ======================================================================
  // DEMO: a small, honest copy of the app.
  // ======================================================================
  const side = $("#demoSide"), main = $("#demoMain"), back = $("#sheetBack"), sheet = $("#sheet");
  if (!side) return;

  const icons = { drive: "#i-drive", down: "#i-down", desk: "#i-desk", copy: "#i-copy", clock: "#i-clock" };
  const fresh = () => ({
    tab: "space",
    freeGB: 6.4,
    trashGB: 0,
    removed: new Set(),
    culprits: [
      { id: "adobe", icon: "🎞️", tint: "#f59e0b", name: "Adobe video previews", risk: "safe", size: 139.3,
        sum: "Preview copies Premiere makes of every video you edited.",
        explain: "Adobe Premiere keeps preview copies of every video you ever edited. These are safe to remove; Premiere recreates them if needed.",
        items: [["Media Cache Files", 137.2], ["Media Cache database", 2.1]] },
      { id: "xcode", icon: "🔨", tint: "#3b82f6", name: "Xcode build files", risk: "safe", size: 20.4,
        sum: "Temporary files Xcode makes every time it builds an app.",
        explain: "Xcode keeps a copy of every build so the next one is faster. Old projects keep theirs forever. Xcode makes new ones when needed.",
        items: [["Kipple-fhqzvbwk", 9.8], ["Weather-abcxyz", 6.2], ["OldProject-qqq", 4.4]] },
      { id: "installers", icon: "📦", tint: "#a16207", name: "Old macOS installers", risk: "safe", size: 14.8,
        sum: "Installers for macOS versions you already installed.",
        explain: "These “Install macOS” apps are only needed to install that version. You can download them again from the App Store.",
        items: [["Install macOS Sequoia", 14.8]] },
      { id: "caches", icon: "🧺", tint: "#f59e0b", name: "App caches", risk: "safe", size: 13.4,
        sum: "Temporary files apps keep so they open things faster.",
        explain: "Apps save copies of things they downloaded or worked out. Removing them is safe; apps rebuild what they need.",
        items: [["Spotify", 7.9], ["Google Chrome", 3.2], ["Slack", 1.4], ["Figma", 0.9]] },
      { id: "backups", icon: "📱", tint: "#a855f7", name: "iPhone & iPad backups", risk: "review", size: 85.9,
        sum: "Full backups of your phones and tablets, even ones you sold.",
        explain: "Each backup is a full copy of a device. Only remove a backup if you don't need it, or if the device also backs up to iCloud.",
        items: [["Anna's iPhone · backed up 3 March 2026", 64.2, false], ["Old iPad · backed up 12 June 2022", 21.7, true]] },
      { id: "docker", icon: "🐳", tint: "#22c55e", name: "Docker disk image", risk: "review", size: 31.4,
        sum: "One big file where Docker keeps its images and containers.",
        explain: "Docker's own cleanup removes stopped containers and unused images. Running ones are kept.",
        items: [["Docker disk", 31.4, true]] },
      { id: "photos", icon: "🖼️", tint: "#eab308", name: "Photos library", risk: "guide", size: 88.5,
        sum: "Your photos and videos. Kipple never touches it.",
        explain: "Most of this is your own photos. Apple's tools can shrink it safely:",
        steps: ["Photos › Settings › iCloud › Optimise Mac Storage.", "Quit Photos, hold ⌥⌘ while opening it, and choose Repair.", "Empty the Recently Deleted album."] },
    ],
    files: [
      ["168623.pdf", "Kitepost invoice $1,511.52 2026-10-09.pdf", "Invoices", "pdf"],
      ["document (20).pdf", "Western Power bill £84.20 2026-10-29.pdf", "Invoices", "pdf"],
      ["Receipt_9217889.pdf", "ZipRide receipt €27.75 2026-11-02.pdf", "Receipts", "pdf"],
      ["document.pdf", "Indus Airways ticket 2026-11-16.pdf", "Travel", "pdf"],
      ["scan0004.pdf", "Lease agreement 2026-09-01.pdf", "Contracts", "pdf"],
      ["statement_oct.pdf", "Northbank bank statement 2026-10-31.pdf", "Bank statements", "pdf"],
      ["IMG_4240.HEIC", "Photo 2026-11-04 at 19.22.10.HEIC", "Pictures", "heic"],
      ["Screenshot 2026-11-28 at 10.14.03.png", null, "Screenshots", "png"],
      ["Notion-3.12.0.dmg", null, "Installers", "dmg"],
      ["budget-q4.xlsx", null, "Spreadsheets", "xlsx"],
      ["x7f2a9.bin", "unsure", null, "bin"],
    ],
    tidy: "idle", // idle → reading → ready → done
    folders: {},
  });
  let S = fresh();

  // ---- Sidebar ----
  function renderSide() {
    const it = (key, icon, name, badge, on) =>
      `<div class="it ${on ? "on" : ""}" data-go="${key}" style="cursor:pointer"><svg class="ic"><use href="${icon}"/></svg>${name}${badge ? `<span class="b">${badge}</span>` : ""}</div>`;
    side.innerHTML = `
      <h6>Space</h6>${it("space", icons.drive, "Storage", S.removed.size ? "" : "251 GB", S.tab === "space")}
      <h6>Tidy</h6>${it("tidy", icons.down, "Downloads", S.tidy === "done" ? "" : S.files.length, S.tab === "tidy")}
      ${it("tidy", icons.desk, "Desktop", "38", false)}
      <h6>Clean up</h6>${it("space", icons.copy, "Duplicates", "", false)}${it("tidy", icons.clock, "History", "", false)}`;
    $$("[data-go]", side).forEach((el) => el.addEventListener("click", () => setTab(el.dataset.go)));
  }

  function setTab(tab) {
    S.tab = tab;
    $$(".tabs button").forEach((b) => { b.classList.toggle("on", b.dataset.tab === tab); b.setAttribute("aria-selected", b.dataset.tab === tab); });
    render();
  }
  $$(".tabs button").forEach((b) => b.addEventListener("click", () => setTab(b.dataset.tab)));

  function render() {
    renderSide();
    S.tab === "space" ? renderSpace() : renderTidy();
  }

  // ---- Make room ----
  function renderSpace() {
    const left = S.culprits.filter((c) => !S.removed.has(c.id));
    const used = TOTAL - S.freeGB;
    const groups = [["safe", "Safe to remove"], ["review", "Have a look first"], ["guide", "Tidy up with Apple's tools"]];
    main.innerHTML = `
      <div class="card disk">
        <div class="top">
          <div><div class="hd">Macintosh HD</div>
            <div class="free" style="color:${S.freeGB < 10 ? "var(--danger)" : "inherit"}">${gb(S.freeGB)} free</div>
            <div class="used">${gb(used)} used of ${TOTAL} GB</div></div>
          ${S.trashGB > 0 ? `<div class="can">In the Trash <b style="color:var(--ink)">${gb(S.trashGB)}</b><button class="mini" id="emptyTrash" style="margin-top:6px">Empty Trash…</button></div>` : ""}
        </div>
        <div class="bar">
          ${heroSegments.map((s) => `<div class="seg" style="flex:0 0 ${(s.gb / TOTAL) * 100 * (used / (TOTAL - 6.4))}%;background:${s.color}"></div>`).join("")}
        </div>
        <div class="used" style="font-size:12.5px">${S.freeGB < 10 ? "⚠️ Your Mac is almost full. Start with the safe items below." : "Nice. That's room to breathe."}</div>
      </div>
      ${groups.map(([risk, title]) => {
        const list = left.filter((c) => c.risk === risk);
        if (!list.length) return "";
        return `<div style="margin:18px 2px 8px;font-weight:700;font-size:14px">${title}</div>
          <div class="card">${list.map((c) => `
            <div class="row in d-row" data-open="${c.id}">
              <div class="tile" style="background:${c.tint}22">${c.icon}</div>
              <div><div class="n">${esc(c.name)} <span class="badge ${c.risk}">${riskLabel[c.risk]}</span></div><div class="s">${esc(c.sum)}</div></div>
              <div class="act"><div class="sz">${gb(c.size)}</div>
                <button class="mini ${c.risk === "safe" ? "" : "ghost"}" data-act="${c.id}">${c.risk === "safe" ? "Clean" : c.risk === "review" ? "Review…" : "Show me how"}</button></div>
            </div>`).join("")}</div>`;
      }).join("")}`;
    $$("[data-open]", main).forEach((el) => el.addEventListener("click", (e) => {
      if (e.target.closest("[data-act]")) return;
      openDetail(el.dataset.open);
    }));
    $$("[data-act]", main).forEach((el) => el.addEventListener("click", () => {
      const c = S.culprits.find((x) => x.id === el.dataset.act);
      c.risk === "safe" ? confirmTrash(c, c.items) : openDetail(c.id);
    }));
    $("#emptyTrash")?.addEventListener("click", confirmEmpty);
  }

  function openDetail(id) {
    const c = S.culprits.find((x) => x.id === id);
    const pick = c.risk === "review";
    showSheet(`
      <h4>${c.icon} ${esc(c.name)}</h4>
      <p>${esc(c.explain)}</p>
      ${c.steps ? `<ol style="padding-left:20px;margin:0 0 14px">${c.steps.map((s) => `<li style="margin:6px 0">${esc(s)}</li>`).join("")}</ol>` : ""}
      ${c.items ? `<div class="list">${c.items.map((it, i) => `
        <label class="li" style="cursor:${pick ? "pointer" : "default"}">
          <span>${pick ? `<input type="checkbox" data-i="${i}" ${it[2] ? "checked" : ""}> ` : ""}${esc(it[0])}</span><span>${gb(it[1])}</span>
        </label>`).join("")}</div>` : ""}
      ${c.risk !== "guide" ? `<div class="note">↶ Everything goes to the Trash first, so you can put it back.</div>` : ""}
      <div class="acts" style="margin-top:16px">
        <button class="mini ghost" data-close>Close</button>
        ${c.risk !== "guide" ? `<button class="mini" id="detailGo">Move to Trash…</button>` : ""}
      </div>`);
    $("#detailGo")?.addEventListener("click", () => {
      const items = pick ? $$("input[data-i]", sheet).filter((x) => x.checked).map((x) => c.items[+x.dataset.i]) : c.items;
      if (!items.length) return;
      confirmTrash(c, items);
    });
  }

  function confirmTrash(c, items) {
    const total = items.reduce((a, b) => a + b[1], 0);
    showSheet(`
      <h4>Move ${items.length} item${items.length > 1 ? "s" : ""} to the Trash?</h4>
      <p>You can put anything back from the Trash until you empty it. Every item is listed below.</p>
      <div class="list">${items.map((it) => `<div class="li"><span>${esc(it[0])}</span><span>${gb(it[1])}</span></div>`).join("")}</div>
      <div class="acts"><span style="margin-right:auto;font-weight:700">Total ${gb(total)}</span>
        <button class="mini ghost" data-close>Cancel</button><button class="mini" id="goTrash">Move to Trash</button></div>`);
    $("#goTrash").addEventListener("click", async () => {
      hideSheet();
      const row = $(`[data-open="${c.id}"]`, main);
      row?.classList.add("gone");
      await wait(450);
      c.size -= total;
      c.items = c.items.filter((it) => !items.includes(it));
      if (!c.items.length || c.size < 0.05) S.removed.add(c.id);
      S.trashGB += total;
      render();
    });
  }

  function confirmEmpty() {
    showSheet(`
      <h4>Empty the Trash?</h4>
      <p>This is the step that gives the space back. Everything in the Trash is deleted for good.</p>
      <div class="acts"><button class="mini ghost" data-close>Cancel</button><button class="mini" id="goEmpty" style="background:var(--review)">Empty Trash</button></div>`);
    $("#goEmpty").addEventListener("click", () => {
      hideSheet();
      const from = S.freeGB, to = S.freeGB + S.trashGB;
      S.trashGB = 0;
      const start = performance.now();
      const tick = (t) => {
        const p = Math.min(1, (t - start) / (reduce ? 1 : 900));
        S.freeGB = from + (to - from) * (1 - Math.pow(1 - p, 3));
        renderSpace();
        if (p < 1) requestAnimationFrame(tick);
      };
      requestAnimationFrame(tick);
    });
  }

  // ---- Make order ----
  function renderTidy() {
    const counts = {};
    if (S.tidy === "done") S.files.forEach((f) => f[2] && (counts[f[2]] = (counts[f[2]] || 0) + 1));
    const folderNames = [...new Set(S.files.map((f) => f[2]).filter(Boolean))];
    main.innerHTML = `
      <div style="display:flex;justify-content:space-between;align-items:flex-end;gap:16px;flex-wrap:wrap">
        <div><div style="font-family:var(--display);font-size:28px;font-weight:800;letter-spacing:-.02em">Tidy your <span class="tone">Downloads</span></div>
          <div class="used">Kipple reads each file on this Mac and suggests a clear name and the right folder.</div></div>
        <div id="tidyCta"></div>
      </div>
      <div class="folders">${folderNames.map((n) => `
        <div class="folder" data-folder="${esc(n)}">📁<div><b>${esc(n)}</b><small>${counts[n] || 0} file${counts[n] === 1 ? "" : "s"}</small></div></div>`).join("")}</div>
      <div class="card" id="tidyList">${S.tidy === "done" ? `<div style="padding:28px;text-align:center"><div style="font-size:40px">✅</div>
        <div style="font-weight:750;font-size:18px;margin-top:6px">Tidied ${S.files.filter((f) => f[2]).length} files into ${folderNames.length} folders</div>
        <div class="used">Every file can go back to its old name and place.</div></div>` : S.files.map((f, i) => tidyRow(f, i)).join("")}</div>`;
    const cta = $("#tidyCta");
    if (S.tidy === "idle") cta.innerHTML = `<button class="mini" style="height:36px;padding:0 16px" id="readBtn">🔍 Read ${S.files.length} files</button>`;
    if (S.tidy === "ready") cta.innerHTML = `<button class="mini" style="height:36px;padding:0 16px" id="tidyBtn">Tidy ${S.files.filter((f) => f[2]).length} files</button>`;
    if (S.tidy === "done") cta.innerHTML = `<button class="mini ghost" style="height:36px;padding:0 16px" id="undoBtn">↶ Undo</button>`;
    $("#readBtn")?.addEventListener("click", readFiles);
    $("#tidyBtn")?.addEventListener("click", tidyFiles);
    $("#undoBtn")?.addEventListener("click", () => { S.tidy = "ready"; render(); });
  }

  function tidyRow(f, i, state = S.tidy) {
    const [old, neu, folder, ext] = f;
    if (state === "idle") return `<div class="t-row" data-row="${i}"><span></span><div class="doc" data-ext="${ext.toUpperCase()}"></div><div><div class="nm">${esc(old)}</div><div class="was">Not read yet</div></div><span></span></div>`;
    if (state === "reading") return `<div class="t-row reading" data-row="${i}"><span></span><div class="doc shimmer" data-ext="${ext.toUpperCase()}"></div><div><div class="nm">${esc(old)}</div><div class="was">Reading on this Mac…</div></div><span></span></div>`;
    if (neu === "unsure") return `<div class="t-row" data-row="${i}"><span></span><div class="doc" data-ext="${ext.toUpperCase()}"></div><div><div class="nm">${esc(old)}</div><div class="was" style="color:var(--review)">Not sure what this is, so it stays as it is</div></div><span></span></div>`;
    return `<div class="t-row" data-row="${i}"><span class="ck">✓</span><div class="doc" data-ext="${ext.toUpperCase()}"></div>
      <div><div class="nm">${esc(neu || old)}</div><div class="was">${neu ? `was ${esc(old)}` : "name kept"}</div></div><span class="chip">📁 ${esc(folder)}</span></div>`;
  }

  async function readFiles() {
    S.tidy = "reading";
    render();
    const list = $("#tidyList");
    for (let i = 0; i < S.files.length; i++) {
      await wait(180);
      const row = $(`[data-row="${i}"]`, list);
      if (row) row.outerHTML = tidyRow(S.files[i], i, "ready");
    }
    S.tidy = "ready";
    render();
  }

  async function tidyFiles() {
    const list = $("#tidyList");
    for (let i = 0; i < S.files.length; i++) {
      const f = S.files[i];
      if (!f[2]) continue;
      const row = $(`[data-row="${i}"]`, list);
      row?.classList.add("flown");
      const card = $(`[data-folder="${CSS.escape(f[2])}"]`, main);
      if (card) {
        const small = $("small", card);
        const n = (+small.textContent.split(" ")[0] || 0) + 1;
        small.textContent = `${n} file${n === 1 ? "" : "s"}`;
        card.classList.add("pulse");
        setTimeout(() => card.classList.remove("pulse"), 280);
      }
      await wait(150);
    }
    await wait(300);
    S.tidy = "done";
    render();
  }

  // ---- Sheet ----
  function showSheet(html) {
    sheet.innerHTML = html;
    back.classList.add("on");
    $$("[data-close]", sheet).forEach((b) => b.addEventListener("click", hideSheet));
    setTimeout(() => $("button:last-of-type", sheet)?.focus({ preventScroll: true }), 50);
  }
  function hideSheet() { back.classList.remove("on"); }
  back.addEventListener("click", (e) => { if (e.target === back) hideSheet(); });
  document.addEventListener("keydown", (e) => { if (e.key === "Escape") hideSheet(); });

  render();
})();
