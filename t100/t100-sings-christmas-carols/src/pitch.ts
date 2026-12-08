// The T100's one voice and how the player tunes it.
//
// The speaker (Tech Ref pp.16, 25; t100/src/machine/speaker.ts): CTC channel 1's zero-count output
// through a divide-by-two flip-flop, gated by PIO port A bit 7. A timer with prescaler p (16 or
// 256) and time constant n (1 to 256) sounds at 3 993 600 / p / n / 2 Hz.
//
// T-BASIC's own table of speaker settings is printed in the Technical Reference, p.26 ("T-BASIC
// Speaker Frequency Table"): 83 entries, the "contents of byte to CTC channel 1 (decimal)" and the
// frequency. Entry n is the semitone n above C1 (entry 0 is 33 Hz, entry 48 is 523 Hz); entries 0
// to 46 are the low range (the prescaler bit 1: 1/256), 47 to 82 the high range (1/16): 46 is
// 17 -> "460Hz", 47 is 253 -> "494Hz". The prescaler is the CTC control word's bit 5: 27h for the
// low range, 07h for the high one, written to channel 1 (port 29h) before the constant. (The Tech
// Ref's p.25 names "CTC channel 3, bit 5"; the ROM's own SOUND writes 27h or 07h to channel 1,
// observed by tools/rom-sound-table.ts.)
//
// Entry n is the step n of PAiA's 8780 (n = 0 at C1), so the Poly-88 player's note events play
// unchanged: a note's byte is the card's step, and the step is the table's entry.

export const CLOCK_HZ = 3_993_600;
/** CTC control words: timer, time constant follows, software reset; prescaler 16 or 256. */
export const CTC_HIGH = 0x07;
export const CTC_LOW = 0x27;

/** The printed table (Tech Ref p.26): the time constant of entry n and its printed frequency. */
const PRINTED: readonly [constant: number, hz: number][] = [
  [239, 33], [225, 35], [213, 37], [201, 39], [190, 41], [179, 44], [169, 46], [159, 49], [150, 52], [142, 55], [134, 58], [127, 62],
  [119, 66], [113, 69], [106, 74], [100, 78], [95, 82], [89, 88], [84, 93], [80, 98], [75, 104], [71, 110], [67, 117], [63, 124],
  [60, 130], [56, 140], [53, 147], [50, 156], [47, 166], [45, 174], [42, 186], [40, 195], [38, 206], [36, 217], [34, 230], [32, 244],
  [30, 260], [28, 279], [27, 289], [25, 313], [24, 326], [22, 355], [21, 372], [20, 391], [19, 411], [18, 434], [17, 460], [253, 494],
  [239, 523], [225, 556], [213, 587], [201, 622], [190, 658], [179, 698], [169, 740], [159, 786], [150, 833], [142, 880], [134, 933], [127, 984],
  [119, 1050], [113, 1106], [106, 1179], [100, 1250], [95, 1316], [89, 1404], [84, 1488], [80, 1563], [75, 1667], [71, 1761], [67, 1866], [63, 1984],
  [60, 2083], [56, 2232], [53, 2358], [50, 2500], [47, 2660], [45, 2778], [42, 2976], [40, 3125], [38, 3289], [36, 3472], [34, 3676],
];

export interface Setting {
  entry: number;
  /** The CTC control word (27h low range, 07h high range) and the time constant (1 to 256). */
  control: number;
  constant: number;
  /** What the speaker sounds, and the frequency the Tech Ref prints. */
  hz: number;
  printedHz: number;
  /** Equal temperament (A4 = 440 Hz) and how far the setting is from it, in cents. */
  ideal: number;
  cents: number;
}

/** Equal-tempered frequency of the semitone n above C1 (A4 = 440 Hz). */
export const idealHz = (n: number): number => 440 * 2 ** ((n + 24 - 69) / 12);

export const TBASIC_TABLE: readonly Setting[] = PRINTED.map(([constant, printedHz], entry) => {
  const control = entry <= 46 ? CTC_LOW : CTC_HIGH;
  const hz = CLOCK_HZ / (control === CTC_LOW ? 256 : 16) / constant / 2;
  const ideal = idealHz(entry);
  return { entry, control, constant, hz, printedHz, ideal, cents: 1200 * Math.log2(hz / ideal) };
});

/** The setting nearest equal temperament for semitone n in the range T-BASIC uses for it (the
 *  prescaler of the printed table), over every time constant, at the machine's real clock. */
export function nearest(n: number): { control: number; constant: number; hz: number } {
  const want = idealHz(n);
  let best = { control: 0, constant: 0, hz: 0 };
  for (const [control, p] of [[CTC_LOW, 256], [CTC_HIGH, 16]] as const) {
    if (control !== TBASIC_TABLE[n].control) continue;
    for (let k = 1; k <= 256; k++) {
      const hz = CLOCK_HZ / p / k / 2;
      if (!best.hz || Math.abs(Math.log2(hz / want)) < Math.abs(Math.log2(best.hz / want))) best = { control, constant: k, hz };
    }
  }
  return best;
}

/** The player's table for the card's steps 0 to 63: T-BASIC's two ranges as printed, and in each
 *  the time constant nearest equal temperament at the machine's clock of 3.9936 MHz. The printed
 *  frequencies are those of a 4 MHz clock (239 at 1/16 is 523.0 Hz at 4 MHz, 522.2 Hz at
 *  3.9936 MHz), and 11 of the 83 printed constants are one off the nearest (entry 33: 36 is
 *  -26 cents, 35 is +23). */
export const PLAYER_TABLE: readonly Setting[] = TBASIC_TABLE.slice(0, 64).map((t) => {
  const { control, constant, hz } = nearest(t.entry);
  return { ...t, control, constant, hz, cents: 1200 * Math.log2(hz / t.ideal) };
});

/** The player's pitch table as the assembler source includes it: the control word and the
 *  constant byte (256 is written as 0) of every step. */
export function pitchSource(): string {
  const rows: string[] = [];
  for (const s of PLAYER_TABLE) {
    const p = TBASIC_TABLE[s.entry];
    rows.push(`        db ${s.control.toString(16).toUpperCase().padStart(2, "0")}h,${s.constant & 0xff}    ; ${s.entry}: ${s.hz.toFixed(1)} Hz, ${s.cents >= 0 ? "+" : ""}${s.cents.toFixed(1)} cents (T-BASIC's printed table: ${p.constant}, "${p.printedHz}Hz")`);
  }
  return rows.join("\n") + "\n";
}

/** The frequency the player sounds for the card's step n. */
export const stepHz = (n: number): number => PLAYER_TABLE[n].hz;
