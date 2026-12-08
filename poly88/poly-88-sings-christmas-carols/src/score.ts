// Scores for the Christmas player: a melody typed as text, compiled into the player's note events,
// and the timeline those events mean on PAiA's 8780 (the bytes on port FFH and their ticks), which
// the headless test holds the machine to.
//
// The text: tokens between spaces.
//   T120        tempo: quarter notes a minute
//   L+ / L-     legato on / off: in legato every note is slurred into the next (the gate flag D6
//               stays set, so the voice is not struck again) unless a breath (,), a rest or the end
//               follows
//   |           a bar line (counted on screen)
//   ,           a breath: the note before it is released before the next
//   C4q  F#4e.  Bb3h~  E5q'
//               a note: letter, # or b, octave (C4 = middle C), length w h q e s (whole to
//               sixteenth), . dotted, ~ tied (same pitch: one longer note) or slurred (another
//               pitch: legato) into the next, ' staccato (half its length sounding)
//   Rq  Rh.     a rest
//
// The player's events (two bytes; control bytes F0H and up):
//   pitch byte: bits 0-5 the step above the player's lowest note (0 to 36: three octaves from C3,
//   the card's step 24) or 3FH for a rest; bit 6 slurred/tied into the next; bit 7 staccato;
//   then the length in thirty-seconds (1 to 255).
//   FDH a bar line; FEH n the tempo as n = 16 x the ticks (1/60 s) of a thirty-second; FFH the end.
//   FCH n the arpeggio partner: n the card's step (1 to 63) of a second note, 0 none. While a note
//   sounds, the player sets the card on every tick: the melody two ticks, the partner one (the
//   bass a third less present than the melody; one note at a time, as the 8780 is one voice: the two lines sound as one fast arpeggio).
//
// In the text, /D2 sets the partner from here on (any pitch the card can play, C1 to D#6) and /-
// clears it. A tie (~) across a partner change stays two notes, the second slurred (not struck).
//
// The 8780 (J. S. Simonton, "Equally Tempered Digital to Analog Converter", PAiA; issue #1705):
// D0-D5 the semitone of 64 (n = 0 at C1 by the project's default tuning), D6 the gate (trigger flag
// 1), written to port FFH as Easy Music does.

export const LOWEST = 24; // the card's step for the player's step 0 (C3, 130.8 Hz)
export const RANGE = 36; // three octaves: steps 0 to 36
export const REST = 0x3f;
export const TIE = 0x40;
export const STACCATO = 0x80;
export const BAR = 0xfd;
export const TEMPO = 0xfe;
export const END = 0xff;
export const ARP = 0xfc;
export const GATE = 0x40;
export const TICK_HZ = 60;

const LENGTHS: Record<string, number> = { w: 32, h: 16, q: 8, e: 4, s: 2 };
const NOTE: Record<string, number> = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };

export interface Note {
  /** The player's step (0-36) or undefined for a rest. */
  step?: number;
  units: number;
  slur: boolean;
  staccato: boolean;
}

export type Item = { kind: "note"; note: Note } | { kind: "bar" } | { kind: "tempo"; bpm: number; tpu16: number } | { kind: "arp"; card: number };

/** The player's tempo byte for quarter notes a minute: 16 x (3600 / (bpm x 8)) ticks a thirty-second. */
export const tempoByte = (bpm: number): number => {
  const v = Math.round((16 * 3600) / (bpm * 8));
  if (v < 16 || v > 160) throw new Error(`tempo ${bpm}: out of the player's range`);
  return v;
};

/** The score's text as items, ties to the same pitch merged into one note. */
export function parse(text: string): Item[] {
  const out: Item[] = [];
  let legato = false;
  let last: Note | undefined;
  let tieOpen = false;
  const tokens = text.split(/\s+/).filter(Boolean);
  for (const t of tokens) {
    let m: RegExpExecArray | null;
    if ((m = /^T(\d+)$/.exec(t))) {
      const bpm = Number(m[1]);
      out.push({ kind: "tempo", bpm, tpu16: tempoByte(bpm) });
    } else if (t === "L+" || t === "L-") legato = t === "L+";
    else if (t === "|") out.push({ kind: "bar" });
    else if (t === "/-") {
      out.push({ kind: "arp", card: 0 });
      tieOpen = false;
    } else if ((m = /^\/([A-G])(#|b)?(\d)$/.exec(t))) {
      const card = NOTE[m[1]] + (m[2] === "#" ? 1 : m[2] === "b" ? -1 : 0) + 12 * (Number(m[3]) - 1); // C1 = step 0
      if (card < 1 || card > 63) throw new Error(`${t}: outside the card's steps (C#1 to D#6)`);
      out.push({ kind: "arp", card });
      tieOpen = false; // a tie across a partner change: two notes, the second slurred
    }
    else if (t === ",") {
      if (!last || last.step === undefined) throw new Error("a breath must follow a note");
      last.slur = false;
    } else if ((m = /^R([whqes])(\.?)$/.exec(t))) {
      if (tieOpen) throw new Error(`a tie into a rest at "${t}"`);
      if (last) last.slur = false;
      last = { units: len(m[1], m[2]), slur: false, staccato: false };
      out.push({ kind: "note", note: last });
    } else if ((m = /^([A-G])(#|b)?(\d)([whqes])(\.?)([~']?)$/.exec(t))) {
      const midiish = NOTE[m[1]] + (m[2] === "#" ? 1 : m[2] === "b" ? -1 : 0) + 12 * Number(m[3]);
      const step = midiish - 12 * 3; // C3 = step 0
      if (step < 0 || step > RANGE) throw new Error(`${t}: outside the player's three octaves (C3 to C6)`);
      const units = len(m[4], m[5]);
      const staccato = m[6] === "'";
      const tie = m[6] === "~";
      if (tieOpen && last && last.step === step) {
        // a tie: one longer note
        last.units += units;
        last.slur = tie || legato;
        last.staccato = staccato;
      } else {
        last = { step, units, slur: tie || (legato && !staccato), staccato };
        out.push({ kind: "note", note: last });
      }
      tieOpen = tie;
    } else throw new Error(`unknown token "${t}"`);
  }
  if (tieOpen) throw new Error("the score ends in a tie");
  if (last) last.slur = false;
  // a note slurred into a rest is released
  for (let i = 0; i < out.length; i++) {
    const it = out[i];
    if (it.kind !== "note" || !it.note.slur) continue;
    const next = out.slice(i + 1).find((x) => x.kind === "note");
    if (!next || (next.kind === "note" && next.note.step === undefined)) it.note.slur = false;
  }
  for (const it of out) if (it.kind === "note" && it.note.units > 255) throw new Error("a note longer than 255 thirty-seconds");
  return out;
}

function len(l: string, dot: string): number {
  const u = LENGTHS[l];
  return dot ? u + u / 2 : u;
}

/** The player's event bytes. */
export function compile(items: Item[]): number[] {
  const out: number[] = [];
  for (const it of items) {
    if (it.kind === "bar") out.push(BAR);
    else if (it.kind === "tempo") out.push(TEMPO, it.tpu16);
    else if (it.kind === "arp") out.push(ARP, it.card);
    else {
      const n = it.note;
      const b = n.step === undefined ? REST : n.step | (n.slur ? TIE : 0) | (n.staccato ? STACCATO : 0);
      out.push(b, n.units);
    }
  }
  out.push(END);
  return out;
}

export const bars = (items: Item[]): number => items.filter((i) => i.kind === "bar").length + 1;

export interface Write {
  /** The tick (1/60 s) from the first note's start. */
  tick: number;
  byte: number;
}

/** What the events mean on the card: every byte on port FFH at its tick, at the speed `scale`
 *  (8 = as written; the player's + and - keys move it from 4 to 12, larger is slower). The length of
 *  a note in ticks is (units x tempo x scale / 8 + carry) / 16, the carry kept from note to note.
 *  A note sounds its length less one tick and is released for that tick, as Easy Music's notes are;
 *  a slurred note sounds its whole length; a staccato note half of it. A rest releases the gate. */
export function timeline(items: Item[], scale = 8): Write[] {
  const out: Write[] = [];
  let tpu = 0;
  let carry = 0;
  let t = 0;
  let pitch = LOWEST;
  let partner = 0;
  for (const it of items) {
    if (it.kind === "tempo") tpu = (it.tpu16 * scale) >> 3;
    if (it.kind === "arp") partner = it.card;
    if (it.kind !== "note") continue;
    if (!tpu) throw new Error("a note before the tempo");
    const total = it.note.units * tpu + carry;
    const n = total >> 4;
    carry = total & 15;
    const s = it.note.step;
    if (s === undefined) {
      out.push({ tick: t, byte: pitch });
    } else {
      pitch = LOWEST + s;
      out.push({ tick: t, byte: pitch | GATE });
      const on = it.note.staccato ? Math.max(1, n >> 1) : it.note.slur || n < 2 ? n : n - 1;
      if (partner) for (let k = 1; k < on; k++) out.push({ tick: t + k, byte: (k % 3 === 2 ? partner : pitch) | GATE });
      if (on < n) out.push({ tick: t + on, byte: pitch });
    }
    t += n;
  }
  out.push({ tick: t, byte: 0 });
  return out;
}

/** The frequency of the card's step n by the project's tuning (n = 0 at C1, 32.703 Hz). */
export const stepHz = (n: number): number => 32.703195662574829 * 2 ** (n / 12);

const NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"];
export const stepName = (s: number): string => `${NAMES[s % 12]}${3 + Math.floor(s / 12)}`;
