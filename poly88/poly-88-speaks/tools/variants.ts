// Candidate voices for the next iteration of the 2026 voice, heard through tools/wer-loop.ts before
// one of them is written in 8080 code (asm/engine.inc) and src/engine.ts. Each takes the phoneme
// codes convert() makes (NRL's phonemes and the marks) and gives the cues for the card. They are
// tuned on the Harvard lists 1-5 and reported on lists 6-10, which no choice here looks at.
import { END, WORD } from "../src/engine.ts";
import { COMMON } from "./common-words.ts";
import { NGSL_DICTIONARY } from "../src/dictionary-ngsl.ts";
import { inflect } from "./inflect.ts";
import { COMMA, DASH, GAP, NRL, PERIOD, QUEST, sc, STRESS, VOWEL_LAST, type Cue, type MapRule } from "../src/voice.ts";

export type Variant = (phon: number[], map: MapRule[], vtab: number[][][], line: string) => Cue[];

/** The knobs of voice2026 (src/engine.ts); `base()` is that voice exactly. */
export interface Knobs {
  /** The clock for the whole utterance (8 PAiA's setting; a lower value is faster and higher). */
  clock: number;
  /** The clock of a question's last word. */
  questionClock: number;
  /** A pause phoneme between words (none: only PA0 between two vowels, as now). */
  wordGap: "none" | "PA0" | "PA0-before-stop" | "PA0x2";
  /** Stressed vowels: the variant table's column (0 stressed, as now; 2 the long one). */
  stressedColumn: 0 | 2;
  /** Where the vowels come from: the 2026 table (stressed, unstressed, final) or the NRL report's
   *  rules, as the 1976 voice says them (longer SC-01 vowels), with the 2026 inflection. */
  vowels: "table" | "report";
  /** Pauses: PA1s after a comma, and after a period or question mark. */
  commaPauses: number;
  stopPauses: number;
}
export const BASE: Knobs = { clock: 8, questionClock: 7, wordGap: "none", stressedColumn: 0, vowels: "table", commaPauses: 1, stopPauses: 2 };

/** The SC-01's stops and affricates: a closure the listener needs to hear a word start. */
const STOPS = new Set(["B", "D", "G", "K", "P", "T", "DT", "CH", "J"].map(sc));

export function voiceX(k: Knobs): Variant {
  return (phon, map, vtab) => {
    const out: Cue[] = [{ kind: "clock", value: k.clock }];
    const n = phon.indexOf(END);
    const isPause = (b: number) => b === COMMA || b === PERIOD || b === QUEST || b === DASH;
    const ph = (q: number, d: number) => {
      for (q += d; q >= 0 && q < n; q += d) if (phon[q] < WORD && phon[q] !== STRESS) return phon[q];
      return undefined;
    };
    let j0 = 0;
    let words = 0;
    while (j0 < n) {
      let e = j0;
      while (e < n && phon[e] !== PERIOD && phon[e] !== QUEST) e++;
      const question = e < n && phon[e] === QUEST;
      let lastStress = -1, lastWord = -1;
      for (let j = j0; j < e; j++) {
        if (phon[j] === STRESS) lastStress = j;
        if (phon[j] & WORD) lastWord = j;
      }
      let stress = false;
      let clocked = false;
      const stop = e < n ? e + 1 : e;
      for (let j = j0; j < stop; j++) {
        const b = phon[j];
        if (b & WORD) {
          if (question && j === lastWord) {
            out.push({ kind: "clock", value: k.questionClock });
            clocked = true;
          }
          // a pause between two words (not before the first, not after a pause)
          const prev = out.length ? out[out.length - 1] : undefined;
          const afterPause = prev && prev.kind === "ph" && ((prev.byte & 63) === 62 || (prev.byte & 63) === 3);
          if (words > 0 && !afterPause && k.wordGap !== "none") {
            const next = ph(j, 1);
            const mapped = next !== undefined ? map.find((x) => x.ph === next)?.out[0] : undefined;
            if (k.wordGap === "PA0x2") out.push({ kind: "ph", byte: 3 }, { kind: "ph", byte: 3 });
            else if (k.wordGap === "PA0" || (mapped !== undefined && STOPS.has(mapped))) out.push({ kind: "ph", byte: 3 });
          }
          words++;
          out.push({ kind: "word", n: b & 0x7f });
          continue;
        }
        if (b === STRESS) {
          stress = true;
          continue;
        }
        let inf = 1;
        if (question && lastWord >= 0 && j > lastWord) inf = 3;
        else if (!question && lastStress >= 0 && j > lastStress + 1) inf = 0;
        if (b === GAP) {
          const l = ph(j, -1), r = ph(j, 1);
          if (l !== undefined && r !== undefined && l <= VOWEL_LAST && r <= VOWEL_LAST) out.push({ kind: "ph", byte: 3 | (inf << 6) });
          continue;
        }
        if (isPause(b)) {
          if (clocked && b === QUEST) {
            out.push({ kind: "clock", value: k.clock });
            clocked = false;
          }
          const m = b === PERIOD || b === QUEST ? k.stopPauses : k.commaPauses;
          for (let q = 0; q < m; q++) out.push({ kind: "ph", byte: 62 });
          continue;
        }
        if (b <= VOWEL_LAST) {
          let fin = true;
          for (let q = j + 1; q < n; q++) {
            if (isPause(phon[q])) break;
            if (phon[q] <= VOWEL_LAST) {
              fin = false;
              break;
            }
          }
          const vinf = stress ? (inf === 3 ? 3 : 2) : inf;
          if (k.vowels === "report") {
            const l = ph(j, -1), r = ph(j, 1);
            const m = map.find((x) => x.ph === b && (x.left === undefined || x.left === l) && (x.right === undefined || x.right === r));
            if (m) for (const c of m.out) out.push({ kind: "ph", byte: c | (vinf << 6) });
            stress = false;
            continue;
          }
          const v = vtab[b][fin ? 2 : stress ? k.stressedColumn : 1];
          for (const c of v) out.push({ kind: "ph", byte: c | (vinf << 6) });
          stress = false;
          continue;
        }
        const left = ph(j, -1), right = ph(j, 1);
        const r = map.find((x) => x.ph === b && (x.left === undefined || x.left === left) && (x.right === undefined || x.right === right));
        if (r) for (const c of r.out) out.push({ kind: "ph", byte: c | (inf << 6) });
      }
      j0 = stop;
    }
    if (out.length && (out[out.length - 1] as { byte?: number }).byte !== 62) out.push({ kind: "ph", byte: 62 });
    return out;
  };
}

const nrlCode = (name: string) => (NRL as readonly string[]).indexOf(name);
const EH = nrlCode("EH"), AX = nrlCode("AX");
const REDUCE_BEFORE = new Set(["N", "L", "S", "M"].map(nrlCode));
/** An unstressed EH after the word's stress, before N, L, S or M, is the schwa: chicken, seven,
 *  kittens, sickness (the rules give EH, a full vowel, where English says AX). */
export function reduce(phon: number[]): number[] {
  const out = [...phon];
  let stressed = false;
  for (let k = 0; k < out.length; k++) {
    const b = out[k];
    if (b & WORD) {
      stressed = false;
      continue;
    }
    if (b === STRESS) {
      stressed = true;
      k++; // the stressed vowel itself stays
      continue;
    }
    if (b === EH && stressed && REDUCE_BEFORE.has(out[k + 1])) out[k] = AX;
  }
  return out;
}

/** A candidate's words added to the dictionary (src/dictionary.ts) for its conversion. */
export const DICTS: Record<string, Record<string, string>> = { dict: COMMON, dictreduce: COMMON, gapdict: COMMON, ngsl: NGSL_DICTIONARY, ngslinf: { ...inflect(NGSL_DICTIONARY), ...NGSL_DICTIONARY }, ngslreduce: NGSL_DICTIONARY };

export const VARIANTS: Record<string, Variant> = {
  base: voiceX(BASE),
  dict: voiceX(BASE),
  hybrid: voiceX({ ...BASE, vowels: "report" }),
  // round 2: the word gap (round 1's winner) with each of the others
  gap2: voiceX({ ...BASE, wordGap: "PA0x2" }),
  gapdict: voiceX({ ...BASE, wordGap: "PA0" }),
  gapreduce: (p, m, v, l) => voiceX({ ...BASE, wordGap: "PA0" })(reduce(p), m, v, l),
  gaphybrid: voiceX({ ...BASE, wordGap: "PA0", vowels: "report" }),
  gapclock15: voiceX({ ...BASE, wordGap: "PA0", clock: 15, questionClock: 14 }),
  gaplong: voiceX({ ...BASE, wordGap: "PA0", stressedColumn: 2 }),
  // iteration 3: the word gap (iteration 2) with the NGSL dictionary
  ngsl: voiceX({ ...BASE, wordGap: "PA0" }),
  ngslinf: voiceX({ ...BASE, wordGap: "PA0" }),
  ngslreduce: (p, m, v, l) => voiceX({ ...BASE, wordGap: "PA0" })(reduce(p), m, v, l),
  reduce: (p, m, v, l) => voiceX(BASE)(reduce(p), m, v, l),
  dictreduce: (p, m, v, l) => voiceX(BASE)(reduce(p), m, v, l),
  gap: voiceX({ ...BASE, wordGap: "PA0" }),
  gapstop: voiceX({ ...BASE, wordGap: "PA0-before-stop" }),
  // a lower clock value is faster and higher (the question's rise is 8 to 7): slower is 9, 10
  clock9: voiceX({ ...BASE, clock: 9, questionClock: 8 }),
  clock10: voiceX({ ...BASE, clock: 10, questionClock: 9 }),
  clock12: voiceX({ ...BASE, clock: 12, questionClock: 11 }),
  clock15: voiceX({ ...BASE, clock: 15, questionClock: 14 }),
  longstress: voiceX({ ...BASE, stressedColumn: 2 }),
};
