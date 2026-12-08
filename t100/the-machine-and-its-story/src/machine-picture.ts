// The second picture of the 160 x 200 eight-colour mode: the machine itself in flat colours (the
// monitor, the keyboard unit, the floppy unit), and what moves on it: a program is typed on its
// small screen behind a cursor, the drive's light comes on, colour bars are drawn, the screen is
// cleared, and it begins again. The project's own drawing; the proportions are free.
//
// The movement is a list of small writes (`machineOps`), each after a number of ticks: the
// program plays the list (asm/demo.z80, page_machine), the tests apply the same list to the
// picture and compare with the video memory. No write is longer than a few hundred bytes: one
// video memory byte takes a scan line.

const BLACK = 0, BLUE = 1, RED = 2, GREEN = 4, CYAN = 5, WHITE = 7;
const W = 160, H = 200;

/** The small screen's text area, in bytes (two dots each) and rasters. */
const TEXT_COL = 26;
const TEXT_COLS = 28;
const TEXT_Y = 28;
const TEXT_ROWS = 63;
const LINE_Y = 30;
const LINE_PITCH = 8;
const CHAR_ROWS = 3;
/** The drive light: one byte, two rasters. */
const LIGHT_COL = 74;
const LIGHT_Y = 88;

/** What is typed (only its shape shows: a dot for every character that is not a space). */
export const TYPED = ["10 SCREEN 1", "20 FOR C=1 TO 7", "30 COLOR C", "40 LINE(0,C*8)-(159,C*8)", "50 NEXT", "RUN"];

/** The colour (0 to 7) of each dot. */
export function paintMachine(): Uint8Array {
  const p = new Uint8Array(W * H);
  const box = (x0: number, y0: number, x1: number, y1: number, c: number) => {
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) p[y * W + x] = c;
  };
  /** A filled box with a black outline one dot wide. */
  const part = (x0: number, y0: number, x1: number, y1: number, c: number) => {
    box(x0, y0, x1, y1, BLACK);
    box(x0 + 1, y0 + 1, x1 - 1, y1 - 1, c);
  };
  // the wall and the desk: two flat bands
  box(0, 0, W - 1, 123, BLUE);
  box(0, 124, W - 1, H - 1, CYAN);
  // the monitor: its foot first, then the case and the dark screen
  part(56, 112, 103, 119, WHITE);
  part(68, 104, 91, 113, WHITE);
  box(69, 104, 90, 113, WHITE);
  part(40, 14, 119, 104, WHITE);
  box(48, 22, 111, 94, BLACK);
  box(48, 98, 63, 100, BLACK); // the name plate
  box(112, 98, 113, 99, GREEN); // the power light
  // the floppy unit beside it: two slots and a light (dark until the drive runs)
  part(124, 70, 155, 119, WHITE);
  box(128, 80, 151, 82, BLACK);
  box(128, 98, 151, 100, BLACK);
  box(2 * LIGHT_COL, LIGHT_Y, 2 * LIGHT_COL + 1, LIGHT_Y + 1, BLACK);
  // the keyboard unit in front: five rows of keys, a space bar, the pad at the right
  part(20, 130, 139, 178, WHITE);
  for (let row = 0; row < 5; row++) {
    const y = 136 + 6 * row;
    for (let x = 26 + (row & 1); x <= 132; x += 2) {
      if (x >= 108 && x <= 113) continue; // the gap before the pad
      if (row === 4 && x >= 44 && x < 108) continue; // the space bar's place
      box(x, y, x, y + 3, BLACK);
    }
  }
  box(46, 160, 103, 163, BLACK);
  return p;
}

/** The picture as video memory bytes (80 a raster: left dot in bits 6-4, right dot in bits 2-0). */
export function machineBytes(): Uint8Array {
  const p = paintMachine();
  const out = new Uint8Array((W / 2) * H);
  for (let i = 0; i < out.length; i++) out[i] = (p[2 * i] << 4) | p[2 * i + 1];
  return out;
}

export interface Op {
  /** Ticks to wait before the write (0 to 254). */
  wait: number;
  /** The byte column (0 to 79) and the first raster. */
  col: number;
  y: number;
  /** `count` bytes of `value` on each of `rows` rasters. */
  count: number;
  value: number;
  rows: number;
}

/** One pass of the movement; the last write leaves the picture as it began. */
export function machineOps(): Op[] {
  const ops: Op[] = [];
  let lightNow = 0;
  const put = (wait: number, col: number, y: number, count: number, value: number, rows: number) => {
    // (a wait is one byte: a longer one is split by writing the light once more as it is)
    for (; wait > 254; wait -= 254) ops.push({ wait: 254, col: LIGHT_COL, y: LIGHT_Y, count: 1, value: lightNow, rows: 2 });
    ops.push({ wait, col, y, count, value, rows });
  };
  const light = (wait: number, on: boolean) => put(wait, LIGHT_COL, LIGHT_Y, 1, (lightNow = on ? (RED << 4) | RED : 0), 2);
  const DOT = GREEN << 4, CURSOR = (GREEN << 4) | GREEN;
  const cell = (wait: number, line: number, at: number, value: number) => put(wait, TEXT_COL + at, LINE_Y + LINE_PITCH * line, 1, value, CHAR_ROWS);
  // the cursor waits, then the lines are typed: a character every six ticks
  cell(50, 0, 0, CURSOR);
  cell(30, 0, 0, 0);
  cell(30, 0, 0, CURSOR);
  TYPED.forEach((text, line) => {
    if (text.length >= TEXT_COLS) throw new Error(`a typed line of ${text.length} characters`);
    [...text].forEach((ch, i) => {
      cell(6, line, i, ch === " " ? 0 : DOT);
      cell(0, line, i + 1, CURSOR);
    });
    // RETURN: the cursor leaves the line's end and stands at the next line's start
    cell(18, line, text.length, 0);
    if (line + 1 < TYPED.length) cell(0, line + 1, 0, CURSOR);
  });
  // RUN: the drive's light, then seven colour bars, one to each eighth note of the tune
  light(24, true);
  for (let c = 1; c <= 7; c++) {
    put(24, TEXT_COL, TEXT_Y + 9 * (c - 1), TEXT_COLS, (c << 4) | c, 9);
    light(12, c % 2 === 0);
  }
  light(12, false);
  // the bars stand for a while, then the screen is cleared and it begins again
  put(250, TEXT_COL, TEXT_Y, TEXT_COLS, 0, TEXT_ROWS);
  return ops;
}

/** Applies the first `n` writes to the picture's bytes (80 a raster). */
export function applyOps(bytes: Uint8Array, ops: readonly Op[], n = ops.length): Uint8Array {
  const out = bytes.slice();
  for (const op of ops.slice(0, n)) for (let r = 0; r < op.rows; r++) out.fill(op.value, (op.y + r) * 80 + op.col, (op.y + r) * 80 + op.col + op.count);
  return out;
}
