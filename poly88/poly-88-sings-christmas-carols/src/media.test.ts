// The tape and the disk the build writes, read back by independent rules: the tape's records and sums,
// the disk by the directory reader. (The read-back of the tape's audio through a tape decoder is tested
// in the museum's own repository, where the decoder lives.)
import { describe, expect, it } from "vitest";
import { poly88Synth } from "../../../shared/poly88-tape/src/index.ts";
import { build, DISK_FILE, DISK_NAME, TAPE_NAME } from "./build.ts";
import { execDisk, execFileBytes, readExecDirectory, SBUFL, SECTOR } from "./execdisk.ts";
import { dataChecksum, SYNC, tapeRecords } from "./tape.ts";

describe("the Exec disk", () => {
  it("holds the program as Christmas.GO from sector 4, runnable at 3200H, with a holding directory", () => {
    const b = build("disk");
    const d = readExecDirectory(b.media);
    expect(b.media.length).toBe(350 * SECTOR);
    expect(d).toMatchObject({ checksumOk: true, name: DISK_NAME, nf: 1 });
    expect(d.files).toEqual([{ flag: DISK_FILE.length, name: DISK_FILE, ext: "GO", fda: 4, dns: Math.ceil(b.program.bytes.length / SECTOR), la: 0x3200, sa: b.start }]);
    expect(d.nda).toBe(4 + d.files[0].dns);
    expect(d.nfa).toBe(SBUFL + 0x0f + 1 + DISK_FILE.length + 10);
    expect(execFileBytes(b.media, d.files[0]).subarray(0, b.program.bytes.length)).toEqual(b.program.bytes);
    // the rest of the disk is zero
    expect(b.media.subarray((4 + d.files[0].dns) * SECTOR).every((x) => x === 0)).toBe(true);
  });
  it("refuses what Exec would refuse", () => {
    expect(() => execDisk("TOO LONG!", [])).toThrow();
    expect(() => execDisk("X", [{ name: "A", ext: "GO", data: new Uint8Array(1), la: 0, sa: 0 }])).toThrow(/load address/);
    expect(() => execDisk("X", [{ name: "A", ext: "G", data: new Uint8Array(1), la: 1, sa: 1 }])).toThrow(/two characters/);
  });
});

describe("the Poly-88 tape", () => {
  it("is a comment, the program in 256-byte records and an auto-execute record, all named XMAS", () => {
    const b = build("tape");
    const recs = tapeRecords({ name: TAPE_NAME, comment: "THE CHRISTMAS PLAYER (2026)", origin: b.program.origin, bytes: b.program.bytes, start: b.start });
    expect(recs[0].type).toBe(1);
    expect(recs.at(-1)).toMatchObject({ type: 3, addr: b.start });
    expect(recs.every((r) => r.name === TAPE_NAME)).toBe(true);
    // the CAS is every record's bytes with its sync characters
    let p = 0;
    for (const r of recs) {
      for (let k = 0; k < SYNC; k++) expect(b.media[p++]).toBe(0xe6);
      expect(b.media[p]).toBe(0x01);
      p += 1 + 15 + (r.data.length ? r.data.length + 1 : 0);
    }
    expect(p).toBe(b.media.length);
  });
  it("never writes a record whose data checksum is E6h, the sync byte (#1822), and still holds the program", () => {
    // 600 bytes whose first 256 sum to 26: the checksum of a full first record would be E6h
    const bytes = new Uint8Array(600).map((_, i) => (i * 7 + 3) & 255);
    let sum = 0;
    for (let i = 0; i < 255; i++) sum += bytes[i];
    bytes[255] = (26 - sum) & 255;
    expect(dataChecksum(bytes.subarray(0, 256))).toBe(0xe6);
    const recs = tapeRecords({ name: "T", comment: "T", origin: 0x2000, bytes, start: 0x2000 }).filter((r) => r.type === 0);
    for (const r of recs) expect(dataChecksum(r.data)).not.toBe(0xe6);
    expect(recs[0].data.length).toBe(255);
    expect(Uint8Array.from(recs.flatMap((r) => r.data))).toEqual(bytes);
    let at = 0x2000;
    for (const r of recs) {
      expect(r.addr).toBe(at);
      at += r.data.length;
    }
  });
});
