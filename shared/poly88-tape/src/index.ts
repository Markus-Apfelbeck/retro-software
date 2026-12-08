// The Poly-88 tape writer the programs' builds use: POLYFORMAT records as a signal (Polyphase or
// Byte Standard, as PolyMorphic's interface manual describes them) and that signal as a WAV.
// The project's own code (MIT), taken unchanged in behaviour from the calculator and computer museum project's
// tape components: periph.tape-codec-poly88 1.2.11 (synth.ts, output.ts and the two interval
// constants of poly88.ts) and periph.tape-restore 3.7.0 (signal.ts: makeSignal and TapeSignal).
// Only the writing half is here; the reader and the restoration stay in the museum's components.

/** A tape's signal. The level at time t is (initialLevel + the number of edges at or before t) & 1. */
export interface TapeSignal {
  /** Level changes in seconds, ascending. */
  edges: Float64Array;
  initialLevel: number;
  /** The tape's length in seconds (at least the last edge). */
  length: number;
  name?: string;
}

export function makeSignal(edges: ArrayLike<number>, opts: { initialLevel?: number; length?: number; name?: string } = {}): TapeSignal {
  const e = edges instanceof Float64Array ? edges : Float64Array.from(edges);
  const last = e.length ? e[e.length - 1] : 0;
  return { edges: e, initialLevel: (opts.initialLevel ?? 0) & 1, length: Math.max(opts.length ?? 0, last), name: opts.name };
}

/** Half a cycle at 2400 Hz and at 1200 Hz, in seconds. */
export const HALF_2400 = 1 / 4800;
export const HALF_1200 = 1 / 2400;

export type Poly88Mode = "polyphase" | "byte";

export interface Poly88Record {
  name: string;
  record: number;
  addr: number;
  type: number;
  data: number[];
}

/** A record's bytes from its sync characters on: $E6 × sync, SOH, header with its checksum, then (for a
 *  record with data) the data and its checksum. */
export function poly88RecordBytes(r: Poly88Record, sync = 32): number[] {
  const head = [...r.name.padEnd(8, " ").slice(0, 8)].map((c) => c.charCodeAt(0));
  head.push(r.record & 0xff, r.record >> 8, r.data.length & 0xff, r.addr & 0xff, r.addr >> 8, r.type);
  let h = 0;
  for (const b of head) h = (h + b) & 0xff;
  head.push((256 - h) & 0xff);
  const out = [...Array(sync).fill(0xe6), 0x01, ...head];
  if (r.data.length) {
    let d = 0;
    for (const b of r.data) d = (d + b) & 0xff;
    out.push(...r.data, (256 - d) & 0xff);
  }
  return out;
}

/** A tape of records in one mode, with `gap` seconds of silence before, between and after them. */
export function poly88Synth(records: Poly88Record[], mode: Poly88Mode, opts: { sync?: number; gap?: number } = {}): TapeSignal {
  const gap = opts.gap ?? 0.5;
  const e: number[] = [];
  let t = gap;
  for (const r of records) {
    const bytes = poly88RecordBytes(r, opts.sync ?? (mode === "polyphase" ? 64 : 16));
    if (mode === "polyphase") {
      const bits = bytes.flatMap((v) => Array.from({ length: 8 }, (_, k) => (v >> k) & 1));
      const T = 2 * HALF_2400;
      for (let k = 0; k < bits.length; k++) {
        e.push(t);
        if (k + 1 < bits.length && bits[k + 1] === bits[k]) e.push(t + T / 2);
        t += T;
      }
    } else {
      const bits: number[] = Array(30).fill(1);
      for (const v of bytes) bits.push(0, ...Array.from({ length: 8 }, (_, k) => (v >> k) & 1), 1, 1);
      bits.push(...Array(10).fill(1));
      for (const b of bits) for (let q = 0; q < (b ? 16 : 8); q++) {
        e.push(t);
        t += b ? HALF_2400 : HALF_1200;
      }
    }
    t += gap;
  }
  return makeSignal(e, { initialLevel: 0, length: t });
}

/** A 16-bit mono WAV of a signal: a square wave that changes level at every edge; where no edge comes
 *  for longer than `quiet` seconds (a pause between records, silence), the output is silent. */
export function poly88Wav(s: TapeSignal, opts: { sampleRate?: number; amplitude?: number; quiet?: number } = {}): Uint8Array {
  const rate = opts.sampleRate ?? 44_100;
  const amp = Math.round((opts.amplitude ?? 0.7) * 32767);
  const quiet = opts.quiet ?? 0.002;
  const n = Math.ceil(s.length * rate);
  const out = new Uint8Array(44 + 2 * n);
  const dv = new DataView(out.buffer);
  const ascii = (o: number, t: string) => [...t].forEach((ch, i) => (out[o + i] = ch.charCodeAt(0)));
  ascii(0, "RIFF");
  dv.setUint32(4, 36 + 2 * n, true);
  ascii(8, "WAVE");
  ascii(12, "fmt ");
  dv.setUint32(16, 16, true);
  dv.setUint16(20, 1, true);
  dv.setUint16(22, 1, true);
  dv.setUint32(24, rate, true);
  dv.setUint32(28, rate * 2, true);
  dv.setUint16(32, 2, true);
  dv.setUint16(34, 16, true);
  ascii(36, "data");
  dv.setUint32(40, 2 * n, true);
  const e = s.edges;
  let k = 0;
  let level = s.initialLevel & 1;
  for (let i = 0; i < n; i++) {
    const t = i / rate;
    while (k < e.length && e[k] <= t) {
      level ^= 1;
      k++;
    }
    const last = k > 0 ? e[k - 1] : -Infinity;
    const next = k < e.length ? e[k] : Infinity;
    const silent = t - last > quiet && next - t > quiet;
    dv.setInt16(44 + 2 * i, silent ? 0 : level ? amp : -amp, true);
  }
  return out;
}
