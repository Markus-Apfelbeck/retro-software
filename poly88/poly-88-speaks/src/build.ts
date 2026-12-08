// The build: Poly Speaks' assembly sources and tables to the program, then to a Poly-88 tape and an
// Exec disk (the Christmas player's writers, poly88/poly-88-sings-christmas-carols). The tables are written here
// from the rules (rules/), the dictionary and the vowel table, as include files for ASM80.
import { readFileSync } from "node:fs";
import { asm, type Assembled } from "../../poly-88-sings-christmas-carols/src/build.ts";
import { execDisk } from "../../poly-88-sings-christmas-carols/src/execdisk.ts";
import { tapeCas, tapeWav, type TapeProgram } from "../../poly-88-sings-christmas-carols/src/tape.ts";
import { DICTIONARY } from "./dictionary.ts";
import { NGSL_DICTIONARY } from "./dictionary-ngsl.ts";
import { tables, VOWELS_2026, type Tables } from "./engine.ts";
import { NRL, sc, SC01, token, votraxRules, type MapRule } from "./voice.ts";

const RULES = JSON.parse(readFileSync(new URL("../rules/eng_to_ipa.json", import.meta.url), "utf8"));
const VOTRAX = JSON.parse(readFileSync(new URL("../rules/ipa_to_votrax.json", import.meta.url), "utf8"));

export const OPENING = "Hi, my name is Poly. How can I help?";

/** The engine's tables; `extra` adds words to the dictionary (a candidate voice's, tools/variants.ts). */
export function engineTables(extra: Record<string, string> = {}): { t: Tables; map: MapRule[]; vtab: number[][][] } {
  return {
    t: tables(RULES, { ...NGSL_DICTIONARY, ...DICTIONARY, ...extra }),
    map: votraxRules(VOTRAX),
    vtab: NRL.slice(0, 16).map((v) => VOWELS_2026[v].map((s) => s.split(" ").map(sc))),
  };
}

export type Target = "tape" | "disk";
export const TARGETS = {
  tape: { origin: 0x2000, screen: 0xf800, exit: 0x0000, machine: "Poly-88", medium: "tape", start: "Monitor: P SPEAKS RETURN" },
  disk: { origin: 0x3200, screen: 0x1800, exit: 0x0403, machine: "System 8813", medium: "disk", start: "Exec: <2>Speaks" },
} as const;

const hex = (v: number) => `0${v.toString(16).toUpperCase()}h`;
export function str(s: string): string {
  if (!/^[\x20-\x7e]*$/.test(s) || s.includes('"')) throw new Error(`not a plain string for the screen: ${s}`);
  return `"${s}"`;
}
export function fit(s: string, n: number): string {
  if (s.length > n) throw new Error(`"${s}" is longer than ${n} characters`);
  return s;
}
const db = (bytes: number[]) => {
  const out: string[] = [];
  for (let i = 0; i < bytes.length; i += 16) out.push(`        DB ${bytes.slice(i, i + 16).join(",")}`);
  return out.join("\n");
};
const ch = (c: string) => c.charCodeAt(0);

/** The engine's tables (tables.inc's first part, shared with Altair Speaks): the character classes, the
 *  rules, the report's Votrax rules, the dictionary (with `extra` words), the 2026 vowels, the SC-01's
 *  names and the numbers' words. */
export function engineTableLines(extra: Record<string, string> = {}): string[] {
  const { t, map, vtab } = engineTables(extra);
  const L: string[] = ["; written by src/build.ts"];
  // character classes
  const cls = Array.from({ length: 128 }, (_, c) => {
    const s = String.fromCharCode(c);
    return ("AEIOUY".includes(s) && c >= 65 ? 1 : 0) | ("BCDFGHJKLMNPQRSTVWXZ".includes(s) && c >= 65 ? 2 : 0) | ("BDVGJLMNRWZ".includes(s) && c >= 65 ? 4 : 0) | ("EIY".includes(s) && c >= 65 ? 8 : 0) | ("SCGZXJ".includes(s) && c >= 65 ? 16 : 0) | ("TSRDLZNJ".includes(s) && c >= 65 ? 32 : 0);
  });
  L.push("ctab:", db(cls));
  // the rules by their first character (20H-5FH), in the order the program tries them
  const groups = new Map<number, string[]>();
  for (const r of t.rules) {
    const c = ch(r.match[0]);
    if (c < 0x20 || c >= 0x60) throw new Error(`a rule for ${r.match[0]}`);
    const out = r.out.filter((o) => o !== " ").map(token);
    const rec = [r.match.length, ...[...r.match].map(ch), r.left.length, ...[...r.left].reverse().map(ch), r.right.length, ...[...r.right].map(ch), out.length, ...out];
    if (!groups.has(c)) groups.set(c, []);
    groups.get(c)!.push(`        DB ${rec.join(",")}    ; ${r.text.replace(/;/g, ",")}`);
  }
  L.push("ridx:");
  for (let c = 0x20; c < 0x60; c++) L.push(`        DW ${groups.has(c) ? `rg${c.toString(16)}` : "0"}`);
  for (const [c, lines] of groups) L.push(`rg${c.toString(16)}:`, ...lines, "        DB 0");
  // the report's Votrax rules
  L.push("vtrax:");
  for (const m of map) L.push(`        DB ${[m.ph, m.left ?? 0xff, m.right ?? 0xff, m.out.length, ...m.out].join(",")}`);
  L.push("        DB 0FFh");
  // the dictionary
  L.push("dict:");
  for (const [w, p] of t.dict) L.push(`        DB ${w.length},${str(w)},${p.join(",")},0FFh`);
  L.push("        DB 0");
  // the vowels of the 2026 voice: 3 variants x 2 bytes
  L.push("vtab:", db(vtab.flatMap((v) => v.flatMap((x) => [x[0], x[1] ?? 0xff]))));
  // the SC-01's names, 4 characters each
  L.push("scnames:", db(SC01.flatMap((n) => [...n.padEnd(4)].map(ch))));
  // the numbers' words
  const words = (list: string[]) => list.map((w) => `${str(w)},0`).join(",");
  L.push(`wones:  DB ${words(["ZERO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE"])}`);
  L.push(`        DB ${words(["TEN", "ELEVEN", "TWELVE", "THIRTEEN", "FOURTEEN", "FIFTEEN", "SIXTEEN", "SEVENTEEN", "EIGHTEEN", "NINETEEN"])}`);
  L.push(`wtens:  DB 0,0,${words(["TWENTY", "THIRTY", "FORTY", "FIFTY", "SIXTY", "SEVENTY", "EIGHTY", "NINETY"])}`);
  L.push(`wthou:  DB "THOUSAND",0`, `whund:  DB "HUNDRED",0`);
  return L;
}

export function includes(target: Target): Record<string, string> {
  const T = TARGETS[target];
  const L = engineTableLines();
  // the texts
  L.push(`title:  DB ${str(fit(`* POLY SPEAKS *  PAiA's SS-100 and the SC-01 on the ${T.machine}`, 64))},0`);
  L.push(`m1976:  DB ${str(fit("Voice: 1976, the NRL rules as published.   ESC: the 2026 voice", 64))},0`);
  L.push(`m2026:  DB ${str(fit("Voice: 2026, the rules improved on the same chip.   ESC: 1976", 64))},0`);
  L.push(`labels: DB 3,0,${str("Spoken:")},0`, "        DB 0FFh");
  L.push(`footer: DB ${str(fit("Rules: NRL Report 7948 (Elovitz et al. 1976), transcr. Kennedy", 64))},0`);
  L.push(`opening: DB ${str(OPENING)},0`);
  const how: [number, number, string][] = [
    [3, 2, "HOW IT WAS MADE"],
    [5, 1, "Poly Speaks is 8080 machine code, written in 2026 for this"],
    [6, 1, "machine by the calculator and computer museum project (MIT)."],
    [7, 1, "Letters to sounds: the NRL rules (Elovitz, Johnson, McHugh,"],
    [8, 1, "Shore 1976), transcribed by Greg Kennedy (Unlicense), and the"],
    [9, 1, "report's rules for the Votrax. The 2026 voice adds a lexicon,"],
    [10, 1, "stress, inflection, the vowels' timing variants and pauses."],
    [11, 1, "RETURN speaks, RETURN alone repeats, ESC changes the voice."],
    [12, 1, `To start it: ${T.start}. Source: in the pack`],
    [13, 1, `Nothing of PolyMorphic's, PAiA's or Votrax's is on the ${T.medium}.`],
  ];
  L.push("htext:");
  for (const [r, c, s] of how) L.push(`        DB ${r},${c},${str(fit(s, 64 - c))},0`);
  L.push("        DB 0FFh");
  L.push(`howft:  DB ${str(fit("Sources: NRL Report 7948 (1976), PAiA SS100-L (1982), the pack", 64))},0`);
  const hw = [`; written by src/build.ts: the ${target} build`, `ORIGIN  EQU ${hex(T.origin)}`, `SCREEN  EQU ${hex(T.screen)}`, `EXIT    EQU ${hex(T.exit)}`].join("\n");
  return { "hw.inc": `${hw}\n`, "tables.inc": `${L.join("\n")}\n` };
}

export interface Built {
  target: Target;
  program: Assembled;
  start: number;
  media: Uint8Array;
  wav?: Uint8Array;
}

export function build(target: Target): Built {
  const program = asm("speaks.a80", includes(target), new URL("../asm/", import.meta.url));
  const start = program.symbols.get("start")!;
  if (target === "tape") {
    const p: TapeProgram = { name: "SPEAKS", comment: "POLY SPEAKS (2026)", origin: program.origin, bytes: program.bytes, start };
    return { target, program, start, media: tapeCas(p), wav: tapeWav(p) };
  }
  return { target, program, start, media: execDisk("SPEAKS26", [{ name: "Speaks", ext: "GO", data: program.bytes, la: program.origin, sa: start }]) };
}
