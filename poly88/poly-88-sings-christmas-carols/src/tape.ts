// A Poly-88 tape of a machine-code program, in POLYFORMAT (POLY-88 System Volume II, Appendix D,
// pp. 82-85): a COMMENT record that the Monitor 4.0's loader echoes to the screen, ABSOLUTE BINARY
// records of 256 bytes, and an AUTO-EXECUTE record ("the address in the ADDR field is jumped to"),
// all under one name, as the loader "accepts" only the records whose name is the one typed after P.
// The records' bytes come from the tape codec (components/tape-codec-poly88, poly88RecordBytes); the
// .CAS file is those bytes one record after another, the form of the library's other Poly-88 tapes;
// the WAV is the same records in Polyphase (2400 baud), for a real recorder.
import { poly88RecordBytes, poly88Synth, poly88Wav, type Poly88Record } from "../../../shared/poly88-tape/src/index.ts";

/** Sync characters before each record (the manual's 16 and some to spare for a real recorder). */
export const SYNC = 32;

export interface TapeProgram {
  /** The file's name on the tape (1 to 8 characters): what is typed after P at the monitor. */
  name: string;
  comment: string;
  origin: number;
  bytes: Uint8Array;
  start: number;
}

/** A record's data checksum as POLYFORMAT writes it: the byte that brings the data's sum to 0. */
export function dataChecksum(d: ArrayLike<number>): number {
  let sum = 0;
  for (let i = 0; i < d.length; i++) sum += d[i];
  return (256 - (sum & 255)) & 255;
}

export function tapeRecords(p: TapeProgram): Poly88Record[] {
  if (!/^[A-Z0-9]{1,8}$/.test(p.name)) throw new Error(`tape name "${p.name}": 1 to 8 letters or digits`);
  const out: Poly88Record[] = [];
  let n = 0;
  const comment = [...`\r${p.comment}\r`].map((c) => c.charCodeAt(0));
  if (comment.length > 256) throw new Error("the comment is longer than a record");
  out.push({ name: p.name, record: n++, addr: 0, type: 1, data: comment });
  // records of 256 bytes; one whose data checksum would be E6h (the sync byte) is made shorter, so
  // the next record starts a byte earlier: the museum's native tape reader lost such a record (#1822),
  // and a real Poly-88 loads a record by its own address and length either way
  for (let o = 0; o < p.bytes.length; ) {
    let len = Math.min(256, p.bytes.length - o);
    while (len > 1 && dataChecksum(p.bytes.subarray(o, o + len)) === 0xe6) len--;
    out.push({ name: p.name, record: n++, addr: p.origin + o, type: 0, data: [...p.bytes.subarray(o, o + len)] });
    o += len;
  }
  out.push({ name: p.name, record: n++, addr: p.start, type: 3, data: [] });
  return out;
}

export function tapeCas(p: TapeProgram): Uint8Array {
  return Uint8Array.from(tapeRecords(p).flatMap((r) => poly88RecordBytes(r, SYNC)));
}

export function tapeWav(p: TapeProgram): Uint8Array {
  return poly88Wav(poly88Synth(tapeRecords(p), "polyphase", { sync: SYNC * 2, gap: 1 }), { sampleRate: 44_100 });
}
