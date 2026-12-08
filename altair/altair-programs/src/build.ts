// The build of the Altair Teletype programs of 2026: each program's 8080 source to its image at
// 0100h with its check byte, then to a paper tape for the Teletype tape bootstrap (asm/boot.a80).
// New software of 2026 by the calculator and computer museum project; MIT licence.
import { execFileSync } from "node:child_process";
import { copyFileSync, mkdtempSync, readdirSync, readFileSync, rmSync } from "node:fs";
import { createRequire } from "node:module";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

/** ASM80 by Martin Maly, MIT licence, pinned to 1.11.14 (package.json). */
const ASM80 = createRequire(import.meta.url).resolve("asm80/asm80.js");
const ASM_DIR = fileURLToPath(new URL("../asm/", import.meta.url));

/** The programs: their source in asm/ and the name of their media. */
export const PROGRAMS = {
  picture: { source: "picture.a80", file: "altair-at-ten-cps" },
  card: { source: "card.a80", file: "christmas-card" },
  banner: { source: "banner.a80", file: "tape-banner" },
  art: { source: "art.a80", file: "teletype-compositions" },
  play: { source: "play.a80", file: "altair-play" },
} as const;
export type Program = keyof typeof PROGRAMS;

export const ORIGIN = 0x0100;
/** Blank tape before and after (NUL: only the feed holes), 4 inches each at 10 rows an inch. */
export const LEADER = 40;

export interface Assembled {
  /** origin .. theend inclusive (theend is the check byte). */
  bytes: Uint8Array;
  origin: number;
  symbols: Map<string, number>;
  listing: string;
}

/** Assembles asm/<name> (8080) and returns the bytes from its ORG to its `theend` label (inclusive). */
export function asm(name: string): Assembled {
  const dir = mkdtempSync(join(process.env.RUNNER_TEMP ?? tmpdir(), "altair-programs-"));
  try {
    for (const f of readdirSync(ASM_DIR)) copyFileSync(join(ASM_DIR, f), join(dir, f));
    let said = "";
    try {
      said = execFileSync(process.execPath, [ASM80, "-m", "I8080", "-t", "bin", "-o", "out.bin", name], { cwd: dir, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
    } catch (e) {
      const x = e as { stdout?: string; stderr?: string };
      throw new Error(`asm80 failed on ${name}:\n${x.stdout ?? ""}${x.stderr ?? ""}`);
    }
    if (/^ERROR/m.test(said)) throw new Error(`asm80 failed on ${name}:\n${said}`);
    const image = new Uint8Array(readFileSync(join(dir, "out.bin")));
    const listing = readFileSync(join(dir, "out.lst"), "utf8");
    const symbols = new Map<string, number>();
    for (const m of listing.matchAll(/^([A-Za-z_][A-Za-z0-9_]*):\s+([0-9A-F]{4}) DEFINED AT LINE/gm)) symbols.set(m[1].toLowerCase(), parseInt(m[2], 16));
    const org = /^([0-9A-F]{4})\s+\.ORG\b/m.exec(listing);
    const end = symbols.get("theend");
    if (!org || end === undefined) throw new Error(`${name}: the listing has no ORG or no theend label`);
    const origin = parseInt(org[1], 16);
    return { bytes: image.slice(origin, end + 1), origin, symbols, listing };
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

/** The Teletype tape bootstrap's bytes (39, at 0000h). */
export function bootstrap(): Uint8Array {
  const a = asm("boot.a80");
  // boot.a80's theend is a label after the last instruction, not a check byte
  return a.bytes.slice(0, a.symbols.get("theend")! - a.origin);
}

/** The bootstrap as the README lists it: address and bytes in octal, eight to a line. */
export function octalListing(bytes: Uint8Array): string {
  const o = (v: number, n: number) => v.toString(8).padStart(n, "0");
  const lines: string[] = [];
  for (let a = 0; a < bytes.length; a += 8) lines.push(`${o(a, 6)}: ${[...bytes.slice(a, a + 8)].map((b) => o(b, 3)).join(" ")}`);
  return lines.join("\n");
}

export interface Built {
  program: Assembled;
  /** the image as loaded: origin .. check byte, padded with NUL to whole 16-byte blocks. */
  image: Uint8Array;
  tape: Uint8Array;
}

/** A program's image with its check byte set, and its tape. */
export function build(p: Program): Built {
  const program = asm(PROGRAMS[p].source);
  if (program.origin !== ORIGIN) throw new Error(`${p}: ORG must be ${ORIGIN.toString(16)}h`);
  const b = program.bytes;
  let sum = 0;
  for (let i = 0; i < b.length - 1; i++) sum = (sum + b[i]) & 0xff;
  b[b.length - 1] = (0x100 - sum) & 0xff;
  const blocks = Math.ceil(b.length / 16);
  if (blocks > 255) throw new Error(`${p}: ${b.length} bytes, more than the bootstrap's 255 blocks`);
  if (ORIGIN + blocks * 16 > 0x3d00) throw new Error(`${p}: runs into the programs' variables at 3D00h`);
  const image = new Uint8Array(blocks * 16);
  image.set(b);
  const tape = new Uint8Array(LEADER + 1 + image.length + LEADER);
  tape[LEADER] = blocks;
  tape.set(image, LEADER + 1);
  return { program, image, tape };
}

/** Seconds the tape takes through the reader at 10 characters a second. */
export const loadSeconds = (tape: Uint8Array) => tape.length / 10;
