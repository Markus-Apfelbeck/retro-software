// Poly Speaks' engine as the 8080 program runs it, step for step on the same bytes: the
// reference the headless test holds the program's port writes to, and the source of its tables.
//   1. normalize: the typed line to NORM (capitals; a space around every group of characters that
//      are not letters; one space between tokens; a space at each end); in "2026" a number of up to
//      five digits is written out in words first (TWELVE, ONE HUNDRED FIVE);
//   2. convert: NORM to PHON: at each token's start a word mark (80H + n); in "2026" a token in the
//      dictionary gives its entry; else the NRL rules (nrl.ts), letter by letter. In "2026" a rule word
//      gets a stress mark before its first vowel, and a consonant equal to the one before it in the
//      same word is dropped;
//   3. voice: PHON to cues: voice.ts's two voices.
import { normalize as nrlNormalize, parseRules, type Rule, type RuleSet } from "./nrl.ts";
import { COMMA, DASH, GAP, nrl, PERIOD, QUEST, STRESS, token, VOWEL_LAST, type Cue, type MapRule } from "./voice.ts";

export type Mode = "1976" | "2026";
export const WORD = 0x80;
export const END = 0xff;

const ONES = ["ZERO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "ELEVEN", "TWELVE", "THIRTEEN", "FOURTEEN", "FIFTEEN", "SIXTEEN", "SEVENTEEN", "EIGHTEEN", "NINETEEN"];
const TENS = ["", "", "TWENTY", "THIRTY", "FORTY", "FIFTY", "SIXTY", "SEVENTY", "EIGHTY", "NINETY"];
export const NUMBER_WORDS = { ONES, TENS };

/** A number below 1000 in words (no leading space): "ONE HUNDRED FIVE". */
function below1000(n: number): string[] {
  const out: string[] = [];
  if (n >= 100) {
    out.push(ONES[Math.floor(n / 100)], "HUNDRED");
    n %= 100;
    if (n === 0) return out;
  }
  if (n >= 20) {
    out.push(TENS[Math.floor(n / 10)]);
    if (n % 10) out.push(ONES[n % 10]);
  } else out.push(ONES[n]);
  return out;
}
/** Up to 65535 in words; the 8080 program reads a number of up to five digits that fits 16 bits. */
export function numberWords(n: number): string[] {
  if (n >= 1000) {
    const rest = n % 1000;
    return [...below1000(Math.floor(n / 1000)), "THOUSAND", ...(rest ? below1000(rest) : [])];
  }
  return below1000(n);
}

export function normalize(line: string, mode: Mode): string {
  let s = line.toUpperCase();
  // 2026: an exclamation ends a sentence, a semicolon or colon is a comma (the rules have neither)
  if (mode === "2026") s = s.replace(/!/g, ".").replace(/[;:]/g, ",");
  if (mode === "2026") s = s.replace(/[0-9]+/g, (d) => (d.length <= 5 && Number(d) <= 65535 ? ` ${numberWords(Number(d)).join(" ")} ` : d));
  return nrlNormalize(s);
}

export interface Tables {
  rules: Rule[];
  dict: Map<string, number[]>;
}

export function tables(ruleSet: RuleSet, dictionary: Record<string, string>): Tables {
  const dict = new Map<string, number[]>();
  for (const [w, p] of Object.entries(dictionary)) dict.set(w, p.split(/\s+/).flatMap((t) => (t.startsWith("'") ? [STRESS, nrl(t.slice(1))] : [nrl(t)])));
  return { rules: parseRules(ruleSet), dict };
}

const isVowelPh = (b: number) => b <= VOWEL_LAST;
const isConsPh = (b: number) => b > VOWEL_LAST && b < GAP;

// the suffix step's sounds (NRL codes): IH 1, P 17, T 19, D 20, K 21, F 23, TH 25, S 27, Z 28, SH 29,
// ZH 30, CH 32, JH 33, NX 36
const SIBILANTS = new Set([27, 28, 29, 30, 32, 33]);
const VOICELESS = new Set([17, 19, 21, 23, 25]);
const lastPh = (p: number[]) => [...p].reverse().find((b) => b !== STRESS) ?? -1;
const sfxS = (p: number[]) => { const l = lastPh(p); return SIBILANTS.has(l) ? [1, 28] : VOICELESS.has(l) ? [27] : [28]; };
const sfxD = (p: number[]) => { const l = lastPh(p); return l === 19 || l === 20 ? [1, 20] : VOICELESS.has(l) || l === 27 || l === 29 || l === 32 ? [19] : [20]; };

/** The dictionary, and since iteration 3 a word's inflected form: the word itself, else in this order
 *  -ies or -ied on a word in -y, -ing on the word or on the word in -e, -ed on the word or on the
 *  word in -e, -es after s, x, z, ch or sh, a plain -s (not -ss). The stem has at least 3 letters;
 *  the ending sounds by the stem's last phoneme (-s as S, Z or IH Z; -ed as T, D or IH D; -ing IH NX). */
export function lookup(dict: Map<string, number[]>, tok: string): number[] | undefined {
  const d = dict.get(tok);
  if (d) return d;
  const n = tok.length;
  const get = (stem: string) => dict.get(stem);
  let p: number[] | undefined;
  if (n >= 5 && tok.endsWith("IES") && (p = get(tok.slice(0, -3) + "Y"))) return [...p, 28];
  if (n >= 5 && tok.endsWith("IED") && (p = get(tok.slice(0, -3) + "Y"))) return [...p, 20];
  if (n >= 6 && tok.endsWith("ING") && ((p = get(tok.slice(0, -3))) || (p = get(tok.slice(0, -3) + "E")))) return [...p, 1, 36];
  if (n >= 5 && tok.endsWith("ED") && ((p = get(tok.slice(0, -2))) || (p = get(tok.slice(0, -1))))) return [...p, ...sfxD(p)];
  if (n >= 5 && tok.endsWith("ES") && /(S|X|Z|CH|SH)ES$/.test(tok) && (p = get(tok.slice(0, -2)))) return [...p, 1, 28];
  if (n >= 4 && tok.endsWith("S") && !tok.endsWith("SS") && (p = get(tok.slice(0, -1)))) return [...p, ...sfxS(p)];
  return undefined;
}

/** NORM to PHON. Returns the bytes and the tokens' text (for the screen). */
export function convert(norm: string, mode: Mode, t: Tables): { phon: number[]; tokens: string[] } {
  // the matcher of nrl.ts, rule by rule, as the program walks its tables
  const phon: number[] = [];
  const tokens: string[] = [];
  let i = 1;
  let stressed = true; // the current word has its stress (dictionary words and outside words)
  let wordStart = 0;
  const emit = (b: number) => {
    if (mode === "2026" && isConsPh(b) && phon.length > wordStart && phon[phon.length - 1] === b) return;
    if (mode === "2026" && isVowelPh(b) && !stressed) {
      phon.push(STRESS);
      stressed = true;
    }
    phon.push(b);
  };
  while (i < norm.length) {
    if (norm[i] !== " " && norm[i - 1] === " ") {
      const end = norm.indexOf(" ", i);
      const tok = norm.slice(i, end);
      // a word (letters or digits) gets a mark of its own; punctuation joins the word before it on
      // the screen and gets none
      if ((/[A-Z0-9]/.test(tok[0]) || tokens.length === 0) && tokens.length < 64) {
        phon.push(WORD | tokens.length);
        tokens.push(tok);
        wordStart = phon.length;
        stressed = true;
        if (mode === "2026") {
          const d = lookup(t.dict, tok);
          if (d) {
            phon.push(...d);
            i = end;
            continue;
          }
          stressed = !/[A-Z]/.test(tok);
        }
      } else if (tokens.length) tokens[tokens.length - 1] += tok;
    }
    const hit = t.rules.find((r) => r.match[0] === norm[i] && appliesAt(r, norm, i));
    if (!hit) {
      i++;
      continue;
    }
    for (const o of hit.out) if (o !== " ") emit(token(o));
    i += hit.match.length;
  }
  phon.push(END);
  return { phon, tokens };
}

import { applies as appliesAt } from "./nrl.ts";

/** "1976": the report's Votrax rules on the phonemes as they stand (neighbours: the phonemes before
 *  and after, word marks skipped), inflection 0, the clock at PAiA's setting 8. */
export function voice1976(phon: number[], map: MapRule[]): Cue[] {
  const out: Cue[] = [{ kind: "clock", value: 8 }];
  const ph = (k: number, d: number) => {
    for (k += d; k >= 0 && k < phon.length; k += d) if (phon[k] < WORD) return phon[k];
    return undefined;
  };
  for (let k = 0; k < phon.length && phon[k] !== END; k++) {
    const b = phon[k];
    if (b & WORD) {
      out.push({ kind: "word", n: b & 0x7f });
      continue;
    }
    const left = ph(k, -1), right = ph(k, 1);
    const r = map.find((x) => x.ph === b && (x.left === undefined || x.left === left) && (x.right === undefined || x.right === right));
    if (r) for (const c of r.out) out.push({ kind: "ph", byte: c });
  }
  return out;
}

/** The "2026" vowels: for each NRL vowel the SC-01 phonemes when stressed, unstressed, and as the
 *  last vowel before a pause (lengthened). */
export const VOWELS_2026: Record<string, [string, string, string]> = {
  IY: ["E1", "E1", "E"],
  IH: ["I1", "I2", "I1"],
  EY: ["A1 AY", "A2 AY", "A AY"],
  EH: ["EH1", "EH2", "EH"],
  AE: ["AE", "AE1", "AE"],
  AA: ["AH1", "AH2", "AH"],
  AO: ["AW1", "AW2", "AW"],
  OW: ["O1 U1", "O2 U1", "O U1"],
  UH: ["OO1", "OO1", "OO"],
  UW: ["U1", "U1", "U"],
  ER: ["ER", "ER", "ER"],
  AX: ["UH3", "UH3", "UH2"],
  AH: ["UH1", "UH2", "UH"],
  AY: ["AH1 E1", "AH2 I3", "AH E1"],
  AW: ["AH1 O1", "AH2 O2", "AH O1"],
  OY: ["O1 E1", "O2 E1", "O1 E1"],
};

/** "2026": as described in voice.ts. The consonants take the report's rules (their L and R
 *  contexts); the vowels VOWELS_2026; pauses by punctuation; inflection and clock as the sentence
 *  goes. `vtab[v]` are the SC-01 codes per vowel and variant (0 stressed, 1 unstressed, 2 final). */
/** The 2026 voice's reduction (iteration 3): an unstressed EH after the word's stress, before N, L, S
 *  or M, is the schwa AX (chicken, seven, kittens, sickness: the rules give the full vowel EH). */
const R_EH = 3, R_AX = 11;
const R_BEFORE = new Set([35, 37, 27, 34]); // N, L, S, M
export function reduce(phon: number[]): number[] {
  const out = [...phon];
  let stressed = false;
  for (let k = 0; k < out.length && out[k] !== END; k++) {
    const b = out[k];
    if (b & WORD) stressed = false;
    else if (b === STRESS) {
      stressed = true;
      k++; // the stressed vowel itself stays
    } else if (b === R_EH && stressed && R_BEFORE.has(out[k + 1])) out[k] = R_AX;
  }
  return out;
}

export function voice2026(phon0: number[], map: MapRule[], vtab: number[][][]): Cue[] {
  const phon = reduce(phon0);
  const out: Cue[] = [{ kind: "clock", value: 8 }];
  const n = phon.indexOf(END);
  const isPause = (b: number) => b === COMMA || b === PERIOD || b === QUEST || b === DASH;
  const ph = (k: number, d: number) => {
    for (k += d; k >= 0 && k < n; k += d) if (phon[k] < WORD && phon[k] !== STRESS) return phon[k];
    return undefined;
  };
  let k = 0;
  let words = 0;
  while (k < n) {
    // one sentence: to a period or question mark (included), or the end
    let e = k;
    while (e < n && phon[e] !== PERIOD && phon[e] !== QUEST) e++;
    const question = e < n && phon[e] === QUEST;
    let lastStress = -1, lastWord = -1;
    for (let j = k; j < e; j++) {
      if (phon[j] === STRESS) lastStress = j;
      if (phon[j] & WORD) lastWord = j;
    }
    let stress = false;
    let clocked = false;
    const stop = e < n ? e + 1 : e;
    for (let j = k; j < stop; j++) {
      const b = phon[j];
      if (b & WORD) {
        if (question && j === lastWord) {
          out.push({ kind: "clock", value: 7 });
          clocked = true;
        }
        // a short pause (PA0) between two words, unless a pause is there already: the chip runs
        // words together, and listeners hear where one ends (iteration 2: word error rate 54 % to 43 %)
        const prev = out[out.length - 1];
        const paused = prev.kind === "ph" && ((prev.byte & 63) === 62 || (prev.byte & 63) === 3);
        if (words++ > 0 && !paused) out.push({ kind: "ph", byte: 3 });
        out.push({ kind: "word", n: b & 0x7f });
        continue;
      }
      if (b === STRESS) {
        stress = true;
        continue;
      }
      // the inflection: 1; 2 on a stressed vowel; after the sentence's last stress 0 (a statement)
      // or from its last word 3 (a question)
      let inf = 1;
      if (question && lastWord >= 0 && j > lastWord) inf = 3;
      else if (!question && lastStress >= 0 && j > lastStress + 1) inf = 0;
      if (b === GAP) {
        const l = ph(j, -1), r = ph(j, 1);
        if (l !== undefined && r !== undefined && l <= VOWEL_LAST && r <= VOWEL_LAST) out.push({ kind: "ph", byte: 3 | (inf << 6) }); // PA0
        continue;
      }
      if (isPause(b)) {
        if (clocked && b === QUEST) {
          out.push({ kind: "clock", value: 8 });
          clocked = false;
        }
        out.push({ kind: "ph", byte: 62 }); // PA1
        if (b === PERIOD || b === QUEST) out.push({ kind: "ph", byte: 62 });
        continue;
      }
      if (b <= VOWEL_LAST) {
        // the last vowel before a pause or the end
        let fin = true;
        for (let q = j + 1; q < n; q++) {
          if (isPause(phon[q])) break;
          if (phon[q] <= VOWEL_LAST) {
            fin = false;
            break;
          }
        }
        const v = vtab[b][fin ? 2 : stress ? 0 : 1];
        // a stressed vowel 2, but in a question's last word the rise (3) goes on
        const vinf = stress ? (inf === 3 ? 3 : 2) : inf;
        for (const c of v) out.push({ kind: "ph", byte: c | (vinf << 6) });
        stress = false;
        continue;
      }
      const left = ph(j, -1), right = ph(j, 1);
      const r = map.find((x) => x.ph === b && (x.left === undefined || x.left === left) && (x.right === undefined || x.right === right));
      if (r) for (const c of r.out) out.push({ kind: "ph", byte: c | (inf << 6) });
    }
    k = stop;
  }
  if (out.length && (out[out.length - 1] as { byte?: number }).byte !== 62) out.push({ kind: "ph", byte: 62 });
  return out;
}
