// The list "Mac folders from A to Z" (pages/mac-folders.html): one table for each place, made from guides/folders.json, the same answers as
// the "What is this folder?" box. It's plain HTML, so it can be read without a script, by people and by search engines.
import { esc, slugify } from "./build-guides.mjs";

const VERDICT = { safe: "Safe", care: "Your call", keep: "Leave it" };
/// The first group that fits gets the folder. `cut` is the part of the path the heading already says; it's shown in gray.
const GROUPS = [
  ["anywhere", "Names you can find anywhere", "These are the same wherever they turn up. A star stands for any name.", (p) => !/^[~/]/.test(p), ""],
  ["application-support", "In Application Support", "Your apps' own data, inside your Library. Some of the biggest things on a Mac are here.", (p) => p.startsWith("~/Library/Application Support"), "~/Library/Application Support/"],
  ["caches", "In Caches", "Most of these come back by themselves. A few hold work you haven't saved.", (p) => p.startsWith("~/Library/Caches"), "~/Library/Caches/"],
  ["containers", "In Containers", "One private folder for each app. The names are web addresses written backwards.", (p) => p.startsWith("~/Library/Containers"), "~/Library/Containers/"],
  ["group-containers", "In Group Containers", "What apps from one maker share. The first ten characters are often a code for the maker.", (p) => p.startsWith("~/Library/Group Containers"), "~/Library/Group Containers/"],
  ["developer", "In Developer: Xcode's folders", "You only have these if you make apps, or once installed Xcode.", (p) => /^(~\/|\/)Library\/Developer/.test(p), ""],
  ["library", "The rest of your Library", "In Finder, choose <b>Go › Go to Folder…</b> and type <code>~/Library</code>.", (p) => p.startsWith("~/Library"), "~/Library/"],
  ["home", "In your home folder", "The folder with your name. What starts with a dot is hidden: press <kbd>Command</kbd> <kbd>Shift</kbd> <kbd>.</kbd> in Finder to see it.", (p) => p.startsWith("~/"), "~/"],
  ["disk", "Outside your home folder", "What everyone who uses this Mac shares, and macOS itself.", () => true, ""],
];
/// They come in this order on the page.
const ORDER = ["home", "library", "application-support", "caches", "containers", "group-containers", "developer", "disk", "anywhere"];

const key = (p) => p.replace(/^[~/.*\s]+/, "").toLowerCase();
export const idFor = (f) => "f-" + slugify(f.at[0].replace(/^~\/Library\//, "").replace(/^\//, "disk-").replace(/\*/g, ""));

function path(p, cut) {
  const known = cut && p.startsWith(cut) && p.length > cut.length ? cut : "";
  return `<code>${known ? `<span>${esc(known)}</span>` : ""}${esc(p.slice(known.length))}</code>`;
}

/// The last sentence of the advice leads to the guide, so no two hundred links say "More".
export function linkLast(text, href, title) {
  const at = text.slice(0, -1).lastIndexOf(". ") + 1;
  return `${esc(text.slice(0, at))}${at ? " " : ""}<a href="${href}" title="${esc(title)}">${esc(text.slice(at).trim())}</a>`;
}

export function folderList(folders, titles) {
  const groups = new Map(GROUPS.map(([id, name, intro, , cut]) => [id, { id, name, intro, cut, list: [] }]));
  for (const f of folders) groups.get(GROUPS.find((g) => g[3](f.at[0]))[0]).list.push(f);
  const ids = new Set();
  const sections = ORDER.map((id) => groups.get(id)).map((g) => {
    // The folder itself first, then what's in it.
    g.list.sort((a, b) => (b.at[0] + "/" === g.cut) - (a.at[0] + "/" === g.cut) || key(a.at[0]).localeCompare(key(b.at[0])));
    const rows = g.list.map((f) => {
      const row = idFor(f), title = titles.get(f.to.split("#")[0]);
      if (ids.has(row)) throw new Error(`folders.json: two places get the id ${row}`);
      if (!title) throw new Error(`folders.json: no guide called ${f.to}`);
      ids.add(row);
      return `<tr id="${row}"><th>${f.at.map((p) => path(p, g.cut)).join("<br>")}</th><td><span class="v v-${f.v}">${VERDICT[f.v]}</span></td><td>${esc(f.what)} ${linkLast(f.then, `/guides/${f.to}`, title)}</td></tr>`;
    });
    return `<h2 id="${g.id}">${g.name}</h2>\n<p>${g.intro}</p>\n<div class="gtable flist"><table><thead><tr><th>Folder</th><th>Can it go?</th><th>What it is, and what to do</th></tr></thead><tbody>\n${rows.join("\n")}\n</tbody></table></div>`;
  });
  const safe = folders.filter((f) => f.v === "safe").sort((a, b) => key(a.at[0]).localeCompare(key(b.at[0])));
  const count = (v) => String(folders.filter((f) => f.v === v).length);
  return {
    folderCount: String(folders.length), folderSafe: count("safe"), folderCare: count("care"), folderKeep: count("keep"),
    folderNames: String(folders.reduce((n, f) => n + f.at.length, 0)),
    safeFolders: `<div class="gtable flist"><table><thead><tr><th>Folder</th><th>What it is</th></tr></thead><tbody>\n${safe.map((f) => `<tr><th><a href="#${idFor(f)}">${path(f.at[0], "")}</a></th><td>${esc(f.what)}</td></tr>`).join("\n")}\n</tbody></table></div>`,
    folderTables: sections.join("\n"),
  };
}
