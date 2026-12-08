// The Japanese glyphs: read from the k8x12 font (font/k8x12, 8 x 12 dots, see its SOURCE.md for
// the licence) with a small BDF reader of the project's own. The BDF is data; nothing of it is executed.
// The build takes only the glyphs a text uses.
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";

const BDF = new URL("../font/k8x12/k8x12.bdf", import.meta.url);
/** The file is pinned: another k8x12.bdf would change the disk. */
export const BDF_SHA256 = "97361b327b410c2cd6e8fe87ed3873387229e76af13829931d6987f267585277";
export const GLYPH_W = 8;
export const GLYPH_H = 12;

export interface Font {
  /** The glyph of a code point: 12 rows, bit 7 the leftmost dot; undefined if the font lacks it. */
  glyph(codePoint: number): Uint8Array | undefined;
  count: number;
}

/** Parses a BDF font of fixed cell size: FONT_ASCENT/FONT_DESCENT give the cell, each glyph's BBX
 *  (width, height, x offset, y offset from the baseline) places its BITMAP rows in it. */
export function parseBdf(text: string): Font {
  const ascent = Number(/^FONT_ASCENT (\d+)/m.exec(text)?.[1]);
  const descent = Number(/^FONT_DESCENT (\d+)/m.exec(text)?.[1]);
  if (ascent + descent !== GLYPH_H) throw new Error(`the font's cell is ${ascent + descent} dots high, not ${GLYPH_H}`);
  const glyphs = new Map<number, Uint8Array>();
  const lines = text.split(/\r?\n/);
  for (let i = 0; i < lines.length; i++) {
    if (!lines[i].startsWith("ENCODING ")) continue;
    const code = Number(lines[i].slice(9));
    let bbx: number[] = [];
    for (i++; !lines[i].startsWith("BITMAP"); i++) if (lines[i].startsWith("BBX ")) bbx = lines[i].slice(4).split(" ").map(Number);
    const [w, h, xoff, yoff] = bbx;
    if (w === undefined || xoff < 0 || xoff + w > GLYPH_W) throw new Error(`glyph ${code}: a box of ${bbx} does not fit the 8-dot cell`);
    const rows = new Uint8Array(GLYPH_H);
    const top = ascent - (yoff + h);
    for (let r = 0; r < h; r++) {
      const row = top + r;
      const bits = parseInt(lines[++i].slice(0, 2), 16) >> xoff;
      if (row < 0 || row >= GLYPH_H) {
        if (bits) throw new Error(`glyph ${code}: a dot outside the cell`);
      } else rows[row] = bits;
    }
    glyphs.set(code, rows);
  }
  return { glyph: (cp) => glyphs.get(cp), count: glyphs.size };
}

let cached: Font | null = null;
export function k8x12(): Font {
  if (cached) return cached;
  const bytes = readFileSync(BDF);
  const sha = createHash("sha256").update(bytes).digest("hex");
  if (sha !== BDF_SHA256) throw new Error(`font/k8x12/k8x12.bdf is not the pinned file (sha256 ${sha})`);
  cached = parseBdf(bytes.toString("latin1"));
  return cached;
}

/** A glyph as the 640 x 200 screen takes it: each font dot three screen dots wide (the screen's
 *  dots are 2.4 times as tall as wide), so 3 bytes a row, 36 bytes a glyph, a cell of 24 x 12. */
export function widen(rows: Uint8Array): number[] {
  const out: number[] = [];
  for (const row of rows) {
    let bits = 0;
    for (let d = 0; d < 8; d++) if (row & (0x80 >> d)) bits |= 0b111 << (21 - 3 * d);
    out.push((bits >> 16) & 0xff, (bits >> 8) & 0xff, bits & 0xff);
  }
  return out;
}
