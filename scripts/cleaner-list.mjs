// The page "Mac cleaners compared" (pages/mac-cleaners.html): every table and every number in it is made from guides/cleaners.json.
// A price, a version or a rule about the Trash is changed there, once. It's plain HTML, so it can be read without a script.
import { esc } from "./build-guides.mjs";

const GOES = { trash: ["safe", "To the Trash"], part: ["care", "Partly for good"], gone: ["care", "Gone for good"], unsaid: ["keep", "Not said"] };
const GROUPS = [
  ["all", "Cleaners that do several jobs", "Caches, big files, removing apps and more, in one window. All of these cost something in the end, except the free versions of CCleaner and Cleaner One."],
  ["free", "Free cleaners", "Nothing is locked in these. Behind most of them is one person."],
  ["apps", "Uninstallers", "These find the files an app leaves behind. They don't clean anything else."],
  ["map", "Disk maps", "They show what's big, and leave the decision to you."],
  ["dev", "Cleaners for people who write software", "For Xcode, package caches and build folders. If you don't know those words, you don't need one of these."],
];
const money = (n) => `$${n.toFixed(2).replace(/\.00$/, "")}`;
const and = (list) => list.length < 2 ? list.join("") : `${list.slice(0, -1).join(", ")} and ${list.at(-1)}`;
const NUMBERS = ["none", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"];
const word = (n) => NUMBERS[n] ?? String(n);
const Word = (n) => word(n).replace(/^./, (c) => c.toUpperCase());
const MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
const when = (d) => !d ? "" : `${MONTHS[+d.slice(5, 7) - 1].slice(0, 3)} ${d.length > 7 ? `${+d.slice(8)}, ` : ""}${d.slice(0, 4)}`;
const older = (a, b) => a.split(".")[0] - b.split(".")[0] || (a.split(".")[1] ?? 0) - (b.split(".")[1] ?? 0);

export function cleanerList(raw, facts, titles) {
  const all = JSON.parse(JSON.stringify(raw).replace(/\{\{(\w+)\}\}/g, (_, k) => { if (!facts[k]) throw new Error(`cleaners.json: no fact called ${k}`); return facts[k]; }));
  for (const c of all) {
    if (!c.page && !titles.has(c.guide)) throw new Error(`cleaners.json: no guide called ${c.guide}`);
    if (!GOES[c.goes] || !["all", "part", "look", "no"].includes(c.free)) throw new Error(`cleaners.json: ${c.name}: goes or free`);
  }
  const jump = (c) => `<a href="#${c.id}">${esc(c.name)}</a>`;
  const names = (test) => and(all.filter(test).sort((a, b) => a.name.localeCompare(b.name)).map(jump));
  const count = (test) => all.filter(test).length;
  const open = (c) => c.open === "open" ? "open source" : c.open === "part" ? "partly open source" : c.open === "public" ? "code is public" : "";
  const out = (href, text) => href ? `<a href="${esc(href)}">${text}</a>` : text;

  const HEADS = ["Cleaner", "Price", "Without paying", "Deleted files go", "Newest version"];
  const row = (c) => {
    const guide = c.page ?? `/guides/${c.guide}`, title = c.page ? "The facts about Kipple" : titles.get(c.guide);
    const small = [c.by === "ours" ? "ours" : c.by, open(c)].filter(Boolean).join(", ");
    return `<tr id="${c.id}"><th><a href="${guide}" title="${esc(title)}">${esc(c.name)}</a><small>${esc(small)}</small></th><td data-th="${HEADS[1]}">${out(c.priceUrl ?? c.url, esc(c.price))}</td><td data-th="${HEADS[2]}">${esc(c.freeText)}</td><td data-th="${HEADS[3]}"><span class="v v-${GOES[c.goes][0]}">${GOES[c.goes][1]}</span>${c.goesText ? ` ${out(c.goesUrl, esc(c.goesText))}` : ""}</td><td data-th="${HEADS[4]}">${esc(c.version)}${c.date ? `, ${when(c.date)}` : ""}${c.macos ? `<br>${esc(c.macos).replace(/macOS (?=\d)/g, "macOS&nbsp;")}` : ""}</td></tr>`;
  };
  const cleanerTables = GROUPS.map(([id, name, intro]) => {
    const list = all.filter((c) => c.group === id).sort((a, b) => a.name.localeCompare(b.name));
    return `<h3 id="${id}">${name}</h3>\n<p>${intro}</p>\n<div class="gtable clist"><table><thead><tr>${HEADS.map((h) => `<th>${h}</th>`).join("")}</tr></thead><tbody>\n${list.map(row).join("\n")}\n</tbody></table></div>`;
  }).join("\n");

  // What it costs you over three years, the cheaper way to pay first.
  const paid = all.filter((c) => c.once || c.three).map((c) => ({ ...c, best: Math.min(c.once ?? Infinity, c.three ?? Infinity) })).sort((a, b) => a.best - b.best);
  const cell = (c, n) => n === undefined ? "Not possible" : n === c.best ? `<b>${money(n)}</b>` : money(n);
  const priceTable = `<div class="gtable gslim"><table><thead><tr><th>Cleaner</th><th>Paid once</th><th>Three years of the plan</th></tr></thead><tbody>\n${paid.map((c) => `<tr><th>${jump(c)}</th><td class="num">${cell(c, c.once)}</td><td class="num">${c.three === undefined ? "Has none" : cell(c, c.three)}</td></tr>`).join("\n")}\n</tbody></table></div>`;

  const ai = all.filter((c) => c.ai);
  const aiTable = `<div class="gtable"><table><thead><tr><th>Cleaner</th><th>What the AI does</th><th>Where it runs</th></tr></thead><tbody>\n${ai.map((c) => `<tr><th>${jump(c)}</th><td>${esc(c.ai)}</td><td>${out(c.aiUrl, esc(c.aiWhere))}</td></tr>`).join("\n")}\n</tbody></table></div>`;

  const systems = [...new Set(all.map((c) => c.from).filter((v) => v && older(v, "13") < 0))].sort(older);
  const oldTable = `<div class="gtable gslim"><table><thead><tr><th>Runs from</th><th>Cleaners</th></tr></thead><tbody>\n${systems.map((v) => `<tr><th>macOS&nbsp;${v}</th><td>${names((c) => c.from === v)}</td></tr>`).join("\n")}\n</tbody></table></div>`;

  return {
    data: all,
    tokens: {
      cleanerCount: String(all.length), cleanersFree: String(count((c) => c.free === "all")), cleanersOpen: word(count((c) => c.open === "open")), CleanersOpen: Word(count((c) => c.open === "open")),
      cleanersTrash: String(count((c) => c.goes === "trash")), cleanersGone: word(count((c) => c.goes === "gone" || c.goes === "part")), CleanersGone: Word(count((c) => c.goes === "gone" || c.goes === "part")), cleanersUnsaid: String(count((c) => c.goes === "unsaid")),
      cleanersAI: word(ai.length), CleanersAI: Word(ai.length), cleanerCheapest: money(Math.min(...paid.map((c) => c.once ?? Infinity))), cleanerDearest: money(Math.max(...paid.map((c) => c.best))),
      namesFree: names((c) => c.free === "all"), namesOpen: names((c) => c.open === "open"), namesTrash: names((c) => c.goes === "trash"), namesPart: names((c) => c.goes === "part"), namesGone: names((c) => c.goes === "gone"), namesUnsaid: names((c) => c.goes === "unsaid"),
      namesAgent: names((c) => c.agent),
      cleanerTables, priceTable, aiTable, oldTable,
    },
  };
}
