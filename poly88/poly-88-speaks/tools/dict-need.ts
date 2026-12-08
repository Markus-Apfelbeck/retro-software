// The words of tools/common-words.ts that the program needs in its dictionary: those the NRL rules
// (with the dictionary as it is) say otherwise, stress included. Prints them as dictionary entries.
//   node tools/dict-need.ts
import { engineTables } from "../src/build.ts";
import { DICTIONARY } from "../src/dictionary.ts";
import { convert, normalize } from "../src/engine.ts";
import { COMMON } from "./common-words.ts";

const plain = engineTables();
const withc = engineTables(COMMON);
const need: [string, string][] = [];
for (const [w, p] of Object.entries(COMMON)) {
  if (DICTIONARY[w] === p) continue;
  const a = convert(normalize(w, "2026"), "2026", plain.t).phon.join(",");
  const b = convert(normalize(w, "2026"), "2026", withc.t).phon.join(",");
  if (a !== b) need.push([w, p]);
}
for (const [w, p] of need) console.log(`  ${w}: "${p}",`);
console.error(`${need.length} of ${Object.keys(COMMON).length} words differ from the rules`);
