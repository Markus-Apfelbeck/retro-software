// What the player shows and plays, as the assembler source includes it (gen.inc): the carols as
// note events, the pitch table, the screens' texts and their places. The carols and their note
// events are the Poly-88 player's (poly88/poly-88-sings-christmas-carols/src/carols.ts and score.ts): the same
// scores, the same articulation and tempo, compiled by the same code, so the two players play the
// same notes at the same ticks; only the voice differs.
import { CAROLS, type Carol } from "../../../poly88/poly-88-sings-christmas-carols/src/carols.ts";
import { bars, compile, LOWEST, parse, RANGE } from "../../../poly88/poly-88-sings-christmas-carols/src/score.ts";
import { PLAYER_TABLE, pitchSource } from "./pitch.ts";

export { CAROLS, LOWEST, RANGE };

/** The screen: 80 x 25 text cells (Tech Ref p.38), each row a colour cell and 80 characters. */
export const COLS = 80;
export const ROWS = 25;
export const COLOURS = { black: 0, blue: 1, red: 2, magenta: 3, green: 4, cyan: 5, yellow: 6, white: 7 } as const;
type Colour = keyof typeof COLOURS;

/** Where things stand on a carol's screen. */
export const LAYOUT = {
  titleRow: 3,
  creditRow: 4,
  statusRow: 6,
  noteRow: 7,
  bassRow: 8,
  barTop: 10,
  barRows: 8,
  baseRow: 18,
  arrRow: 21,
  footRow: 24,
  /** Columns on the status and note rows. */
  barCol: 6, // "Bar nnn of nnn"
  speedCol: 23,
  soundCol: 34,
  keysCol: 46,
  noteCol: 2,
  lenCol: 12,
  artCol: 28,
  ctcCol: 40,
  /** The menu's countdown line and the model's name in the header. */
  countRow: 17,
  countCol: 2,
  modelCol: 56,
};

/** A note's bar: its height in eighths of a cell (the T100's characters 80h-87h are the lower 1/8
 *  to 8/8 of a cell, Programmer's Reference Appendix C) for the player's step 0 to 36. */
export const barHeight = (step: number): number => 8 + ((3 * step) >> 1);

const NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"];
/** The name of the card's step n (n = 0 is C1). */
export const stepName = (n: number): string => `${NAMES[n % 12]}${1 + Math.floor(n / 12)}`;

/** The names of a note's length, by its thirty-seconds. */
const LENGTH_NAMES: Record<number, string> = {
  1: "thirty-second", 2: "sixteenth", 3: "dotted 16th", 4: "eighth", 6: "dotted eighth", 8: "quarter", 12: "dotted quarter",
  16: "half", 24: "dotted half", 32: "whole", 48: "dotted whole",
};
export const LEN_WIDTH = 15;
export const lengthName = (units: number): string => LENGTH_NAMES[units] ?? `${units}/32`;

/** A line of a screen: row, column, the bytes; `reverse` sets the ninth bit (reversed cells). */
export interface Line {
  row: number;
  col: number;
  text: string;
  reverse?: boolean;
}

const bytesOf = (s: string): number[] =>
  [...s].map((ch) => {
    const c = ch.codePointAt(0)!;
    if (c > 0xff || c === 0) throw new Error(`a character the screen cannot show: ${JSON.stringify(ch)}`);
    return c;
  });

const check = (l: Line) => {
  const n = bytesOf(l.text).length;
  if (l.row < 0 || l.row >= ROWS || l.col < 0 || l.col + n > COLS) throw new Error(`the line "${l.text}" does not fit at row ${l.row}, column ${l.col}`);
};

/** A colour code cell in a line (Tech Ref p.39: F8h + colour sets the colour of what follows and shows blank). */
export const colour = (c: Colour): string => String.fromCharCode(0xf8 + COLOURS[c]);
const FULL = "\x87";
const HALF = "\x83";
const HLINE = "\x95";

const HEADER: Line[] = [{ row: 0, col: 2, text: "THE CHRISTMAS PLAYER" }, { row: 1, col: 0, text: HLINE.repeat(COLS) }];
const HEADER_COLOURS: [number, Colour][] = [[0, "yellow"], [1, "cyan"]];

/** The menu: the carols, the keys, the countdown line, a tree in the block characters. */
export function menuLines(carols: readonly Carol[]): { lines: Line[]; colours: [number, Colour][] } {
  const lines: Line[] = [
    ...HEADER,
    { row: 3, col: 2, text: "Six carols on the machine's one square-wave voice," },
    { row: 4, col: 2, text: "tuned as T-BASIC tunes its SOUND statement." },
    ...carols.map((c, i) => ({ row: 6 + i, col: 2, text: `${i + 1}  ${c.title.padEnd(18)}${c.credit}` })),
    { row: 13, col: 2, text: "A  all of them in turn     H  how it was made" },
    { row: 14, col: 2, text: "S  sound off and on         While a carol plays:" },
    { row: 15, col: 2, text: "SPACE next   M or ESC the menu   + - faster, slower" },
    { row: 20, col: 2, text: "New software of 2026 by the calculator and computer museum project." },
    { row: 21, col: 2, text: "Nothing of Toshiba's is on this disk." },
    { row: 24, col: 1, text: "Sources: Toshiba T100 Technical Reference pp.16, 25-26; the README of this pack" },
  ];
  // the tree, right of the list: a star, rows of blocks widening by a cell each side, the trunk
  const tc = 70;
  lines.push({ row: 3, col: tc - 1, text: `${colour("yellow")}*` });
  for (let r = 0; r < 8; r++) lines.push({ row: 4 + r, col: tc - r - 2, text: `${colour("green")}${HALF}${FULL.repeat(2 * r + 1)}${HALF}` });
  lines.push({ row: 12, col: tc - 2, text: `${colour("red")}${FULL.repeat(3)}` });
  const colours: [number, Colour][] = [...HEADER_COLOURS, [3, "white"], [4, "white"], ...carols.map((_, i) => [6 + i, "white"] as [number, Colour]), [13, "cyan"], [14, "cyan"], [15, "cyan"], [LAYOUT.countRow, "green"], [20, "white"], [21, "white"], [24, "cyan"]];
  return { lines, colours };
}

/** The page on how the program was made (the round of all carols ends with it). */
export function howLines(): { lines: Line[]; colours: [number, Colour][] } {
  const text = [
    "How it was made",
    "",
    "A new program of 2026 in Z80 machine code, started by the machine's own IPL.",
    "The carols are the scores of the project's Christmas Player for the Poly-88:",
    "the same notes, tempo and articulation, here on the T100's one square wave.",
    "",
    "The tuning is T-BASIC's: entry n of its speaker table (Tech Ref p.26) is the",
    "semitone n above C1, B4 and up with the CTC's prescaler 16, the rest with 256.",
    "Each time constant is the one nearest pitch at the real clock, 3.9936 MHz.",
    "",
    "A CTC interrupt 60 times a second plays the notes, the screen drawn between.",
    "Channel 2 divides the clock to 120 Hz, channel 3 counts two of its pulses.",
    "A note sounds its length less one tick, a slurred one all of it, a staccato",
    "one half. Handel's chorus plays two lines on the one voice as a fast arpeggio:",
    "of every three ticks the tune sounds two, the bass one.",
    "",
    "Carol 6's notes are after the edition by Nicolas Sceaux (CC BY-SA 4.0). The",
    "program, the other scores and this text are under the MIT licence.",
  ];
  const lines: Line[] = [...HEADER, ...text.map((t, i) => ({ row: 3 + i, col: 2, text: t })).filter((l) => l.text), { row: 24, col: 1, text: "Sources: tools/t100-christmas in the project's repository; this pack's README" }];
  const colours: [number, Colour][] = [...HEADER_COLOURS, [3, "yellow"], ...text.slice(1).map((_, i) => [4 + i, "white"] as [number, Colour]), [24, "cyan"]];
  return { lines, colours };
}

/** The fixed parts of a carol's screen (the carol's own texts are written by the program). */
export function carolLines(): { lines: Line[]; colours: [number, Colour][] } {
  const L = LAYOUT;
  const lines: Line[] = [
    ...HEADER,
    { row: L.statusRow, col: L.barCol - 4, text: "Bar" },
    { row: L.statusRow, col: L.barCol + 4, text: "of" },
    { row: L.statusRow, col: L.speedCol - 6, text: "Speed" },
    { row: L.statusRow, col: L.keysCol, text: "SPACE next  M menu  + -  S sound" },
    { row: L.baseRow, col: 0, text: "\x94".repeat(COLS) },
    { row: L.arrRow, col: 2, text: "Arranged 2026 by the calculator and computer museum project" },
  ];
  const barColours: Colour[] = ["red", "red", "magenta", "yellow", "yellow", "green", "green", "green"];
  const colours: [number, Colour][] = [
    ...HEADER_COLOURS,
    [L.titleRow, "yellow"],
    [L.creditRow, "white"],
    [L.statusRow, "cyan"],
    [L.noteRow, "white"],
    [L.bassRow, "magenta"],
    ...barColours.map((c, i) => [L.barTop + i, c] as [number, Colour]),
    [L.baseRow, "white"],
    [L.arrRow, "green"],
    [L.footRow, "cyan"],
  ];
  return { lines, colours };
}

const db = (bytes: number[]): string => {
  const rows: string[] = [];
  for (let i = 0; i < bytes.length; i += 16) rows.push(`        db ${bytes.slice(i, i + 16).join(",")}`);
  return rows.join("\n");
};
const asText = (s: string): number[] => [...bytesOf(s), 0];

function linesSource(label: string, page: { lines: Line[]; colours: [number, Colour][] }): string {
  for (const l of page.lines) check(l);
  const out = [`${label}_colours:`, db([...page.colours.flatMap(([r, c]) => [r, COLOURS[c]]), 0xff])];
  out.push(`${label}_lines:`);
  for (const l of page.lines) out.push(db([l.row, l.col, l.reverse ? 0x80 : 0, ...asText(l.text)]));
  out.push("        db 0FFh");
  return out.join("\n");
}

export interface Compiled {
  carol: Carol;
  events: number[];
  bars: number;
}

export function compileCarols(carols: readonly Carol[] = CAROLS): Compiled[] {
  return carols.map((carol) => {
    const items = parse(carol.score);
    return { carol, events: compile(items), bars: bars(items) };
  });
}

const TONE_W = 30;

/** genequ.inc: the numbers the program takes from the build. */
export function genEquates(carols: readonly Carol[] = CAROLS): string {
  const parts = ["; generated by src/data.ts; do not edit", `NSONGS  EQU ${carols.length}`, `LOWEST  EQU ${LOWEST}`];
  for (const [k, v] of Object.entries(LAYOUT)) parts.push(`L_${k.toUpperCase()} EQU ${v}`);
  parts.push(`LENW    EQU ${LEN_WIDTH + 1}`, `TONEW   EQU ${TONE_W + 1}`);
  return parts.join("\n") + "\n";
}

/** gen.inc: everything else the program takes from the build. */
export function genInclude(carols: readonly Carol[] = CAROLS): string {
  const L = LAYOUT;
  const compiled = compileCarols(carols);
  for (const c of carols) {
    if (c.title.length > 18) throw new Error(`${c.id}: the title is longer than 18 characters`);
    check({ row: L.creditRow, col: 6, text: c.credit });
    check({ row: L.footRow, col: 1, text: c.source });
  }
  const parts: string[] = ["; generated by src/data.ts; do not edit"];
  parts.push("", "; the pitch of the card's steps 0 to 63: CTC channel 1's control word and time constant", "pitchtab:", pitchSource());
  // the names of the card's steps, three characters each
  parts.push("names:", db(Array.from({ length: 64 }, (_, n) => bytesOf(stepName(n).padEnd(3))).flat()));
  // what the CTC is set to for each step, as the note row shows it
  parts.push(
    "tonetxt:",
    ...PLAYER_TABLE.map((s) => db(asText(`CTC1 ${s.control.toString(16).toUpperCase().padStart(2, "0")}h,${String(s.constant).padStart(4)}  ${s.hz.toFixed(1).padStart(6)} Hz`.padEnd(TONE_W)))),
  );
  // the length names, LENW bytes each, by thirty-seconds 0 to 255
  parts.push("lennames:", ...Array.from({ length: 256 }, (_, u) => db(asText((u ? lengthName(u) : "").padEnd(LEN_WIDTH)))));
  // the songs: events, title, credit, source; the bars of each
  parts.push("songs:");
  compiled.forEach((_, i) => parts.push(`        dw song${i}, title${i}, credit${i}, source${i}`));
  parts.push("nbars:", db(compiled.map((c) => c.bars)));
  compiled.forEach((c, i) => {
    parts.push(`title${i}:`, db(asText(c.carol.title)), `credit${i}:`, db(asText(c.carol.credit)), `source${i}:`, db(asText(c.carol.source)));
    parts.push(`song${i}:`, db(c.events));
  });
  parts.push(linesSource("menu", menuLines(carols)), linesSource("how", howLines()), linesSource("carol", carolLines()));
  // by the program's model byte: 0 another ROM, 1 the T100, 2 the Pasopia
  parts.push("modelname:", db(asText("for the T100 and Pasopia".padStart(24))), db(asText("on the Toshiba T100".padStart(24))), db(asText("on the Toshiba Pasopia".padStart(24))));
  return parts.join("\n") + "\n";
}
