// The page "Mac storage in numbers" (pages/mac-storage-tests.html): one table for each topic, made from guides/tests.json. Every line comes from
// a test we ran ourselves and leads to the guide that describes it. The same lines are in site/tests.json.
import { esc } from "./build-guides.mjs";

const TOPICS = [
  ["speed", "What makes a Mac slower, or faster?", "Less than people say. The Macs were rented M1 models with 7 GB of memory."],
  ["space", "What gives space back, and what doesn't?", "We looked at the free space before and after."],
  ["full", "What happens on a full disk, and in the Trash?", "We filled a disk until nothing could be saved, and put awkward things in the Trash."],
  ["numbers", "Why do the numbers never match?", "The same disk, asked in different places."],
  ["size", "How big are these things?", "On our test Macs. On yours, most of them are bigger, because you use it every day."],
  ["files", "What does Finder do with your files?", "Two searches and two ways to rename."],
  ["tools", "What do cleaners and AI do?", "One cleaner and two tests with AI, which don't need a Mac."],
];

export function testList(tests) {
  for (const x of tests) if (!TOPICS.some(([id]) => id === x.topic)) throw new Error(`tests.json: no topic called ${x.topic}`);
  const tables = TOPICS.map(([id, name, intro]) => {
    const rows = tests.filter((x) => x.topic === id).map((x) => `<tr><th><a href="${x.to}">${esc(x.test)}</a></th><td>${esc(x.result)}</td><td>${x.macos.length ? x.macos.join(", ") : "Not needed"}</td></tr>`);
    return `<h2 id="${id}">${name}</h2>\n<p>${intro}</p>\n<div class="gtable"><table><thead><tr><th>What we did</th><th>What happened</th><th>macOS</th></tr></thead><tbody>\n${rows.join("\n")}\n</tbody></table></div>`;
  });
  return { testCount: String(tests.length), testTables: tables.join("\n") };
}
