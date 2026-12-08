// The NRL letter-to-sound rules (H. Elovitz, R. Johnson, A. McHugh, J. Shore, "Automatic translation
// of English text to phonetics by means of letter-to-sound rules", NRL Report 7948, 1976), as
// transcribed by Greg Kennedy (p5-NRL-TextToPhoneme, the Unlicense): rules/eng_to_ipa.json.
//
// Two matchers of the same rules:
//   - `translateRegex`: the rules read as regular expressions, as Kennedy's Perl does (the
//     reference: every rule's left context anchored at the cursor, its right context after the match);
//   - `translate`: the matcher the 8080 program implements, character by character without
//     backtracking (left contexts are matched leftward, right contexts rightward). The tests hold
//     the two to the same output on a word list.
// Text is normalized as the report and Kennedy's program do: capitals, a space before and after
// every group of characters that are not letters, runs of spaces made one, a space at each end.

export interface Rule {
  left: string;
  match: string;
  right: string;
  /** The output tokens: phoneme symbols (AX, IY, ...), " " (nothing), or "<,>" style pauses. */
  out: string[];
  /** The rule as written. */
  text: string;
}

export type RuleSet = Record<string, string[]>;

const LINE = /^([^[]*)\[([^\]]+)\]([^=]*)=\/(.*)\/$/;

/** The rules in the order the program tries them: the groups by name (longest first, then
 *  alphabetical, as Kennedy's program flattens them), each group in its written order. */
export function parseRules(set: RuleSet): Rule[] {
  const names = Object.keys(set).sort((a, b) => b.length - a.length || (a < b ? -1 : a > b ? 1 : 0));
  const out: Rule[] = [];
  for (const g of names)
    for (const text of set[g]) {
      const m = LINE.exec(text);
      if (!m) throw new Error(`a rule I cannot read: ${text}`);
      const body = m[4].trim();
      // two pairs that a leftward matcher without backtracking would get wrong are written as one
      // class each: "^:" (a consonant, then any more) is "one or more consonants" (*), and "##" (a
      // run of vowels, then another) is "two or more vowels" (=)
      out.push({ left: m[1].replace(/\^:/g, "*").replace(/##/g, "="), match: m[2], right: m[3].replace(/##/g, "="), out: body === "" ? [" "] : body.startsWith("<") ? [body] : body.split(/\s+/), text });
    }
  return out;
}

export function normalize(text: string): string {
  let s = ` ${text.toUpperCase()} `;
  s = s.replace(/([^A-Z ]+)/g, " $1 ");
  return s.replace(/\s+/g, " ");
}

const VOWELS = "AEIOUY";
const CONSONANTS = "BCDFGHJKLMNPQRSTVWXZ";
const isV = (c: string | undefined) => !!c && VOWELS.includes(c);
const isC = (c: string | undefined) => !!c && CONSONANTS.includes(c);

const CLASS: Record<string, string> = {
  "#": "[AEIOUY]+",
  ".": "[BDVGJLMNRWZ]",
  "%": "(?:ER|E|ES|ED|ING|ELY)",
  "&": "(?:S|C|G|Z|X|J|CH|SH)",
  "@": "(?:T|S|R|D|L|Z|N|J|TH|CH|SH)",
  "^": "[BCDFGHJKLMNPQRSTVWXZ]",
  "+": "[EIY]",
  ":": "[BCDFGHJKLMNPQRSTVWXZ]*",
};
const esc = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
const toRe = (ctx: string) => [...ctx].map((c) => CLASS[c] ?? esc(c)).join("");

/** The reference: Kennedy's matching, as regular expressions. */
export function translateRegex(rules: Rule[], text: string): string[] {
  const s = normalize(text);
  const orig = (c: string) => c.replace(/\*/g, "^:").replace(/=/g, "##");
  const compiled = rules.map((r) => ({ r, prev: new RegExp(`${toRe(orig(r.left))}$`), next: new RegExp(`^${esc(r.match)}${toRe(orig(r.right))}`) }));
  const out: string[] = [];
  let i = 1;
  while (i < s.length) {
    const parsed = s.slice(0, i);
    const rest = s.slice(i);
    const hit = compiled.find((c) => c.prev.test(parsed) && c.next.test(rest));
    if (!hit) {
      out.push(" ");
      i++;
      continue;
    }
    out.push(...hit.r.out);
    i += hit.r.match.length;
  }
  return out;
}

/** One context item leftward from position p (the character before it is s[p-1]); returns the new
 *  position or -1. */
function leftItem(s: string, p: number, c: string): number {
  const ch = s[p - 1];
  switch (c) {
    case "*": {
      if (!isC(ch)) return -1;
      while (isC(s[p - 1])) p--;
      return p;
    }
    case "=": {
      const q = p;
      while (isV(s[p - 1])) p--;
      return q - p >= 2 ? p : -1;
    }
    case "#": {
      if (!isV(ch)) return -1;
      while (isV(s[p - 1])) p--;
      return p;
    }
    case ":":
      while (isC(s[p - 1])) p--;
      return p;
    case "^":
      return isC(ch) ? p - 1 : -1;
    case ".":
      return ch && "BDVGJLMNRWZ".includes(ch) ? p - 1 : -1;
    case "+":
      return ch && "EIY".includes(ch) ? p - 1 : -1;
    case "&":
      if (ch === "H" && (s[p - 2] === "C" || s[p - 2] === "S")) return p - 2;
      return ch && "SCGZXJ".includes(ch) ? p - 1 : -1;
    case "@":
      if (ch === "H" && (s[p - 2] === "T" || s[p - 2] === "C" || s[p - 2] === "S")) return p - 2;
      return ch && "TSRDLZNJ".includes(ch) ? p - 1 : -1;
    default:
      return ch === c ? p - 1 : -1;
  }
}

/** One context item rightward from position p; returns the new position or -1. */
function rightItem(s: string, p: number, c: string): number {
  const ch = s[p];
  switch (c) {
    case "=": {
      const q = p;
      while (isV(s[p])) p++;
      return p - q >= 2 ? p : -1;
    }
    case "#": {
      if (!isV(ch)) return -1;
      while (isV(s[p])) p++;
      return p;
    }
    case ":":
      while (isC(s[p])) p++;
      return p;
    case "^":
      return isC(ch) ? p + 1 : -1;
    case ".":
      return ch && "BDVGJLMNRWZ".includes(ch) ? p + 1 : -1;
    case "+":
      return ch && "EIY".includes(ch) ? p + 1 : -1;
    case "%":
      // the suffixes; % stands last in every right context of these rules
      for (const x of ["ING", "ELY", "ER", "ES", "ED", "E"]) if (s.startsWith(x, p)) return p + x.length;
      return -1;
    case "&":
      if ((ch === "C" || ch === "S") && s[p + 1] === "H") return p + 2;
      return ch && "SCGZXJ".includes(ch) ? p + 1 : -1;
    case "@":
      if ((ch === "T" || ch === "C" || ch === "S") && s[p + 1] === "H") return p + 2;
      return ch && "TSRDLZNJ".includes(ch) ? p + 1 : -1;
    default:
      return ch === c ? p + 1 : -1;
  }
}

/** Whether `r` applies at position i of the normalized text. */
export function applies(r: Rule, s: string, i: number): boolean {
  if (!s.startsWith(r.match, i)) return false;
  let p = i;
  for (let k = r.left.length - 1; k >= 0 && p >= 0; k--) p = leftItem(s, p, r.left[k]);
  if (p < 0) return false;
  p = i + r.match.length;
  for (let k = 0; k < r.right.length && p >= 0; k++) p = rightItem(s, p, r.right[k]);
  return p >= 0;
}

/** The 8080 program's matching: the first rule of the character's rules that applies. */
export function translate(rules: Rule[], text: string): string[] {
  const s = normalize(text);
  const out: string[] = [];
  let i = 1;
  while (i < s.length) {
    const hit = rules.find((r) => r.match[0] === s[i] && applies(r, s, i));
    if (!hit) {
      out.push(" ");
      i++;
      continue;
    }
    out.push(...hit.out);
    i += hit.match.length;
  }
  return out;
}
