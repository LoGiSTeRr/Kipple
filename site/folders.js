// The search box on the guides page and "What is this folder?" in guides. It looks names and paths up in folders.json, here in the browser:
// what somebody types is never sent anywhere. The answers are written in guides/folders.json.
(() => {
  const input = document.getElementById("fq"), out = document.getElementById("fres");
  if (!input || !out) return;
  const VERDICT = { safe: "Safe", care: "Your call", keep: "Leave it" };
  let list = null, loading = null;

  /// "/Users/anna/Library/Caches/" and "~/library/caches" are the same place, "/Library/Caches" is another one.
  const tidy = (s) => {
    const t = s.trim().replace(/^["']|["']$/g, "").replace(/^file:\/\//i, "").replace(/\\(.)/g, "$1").replace(/^\/Volumes\/Macintosh HD(?=\/|$)/i, "")
      .replace(/^\/System\/Volumes\/Data(?=\/.)/i, "").replace(/^\/Users\/(?!Shared(?:\/|$)|Deleted Users(?:\/|$))[^/]+/i, "~").replace(/^\$HOME(?=\/|$)/, "~");
    return (t.length > 1 ? t.replace(/\/+$/, "") : t).toLowerCase();
  };
  const last = (p) => p.split("/").pop();
  const isPath = (q) => /^[~/]/.test(q);

  function load() {
    loading ??= fetch("/folders.json").then((r) => { if (!r.ok) throw new Error(r.status); return r.json(); })
      .then((all) => { list = all.flatMap((f) => [...f.at, ...(f.also ?? [])].map((at, i) => ({ f, at, key: at.toLowerCase(), nickname: i >= f.at.length }))); })
      .catch(() => { loading = null; });
    return loading;
  }

  function score(e, q, name) {
    if (e.key === q) return 100;
    // A folder somebody calls "Trash" in their Documents isn't the Trash.
    if (e.nickname && isPath(q)) return 0;
    const own = last(e.key).replace("*", "");
    // "*.lrcat" is any name with that ending, "swapfile*" any name that starts like that. The longest pattern wins.
    if (e.key.startsWith("*") && name.endsWith(own)) return 96 + own.length / 100;
    if (e.key.endsWith("*") && name.startsWith(own) && (!isPath(q) || !e.key.includes("/") || q.startsWith(e.key.slice(0, -1)))) return 96;
    if (own === name && !e.key.includes("/")) return 96;   // found anywhere, like node_modules
    if (!isPath(q) && e.key.endsWith("/" + q)) return 90;
    if (own === name) return 80;
    if (own === "." + name) return 90;
    if (own.startsWith(name) || own.replace(/^\./, "").startsWith(name)) return 60;
    if (name.length > 3 && own.includes(name)) return 40;
    return name.length > 3 && e.f.what.toLowerCase().includes(name) ? 20 : 0;
  }

  /// The best place of each entry, best entries first.
  function find(q) {
    const name = last(q), best = new Map();
    if (name.length < 2 && q.length > 2) return [];
    for (const e of list) { const s = score(e, q, name); if (s && s > (best.get(e.f)?.s ?? 0)) best.set(e.f, { s, e }); }
    const near = (h) => (h.e.key.startsWith("~/library/") ? 2 : h.e.key.startsWith("~") ? 1 : 0);
    let hits = [...best.values()].sort((a, b) => b.s - a.s || near(b) - near(a) || a.e.key.length - b.e.key.length);
    if (hits[0]?.s >= 90) hits = hits.filter((h) => h.s >= 80);
    return hits;
  }

  /// The closest folder around a path that we know.
  function around(q) {
    for (let p = q; p.lastIndexOf("/") > 0;) { p = p.slice(0, p.lastIndexOf("/")); const e = list.find((x) => x.key === p); if (e) return e; }
    return null;
  }

  /// Names that are codes: they say whose folder it is, though we don't know the folder.
  function code(name) {
    const to = "what-is-this-folder-on-my-mac#name", guide = "How to read names like this";
    if (/^com_apple_mobileasset/.test(name)) return { v: "keep", what: "A download macOS made for itself.", then: "Not in Finder. Some of them can go through settings.", to: "what-is-assetsv2-on-mac#smaller", guide: "Which of these downloads can go?" };
    if (/^(group\.)?com\.apple\./.test(name)) return { v: "keep", what: "The name says it belongs to macOS or one of Apple's apps.", then: "We don't know this one, so leave it.", to, guide };
    if (/^[0-9a-f]{8}-[0-9a-f]{4}-/.test(name)) return { v: "care", what: "A code instead of a name. In Containers that's an iPhone or iPad app, in MobileSync a backup of a phone.", then: "Look inside before you decide.", to, guide };
    const maker = name.replace(/^[a-z0-9]{10}\.(?=.)/, (m) => (/\d/.test(m) ? "" : m)).replace(/^group\./, "").match(/^(?:com|org|net|io|app|de|me|co|dev|ai|us|uk|fr|ru|cn|jp|eu)\.([\w-]+)\./);
    if (maker) return { v: "care", what: `It belongs to an app. The name is a web address written backwards, and the maker here is "${maker[1]}".`, then: "If you still use something from them, leave it. If not, it may be a leftover.", to: "find-leftovers-of-deleted-mac-apps", guide: "How to find what deleted apps left behind" };
    if (/^[a-z0-9]{10}\./.test(name) && /\d/.test(name.slice(0, 10))) return { v: "care", what: "The first ten characters are a code for the maker of an app.", then: "Find out who it is before you delete anything.", to: "can-i-delete-group-containers-mac", guide: "How to look up such a code" };
    return null;
  }

  const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text) e.textContent = text; return e; };
  function card(name, where, f) {
    const a = el("a"), top = el("span", "ftop");
    a.href = "/guides/" + f.to;
    top.append(el("code", "", name), el("span", "v v-" + f.v, VERDICT[f.v]));
    if (where && where !== name) top.append(el("small", "", where));
    a.append(top, el("p", "", `${f.what} ${f.then}`), el("em", "", f.guide));
    return a;
  }
  function known(e) {
    const at = e.at.replace("*", "").trim(), short = /^\/[^/]+(\/[^/]+)?$/.test(at);
    return card(short ? at : last(at), at.includes("/") ? at : e.f.at[0].includes("/") ? e.f.at[0] : "", e.f);
  }
  const say = (text) => el("p", "fsay", text);

  // On the guides page the box finds guides too. Their titles and descriptions are on the page already, so this needs no list.
  const LITTLE = new Set("a an and any are as at be big can delete do does for from get have how i if in into is it its many me much my of off on or our out remove safe safely should so that the there these they this to too up use using was what when where which who why will with you your mac macs macbook".split(" "));
  const words = (s) => s.toLowerCase().replace(/[’']s\b/g, "").match(/[\p{L}\p{N}]+/gu) ?? [];
  const stem = (w) => (w.length > 4 ? w.replace(/(?:ies|es|s|ing|ed|y)$/, "") : w);
  const guides = [...document.querySelectorAll(".ggroup .gcard")].map((a) => ({ a, title: words(a.querySelector("b").textContent), text: words(a.querySelector("span").textContent + " " + a.pathname) }));
  function guidesFor(typed) {
    const ask = [...new Set(words(typed).filter((w) => w.length > 1 && !LITTLE.has(w)).map(stem))];
    if (!ask.length || isPath(typed)) return [];
    const scored = guides.map((g, i) => {
      let s = 0, found = 0;
      for (const w of ask) { const n = g.title.some((x) => x.startsWith(w)) ? 3 : g.text.some((x) => x.startsWith(w)) ? 1 : 0; s += n; found += n > 0; }
      return { g, i, s, found };
    }).filter((x) => x.found && x.found >= (ask.length < 3 ? ask.length : Math.ceil(ask.length * 0.6)));
    return scored.sort((a, b) => b.found - a.found || b.s - a.s || a.i - b.i).map((x) => x.g);
  }
  function addGuides(typed, most) {
    const hits = guidesFor(typed);
    if (!hits.length) return;
    if (out.children.length) out.append(say(hits.length === 1 ? "And a guide about it:" : "And guides about it:"));
    for (const g of hits.slice(0, most)) {
      const a = el("a"); a.href = g.a.getAttribute("href");
      a.append(el("b", "", g.a.querySelector("b").textContent), el("p", "", g.a.querySelector("span").textContent)); out.append(a);
    }
    if (hits.length > most) out.append(say(`${hits.length - most} more below on this page. Another word narrows it down.`));
  }

  function show() {
    const typed = input.value.trim(), q = tidy(typed);
    out.textContent = "";
    if (q.length < 2) return;
    if (!list) {
      load().then(() => { if (list) show(); else { const a = el("a", "", "The list didn't load. Here's the same thing as a page: folders from A to Z."); a.href = "/mac-folders"; out.replaceChildren(a); } });
      return;
    }
    const hits = find(q), name = last(q), shown = typed.replace(/[/"']+$/, "").split("/").pop();
    const exact = hits.filter((h) => h.s >= 95);
    if (exact.length) { out.append(...exact.slice(0, 1).map((h) => known(h.e))); addGuides(typed, 3); return; }
    const rule = hits[0]?.s >= 80 ? null : code(name), parent = isPath(q) ? around(q) : null;
    if (rule) out.append(card(shown, "", rule));
    if (parent) out.append(say(rule ? "It's inside this folder:" : "We don't know that one itself. It's inside this folder:"), known(parent));
    const more = (isPath(q) ? (parent && parent.key !== "/volumes" ? [] : hits.filter((h) => h.s >= 80)) : rule ? [] : hits.filter((h) => h.s > 20 || !guidesFor(typed).length)).slice(0, 4);
    if (isPath(q) && more.length) out.append(say("We know the same name in another place. That may be something else:"));
    out.append(...more.map((h) => known(h.e)));
    addGuides(typed, more.length ? 3 : 5);
    if (!out.children.length && guides.length && /\s/.test(q) && !isPath(q)) out.append(say("No guide about that yet. Try a single word, like Docker, photos or cache."));
    if (!out.children.length) {
      const p = el("p", "", "We don't know this one yet. As long as you don't know what it is either, leave it where it is. Is it big? "), a = el("a", "", "Kipple's AI can say what it is.");
      a.href = "/#ai"; p.append(a); out.append(p);
    }
  }

  input.addEventListener("focus", load, { once: true });
  input.addEventListener("input", show);
  for (const b of document.querySelectorAll("#fhint button")) b.addEventListener("click", () => { input.value = b.textContent; show(); input.focus(); });
  if (input.value) show();
})();
