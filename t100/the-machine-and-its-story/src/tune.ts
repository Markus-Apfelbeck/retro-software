// Music for the one square-wave voice: note names to the CTC channel 1 settings that play them,
// and the timeline the speaker should then show (the tests compare it with the emulator's).
//
// The speaker gets CTC channel 1's zero-count output divided by two (Tech Ref pp.16, 25), so a
// timer with prescaler p (16 or 256) and time constant n (1 to 256) sounds at
//   3 993 600 / p / n / 2 Hz
// (the Tech Ref's own example: prescaler 16, constant 239 is 522 Hz, "523 Hz", p.26).
// Prescaler 16 reaches down to 487.5 Hz; below that the steps of prescaler 256 are coarse, so a
// low note is only as good as its nearest constant: `cents` says how far off each note is.

export const CLOCK_HZ = 3_993_600;
/** The sequencer's tick: CTC channel 2 as a timer, prescaler 256, constant 156: exactly 100 Hz. */
export const TICK_CONSTANT = 156;
export const TICK_HZ = CLOCK_HZ / 256 / TICK_CONSTANT;

const SEMITONE: Record<string, number> = { C: 0, "C#": 1, D: 2, "D#": 3, E: 4, F: 5, "F#": 6, G: 7, "G#": 8, A: 9, "A#": 10, B: 11 };

/** The equal-tempered frequency of a note such as "A4" (440 Hz) or "C#5". */
export function noteHz(name: string): number {
  const m = /^([A-G]#?)(\d)$/.exec(name);
  if (!m) throw new Error(`not a note: ${name}`);
  const midi = 12 * (Number(m[2]) + 1) + SEMITONE[m[1]];
  return 440 * 2 ** ((midi - 69) / 12);
}

export interface Voice {
  /** The CTC control word (07h: prescaler 16, 27h: prescaler 256) and the time constant (256 is sent as 0). */
  control: number;
  constant: number;
  hz: number;
  /** How far the note is from equal temperament, in cents. */
  cents: number;
}

export function voice(name: string): Voice {
  const want = noteHz(name);
  let best: Voice | null = null;
  for (const [control, prescale] of [[0x07, 16], [0x27, 256]] as const) {
    const n = Math.max(1, Math.min(256, Math.round(CLOCK_HZ / prescale / 2 / want)));
    const hz = CLOCK_HZ / prescale / n / 2;
    const cents = 1200 * Math.log2(hz / want);
    if (!best || Math.abs(cents) < Math.abs(best.cents)) best = { control, constant: n, hz, cents };
  }
  return best!;
}

/** A note or a rest ("-") and its length in ticks. */
export type Step = readonly [note: string, ticks: number];

export interface Tune {
  /** The sequencer's table: control word (0 = rest), time constant, ticks; FFh ends it (it repeats). */
  table: Uint8Array;
  /** What the speaker does in one pass: frequency (0 = silent) and duration in seconds. */
  timeline: { hz: number; seconds: number }[];
  /** The note furthest from pitch. */
  worstCents: { note: string; cents: number };
}

/** Compiles a tune. Each note sounds for its length less one tick and is silent for the last
 *  tick, so that repeated notes are heard as separate (the sequencer in the program does this). */
export function compileTune(steps: readonly Step[]): Tune {
  const table: number[] = [];
  const timeline: { hz: number; seconds: number }[] = [];
  let worst = { note: "", cents: 0 };
  const quiet = (seconds: number) => {
    const last = timeline[timeline.length - 1];
    if (last && last.hz === 0) last.seconds += seconds;
    else timeline.push({ hz: 0, seconds });
  };
  for (const [note, ticks] of steps) {
    if (!Number.isInteger(ticks) || ticks < 2 || ticks > 255) throw new Error(`a step of ${ticks} ticks`);
    if (note === "-") {
      table.push(0, 0, ticks);
      quiet(ticks / TICK_HZ);
      continue;
    }
    const v = voice(note);
    if (Math.abs(v.cents) > Math.abs(worst.cents)) worst = { note, cents: v.cents };
    table.push(v.control, v.constant & 0xff, ticks);
    timeline.push({ hz: v.hz, seconds: (ticks - 1) / TICK_HZ });
    quiet(1 / TICK_HZ);
  }
  table.push(0xff);
  return { table: Uint8Array.from(table), timeline, worstCents: worst };
}

/** The tune as assembler source (DB lines). */
export function tuneSource(t: Tune): string {
  const rows: string[] = [];
  for (let i = 0; i + 2 < t.table.length; i += 3) rows.push(`        db ${t.table[i]},${t.table[i + 1]},${t.table[i + 2]}`);
  rows.push("        db 0FFh");
  return rows.join("\n") + "\n";
}
