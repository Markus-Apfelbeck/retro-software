// Altair Speaks' build: Poly Speaks' engine (poly88/poly-88-speaks: normal.inc, engine.inc, isr.inc and
// the engine's tables, unchanged) with the Altair's side (asm/altair.a80) at 0200h, and the paper tape:
// the Teletype tape bootstrap's format (altair/altair-programs) carrying the loader (asm/loader.a80, at
// 0100h), then the program with its length and check byte.
import { readFileSync } from "node:fs";
import { asm, type Assembled } from "../../../poly88/poly-88-sings-christmas-carols/src/build.ts";
import { LEADER } from "../../altair-programs/src/build.ts";
import { engineTableLines, fit, str } from "../../../poly88/poly-88-speaks/src/build.ts";

export const ORIGIN = 0x0200;
export const OPENING = "Hi, my name is Altair. How can I help?";
/** What the program prints when it has loaded: it waits for RETURN before it speaks. */
export const READY = "LOADED. PRESS RETURN TO HEAR ME.";
/** Words the Altair's opening needs that the shared dictionary has not (kept out of Poly Speaks' tables). */
export const EXTRA: Record<string, string> = { ALTAIR: "'AE L T EH R" };

const poly = (f: string) => readFileSync(new URL(`../../../poly88/poly-88-speaks/asm/${f}`, import.meta.url), "utf8");
const tty = () => readFileSync(new URL("../../altair-programs/asm/tty.inc", import.meta.url), "utf8");

export function includes(): Record<string, string> {
  const L = engineTableLines(EXTRA);
  L.push(`title:  DB ${str(fit("ALTAIR SPEAKS - PAIA'S SS-100 AND THE VOTRAX SC-01 ON THE ALTAIR 8800", 72))},0`);
  L.push(`m1976:  DB ${str(fit("VOICE: 1976, THE NRL RULES AS PUBLISHED. ESC: THE 2026 VOICE", 64))},0`);
  L.push(`m2026:  DB ${str(fit("VOICE: 2026, THE RULES IMPROVED ON THE SAME CHIP. ESC: 1976", 64))},0`);
  L.push(`opening: DB ${str(OPENING)},0`);
  L.push(`ready:  DB ${str(fit(READY, 64))},0`);
  const how = [
    "HOW IT WAS MADE",
    "ALTAIR SPEAKS IS 8080 MACHINE CODE, WRITTEN IN 2026 FOR THIS",
    "MACHINE BY THE CALCULATOR AND COMPUTER MUSEUM PROJECT (MIT).",
    "IT IS POLY SPEAKS' ENGINE: LETTERS TO SOUNDS BY THE NRL RULES",
    "(ELOVITZ, JOHNSON, MCHUGH, SHORE 1976), TRANSCRIBED BY GREG",
    "KENNEDY (UNLICENSE), AND THE REPORT'S RULES FOR THE VOTRAX.",
    "THE 2026 VOICE ADDS A LEXICON, STRESS, INFLECTION, THE VOWELS'",
    "TIMING VARIANTS AND PAUSES. RETURN SPEAKS, RETURN ALONE",
    "REPEATS, ESC CHANGES THE VOICE, CTRL-C STOPS.",
    "NOTHING OF MITS'S, PAIA'S OR VOTRAX'S IS ON THE TAPE.",
  ];
  L.push("htext:");
  for (const s of how) L.push(`        DB ${str(fit(s, 64))},0`);
  L.push("        DB 0");
  return {
    "hw.inc": `; written by src/build.ts\nORIGIN  EQU 0${ORIGIN.toString(16).toUpperCase()}h\n`,
    "tables.inc": `${L.join("\n")}\n`,
    "normal.inc": poly("normal.inc"),
    "engine.inc": poly("engine.inc"),
    "isr.inc": poly("isr.inc"),
    "tty.inc": tty(),
  };
}

export interface Built {
  program: Assembled;
  loader: Assembled;
  /** the paper tape: leader, the bootstrap's block count and the loader's blocks, the program's
   *  length (low, high), its bytes, its check byte, trailer */
  tape: Uint8Array;
}

export function build(): Built {
  const from = new URL("../asm/", import.meta.url);
  const program = asm("altair.a80", includes(), from);
  const loader = asm("loader.a80", {}, from);
  if (program.origin !== ORIGIN || loader.origin !== 0x0100) throw new Error("the loader goes at 0100h, the program at 0200h");
  if (loader.bytes.length > 0x100) throw new Error("the loader runs into the program");
  const blocks = Math.ceil(loader.bytes.length / 16);
  const p = program.bytes;
  if (p.length > 0xffff) throw new Error("too long for the loader's 16-bit length");
  let sum = 0;
  for (const b of p) sum = (sum + b) & 0xff;
  const check = (256 - sum) & 0xff;
  const tape = new Uint8Array(LEADER + 1 + blocks * 16 + 2 + p.length + 1 + LEADER);
  let at = LEADER;
  tape[at++] = blocks;
  tape.set(loader.bytes, at);
  at += blocks * 16;
  tape[at++] = p.length & 0xff;
  tape[at++] = p.length >> 8;
  tape.set(p, at);
  at += p.length;
  tape[at++] = check;
  return { program, loader, tape };
}
