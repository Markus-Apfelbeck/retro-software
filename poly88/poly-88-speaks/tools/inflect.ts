// The inflected forms of dictionary words, for a candidate that tries what a suffix step in the
// program would give: -s/-es/-ies, -d/-ed/-ied and -ing, with English spelling and the usual
// sounds (-s as S, Z or IH Z; -ed as T, D or IH D). The stress stays where the word has it.
const VOICELESS = new Set(["P", "T", "K", "F", "TH"]);
const SIBILANT = new Set(["S", "Z", "SH", "ZH", "CH", "JH"]);
const VOWEL_LETTERS = /[AEIOU]/;

export function inflect(dict: Record<string, string>): Record<string, string> {
  const out: Record<string, string> = {};
  for (const [w, p] of Object.entries(dict)) {
    const last = p.split(" ").pop()!.replace("'", "");
    const consonantY = w.endsWith("Y") && w.length > 1 && !VOWEL_LETTERS.test(w[w.length - 2]);
    // -s
    const s = SIBILANT.has(last) ? "IH Z" : VOICELESS.has(last) ? "S" : "Z";
    if (/(S|X|Z|CH|SH)$/.test(w)) out[`${w}ES`] = `${p} IH Z`;
    else if (consonantY) out[`${w.slice(0, -1)}IES`] = `${p} Z`;
    else out[`${w}S`] = `${p} ${s}`;
    // -ed
    const d = last === "T" || last === "D" ? "IH D" : VOICELESS.has(last) || ["S", "SH", "CH"].includes(last) ? "T" : "D";
    if (w.endsWith("E")) out[`${w}D`] = `${p} ${d}`;
    else if (consonantY) out[`${w.slice(0, -1)}IED`] = `${p} D`;
    else out[`${w}ED`] = `${p} ${d}`;
    // -ing
    if (w.endsWith("E") && !w.endsWith("EE")) out[`${w.slice(0, -1)}ING`] = `${p} IH NX`;
    else out[`${w}ING`] = `${p} IH NX`;
  }
  for (const w of Object.keys(dict)) delete out[w];
  return out;
}
