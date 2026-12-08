// The Japanese pages. THE JAPANESE TEXT IS MACHINE-WRITTEN AND HAS NOT BEEN REVIEWED BY A
// JAPANESE READER (project decision of 14 Nov 2026); the language page of the disk says so.
//
// Layout in the 640 x 200 mode: every character is a drawn glyph in a cell of 24 x 12 dots
// (3 bytes a raster), Latin letters and digits in the font's full-width forms; 26 cells a line.
// Lines are 16 rasters apart; a screen has a top margin, the heading set apart by a rule, and up
// to ten lines; a chapter's lines are spread evenly over its screens. A line never breaks inside
// a number or a Latin word and never begins with a closing sign or a small kana.
import { JA_CHAPTERS, type JaChapter } from "./chapters.ts";
import { k8x12, widen } from "./font.ts";

/** Bytes a line may take (of the screen's 80: one is left free on each side). */
export const JA_LINE_BYTES = 78;
const TOP = 4;
const PITCH = 16;
/** A page without a heading: 12 lines. */
export const jaRaster = (line: number) => TOP + PITCH * line;
/** A page with a heading: the heading, a rule under it, then 11 lines of text. */
const HEADING_Y = TOP;
const RULE_Y = TOP + 13;
const bodyRaster = (line: number) => TOP + PITCH * (line + 1);
export const JA_BODY_LINES = 10;
/** The raster of the text row whose characters stand on the baseline of the line at raster y. */
export const latinRaster = (y: number) => y + 4;

export interface JaPage {
  lines: { y: number; text: string }[];
  /** Rasters with a rule across the page. */
  rules: number[];
  /** A line in the machine's own type (the sources) in text row JA_SOURCES_ROW. */
  foot?: string;
}
/** The sources' line of a Japanese page: text row 23, from column 2 (the keys are in row 24). */
export const JA_SOURCES_ROW = 23;
export const JA_SOURCES_COL = 2;

/** Chapter 1 in Japanese (all chapters: src/chapters.ts). */
export const JA_CHAPTER_1 = JA_CHAPTERS[0];

const isLatin = (ch: string) => ch.charCodeAt(0) >= 0x20 && ch.charCodeAt(0) <= 0x7e;

export interface Cell {
  ch: string;
  /** The line's first raster and the cell's first byte (1 to 78) on it. */
  y: number;
  col: number;
  /** A drawn glyph: 3 bytes a raster for 12 rasters from y (`bytes`; empty for the blank cell).
   *  A machine character: its code, in the byte `col` of the text row at latinRaster(y). */
  kind: "glyph" | "latin";
  bytes: number[];
  /** A drawn glyph's 12 rows of font dots (bit 7 the leftmost), as the disk holds them: the
   *  program widens each dot to three screen dots when it draws (`bytes`). */
  rows: number[];
  code: number;
}

/** A line's cells from the left margin, with the byte of space around each Latin run. */
function lineCells(text: string, y: number): { cells: Cell[]; bytes: number } {
  const font = k8x12();
  const out: Cell[] = [];
  let col = 1;
  let before: "glyph" | "latin" | null = null;
  for (const ch of text) {
    if (ch === " ") {
      col += 3; // a blank cell between Latin words
      continue;
    }
    // Latin letters, digits and signs are drawn with the font's FULL-WIDTH glyphs (project
    // decision: they read well at 7 dots, where neither the half-width glyphs nor the machine's
    // own small type did); the machine-character kind below stays for a later use
    if (isLatin(ch)) {
      const wide = String.fromCharCode(ch.charCodeAt(0) + 0xfee0);
      const g = font.glyph(wide.charCodeAt(0));
      if (!g) throw new Error(`the font has no full-width glyph for ${ch}`);
      out.push({ ch: wide, y, col, kind: "glyph", bytes: widen(g), rows: [...g], code: 0 });
      col += 3;
      before = "glyph";
      continue;
    }
    const kind: "glyph" | "latin" = "glyph";
    if (before && before !== kind && ch !== "\u3000") col += 1;
    if ((kind as string) === "latin") {
      const code = ch.charCodeAt(0);
      if (code === 0x5c || code === 0x7e) throw new Error(`${ch} is not the same character on both machines`);
      out.push({ ch, y, col, kind, bytes: [], rows: [], code });
      col += 1;
    } else {
      const blank = ch === "\u3000";
      const g = blank ? undefined : font.glyph(ch.codePointAt(0)!);
      if (!blank && !g) throw new Error(`the font has no glyph for ${ch} (U+${ch.codePointAt(0)!.toString(16)})`);
      out.push({ ch, y, col, kind, bytes: g ? widen(g) : [], rows: g ? [...g] : [], code: 0 });
      col += 3;
    }
    before = ch === "\u3000" ? null : kind;
  }
  return { cells: out, bytes: col - 1 };
}
const textBytes = (text: string) => lineCells(text, 0).bytes;

/** Characters that may not begin a line. */
const NO_LINE_START = "、。，．・：；？！）」』ーァィゥェォッャュョ,.:;)";

/** Breaks a paragraph into lines of at most JA_LINE_BYTES. The units that stay whole: a run of
 *  Latin letters, digits and ASCII signs; any other character together with the closing signs
 *  that follow it. */
export function wrapJa(text: string): string[] {
  const units: string[] = [];
  for (const ch of text) {
    const last = units[units.length - 1];
    const word = (c: string) => isLatin(c) && c !== " ";
    if (last !== undefined && ((word(ch) && word(last[last.length - 1])) || NO_LINE_START.includes(ch))) units[units.length - 1] += ch;
    else units.push(ch);
  }
  const lines: string[] = [];
  let line = "";
  for (const u of units) {
    if (textBytes(u) > JA_LINE_BYTES) throw new Error(`a word longer than a line: ${u}`);
    if (textBytes(line + u) > JA_LINE_BYTES) {
      lines.push(line.trimEnd());
      line = u === " " ? "" : u;
    } else line += u;
  }
  if (line) lines.push(line);
  return lines;
}

/** The language page: the choice, and the plain statement about the Japanese text. */
export function languagePage(): JaPage {
  const rows: [number, string][] = [
    [0, "Language / 言語"],
    [2, "　E　　English"],
    [3, "　J　　日本語"],
    [5, "The Japanese text is"],
    [6, "machine-written and has"],
    [7, "not been reviewed."],
    [8, "Demos: English.　実演は英語です。"],
    [9, "日本語の文章は機械が書いたものです。"],
    [10, "日本語を読む人の確認を受けていません。"],
    [11, "Or just wait.　待てば始まります。"],
  ];
  return { lines: rows.map(([n, text]) => ({ y: jaRaster(n), text })), rules: [jaRaster(0) + 13] };
}

/** The cells a line takes (26 at most). */
export const jaCells = (text: string) => Math.ceil(textBytes(text) / 3);

/** A paragraph's sentences (a sentence ends with the full stop and the closing signs after it). */
const sentences = (para: string) => para.match(/[^。]+。?[」』）]*/g) ?? [para];

/** A chapter's screens: on each the heading set apart by a rule (with "1/2" when there are
 *  several), then up to ten lines. A paragraph is indented by one cell; a list (an array in the
 *  chapter's body) is set line by line as written and stays whole on a screen. As few screens as
 *  hold the lines, and the lines as evenly over them as the text allows: a screen may end between
 *  two sentences of a paragraph, whose rest then opens the next screen as a paragraph of its own. */
export function chapterPages(chapter: JaChapter = JA_CHAPTER_1): JaPage[] {
  // the units a screen is made of: a sentence (with its paragraph's number) or a whole list
  const units: { para: number; text?: string; list?: string[] }[] = [];
  chapter.body.forEach((p, para) => {
    if (typeof p === "string") for (const text of sentences(p)) units.push({ para, text });
    else {
      for (const item of p) if (textBytes(item) > JA_LINE_BYTES) throw new Error(`a list line longer than a line: ${item}`);
      units.push({ para, list: p });
    }
  });
  const lay = (from: number, to: number): string[] => {
    const out: string[] = [];
    for (let i = from; i < to; ) {
      const u = units[i];
      if (u.list) {
        out.push(...u.list);
        i++;
        continue;
      }
      let text = "";
      for (; i < to && units[i].para === u.para; i++) text += units[i].text;
      out.push(...wrapJa("\u3000" + text));
    }
    return out;
  };
  const total = lay(0, units.length).length;
  let best: { screens: string[][]; score: number } | null = null;
  for (let count = Math.max(1, Math.ceil(total / JA_BODY_LINES)); !best; count++) {
    if (count > units.length) throw new Error(`the chapter does not fit its screens: ${chapter.heading}`);
    const cuts: number[] = [];
    const tryCuts = (next: number) => {
      if (cuts.length === count - 1) {
        const edges = [0, ...cuts, units.length];
        const screens = edges.slice(1).map((to, n) => lay(edges[n], to));
        const sizes = screens.map((x) => x.length);
        if (Math.max(...sizes) > JA_BODY_LINES) return;
        // the evenness first, then as few screens ending inside a paragraph as can be
        const inside = cuts.filter((c) => units[c].para === units[c - 1].para).length;
        const score = (Math.max(...sizes) - Math.min(...sizes)) * 10 + inside;
        if (!best || score < best.score) best = { screens, score };
        return;
      }
      for (let c = next; c < units.length; c++) {
        cuts.push(c);
        tryCuts(c + 1);
        cuts.pop();
      }
    };
    tryCuts(1);
  }
  const screens = (best as { screens: string[][] } | null)!.screens;
  return screens.map((body, n) => ({
    lines: [{ y: HEADING_Y, text: chapter.heading + (screens.length > 1 ? `\u3000${n + 1}/${screens.length}` : "") }, ...body.map((text, i) => ({ y: bodyRaster(i), text }))],
    rules: [RULE_Y],
    foot: chapter.sources,
  }));
}

/** Every cell of a page with what must reach the video memory. */
export function cells(page: JaPage): Cell[] {
  return page.lines.flatMap(({ y, text }) => {
    const l = lineCells(text, y);
    if (l.bytes > JA_LINE_BYTES) throw new Error(`a line of ${l.bytes} bytes: ${text}`);
    return l.cells;
  });
}

/** The drawn glyphs of all pages, numbered; number 0 is the blank cell. `fullData`: 36 bytes
 *  each, as they reach the screen; `fontData`: 12 bytes each, the font's dots, as the disk holds
 *  them (the program widens them with `widenTable`). */
export function glyphTables(pages: JaPage[]): { full: Map<string, number>; fullData: number[]; fontData: number[] } {
  const full = new Map<string, number>([["\u3000", 0]]);
  const fullData: number[] = Array(36).fill(0);
  const fontData: number[] = Array(12).fill(0);
  for (const page of pages) {
    for (const c of cells(page)) {
      if (c.kind !== "glyph" || full.has(c.ch)) continue;
      if (full.size >= 0x800) throw new Error("more than 2047 different characters");
      full.set(c.ch, full.size);
      fullData.push(...c.bytes);
      fontData.push(...c.rows);
    }
  }
  return { full, fullData, fontData };
}

/** Every byte of font dots widened to the three screen bytes it becomes: 256 x 3 bytes. */
export const widenTable = (): number[] => Array.from({ length: 256 }, (_, b) => widen(Uint8Array.of(b))).flat();

/** A page as the program reads it: FDh and a raster start a line at the left margin; a number
 *  below F0h draws a glyph and moves on three bytes (F0h to F7h and a second byte: glyph number
 *  (first - F0h) x 256 + second); FAh and a code set a machine character and move on one byte;
 *  F9h moves on one byte; FBh and a raster draw a rule; FCh, an address and text ended by 0 write
 *  a line in the machine's own type; FEh ends. */
export function glyphStream(page: JaPage, t: ReturnType<typeof glyphTables>): number[] {
  const out: number[] = [];
  let y = -1;
  let col = 1;
  for (const r of page.rules) out.push(0xfb, r);
  for (const c of cells(page)) {
    if (c.y !== y) {
      out.push(0xfd, (y = c.y));
      col = 1;
    }
    for (; col < c.col; col++) out.push(0xf9);
    if (c.kind === "latin") {
      out.push(0xfa, c.code);
      col += 1;
    } else {
      const n = t.full.get(c.ch)!;
      if (n < 0xf0) out.push(n);
      else out.push(0xf0 + (n >> 8), n & 0xff);
      col += 3;
    }
  }
  if (page.foot !== undefined) {
    if (page.foot.length > 78) throw new Error(`a foot of ${page.foot.length} characters: ${page.foot}`);
    const at = JA_SOURCES_ROW * 81 + JA_SOURCES_COL;
    out.push(0xfc, at & 0xff, at >> 8, ...[...page.foot].map((ch) => {
      const code = ch.charCodeAt(0);
      if (code < 0x20 || code > 0x7d || code === 0x5c) throw new Error(`not a character of both machines: ${ch}`);
      return code;
    }), 0);
  }
  out.push(0xfe);
  return out;
}

/** Half-width katakana (the Pasopia's own character set, JIS X 0201: A1h to DFh) and ASCII to
 *  the machine's character codes. */
export function kana(text: string): number[] {
  return [...text].map((ch) => {
    const c = ch.codePointAt(0)!;
    if (c >= 0x20 && c <= 0x7e) return c;
    if (c >= 0xff61 && c <= 0xff9f) return c - 0xff61 + 0xa1;
    throw new Error(`not a character of the Pasopia's set: ${ch}`);
  });
}

/** The title's lines on the Pasopia when Japanese is chosen, in its own katakana:
 *  "Pasopia to sono monogatari" and "2026-nen ni kakareta Z80 kikaigo no atarashii sofutouea". */
export const KANA_TITLE: [row: number, text: string][] = [
  [12, "ﾊﾟｿﾋﾟｱ ﾄ ｿﾉ ﾓﾉｶﾞﾀﾘ"],
  [14, "2026ﾈﾝ ﾆ ｶｶﾚﾀ Z80 ｷｶｲｺﾞ ﾉ ｱﾀﾗｼｲ ｿﾌﾄｳｪｱ"],
];
/** The foot of a Japanese page on the Pasopia ("peeji", "oto": page, sound) and on the T100. */
export const KANA_FOOT = "E: English    <- -> ﾍﾟｰｼﾞ    S: ｵﾄ    ｷｶｲﾉ ﾍﾟｰｽﾃﾞ ｶｲﾃｲﾏｽ";
export const ASCII_FOOT = "E: English    <- ->: pages    S: sound    drawn at the machine's own pace";
