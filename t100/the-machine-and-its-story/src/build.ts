// The build: assembler sources and the tune to the disk image. `node build.ts` writes
// the files; the tests build the same way and compare.
import { execFileSync } from "node:child_process";
import { copyFileSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { makeDisk, type DiskLayout } from "./disk.ts";
import { compileTune, tuneSource, type Step, type Tune } from "./tune.ts";
import { demoInclude } from "./demo-data.ts";

const ASM_DIR = fileURLToPath(new URL("../asm/", import.meta.url));
/** The assembler: ASM80 by Martin Maly, MIT licence, pinned to 1.11.14 in package.json (a
 *  development dependency; see ASSEMBLER.md). It is run as a tool, as its README describes. */
const ASM80 = fileURLToPath(new URL("../../../tools/asm80/asm80.js", import.meta.url));

export interface Assembled {
  /** The bytes from the source's ORG to its `theend` label. */
  bytes: Uint8Array;
  origin: number;
  /** The labels, in lower case. */
  symbols: Map<string, number>;
  /** The assembler's listing. */
  listing: string;
}

/** Assembles asm/<name> with ASM80; `virtual` supplies generated include files by name. The
 *  sources are copied to a temporary directory, because the assembler writes beside its input. */
export function asm(name: string, virtual: Record<string, string> = {}): Assembled {
  const dir = mkdtempSync(join(process.env.RUNNER_TEMP ?? tmpdir(), "t100-demo-"));
  try {
    for (const f of readdirSync(ASM_DIR)) copyFileSync(join(ASM_DIR, f), join(dir, f));
    for (const [f, text] of Object.entries(virtual)) writeFileSync(join(dir, f), text);
    let said = "";
    try {
      said = execFileSync(process.execPath, [ASM80, "-m", "Z80", "-t", "bin", "-o", "out.bin", name], { cwd: dir, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
    } catch (e) {
      const x = e as { stdout?: string; stderr?: string };
      throw new Error(`asm80 failed on ${name}:\n${x.stdout ?? ""}${x.stderr ?? ""}`);
    }
    if (/^ERROR/m.test(said)) throw new Error(`asm80 failed on ${name}:\n${said}`);
    const image = new Uint8Array(readFileSync(join(dir, "out.bin")));
    const listing = readFileSync(join(dir, "out.lst"), "utf8");
    const symbols = new Map<string, number>();
    for (const m of listing.matchAll(/^([A-Z_][A-Z0-9_]*):\s+([0-9A-F]{4}) DEFINED AT LINE/gm)) symbols.set(m[1].toLowerCase(), parseInt(m[2], 16));
    const org = /^([0-9A-F]{4})\s+\.ORG\b/m.exec(listing);
    const end = symbols.get("theend");
    if (!org || end === undefined) throw new Error(`${name}: the listing has no ORG or no theend label`);
    const origin = parseInt(org[1], 16);
    return { bytes: image.slice(origin, end), origin, symbols, listing };
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

/** Assembles a source text (the tests of the assembler itself use this). */
export function asmText(source: string): Assembled {
  return asm("text.z80", { "text.z80": source });
}

// The hello tune: broken chords in C major, a sixteenth is 12 ticks (0.12 s), four bars.
const S = 12;
const bar = (notes: string): Step[] => notes.split(/\s+/).filter(Boolean).map((n) => [n, S] as const);
export const HELLO_TUNE: Step[] = [
  ...bar("C4 E5 G5 C6  E6 C6 G5 E5  G4 E5 G5 C6  E6 D6 C6 G5"),
  ...bar("F3 F5 A5 C6  F6 C6 A5 F5  C4 F5 A5 C6  F6 E6 D6 C6"),
  ...bar("G3 D5 G5 B5  D6 B5 G5 D5  G4 D5 G5 B5  D6 E6 F6 D6"),
  ...bar("C4 E5 G5 C6  E6 C6 G5 E5  C4 G5 C6 E6"),
  ["C7", 2 * S],
  ["-", 2 * S],
];

// The chapters' tune: sixteen bars in A minor, an eighth is 24 ticks; the low notes are those the
// CTC's coarse low steps hit well (A2, C3, D3, E3, F3, G3).
const E8 = 24;
const bar2 = (notes: string): Step[] => notes.split(/\s+/).filter(Boolean).map((n) => [n, E8] as const);
const AM = "A2 E5 A5 C6 E6 C6 A5 E5", FA = "F3 F5 A5 C6 F6 C6 A5 F5", CM = "C3 E5 G5 C6 E6 C6 G5 E5", GM = "G3 D5 G5 B5 D6 B5 G5 D5";
const DM = "D3 F5 A5 D6 F6 D6 A5 F5", EM = "E3 E5 G#5 B5 E6 B5 G#5 E5";
export const CHAPTER_TUNE: Step[] = [
  ...bar2(AM), ...bar2(FA), ...bar2(CM), ...bar2(GM),
  ...bar2("A2 E6 C6 A5 E5 A5 C6 E6"), ...bar2("F3 F6 C6 A5 F5 A5 C6 F6"), ...bar2("C3 E6 C6 G5 E5 G5 C6 E6"), ...bar2("G3 D6 B5 G5 D5 G5 B5 D6"),
  ...bar2(DM), ...bar2(GM), ...bar2(CM), ...bar2(AM),
  ...bar2(DM), ...bar2(EM), ...bar2("A2 E5 A5 C6 E6 C6 A5 E5"),
  ...bar2("A2 E5 A5 C6"), ["E6", 3 * E8], ["-", E8],
];

export interface Built {
  boot: Assembled;
  program: Assembled;
  tune: Tune;
  /** The demo's second tune (the chapters'). */
  tune2?: Tune;
  /** The demo's first stage (asm/loader.z80) as it is on the disk. */
  stage?: Assembled;
  disk: DiskLayout;
}

const LABEL =
  "Toshiba T100 / Pasopia PA7010 opening disk, milestone A1 (hello).\r\n" +
  "New software of 2026 from the calculator and computer museum project.\r\n" +
  "Cylinder 1 side 0 record 1 is the boot sector; the program follows from cylinder 1 side 1.\r\n";

/** Where the disk builder writes into the boot sector. */
export function bootFields(boot: Assembled): { load: number; count: number; entry: number } {
  const f = (n: string) => {
    const v = boot.symbols.get(n);
    if (v === undefined) throw new Error(`boot.z80 has no ${n} label`);
    return v;
  };
  return { load: f("load"), count: f("count"), entry: f("entry") };
}

/** Milestone A1: the boot sector, the hello program and its disk. */
export function buildHello(): Built {
  const tune = compileTune(HELLO_TUNE);
  const boot = asm("boot.z80");
  if (boot.bytes.length !== 256 || boot.symbols.get("codeend")! > 0xd100) throw new Error(`the boot sector's code ends at ${boot.symbols.get("codeend")!.toString(16)}h: it is one record of 256 bytes`);
  const program = asm("hello.z80", { "tune.inc": tuneSource(tune) });
  const entry = program.symbols.get("start");
  if (entry === undefined) throw new Error("hello.z80 has no start label");
  const disk = makeDisk({ boot: boot.bytes, fields: bootFields(boot), program: program.bytes, load: program.origin, entry, label: LABEL });
  return { boot, program, tune, disk };
}

const DEMO_LABEL =
  "Toshiba T100 / Pasopia PA7010 opening disk: The Machine and Its Story.\r\n" +
  "New software of 2026 from the calculator and computer museum project.\r\n" +
  "Cylinder 1 side 0 record 1 is the boot sector; cylinder 1 side 1 is the first stage (the\r\n" +
  "loading screen); the program follows from cylinder 2 side 0.\r\n";

/** The progress line of the loading screen: 36 columns, rows of 37 cells (asm/loader.z80). */
export const LOADING = { cols: 36, rowCells: 37, titleRow: 9, wordRow: 12, barRow: 14, title: "THE MACHINE AND ITS STORY", word: "LOADING", maxBar: 30 };
/** Cells of the progress line for one track, and the column it starts in, for a program of `tracks`. */
export function progressLine(tracks: number): { step: number; width: number; column: number; cell: number } {
  const step = Math.max(1, Math.floor(LOADING.maxBar / tracks));
  const width = step * tracks;
  if (width > LOADING.cols) throw new Error(`a progress line for ${tracks} tracks does not fit the screen`);
  const column = Math.floor((LOADING.cols - width) / 2);
  return { step, width, column, cell: LOADING.barRow * LOADING.rowCells + 1 + column };
}

/** Milestone A2: the engine, the title, a chapter and the 160 x 200 picture. */
export function buildDemo(): Built {
  const tune = compileTune(HELLO_TUNE);
  const boot = asm("boot.z80");
  const tune2 = compileTune(CHAPTER_TUNE);
  const program = asm("demo.z80", { "tune.inc": tuneSource(tune), "tune2.inc": tuneSource(tune2), "gen.inc": demoInclude() });
  const entry = program.symbols.get("start");
  if (entry === undefined) throw new Error("demo.z80 has no start label");
  const picbuf = program.symbols.get("picbuf");
  if (picbuf === undefined || program.origin + program.bytes.length > picbuf) throw new Error("the program reaches the picture buffer");
  // the first stage: in the picture buffer, above what the program's tracks fill
  const stage = asm("loader.z80");
  const at = (n: string) => {
    const v = stage.symbols.get(n);
    if (v === undefined) throw new Error(`loader.z80 has no ${n} label`);
    return v - stage.origin;
  };
  if (stage.bytes.length > 4096) throw new Error("the first stage is more than one track");
  if (stage.origin < picbuf || stage.origin + 4096 > picbuf + 200 * 80) throw new Error("the first stage must lie in the picture buffer: memory the program uses only later");
  const stageBytes = (where: { track: number; tracks: number }) => {
    const b = stage.bytes.slice();
    const line = progressLine(where.tracks);
    b[at("ptrack")] = where.track;
    b[at("pcount")] = where.tracks;
    b.set([program.origin & 0xff, program.origin >> 8], at("pload"));
    b.set([entry & 0xff, entry >> 8], at("pentry"));
    b[at("pstep")] = line.step;
    b[at("pwidth")] = line.width;
    b.set([line.cell & 0xff, line.cell >> 8], at("pbar"));
    return b;
  };
  const disk = makeDisk({ boot: boot.bytes, fields: bootFields(boot), program: program.bytes, load: program.origin, entry, label: DEMO_LABEL, stage: { load: stage.origin, entry: stage.symbols.get("begin")!, bytes: stageBytes } });
  return { boot, program, tune, tune2, disk, stage: { ...stage, bytes: stageBytes({ track: disk.programTrack, tracks: disk.programTracks }) } };
}
