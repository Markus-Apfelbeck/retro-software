// Poly Speaks' two voices: from the NRL rules' phonemes to the SC-01's 64 phonemes with their
// inflection, as the 8080 program does it, written once here and compiled into the program's tables.
//
// "1976": the NRL report's own IPA-to-Votrax rules (Kennedy's transcription, rules/ipa_to_votrax.json),
// one after the other, inflection 0 and the clock as PAiA's driver sets it (setting 8). Nothing added.
// "2026": the same chip, what is known now:
//   - an exception dictionary for common words the rules get wrong, with their stress (dictionary.ts);
//   - numbers read as numbers;
//   - a double consonant inside a word is one sound (NRL's "little" has two T's);
//   - each vowel by its stress and place: the stressed one long, an unstressed one short, the last
//     vowel before a pause lengthened (the SC-01's timing variants: EH, EH1, EH2, EH3 ...);
//   - inflection per phoneme: 1 for the voice, 2 on a stressed vowel, falling to 0 after the last
//     stress of a statement, rising to 3 through the last word of a question;
//   - the clock: one step faster (higher) for the last word of a question;
//   - pauses by punctuation (comma PA1, sentence end PA1 PA1) and no pause between words unless a
//     vowel meets a vowel.

export const NRL = ["IY", "IH", "EY", "EH", "AE", "AA", "AO", "OW", "UH", "UW", "ER", "AX", "AH", "AY", "AW", "OY", "Y", "P", "B", "T", "D", "K", "G", "F", "V", "TH", "DH", "S", "Z", "SH", "ZH", "HH", "CH", "JH", "M", "N", "NX", "L", "W", "R", "WH"] as const;
export const GAP = 41;
export const COMMA = 42;
export const PERIOD = 43;
export const QUEST = 44;
export const DASH = 45;
/** In a dictionary entry: the next vowel is stressed. */
export const STRESS = 46;
export const VOWEL_LAST = 15; // IY .. OY are 0-15

export const SC01 = ["EH3", "EH2", "EH1", "PA0", "DT", "A2", "A1", "ZH", "AH2", "I3", "I2", "I1", "M", "N", "B", "V", "CH", "SH", "Z", "AW1", "NG", "AH1", "OO1", "OO", "L", "K", "J", "H", "G", "F", "D", "S", "A", "AY", "Y1", "UH3", "AH", "P", "O", "I", "U", "Y", "T", "R", "E", "W", "AE", "AE1", "AW2", "UH2", "UH1", "UH", "O2", "O1", "IU", "U1", "THV", "TH", "ER", "EH", "E1", "AW", "PA1", "STOP"] as const;
export const sc = (name: string): number => {
  const i = (SC01 as readonly string[]).indexOf(name);
  if (i < 0) throw new Error(`no SC-01 phoneme ${name}`);
  return i;
};
export const nrl = (name: string): number => {
  const i = (NRL as readonly string[]).indexOf(name);
  if (i < 0) throw new Error(`no NRL phoneme ${name}`);
  return i;
};
export const token = (t: string): number => (t === "< >" ? GAP : t === "<,>" ? COMMA : t === "<.>" ? PERIOD : t === "<?>" ? QUEST : t === "<->" ? DASH : nrl(t));

/** One mapping rule: for the phoneme `ph`, when the phoneme before is `left` and the one after is
 *  `right` (undefined: any), the SC-01 phonemes `out`. */
export interface MapRule {
  ph: number;
  left?: number;
  right?: number;
  out: number[];
}

/** The report's IPA-to-Votrax rules (rules/ipa_to_votrax.json) as map rules. */
export function votraxRules(json: Record<string, string[]>): MapRule[] {
  const out: MapRule[] = [];
  for (const [name, list] of Object.entries(json))
    for (const r of list) {
      const m = /^(?:(\S+) )?\[([^\]]+)\](?: (\S+))?=\[(.+)\]$/.exec(r);
      if (!m) throw new Error(`a Votrax rule I cannot read: ${r}`);
      const ph = name === "PUNCT" ? token(m[2]) : nrl(m[2]);
      out.push({ ph, left: m[1] ? token(m[1]) : undefined, right: m[3] ? token(m[3]) : undefined, out: m[4].split(/\s+/).map(sc) });
    }
  return out;
}

/** What the speaker plays: a phoneme on the data port (code | inflection << 6), a clock setting on
 *  the parameter port, or the start of the n-th word (for the screen). */
export type Cue = { kind: "ph"; byte: number } | { kind: "clock"; value: number } | { kind: "word"; n: number };

/** 1976: each NRL phoneme by the first rule whose contexts hold (the neighbours as the rules
 *  produced them, word gaps and pauses included), inflection 0. Word cues come with the gaps. */
export function voice1976(ph: number[], words: number[], rules: MapRule[]): Cue[] {
  const out: Cue[] = [];
  for (let i = 0; i < ph.length; i++) {
    const w = words.indexOf(i);
    if (w >= 0) out.push({ kind: "word", n: w });
    const p = ph[i];
    const r = rules.find((x) => x.ph === p && (x.left === undefined || x.left === ph[i - 1]) && (x.right === undefined || x.right === ph[i + 1]));
    if (!r) continue;
    for (const b of r.out) out.push({ kind: "ph", byte: b });
  }
  return out;
}
