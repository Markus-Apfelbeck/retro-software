// The build: the player's assembly source and the carols' scores to the program, then the program
// to a Poly-88 tape (CAS, WAV) and an Exec disk for the System 8813. `node --run build` (build.ts at
// the package root) writes the files; the tests build the same way and compare.
import { execFileSync } from "node:child_process";
import { copyFileSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { CAROLS, type Carol } from "./carols";
import { execDisk } from "./execdisk";
import { bars, compile, parse, RANGE, stepName } from "./score";
import { tapeCas, tapeWav, type TapeProgram } from "./tape";

/** ASM80 by Martin Maly, MIT licence, pinned to 1.11.14 (package.json); run as its README describes. */
const ASM80 = createRequire(import.meta.url).resolve("asm80/asm80.js");

export interface Assembled {
  bytes: Uint8Array;
  origin: number;
  symbols: Map<string, number>;
  listing: string;
}

/** Assembles asm/<name> in 8080 mode with generated include files. */
export function asm(name: string, virtual: Record<string, string> = {}, from: URL = new URL("../asm/", import.meta.url)): Assembled {
  const ASM_DIR = fileURLToPath(from);
  const dir = mkdtempSync(join(process.env.RUNNER_TEMP ?? tmpdir(), "poly88-christmas-"));
  try {
    for (const f of readdirSync(ASM_DIR)) copyFileSync(join(ASM_DIR, f), join(dir, f));
    for (const [f, text] of Object.entries(virtual)) writeFileSync(join(dir, f), text);
    let said = "";
    try {
      said = execFileSync(process.execPath, [ASM80, "-m", "I8080", "-t", "bin", "-o", "out.bin", name], { cwd: dir, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
    } catch (e) {
      const x = e as { stdout?: string; stderr?: string };
      throw new Error(`asm80 failed on ${name}:\n${x.stdout ?? ""}${x.stderr ?? ""}`);
    }
    if (/^ERROR/m.test(said)) throw new Error(`asm80 failed on ${name}:\n${said}`);
    const image = new Uint8Array(readFileSync(join(dir, "out.bin")));
    const listing = readFileSync(join(dir, "out.lst"), "utf8");
    const symbols = new Map<string, number>();
    for (const m of listing.matchAll(/^([A-Z_][A-Z0-9_]*):\s+([0-9A-F]{4}) DEFINED AT LINE/gm)) symbols.set(m[1].toLowerCase(), parseInt(m[2], 16));
    const org = /^([0-9A-F]{4})\s+\.ORG\b/m.exec(listing);
    const end = symbols.get("theend");
    if (!org || end === undefined) throw new Error(`${name}: the listing has no ORG or no theend label`);
    const origin = parseInt(org[1], 16);
    return { bytes: image.slice(origin, end), origin, symbols, listing };
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

export type Target = "tape" | "disk";

/** Where each build runs (POLY-88 Vol. II pp. 52-56; SPG Section 2 and its symbol table):
 *  the Poly-88: loaded by the Monitor 4.0's tape loader at 2000H, the VTI at F800H, a key waiting
 *  when the keyboard flag KBUFF (0C0CH) is zero, and the end a jump to 0 (the monitor's loader);
 *  the System 8813: run by Exec from USER (3200H), the VTI at 1800H, a key waiting when the ring
 *  buffer's put and get pointers KBIP (2D82H) and KBIG (2D84H) differ, the end Exec's Warm (0403H). */
export const TARGETS = {
  tape: { origin: 0x2000, screen: 0xf800, exit: 0x0000, machine: "Poly-88", medium: "tape", keyhit: ["LDA 0C0Ch", "ORA A", "MVI A,0", "RNZ", "INR A", "RET"] },
  disk: { origin: 0x3200, screen: 0x1800, exit: 0x0403, machine: "System 8813", medium: "disk", keyhit: ["LDA 2D82h", "MOV B,A", "LDA 2D84h", "SUB B", "RET"] },
} as const;

const hex = (v: number) => `0${v.toString(16).toUpperCase()}h`;
/** A string for DB: printable ASCII only, in double quotes. */
function str(s: string): string {
  if (!/^[\x20-\x7e]*$/.test(s) || s.includes('"')) throw new Error(`not a plain string for the screen: ${s}`);
  return `"${s}"`;
}
function fit(s: string, n: number, what: string): string {
  if (s.length > n) throw new Error(`${what} "${s}" is longer than ${n} characters`);
  return s;
}

/** The menu's countdown (#2070): the line that counts the seconds down to "all of them in turn", the
 *  cells its number takes (three, the first the space before it), and the line that replaces it once a
 *  key has stopped it. M in the menu draws it afresh with the countdown again (what a start plan types
 *  once the machine runs at real speed: at full speed the menu's seconds pass in a moment). */
export const COUNTDOWN = {
  seconds: 20,
  row: 12,
  col: 2,
  text: "The carols play automatically in 20 s. Any key stops this.",
  /** the column of the space before the number */
  at: 2 + "The carols play automatically in".length,
  stopped: "Stopped: choose a carol with its number, or A, H or Q.",
};

/** The screen's texts of a build. */
export function screens(t: Target, carols: Carol[]) {
  const T = TARGETS[t];
  const title = fit(`* THE CHRISTMAS PLAYER *  for PAiA's 8780 on the ${T.machine}`, 64, "title");
  const menu: [number, number, string][] = [
    ...carols.map((c, i) => [3 + i, 2, `${i + 1}  ${c.title.padEnd(18)} ${c.credit}`] as [number, number, string]),
    [3 + carols.length + 1, 2, "A  all of them in turn   H  how it was made   Q  quit"],
    [11, 2, "Needs PAiA's 8780 D/A on port FF (Media & devices)."],
    [COUNTDOWN.row, COUNTDOWN.col, COUNTDOWN.text],
    [13, 2, "Made in 2026 by the calculator and computer museum project"],
    [14, 2, `Nothing of PolyMorphic's or PAiA's is on this ${T.medium}. MIT.`],
  ];
  const how: [number, number, string][] = [
    [3, 2, "HOW IT WAS MADE"],
    [5, 2, "8080 machine code, written in 2026 for this machine and"],
    [6, 2, "assembled with ASM80 1.11.14. The carols were typed as scores"],
    [7, 2, "and turned into note events by the project's own build; the"],
    [8, 2, t === "tape" ? "tape's records were written by its own tools too." : "disk's directory was written by its own tools too."],
    [9, 2, "The 8780 has one voice. In Handel's chorus the program plays"],
    [10, 2, "the tune two ticks of the 60 Hz clock and the bass one, again"],
    [11, 2, "and again: a fast arpeggio. On the museum's emulator every"],
    [12, 2, "byte to port FF and every pitch were held to the score."],
    [13, 2, "Carols 1-5 are in the public domain; Handel's notes are after"],
    [14, 2, "the edition by Nicolas Sceaux (CC BY-SA 4.0)."],
  ];

  for (const [, c, s] of [...menu, ...how]) fit(s, 64 - c, "a line");
  return { title, menu, how };
}

const LEN_NAMES: Record<number, string> = { 2: "sixteenth", 3: "dotted sixteenth", 4: "eighth", 6: "dotted eighth", 8: "quarter", 12: "dotted quarter", 16: "half", 24: "dotted half", 32: "whole", 48: "dotted whole" };
export const lengthName = (u: number) => (LEN_NAMES[u] ?? `${u}/32`).padEnd(20);

/** The bars' cells for a step (37: none): 7 cells from the top, the left column lit to the height. */
export function column(step: number): number[] {
  const h = step > RANGE ? 0 : 1 + Math.round((step * 20) / RANGE);
  return Array.from({ length: 7 }, (_, r) => {
    const k = 6 - r;
    let b = 0x3f;
    if (h >= 3 * k + 1) b &= ~0x08;
    if (h >= 3 * k + 2) b &= ~0x10;
    if (h >= 3 * k + 3) b &= ~0x20;
    return b;
  });
}

const db = (bytes: number[]) => {
  const out: string[] = [];
  for (let i = 0; i < bytes.length; i += 16) out.push(`        DB ${bytes.slice(i, i + 16).join(",")}`);
  return out.join("\n");
};

/** The menu's tree: 16 x 24 blocks, as 8 x 8 graphics cells. */
export const TREE = [
  ".......##.......",
  "......####......",
  ".......##.......",
  ".......##.......",
  "......####......",
  ".....######.....",
  "......####......",
  ".....######.....",
  "....########....",
  "...##########...",
  ".....######.....",
  "....########....",
  "...##########...",
  "..############..",
  ".##############.",
  "....########....",
  "...##########...",
  "..############..",
  ".##############.",
  "################",
  "......####......",
  "......####......",
  "....########....",
  "................",
];

/** A picture of blocks ('#' lit) as graphics cells, row by row: 2 blocks wide, 3 high a cell. */
export function cells(rows: string[]): { w: number; h: number; bytes: number[] } {
  const w = rows[0].length / 2;
  const h = rows.length / 3;
  if (!Number.isInteger(w) || !Number.isInteger(h) || rows.some((r) => r.length !== 2 * w)) throw new Error("a picture is 2 x 3 blocks a cell");
  const bytes: number[] = [];
  for (let cy = 0; cy < h; cy++)
    for (let cx = 0; cx < w; cx++) {
      let b = 0x3f;
      for (let part = 0; part < 3; part++) {
        if (rows[cy * 3 + part][cx * 2] === "#") b &= ~(1 << (5 - part));
        if (rows[cy * 3 + part][cx * 2 + 1] === "#") b &= ~(1 << (2 - part));
      }
      bytes.push(b);
    }
  return { w, h, bytes };
}

/** hw.inc and songs.inc for a build. */
export function includes(t: Target, carols: Carol[] = CAROLS): Record<string, string> {
  const T = TARGETS[t];
  const s = screens(t, carols);
  const hw = [
    `; written by src/build.ts: the ${t} build`,
    `ORIGIN  EQU ${hex(T.origin)}`,
    `SCREEN  EQU ${hex(T.screen)}`,
    `EXIT    EQU ${hex(T.exit)}`,
    `NSONGS  EQU ${carols.length}`,
  ].join("\n");
  const items = carols.map((c) => parse(c.score));
  const maxUnits = Math.max(...items.flatMap((it) => it.flatMap((i) => (i.kind === "note" ? [i.note.units] : []))));
  const lines: string[] = ["; written by src/build.ts from src/carols.ts", "KEYHIT:", ...T.keyhit.map((x) => `        ${x}`)];
  lines.push(`title:  DB ${str(s.title)}, 0`);
  const block = (label: string, rows: [number, number, string][]) => {
    lines.push(`${label}:`);
    for (const [r, c, text] of rows) lines.push(`        DB ${r}, ${c}, ${str(text)}, 0`);
    lines.push("        DB 0FFh");
  };
  block("mtext", s.menu);
  lines.push(`CDSECS  EQU ${COUNTDOWN.seconds}`);
  lines.push(`CDNUM   EQU SCREEN+${COUNTDOWN.row}*64+${COUNTDOWN.at}`);
  lines.push(`CDLINE  EQU SCREEN+${COUNTDOWN.row}*64+${COUNTDOWN.col}`);
  lines.push(`cdstop: DB ${str(COUNTDOWN.stopped.padEnd(COUNTDOWN.text.length))}, 0`);
  block("htext", s.how);
  const tree = cells(TREE);
  lines.push("tree:", db([2, 55, tree.w, tree.h, ...tree.bytes]));
  lines.push("songs:");
  carols.forEach((_, i) => lines.push(`        DW ev${i}, ti${i}, cr${i}, so${i}`));
  lines.push(`nbars:  DB ${items.map(bars).join(", ")}`);
  carols.forEach((c, i) => {
    lines.push(`ti${i}:    DB ${str(fit(c.title, 30, "title"))}, 0`);
    lines.push(`cr${i}:    DB ${str(fit(c.credit, 30, "credit"))}, 0`);
    lines.push(`so${i}:    DB ${str(fit(c.source, 64, "source"))}, 0`);
    lines.push(`ev${i}:`, db(compile(items[i])));
  });
  lines.push("names:", db(Array.from({ length: RANGE + 1 }, (_, k) => [...stepName(k).padEnd(3)].map((ch) => ch.charCodeAt(0))).flat()));
  lines.push("lennames:");
  for (let u = 0; u <= maxUnits; u++) lines.push(`        DW len${u}`);
  for (let u = 0; u <= maxUnits; u++) lines.push(`len${u}:  DB ${str(lengthName(u))}, 0`);
  lines.push("columns:", db(Array.from({ length: RANGE + 2 }, (_, k) => column(k)).flat()));
  return { "hw.inc": hw + "\n", "songs.inc": lines.join("\n") + "\n" };
}

export interface Built {
  target: Target;
  program: Assembled;
  start: number;
  /** The tape (target tape) or the disk image (target disk). */
  media: Uint8Array;
  wav?: Uint8Array;
}

export const TAPE_NAME = "XMAS";
export const DISK_NAME = "XMAS2026";
export const DISK_FILE = "Christmas";

export function build(t: Target, carols: Carol[] = CAROLS, names = { tape: TAPE_NAME, disk: DISK_NAME, file: DISK_FILE }): Built {
  const program = asm("player.a80", includes(t, carols));
  const start = program.symbols.get("start")!;
  if (t === "tape") {
    const p: TapeProgram = { name: names.tape, comment: "THE CHRISTMAS PLAYER (2026)", origin: program.origin, bytes: program.bytes, start };
    return { target: t, program, start, media: tapeCas(p), wav: tapeWav(p) };
  }
  const media = execDisk(names.disk, [{ name: names.file, ext: "GO", data: program.bytes, la: program.origin, sa: start }]);
  return { target: t, program, start, media };
}
