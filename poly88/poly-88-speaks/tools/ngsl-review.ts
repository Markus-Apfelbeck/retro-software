// What the rules (with the dictionary as it is) say for the NGSL's words by rank, for reviewing them:
//   node tools/ngsl-review.ts <NGSL_12_stats.csv> <from rank> <to rank>
// A word marked * is in the dictionary; the others are the rules' (src/dictionary-ngsl.ts lists the
// ones reviewed and found wrong).
import { readFileSync } from "node:fs";
import { engineTables } from "../src/build.ts";
import { convert, normalize, WORD } from "../src/engine.ts";
import { DICTIONARY } from "../src/dictionary.ts";
import { NRL, STRESS } from "../src/voice.ts";
const [csv, a, b] = process.argv.slice(2);
const [from, to] = [Number(a), Number(b)];
const rows = readFileSync(csv, "utf8").trim().split(/\r?\n/).slice(1).map((l) => l.split(","));
const { t } = engineTables();
const out: string[] = [];
for (const [lemma, rank] of rows) {
  const r = Number(rank);
  if (r < from || r > to) continue;
  const w = lemma.toUpperCase();
  if (!/^[A-Z]+$/.test(w)) { out.push(`${r} ${w} (skip)`); continue; }
  const tag = DICTIONARY[w] ? "D" : "";
  const { phon } = convert(normalize(w, "2026"), "2026", t);
  const s = phon.filter((b) => !(b & WORD) && b !== 0xff && b !== 41).map((b) => (b === STRESS ? "'" : NRL[b])).join(" ").replace(/' /g, "'");
  out.push(`${w}${tag ? "*" : ""}=${s}`);
}
console.log(out.join(" | "));
