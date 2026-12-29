// The page "Mac storage words" (pages/mac-storage-terms.html): one table for each topic, made from guides/terms.json. A word gets two or three plain
// sentences and leads to the guide that says what to do about it. What it says has to be what the guide says.
import { esc, slugify } from "./build-guides.mjs";
import { linkLast } from "./folder-list.mjs";

const TOPICS = [
  ["settings", "What do the words in Storage settings mean?", "You see them in System Settings › General › Storage. Several don't mean what they seem to."],
  ["disk", "What do the words about the disk mean?", "You meet these in Disk Utility, in disk apps and in answers on forums."],
  ["folders", "What do the names of folders and files mean?", "The ones people ask about most. For any other folder, there's <a href=\"/mac-folders\">the list from A to Z</a>."],
  ["cloud", "What do the words about iCloud and other clouds mean?", "They decide whether a file takes space on your Mac, online, or in both places."],
  ["tools", "What do cleaner apps mean by these words?", "Some come from Apple, and some only from the makers of cleaners."],
];
export const termId = (t) => `word-${slugify(t.term)}`;

export function termList(terms, titles) {
  for (const t of terms) if (!TOPICS.some(([id]) => id === t.topic)) throw new Error(`terms.json: no topic called ${t.topic}`);
  const ids = terms.map(termId);
  if (new Set(ids).size !== ids.length) throw new Error("terms.json: a word is in it twice");
  const tables = TOPICS.map(([id, name, intro]) => {
    const rows = terms.filter((t) => t.topic === id).map((t) => {
      const title = titles.get(t.to.split("#")[0]);
      if (!title) throw new Error(`terms.json: no guide called ${t.to}`);
      return `<tr id="${termId(t)}"><th>${esc(t.term)}${t.also ? `<small>${t.also.map(esc).join(", ")}</small>` : ""}</th><td>${esc(t.what)} ${linkLast(t.then, `/guides/${t.to}`, title)}</td></tr>`;
    });
    return `<h2 id="${id}">${name}</h2>\n<p>${intro}</p>\n<div class="gtable flist wlist"><table><thead><tr><th>Word</th><th>What it means</th></tr></thead><tbody>\n${rows.join("\n")}\n</tbody></table></div>`;
  });
  const sorted = [...terms].sort((a, b) => a.term.replace(/^\W+/, "").localeCompare(b.term.replace(/^\W+/, "")));
  return { termCount: String(terms.length), termTables: tables.join("\n"), termIndex: `<p>${sorted.map((t) => `<a href="#${termId(t)}">${esc(t.term)}</a>`).join(" · ")}</p>` };
}
