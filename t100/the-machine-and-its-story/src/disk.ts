// The disk image of an opening disk: a standard T100 5.25-inch disk as a raw "2D" image, the
// form of the archived T100 disks: 35 formatted cylinders (the T100's format; the image file has
// room for the drive's 40, the last five unformatted and zero), 2 sides, 16 records of 256 bytes
// a track in double density, side 0 then side 1 of each cylinder; cylinder 0 side 0 is the
// single-density track every T100 disk has and holds 16 records of 128 bytes in the first 2048
// bytes of its slot. No protection, no odd sectors.
//
// What goes where (asm/boot.z80): the boot sector is cylinder 1, side 0, record 1; the program
// follows from "track 1" = cylinder 1 side 1, in whole tracks of 4096 bytes. A disk with a first
// stage (asm/loader.z80: the loading screen) has the stage on track 1, loaded by the boot sector,
// and the program from track 2 on, loaded by the stage.

export const TRACK_BYTES = 4096;
export const RAW_SIZE = 40 * 2 * TRACK_BYTES;
/** Byte offset of loader track t (0 = cylinder 1 side 0) in the raw image. */
export const trackOffset = (t: number) => (2 + t) * TRACK_BYTES;
/** Formatted cylinders, as T100 disks have them. */
export const CYLINDERS = 35;
/** The loader's tracks: cylinders 1 to 34, both sides. */
export const MAX_TRACKS = (CYLINDERS - 1) * 2;
/** Where the IPL puts the boot sector, and the highest address a program may be loaded to (the
 *  boot sector keeps its stack right under itself). */
export const BOOT_ADDR = 0xd000;
export const LOAD_LIMIT = BOOT_ADDR - 0x40;

export interface DiskParts {
  /** The assembled boot sector (256 bytes, asm/boot.z80) and the addresses of the three values
   *  the builder writes into it: its labels `load`, `count` and `entry`. */
  boot: Uint8Array;
  fields: { load: number; count: number; entry: number };
  /** The program and where it is loaded and entered. */
  program: Uint8Array;
  load: number;
  entry: number;
  /** A first stage that the boot sector loads and enters in the program's place; it loads the
   *  program itself. `bytes` is called with where the program lies on the disk and gives the
   *  stage with those values written into it. */
  stage?: { load: number; entry: number; bytes(program: { track: number; tracks: number }): Uint8Array };
  /** Text for the fifteen free records beside the boot sector (a label a person finds with a disk editor). */
  label?: string;
  /** More tracks after the program (data the program loads itself), each starting on a track. */
  extra?: Uint8Array[];
}

export interface DiskLayout {
  image: Uint8Array;
  /** Tracks of the first stage (0 without one); it starts on track 1. */
  stageTracks: number;
  /** The program's first track and its tracks. The boot sector loads them, or the first stage. */
  programTrack: number;
  programTracks: number;
  /** First track of each `extra` part. */
  extraTracks: number[];
}

export function makeDisk(p: DiskParts): DiskLayout {
  if (p.boot.length !== 256) throw new Error(`the boot sector is ${p.boot.length} bytes, not 256`);
  const programTracks = Math.ceil(p.program.length / TRACK_BYTES);
  if (programTracks < 1 || programTracks > 255) throw new Error(`a program of ${p.program.length} bytes`);
  if (p.load + programTracks * TRACK_BYTES > LOAD_LIMIT) {
    throw new Error(`the program (${programTracks} tracks at ${p.load.toString(16)}h) would reach the boot sector's stack at ${LOAD_LIMIT.toString(16)}h`);
  }
  // a formatted disk: E5h in every data field
  const image = new Uint8Array(RAW_SIZE);
  image.fill(0xe5, 0, CYLINDERS * 2 * TRACK_BYTES);
  // cylinder 0 side 0: 16 x 128 bytes of E5h; the rest of its slot is not on the disk
  image.fill(0, 2048, TRACK_BYTES);
  const boot = p.boot.slice();
  // the IPL enters the sector only if it begins with F3h (DI); observed, tools/observe-ipl.ts
  if (boot[0] !== 0xf3) throw new Error("the boot sector must begin with F3h (DI)");
  const at = (addr: number) => {
    if (addr < BOOT_ADDR || addr > BOOT_ADDR + 254) throw new Error("a boot sector field lies outside the sector");
    return addr - BOOT_ADDR;
  };
  // what the boot sector loads and enters: the first stage if there is one, else the program
  let stage: Uint8Array = new Uint8Array(0);
  let stageTracks = 0;
  if (p.stage) {
    stage = p.stage.bytes({ track: 1, tracks: programTracks });
    stageTracks = Math.ceil(stage.length / TRACK_BYTES);
    if (stageTracks < 1) throw new Error("the first stage is empty");
    // (to the next whole page: the stage's variables may follow its bytes)
    const top = p.stage.load + stageTracks * TRACK_BYTES;
    if (top > LOAD_LIMIT) throw new Error(`the first stage would reach the boot sector's stack at ${LOAD_LIMIT.toString(16)}h`);
    if (p.stage.load < p.load + programTracks * TRACK_BYTES && p.load < top) throw new Error("the program would be loaded over the first stage that loads it");
    stage = p.stage.bytes({ track: 1 + stageTracks, tracks: programTracks });
  }
  const first = p.stage ?? p;
  boot[at(p.fields.load)] = first.load & 0xff;
  boot[at(p.fields.load) + 1] = first.load >> 8;
  boot[at(p.fields.entry)] = first.entry & 0xff;
  boot[at(p.fields.entry) + 1] = first.entry >> 8;
  boot[at(p.fields.count)] = p.stage ? stageTracks : programTracks;
  image.set(boot, trackOffset(0));
  if (p.label) {
    const text = new TextEncoder().encode(p.label);
    if (text.length > 15 * 256) throw new Error("the label does not fit the fifteen free records");
    image.fill(0x20, trackOffset(0) + 256, trackOffset(1));
    image.set(text, trackOffset(0) + 256);
  }
  let t = 1;
  const put = (data: Uint8Array) => {
    const n = Math.ceil(data.length / TRACK_BYTES);
    if (t + n > MAX_TRACKS) throw new Error("the disk is full");
    image.fill(0, trackOffset(t), trackOffset(t + n));
    image.set(data, trackOffset(t));
    const first = t;
    t += n;
    return first;
  };
  if (p.stage) put(stage);
  const programTrack = put(p.program);
  const extraTracks = (p.extra ?? []).map(put);
  return { image, stageTracks, programTrack, programTracks, extraTracks };
}

/** The same disk as an ImageDisk file (.imd): a self-describing sector image that names each
 *  track's recording mode, so it carries the single-density cylinder 0 side 0 beside the
 *  double-density rest. Greaseweazle's documentation lists IMD among the types it writes to disk
 *  with verification and without a format option ("Supported Image Types"). The layout is
 *  ImageDisk's (Dave Dunfield's IMD 1.18 documentation): a text header ended by 1Ah, then for
 *  each track: mode (2 = FM at 250 kbit/s, 5 = MFM at 250 kbit/s), cylinder, head, number of
 *  sectors, size code, the sector numbers, and each sector as 01h and its data, or 02h and one
 *  byte when all its bytes are the same. The date in the header is fixed: the same image always
 *  gives the same file. */
export function toImd(raw: Uint8Array, comment: string): Uint8Array {
  if (raw.length !== RAW_SIZE) throw new Error("a raw image of 327,680 bytes is expected");
  const out: number[] = [...new TextEncoder().encode(`IMD 1.18: 14/11/2026 00:00:00\r\n${comment}\r\n`), 0x1a];
  for (let c = 0; c < CYLINDERS; c++) {
    for (let h = 0; h < 2; h++) {
      const fm = c === 0 && h === 0;
      const size = fm ? 128 : 256;
      out.push(fm ? 2 : 5, c, h, 16, fm ? 0 : 1);
      for (let r = 1; r <= 16; r++) out.push(r);
      const base = (c * 2 + h) * TRACK_BYTES;
      for (let r = 0; r < 16; r++) {
        const data = raw.subarray(base + r * size, base + (r + 1) * size);
        if (data.every((b) => b === data[0])) out.push(2, data[0]);
        else out.push(1, ...data);
      }
    }
  }
  return Uint8Array.from(out);
}

/** The same disk as a D88 image, the form the project's emulator loads from a pack (stored there
 *  as .d88.bin). The layout is the published D88 description (see t100/src/fdc/image/d88.ts): a
 *  header of 2B0h bytes (name, write protect 00h, media 00h = 2D, the file's size, 164 track
 *  offsets by cylinder x 2 + side), then per track its sectors, each with 16 bytes (C, H, R, N,
 *  sectors in the track, density 40h for FM and 00h for MFM, deleted 00h, status 00h, five
 *  reserved, the data's size) and its data. The 35 formatted cylinders are written; cylinder 0
 *  side 0 has its 16 records of 128 bytes in single density. */
export function toD88(raw: Uint8Array, name: string): Uint8Array {
  if (raw.length !== RAW_SIZE) throw new Error("a raw image of 327,680 bytes is expected");
  if (name.length > 16 || /[^\x20-\x7e]/.test(name)) throw new Error("the D88 name is at most 16 ASCII characters");
  const HEADER = 0x2b0;
  const size = HEADER + 16 * (16 + 128) + (CYLINDERS * 2 - 1) * 16 * (16 + 256);
  const out = new Uint8Array(size);
  const dv = new DataView(out.buffer);
  [...name].forEach((ch, i) => (out[i] = ch.charCodeAt(0)));
  dv.setUint32(0x1c, size, true);
  let at = HEADER;
  for (let c = 0; c < CYLINDERS; c++) {
    for (let h = 0; h < 2; h++) {
      const fm = c === 0 && h === 0;
      const len = fm ? 128 : 256;
      dv.setUint32(0x20 + 4 * (c * 2 + h), at, true);
      const base = (c * 2 + h) * TRACK_BYTES;
      for (let r = 0; r < 16; r++) {
        out.set([c, h, r + 1, fm ? 0 : 1], at);
        dv.setUint16(at + 4, 16, true);
        out[at + 6] = fm ? 0x40 : 0x00;
        dv.setUint16(at + 14, len, true);
        out.set(raw.subarray(base + r * len, base + (r + 1) * len), at + 16);
        at += 16 + len;
      }
    }
  }
  return out;
}
