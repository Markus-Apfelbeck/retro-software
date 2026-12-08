// vite-node shared/poly88-tape/cas2wav.ts IN.cas OUT.wav [NAME ...]
// A .cas tape image (POLYFORMAT records one after another, as tools/p88tape writes them) as a Polyphase
// (2400 baud) WAV for a real cassette recorder or an emulator's tape deck: the records of the files NAME
// (all files without a NAME), each with 64 sync characters, one second of silence before, between and
// after them; 44.1 kHz, 16-bit mono. The same writer and settings as the Christmas player's tape.
import { readFileSync, writeFileSync } from "node:fs";
import { poly88Synth, poly88Wav, type Poly88Record } from "./src/index";

/** The records of a .cas: sync characters (E6h), SOH, a 15-byte header with its sum, the data and its sum. */
export function parseCas(d: Uint8Array): Poly88Record[] {
  const out: Poly88Record[] = [];
  let i = 0;
  while (i < d.length) {
    while (i < d.length && d[i] === 0xe6) i++;
    if (d[i] !== 0x01) throw new Error(`no SOH at ${i}`);
    const h = d.subarray(i + 1, i + 16);
    const ln = h[10] || 256;
    const k = i + 16;
    out.push({
      name: String.fromCharCode(...h.subarray(0, 8)).replace(/ +$/, ""),
      record: h[8] | (h[9] << 8),
      addr: h[11] | (h[12] << 8),
      type: h[13],
      data: [...d.subarray(k, k + ln)],
    });
    i = k + ln + 1;
  }
  return out;
}

const [inp, outp, ...names] = process.argv.slice(2);
if (!inp || !outp) throw new Error("usage: cas2wav.ts IN.cas OUT.wav [NAME ...]");
const recs = parseCas(readFileSync(inp)).filter((r) => !names.length || names.includes(r.name));
if (!recs.length) throw new Error(`no records of ${names.join(", ")} in ${inp}`);
writeFileSync(outp, poly88Wav(poly88Synth(recs, "polyphase", { sync: 64, gap: 1 }), { sampleRate: 44_100 }));
console.log(`${outp}: ${recs.length} records`);
