// What the demo's program is built from besides its code: the large letters, the picture of the
// 160 x 200 eight-colour mode with its small moving parts, the pages' text. `demoInclude()` is
// the generated assembler source (asm/demo.z80 includes it as gen.inc); the tests use the same
// data to check what reaches the video memory.

import { CHAPTERS, JA_TEXT_PAGES, TEXT_PAGES } from "./chapters.ts";
import { machineBytes, machineOps } from "./machine-picture.ts";
import { voice } from "./tune.ts";
import { ASCII_FOOT, chapterPages, glyphStream, glyphTables, kana, KANA_FOOT, KANA_TITLE, languagePage, widenTable } from "./ja.ts";

export const BLACK = 0, BLUE = 1, RED = 2, MAGENTA = 3, GREEN = 4, CYAN = 5, YELLOW = 6, WHITE = 7;
export const ROWLEN = 81;

// ---------------------------------------------------------------- large letters (dots of 2 x 1 cells)

const GLYPHS: Record<string, string[]> = {
  T: ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
  "1": [".#.", "##.", ".#.", ".#.", ".#.", ".#.", "###"],
  "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
  "3": [".###.", "#...#", "....#", "..##.", "....#", "#...#", ".###."],
  "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
  "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
  "6": [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."],
  "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
  P: ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
  A: [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
  S: [".###.", "#...#", "#....", ".###.", "....#", "#...#", ".###."],
  O: [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
  I: ["###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"],
  "7": ["#####", "....#", "...#.", "..#..", "..#..", "..#..", "..#.."],
  "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
  Z: ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
  " ": ["...", "...", "...", "...", "...", "...", "..."],
};

/** Seven rows of dots for a word, one dot between letters. */
export function bigWord(word: string): string[] {
  return Array.from({ length: 7 }, (_, r) => [...word].map((ch) => GLYPHS[ch][r]).join("."));
}

/** The first text column (1 to 80) that centres a word of large letters. */
export const bigColumn = (word: string) => 1 + Math.floor((80 - 2 * bigWord(word)[0].length) / 2);

// ---------------------------------------------------------------- the picture

export const PIC_W = 160;
export const PIC_H = 200;
/** A dot of the 160 x 200 mode is this much wider than high on a 4:3 screen. */
const DOT_ASPECT = (4 / 160) / (3 / 200);
export const HORIZON = 130;
export const SEA = BLUE;
/** The boat: rows of the sea that are plain blue, below the sun's reflection. */
export const BOAT_Y = 178;
const BOAT = ["...#..", "..##..", ".###..", "####..", "..#...", "######", ".####."];
const BOAT_COLOUR: Record<string, number> = { "#": WHITE, ".": SEA };
const HULL_ROWS = 2;

/** Mount Fuji against a sunrise over the sea: flat bands, a white sun, a black mountain with a
 *  snow cap, the sun's path on the water. Returns the colour (0 to 7) of each dot. */
export function paint(): Uint8Array {
  const p = new Uint8Array(PIC_W * PIC_H);
  const set = (x: number, y: number, c: number) => {
    if (x >= 0 && x < PIC_W && y >= 0 && y < PIC_H) p[y * PIC_W + x] = c;
  };
  // the sky: four bands, each border softened by four rasters of alternate lines
  const bands: [number, number][] = [[0, BLUE], [42, MAGENTA], [80, RED], [108, YELLOW]];
  for (let y = 0; y < HORIZON; y++) {
    let c = BLUE;
    for (const [from, colour] of bands) {
      if (y >= from) c = colour;
      else if (y >= from - 6 && (from - y) % 2 === 0) c = colour;
    }
    for (let x = 0; x < PIC_W; x++) set(x, y, c);
  }
  // the sun, half risen, clear of the mountain's flank
  const sx = 136, sy = 112, ry = 23, rx = ry / DOT_ASPECT;
  for (let y = sy - ry; y <= sy + ry; y++) {
    for (let x = Math.floor(sx - rx); x <= Math.ceil(sx + rx); x++) {
      if (((x - sx) / rx) ** 2 + ((y - sy) / ry) ** 2 <= 1 && y < HORIZON) set(x, y, WHITE);
    }
  }
  // the mountain: a flat top, sides that sweep out to the shore
  const top = 46, peakL = 50, peakR = 58, baseL = -6, baseR = 118;
  const side = (y: number) => ((y - top) / (HORIZON - top)) ** 1.7;
  const left = (y: number) => Math.round(peakL + (baseL - peakL) * side(y));
  const right = (y: number) => Math.round(peakR + (baseR - peakR) * side(y));
  for (let y = top; y < HORIZON; y++) for (let x = left(y); x <= right(y); x++) set(x, y, BLACK);
  // the snow: white from the top, ending in five tongues
  for (let y = top; y < top + 34; y++) {
    for (let x = left(y); x <= right(y); x++) {
      const tongue = (y - top) - 12 - 16 * Math.abs(Math.sin(((x - peakL + 2) * Math.PI) / 9));
      if (tongue < 0) set(x, y, WHITE);
    }
  }
  // the sea, and the sun's path on it: dashes that widen towards the viewer
  for (let y = HORIZON; y < PIC_H; y++) for (let x = 0; x < PIC_W; x++) set(x, y, SEA);
  for (let y = HORIZON + 1; y < BOAT_Y - 8; y += 2) {
    const d = y - HORIZON;
    const half = 3 + Math.floor(d / 3);
    const shift = ((d * 7) % 5) - 2;
    for (let x = sx - half + shift; x <= sx + half + shift; x++) if (((x + d) >> 1) % 3 !== 0) set(x & ~1, y, YELLOW), set(x | 1, y, YELLOW);
  }
  // short cyan dashes break the sea's flat blue, sparser towards the viewer; none where the boat sails
  for (let y = HORIZON + 3; y < PIC_H - 2; y += 3) {
    if (y >= BOAT_Y - 2 && y < BOAT_Y + BOAT.length + 2) continue;
    const d = y - HORIZON;
    for (let x = (d * 37) % 23; x < PIC_W - 6; x += 23 + ((d * 11) % 17)) {
      if (Math.abs(x - sx) < 8 + d / 3 + 6) continue; // not in the sun's path
      for (let i = 0; i < 4 + (d % 3) * 2; i++) set(x + i, y, CYAN);
    }
  }
  // the far shore: a thin black line under the mountain
  for (let x = 0; x < PIC_W; x++) if (x <= right(HORIZON - 1) + 6) set(x, HORIZON, BLACK);
  return p;
}

/** The picture as the bytes of the video memory: 80 a raster, the left dot in bits 6-4 and the
 *  right dot in bits 2-0 (the ninth bit is set when they are written). */
export function pictureBytes(p: Uint8Array = paint()): Uint8Array {
  const out = new Uint8Array((PIC_W / 2) * PIC_H);
  for (let i = 0; i < out.length; i++) out[i] = (p[2 * i] << 4) | p[2 * i + 1];
  return out;
}

/** Run-length code: count (1 to 255) and value, a count of 0 ends it. */
export function rle(bytes: Uint8Array): number[] {
  const out: number[] = [];
  for (let i = 0; i < bytes.length; ) {
    let n = 1;
    while (i + n < bytes.length && bytes[i + n] === bytes[i] && n < 255) n++;
    out.push(n, bytes[i]);
    i += n;
  }
  out.push(0);
  return out;
}

/** The video memory address of raster y, column 0 of the picture (text column 1): one byte per
 *  raster in the high-resolution address scheme, raster r of text row t at r x 2048 + t x 81. */
export const rasterAddress = (y: number) => (y & 7) * 2048 + (y >> 3) * ROWLEN + 1;

/** The boat's two forms, 4 bytes by its height: its dots from dot 0 (a) or dot 1 (b) of the eight. */
export function boatSprites(): { a: number[]; b: number[]; none: number[]; height: number } {
  const form = (shift: number) =>
    BOAT.flatMap((row, r) => {
      const dots = Array(8).fill(SEA);
      [...row].forEach((ch, i) => (dots[i + shift] = r >= BOAT.length - HULL_ROWS && ch === "#" ? BLACK : BOAT_COLOUR[ch]));
      return [0, 1, 2, 3].map((i) => (dots[2 * i] << 4) | dots[2 * i + 1]);
    });
  return { a: form(0), b: form(1), none: Array(4 * BOAT.length).fill((SEA << 4) | SEA), height: BOAT.length };
}

/** The bytes of the sun's path (both dots yellow): the places that glint. */
export function glints(bytes: Uint8Array = pictureBytes()): number[] {
  const out: number[] = [];
  for (let y = HORIZON + 1; y < PIC_H; y++) for (let c = 0; c < 80; c++) if (bytes[y * 80 + c] === ((YELLOW << 4) | YELLOW)) out.push(rasterAddress(y) + c);
  // every third one is enough, and the list must fit a byte index
  return out.filter((_, i) => i % 3 === 0).slice(0, 199);
}

// ---------------------------------------------------------------- the text

export const TITLE_LINES: [row: number, text: string][] = [
  [12, "THE MACHINE AND ITS STORY"],
  [14, "new software in Z80 machine code, written in 2026"],
  [20, "The disk runs by itself. Any of these keys takes over:"],
  [22, "SPACE: next page    <- ->: pages    S: sound    E: English    J: Nihongo"],
];
/** The same foot in the Pasopia's katakana ("tsugi", "peeji", "oto", "nihongo"). */
export const KANA_TITLE_FOOT = "SPACE: ﾂｷﾞ    <- ->: ﾍﾟｰｼﾞ    S: ｵﾄ    E: English    J: ﾆﾎﾝｺﾞ";
export const CHAPTER_FOOT = "<- ->: pages      S: sound      J: Nihongo";
/** On the closing page while the disk runs by itself (always in English: J ends that), row 23. */
export const CLOSING_AUTO = "Without a key the disk begins again in about 20 seconds.   SPACE: now";

/** Chapter 1 (all chapters: src/chapters.ts). */
export const CHAPTER_1 = CHAPTERS[0];

/** Breaks a paragraph into lines of at most `width` characters. */
export function wrap(text: string, width: number): string[] {
  const lines: string[] = [];
  let line = "";
  for (const word of text.split(" ")) {
    if (line && line.length + 1 + word.length > width) {
      lines.push(line);
      line = word;
    } else line = line ? `${line} ${word}` : word;
  }
  if (line) lines.push(line);
  return lines;
}

const TEXT_COL = 20;
const TEXT_WIDTH = 58;

/** The lines of chapter n's page (1 to 6; 7 is the closing page): row, column, colour, text. */
export function chapterLines(n = 1): { row: number; col: number; colour: number; text: string }[] {
  const chapter = TEXT_PAGES[n - 1];
  const out: { row: number; col: number; colour: number; text: string }[] = [];
  out.push({ row: 2, col: TEXT_COL, colour: YELLOW, text: n <= CHAPTERS.length ? `CHAPTER ${n}` : "THIS DISK" });
  out.push({ row: 4, col: TEXT_COL, colour: WHITE, text: chapter.heading });
  let row = 7;
  for (const para of chapter.body) {
    for (const text of wrap(para, TEXT_WIDTH)) out.push({ row: row++, col: TEXT_COL, colour: WHITE, text });
    row++;
  }
  row = Math.max(row, 22 - chapter.sources.length + 1);
  for (const text of chapter.sources) {
    if (text.length > 78) throw new Error(`a sources line of ${text.length} characters: ${text}`);
    out.push({ row: row++, col: 2, colour: CYAN, text });
  }
  if (row > 23) throw new Error(`the page of chapter ${n} needs ${row} rows`);
  out.push({ row: 24, col: 1 + Math.floor((80 - CHAPTER_FOOT.length) / 2), colour: GREEN, text: CHAPTER_FOOT });
  return out;
}

// ---------------------------------------------------------------- the scrolled list

/** The scroll page: 25 text rows (colour, column from 1, text), of which 13 show at a time. The
 *  same page serves both languages: text mode has only the machine's own type. */
export const SCROLL_ROWS: [colour: number, col: number, text: string][] = [
  [WHITE, 1, ""],
  [YELLOW, 14, "THIS DISK"],
  [WHITE, 14, "1   1981: Toshiba builds a personal computer"],
  [CYAN, 14, "    a picture in 160 x 200 dots and eight colours"],
  [WHITE, 14, "2   The machine: a screen behind ports"],
  [CYAN, 14, "    bars of colour, set in every scan line's retrace"],
  [WHITE, 14, "3   1982: the T100 in America"],
  [CYAN, 14, "    this list, moved by the CRT controller"],
  [WHITE, 14, "4   The software: BASIC, with machine code inside"],
  [CYAN, 14, "    the machine itself, in the same eight colours"],
  [WHITE, 14, "5   1983: a liquid crystal display, and a family"],
  [CYAN, 14, "    large letters, moved by writing only their edges"],
  [WHITE, 14, "6   Why it stayed small, and what is left"],
  [CYAN, 14, "    a curve plotted dot by dot, which plays its own tune"],
  [WHITE, 1, ""],
  [GREEN, 14, "Scrolled by the CRT controller: the HD46505S begins"],
  [GREEN, 14, "the picture 81 cells later at every step, and nothing"],
  [GREEN, 14, "is written to the screen (registers 12 and 13)."],
  [GREEN, 14, "R: the same list redrawn row by row, to compare"],
  [YELLOW, 14, "CREDITS"],
  [WHITE, 14, "Program, pictures, tunes and text: written in 2026"],
  [WHITE, 14, "for the calculator and computer museum project"],
  [WHITE, 14, "Assembler: ASM80 by Martin Maly"],
  [WHITE, 14, "Japanese type: k8x12 by Num Kadoma"],
  [WHITE, 14, "Japanese text: machine-written, not reviewed"],
];
/** The fixed first row of the redrawn scroll. */
export const SCROLL_FIXED: [number, number, string] = [RED, 14, "REDRAWN ROW BY ROW NOW            R: by the CRT controller"];
export const SCROLL_WINDOW = 13;
export const SCROLL_STEPS = 12;

/** A scroll row as the 81 cells of a text row. */
export const scrollCells = ([colour, col, text]: [number, number, string]): number[] => [0xf8 + colour, ...[...text.padStart(col - 1 + text.length).padEnd(80)].map((c) => c.charCodeAt(0))];

// ---------------------------------------------------------------- the pages

/** The Japanese screens of each chapter. */
export const jaPages = () => JA_TEXT_PAGES.map((c) => chapterPages(c));
/** The drawn glyphs of every Japanese page. */
export const jaGlyphs = () => glyphTables([languagePage(), ...jaPages().flat()]);

export interface PageEntry {
  /** The page's routine and its argument in the program, the place's number (the same place has
   *  the same number in both languages), and what the page is. */
  routine: string;
  arg: string;
  place: number;
  kind: "language" | "title" | "chapter" | "picture" | "scroll" | "machine" | "closing" | "bars" | "marquee" | "plot";
  /** How long the page stands when no key is pressed (the disk runs by itself until a key
   *  comes), from the key that opened it, in units of 0.64 s. */
  dwell: number;
  /** A chapter page: the chapter (1 to 6; the closing page is 7) and, in Japanese, the screen (from 0). */
  chapter?: number;
  screen?: number;
}

/** Seconds a page stands by itself (see PageEntry.dwell): a text page long enough to be drawn
 *  (up to 4.8 s) and read, a demonstration long enough to show what moves. */
export const DWELL_SECONDS: Record<PageEntry["kind"], number> = { language: 20, title: 12, chapter: 25, closing: 25, picture: 13, bars: 14, scroll: 16, machine: 14, marquee: 21, plot: 21 };
const DWELL = Object.fromEntries(Object.entries(DWELL_SECONDS).map(([k, sec]) => [k, Math.round(sec / 0.64)])) as Record<PageEntry["kind"], number>;

// ---------------------------------------------------------------- the three demonstrations of 15 Nov 2026

/** One wave of a sine, 256 steps, 0 to 199: the bars' and the plotted curve's movement. */
export const SINE = Array.from({ length: 256 }, (_, i) => Math.round(99.5 + 99.5 * Math.sin((2 * Math.PI * i) / 256)));

/** The bars: scan lines of background colour from the first text row on, the rows that stay
 *  clear for them, the border lines between the vertical sync's end and the first text row
 *  (HD46505S registers 4, 5, 7 and 3 as crtc80 sets them: (32 - 28) x 8 + 6 - 3 = 35). A colour
 *  set in a line's retrace shows from the next line on: the first is set in the retrace of the
 *  first text row's first line, so the bars are that row's second line to the fourteenth row's
 *  first, and the border above stays black. */
export const BAR_LINES = 104;
export const BAR_TOP = 35;
export const BAR_HEIGHT = 12;
export const BAR_BASE = BLUE;
export const BARS: { phase: number; speed: number; colours: number[] }[] = [
  { phase: 0, speed: 2, colours: [RED, RED, YELLOW, YELLOW, WHITE, WHITE, WHITE, WHITE, YELLOW, YELLOW, RED, RED] },
  { phase: 85, speed: 3, colours: [GREEN, GREEN, CYAN, CYAN, WHITE, WHITE, WHITE, WHITE, CYAN, CYAN, GREEN, GREEN] },
  { phase: 170, speed: 1, colours: [MAGENTA, MAGENTA, MAGENTA, YELLOW, YELLOW, WHITE, WHITE, YELLOW, YELLOW, MAGENTA, MAGENTA, MAGENTA] },
];
/** The first line of a bar whose phase is p. */
export const barLine = (p: number) => (SINE[p & 255] >> 1) - (SINE[p & 255] >> 4);
export const BARS_WORD = "Z80A";
export const BARS_ROW = 3;
export const BARS_TEXT: [row: number, colour: number, text: string][] = [
  [14, YELLOW, "EIGHT COLOURS, AND A NEW ONE IN EVERY SCAN LINE"],
  [16, WHITE, "In text this machine has one background colour for the whole screen,"],
  [17, WHITE, "set by an output port. The program waits for the horizontal retrace"],
  [18, WHITE, "of every scan line and sets another one there: bars of colour that"],
  [19, WHITE, "no video memory holds. Nothing is written to the screen meanwhile."],
  [21, CYAN, "The tune keeps its time: its interrupt waits 9 ms of each frame."],
];

/** The marquee: large letters (a dot is two cells) that pass through rows 8 to 14. */
export const MARQUEE_TEXT = "PASOPIA  T100  PASOPIA 5  PASOPIA 7  PASOPIA 16  ";
export const MARQUEE_ROW = 14;
export const MARQUEE_COLOURS = [RED, MAGENTA, YELLOW, YELLOW, GREEN, CYAN, CYAN];
/** The message as dot columns: bit r is the dot of row r; forty empty columns first (the window). */
export function marqueeColumns(): number[] {
  const rows = bigWord(MARQUEE_TEXT);
  const cols = Array.from({ length: rows[0].length + 1 }, (_, x) => rows.reduce((v, row, r) => v | ((row[x] === "#" ? 1 : 0) << r), 0));
  return [...Array(40).fill(0), ...cols];
}
export const MARQUEE_LINES: [row: number, colour: number, text: string][] = [
  [3, YELLOW, "LARGE LETTERS, MOVED BY WRITING ONLY THEIR EDGES"],
  [6, WHITE, "The screen takes one byte in a scan line: 15,000 a second. To redraw"],
  [7, WHITE, "these seven rows for every step would take 36 ms. When letters move"],
  [8, WHITE, "by one cell, only the cells at their edges change: about ninety. They"],
  [9, WHITE, "are written while the beam is below the letters, 30 steps a second."],
];

/** The plotted curve: dots a tick, ticks a colour, the figures (what is added to the two phases
 *  for every dot, in 1/65536 of a wave), and the note for the pen's height (16 rasters a note). */
export const PLOT_DOTS = 16;
export const PLOT_TICKS = 128;
export const PLOT_FIGURES: [dx: number, dy: number][] = [[98, 66], [130, 98], [66, 130], [83, 66]];
export const PLOT_NOTES = ["C7", "A6", "G6", "E6", "D6", "C6", "A5", "G5", "E5", "D5", "C5", "B4", "B4"];
/** The dot column (0 to 159) for a sine value. */
export const plotX = (s: number) => s - (s >> 2) + 5;

/** The pages of a language in their order: chapters with the demonstrations between them. */
export function pageList(lang: "en" | "ja"): PageEntry[] {
  const out: PageEntry[] = [];
  let place = 0;
  const one = (routine: string, kind: PageEntry["kind"]) => out.push({ routine, arg: "0", place: place++, kind, dwell: DWELL[kind] });
  const chapter = (n: number) => {
    const kind = n <= CHAPTERS.length ? "chapter" : "closing";
    if (lang === "en") out.push({ routine: "page_chapter_en", arg: `chapter_en_${n}`, place, kind, chapter: n, dwell: DWELL.chapter });
    else jaPages()[n - 1].forEach((_, screen) => out.push({ routine: "page_chapter_ja", arg: `ja_c${n}_${screen}`, place, kind, chapter: n, screen, dwell: DWELL.chapter }));
    place++;
  };
  one("page_language", "language");
  one("page_title", "title");
  chapter(1);
  one("page_picture", "picture");
  chapter(2);
  one("page_bars", "bars");
  chapter(3);
  one("page_scroll", "scroll");
  chapter(4);
  one("page_machine", "machine");
  chapter(5);
  one("page_marquee", "marquee");
  chapter(6);
  one("page_plot", "plot");
  chapter(7);
  return out;
}

// ---------------------------------------------------------------- the generated source

const db = (bytes: readonly number[], per = 16): string => {
  const rows: string[] = [];
  for (let i = 0; i < bytes.length; i += per) rows.push(`        db ${bytes.slice(i, i + per).join(",")}`);
  return rows.join("\n") + "\n";
};
const dw = (words: readonly number[], per = 8): string => {
  const rows: string[] = [];
  for (let i = 0; i < words.length; i += per) rows.push(`        dw ${words.slice(i, i + per).join(",")}`);
  return rows.join("\n") + "\n";
};
const ascii = (s: string) => [...s].map((c) => {
  const code = c.charCodeAt(0);
  if (code < 0x20 || code > 0x7d || code === 0x5c) throw new Error(`not a character of both machines: ${JSON.stringify(c)}`);
  return code;
});
/** Large letters: a byte per dot (1 or 0), FFh ends a row, FEh the word. */
const bigData = (word: string) => db([...bigWord(word).flatMap((row) => [...[...row].map((d) => (d === "#" ? 1 : 0)), 0xff]), 0xfe], 24);

export function demoInclude(): string {
  const boat = boatSprites();
  const g = glints();
  let s = "; generated by src/demo-data.ts\n";
  s += `BIGT_AT EQU ${3 * ROWLEN + bigColumn("T100")}\nBIGP_AT EQU ${3 * ROWLEN + bigColumn("PASOPIA")}\n`;
  s += `BOATY   EQU ${BOAT_Y}\nBOATH   EQU ${boat.height}\nSEABYTE EQU ${(SEA << 4) | SEA}\nGLINT   EQU ${(YELLOW << 4) | YELLOW}\nGCOUNT  EQU ${g.length}\nGSTEP   EQU 37\n`;
  s += "big_t100:\n" + bigData("T100") + "big_pasopia:\n" + bigData("PASOPIA") + CHAPTERS.map((_, n) => `big_${n + 1}:\n` + bigData(String(n + 1))).join("") + `big_${CHAPTERS.length + 1}:\n        db 0FEh\n`;
  s += "rastab:\n" + dw(Array.from({ length: PIC_H }, (_, y) => rasterAddress(y)));
  s += "picrle:\n" + db(rle(pictureBytes()));
  s += "boat_a:\n" + db(boat.a, 4) + "boat_b:\n" + db(boat.b, 4) + "boat_none:\n" + db(boat.none, 4);
  s += "glit:\n" + dw(g);
  // the second picture and its movement
  s += "pic2rle:\n" + db(rle(machineBytes()));
  s += "animops:\n" + machineOps().map((o) => {
    const at = rasterAddress(o.y) + o.col;
    if (o.wait > 254 || o.count < 1 || o.count > 255 || o.rows < 1 || o.rows > 255) throw new Error("a write of the machine picture does not fit its bytes");
    return `        db ${o.wait},${at & 0xff},${at >> 8},${o.count},${o.value},${o.rows}\n`;
  }).join("") + "        db 0FFh\n";
  // the scroll page's rows: colour byte, blanks, length, text, blanks
  if (SCROLL_ROWS.length !== 25) throw new Error("the scroll page has 25 rows");
  const scrollRow = ([colour, col, text]: [number, number, string]) => {
    if (col - 1 + text.length > 80) throw new Error(`a scroll row too long: ${text}`);
    return db([0xf8 + colour, col - 1, text.length, ...ascii(text), 80 - (col - 1) - text.length], 40);
  };
  s += SCROLL_ROWS.map((r, n) => `scrollrow_${n}:\n` + scrollRow(r)).join("") + "scrollrow_fixed:\n" + scrollRow(SCROLL_FIXED);
  s += "scrollrows:\n" + SCROLL_ROWS.map((_, n) => `        dw scrollrow_${n}\n`).join("") + "scrollfixed:\n        dw scrollrow_fixed\n";
  // a line is: the address of its first cell, then its bytes, ended by 0; a colour byte goes in
  // the cell before the text (the row's own colour byte when the text starts in column 1)
  const codes = (row: number, col: number, colour: number, bytes: number[]) => dw([row * ROWLEN + col - 1]) + db([0xf8 + colour, ...bytes, 0], 24);
  const line = (row: number, col: number, colour: number, text: string) => codes(row, col, colour, ascii(text));
  const centre = (n: number) => 1 + Math.floor((80 - n) / 2);
  s += "title_text:\n" + TITLE_LINES.map(([row, text]) => line(row, 1 + Math.floor((80 - text.length) / 2), row === 14 ? CYAN : row === 22 ? GREEN : WHITE, text)).join("") + dw([0]);
  s += TEXT_PAGES.map((_, n) => `chapter_en_${n + 1}:\n        dw big_${n + 1}\n` + chapterLines(n + 1).map((l) => line(l.row, l.col, l.colour, l.text)).join("") + dw([0])).join("");
  // the Pasopia's own katakana for the title when Japanese is chosen
  s += "title_text_kana:\n" + [...KANA_TITLE, [22, KANA_TITLE_FOOT] as [number, string]].map(([row, text]) => codes(row, centre(text.length), row === 14 ? CYAN : row === 22 ? GREEN : WHITE, kana(text))).join("") + dw([0]);
  // the Japanese pages: the glyphs they use (36 bytes each), and each page as glyph numbers
  const ja = jaPages();
  const set = jaGlyphs();
  s += `FOOT_AT EQU ${24 * ROWLEN + 1 + Math.floor((80 - ASCII_FOOT.length) / 2)}\n`;
  // the font's dots, 12 bytes a glyph; the program widens a row to its 3 screen bytes by widetab
  s += "glyphs:\n" + db(set.fontData, 12) + "widetab:\n" + db(widenTable(), 24);
  s += "ja_language:\n" + db(glyphStream(languagePage(), set));
  s += ja.map((screens, c) => screens.map((p, n) => `ja_c${c + 1}_${n}:\n` + db(glyphStream(p, set))).join("")).join("");
  // the three demonstrations of 15 Nov 2026
  s += `BARLINES EQU ${BAR_LINES}\nBARTOP  EQU ${BAR_TOP}\nBARH    EQU ${BAR_HEIGHT}\nBARBASE EQU ${0x20 + BAR_BASE}\nBARS_AT EQU ${BARS_ROW * ROWLEN + bigColumn(BARS_WORD)}\n`;
  s += "sintab:\n" + db(SINE);
  s += "big_bars:\n" + bigData(BARS_WORD);
  s += BARS.map((b, n) => `barcol_${n}:\n` + db(b.colours.map((c) => 0x20 + c))).join("");
  s += "barinit:\n" + BARS.map((b, n) => `        db ${b.phase},${b.speed}\n        dw barcol_${n}\n`).join("");
  const page = (name: string, lines: [number, number, string][], foot = true) => `${name}:\n` + lines.map(([row, colour, text]) => line(row, 1 + Math.floor((80 - text.length) / 2), colour, text)).join("") + (foot ? line(24, centre(CHAPTER_FOOT.length), GREEN, CHAPTER_FOOT) : "") + dw([0]);
  s += page("bars_text", BARS_TEXT) + page("marquee_text", MARQUEE_LINES);
  s += `CLOSING_PLACE EQU ${pageList("en").find((p) => p.kind === "closing")!.place}\n`;
  s += "closing_auto:\n" + line(23, centre(CLOSING_AUTO.length), YELLOW, CLOSING_AUTO) + dw([0]);
  s += "bars_colours:\n" + Array.from({ length: 13 }, (_, r) => `        dw ${r * ROWLEN}\n        db ${BLACK}\n`).join("") + "        dw 0FFFFh\n";
  s += "marquee_colours:\n" + MARQUEE_COLOURS.map((c, r) => `        dw ${(MARQUEE_ROW + r) * ROWLEN}\n        db ${c}\n`).join("") + "        dw 0FFFFh\n";
  const mq = marqueeColumns();
  s += `MARQ_AT EQU ${MARQUEE_ROW * ROWLEN + 1}\nMARQLEN EQU ${mq.length}\n`;
  if (mq[0] !== 0 || mq[mq.length - 1] !== 0) throw new Error("the marquee's message begins and ends with an empty column");
  s += "        db 0\nmarquee:\n" + db([...mq, ...mq.slice(0, 41)]);
  s += `TICKDOTS EQU ${PLOT_DOTS}\nCOLTICKS EQU ${PLOT_TICKS}\nNFIGS EQU ${PLOT_FIGURES.length}\n`;
  s += "plotfigs:\n" + dw(PLOT_FIGURES.flat());
  s += "plotnotes:\n" + db(PLOT_NOTES.map((n) => {
    const v = voice(n);
    if (v.control !== 0x07) throw new Error(`the plotted curve's note ${n} needs the other prescaler`);
    return v.constant & 0xff;
  }));
  // the pages of each language: routine, its argument, the place's number (the same place in
  // the other language has the same number); a routine of 0 ends the list
  const entry = (p: PageEntry) => `        dw ${p.routine},${p.arg}\n        db ${p.place},${p.dwell}\n`;
  s += "pagetab_en:\n" + pageList("en").map(entry).join("") + "        dw 0\n";
  s += "pagetab_ja:\n" + pageList("ja").map(entry).join("") + "        dw 0\n";
  s += "foot_kana:\n" + db([...kana(KANA_FOOT.padEnd(ASCII_FOOT.length)), 0]) + "foot_ascii:\n" + db([...ascii(ASCII_FOOT), 0]);
  return s;
}
