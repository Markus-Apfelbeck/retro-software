// An Exec disk for the System 8813, written by the project's own code from PolyMorphic's System 88 System
// Programmer's Guide, Section 2 "The System 88 File System" (pp. 7-12; the RML pack
// poly88.doc.system-programmers-guide):
//   - "The system treats each disk as a sequential collection of 256 byte sectors"; "The first four
//     sectors of each disk (0, 1, 2, and 3) contain the main file directory".
//   - "A file is a group of contiguous sectors on a disk".
//   - The directory: Dck (8-bit directory checksum) at 0, Dname (8 bytes) at 1, Nf (number of files)
//     at 9, Nfa (next free directory address) at 0BH, Nda (next free disk address) at 0DH, the FDEs
//     from 0FH. "Since the directory resides in memory in the SBUFL area, the offsets given above are
//     in hexadecimal from SBUFL"; SBUFL is 2800H in the guide's symbol table.
//   - An FDE: a flag byte (80H deleted, 40H system, 20H new; the low five bits the name's length),
//     the name, the two-character extension "in the same order in which they would be typed", FDA,
//     DNS, LA and SA (16 bits each, low byte first). ".GO" is a "runnable machine code file"; "Runr
//     will not load or execute any machine code file with a load address of zero".
// Checked against PolyMorphic's own disks in the library (the test reads them with the same reader):
// Dck is the 8-bit sum of bytes 1-1023, and Nfa is 2800H plus the offset behind the last FDE.
// The image is the library's poly8813-pm form: 35 tracks of 10 sectors, 89,600 bytes, track by track.

export const SECTOR = 256;
export const SECTORS = 350;
export const DIR_SECTORS = 4;
export const SBUFL = 0x2800;

export interface ExecFile {
  name: string;
  /** Two characters, as typed (GO, TX, BS, ...). */
  ext: string;
  data: Uint8Array;
  /** Load and start address (0 for a file that is not runnable). */
  la: number;
  sa: number;
}

export interface ExecEntry {
  name: string;
  ext: string;
  fda: number;
  dns: number;
  la: number;
  sa: number;
  flag: number;
}

export interface ExecDirectory {
  checksumOk: boolean;
  name: string;
  nf: number;
  nfa: number;
  nda: number;
  files: ExecEntry[];
}

const w16 = (out: number[], v: number) => out.push(v & 0xff, (v >> 8) & 0xff);

/** A disk image holding `files` one after another from sector 4, the rest of the disk zero (as the
 *  Exec's INIT leaves it: "writes zeros on the disk ... and then writes out an empty disk directory"). */
export function execDisk(diskName: string, files: ExecFile[], sectors = SECTORS): Uint8Array {
  if (diskName.length > 8) throw new Error(`disk name "${diskName}" is longer than 8 characters`);
  const img = new Uint8Array(sectors * SECTOR);
  const dir: number[] = [0, ...[...diskName.padEnd(8, " ")].map((c) => c.charCodeAt(0))];
  w16(dir, files.length);
  w16(dir, 0); // Nfa, below
  w16(dir, 0); // Nda, below
  let next = DIR_SECTORS;
  for (const f of files) {
    if (f.name.length < 1 || f.name.length > 31) throw new Error(`file name "${f.name}": 1 to 31 characters`);
    if (f.ext.length !== 2) throw new Error(`${f.name}: the extension is two characters`);
    if ((f.ext === "GO" || f.ext === "OV") && f.la === 0) throw new Error(`${f.name}.${f.ext}: a runnable file needs a load address`);
    const dns = Math.ceil(f.data.length / SECTOR);
    if (next + dns > sectors) throw new Error(`${f.name}.${f.ext} does not fit on the disk`);
    img.set(f.data, next * SECTOR);
    dir.push(f.name.length, ...[...f.name, ...f.ext].map((c) => c.charCodeAt(0)));
    w16(dir, next);
    w16(dir, dns);
    w16(dir, f.la);
    w16(dir, f.sa);
    next += dns;
  }
  if (dir.length > DIR_SECTORS * SECTOR) throw new Error("the directory is full");
  const nfa = SBUFL + dir.length;
  dir[11] = nfa & 0xff;
  dir[12] = nfa >> 8;
  dir[13] = next & 0xff;
  dir[14] = next >> 8;
  img.set(dir, 0);
  let s = 0;
  for (let i = 1; i < DIR_SECTORS * SECTOR; i++) s = (s + img[i]) & 0xff;
  img[0] = s;
  return img;
}

/** The main directory of an image, read by the same rules. */
export function readExecDirectory(img: Uint8Array): ExecDirectory {
  const d = img.subarray(0, DIR_SECTORS * SECTOR);
  let s = 0;
  for (let i = 1; i < d.length; i++) s = (s + d[i]) & 0xff;
  const r16 = (o: number) => d[o] | (d[o + 1] << 8);
  const out: ExecDirectory = { checksumOk: s === d[0], name: String.fromCharCode(...d.subarray(1, 9)).replace(/[\0 ]+$/, ""), nf: r16(9), nfa: r16(11), nda: r16(13), files: [] };
  let p = 0x0f;
  while (out.files.length < out.nf && p < d.length) {
    const flag = d[p];
    const n = flag & 0x1f;
    if (!n) break;
    const q = p + 1 + n;
    out.files.push({ flag, name: String.fromCharCode(...d.subarray(p + 1, q)), ext: String.fromCharCode(d[q], d[q + 1]), fda: r16(q + 2), dns: r16(q + 4), la: r16(q + 6), sa: r16(q + 8) });
    p = q + 10;
  }
  return out;
}

/** A file's sectors as the directory gives them. */
export function execFileBytes(img: Uint8Array, e: ExecEntry): Uint8Array {
  return img.slice(e.fda * SECTOR, (e.fda + e.dns) * SECTOR);
}
