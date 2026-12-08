// The build: the player's source, the carols and the pitch table to a self-starting T100 disk. The
// boot sector and the disk's form are the opening demo disk's (tools/t100-demo: asm/boot.z80,
// asm/hw.inc, src/disk.ts), used as they are. The same sources always give the same bytes.
import { execFileSync } from "node:child_process";
import { copyFileSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { makeDisk, toD88, toImd, type DiskLayout } from "../../the-machine-and-its-story/src/disk.ts";
import type { Carol } from "../../../poly88/poly-88-sings-christmas-carols/src/carols.ts";
import { CAROLS, genEquates, genInclude } from "./data.ts";

const OWN = fileURLToPath(new URL("../asm/", import.meta.url));
const DEMO = fileURLToPath(new URL("../../the-machine-and-its-story/asm/", import.meta.url));
/** From the demo disk: the boot sector and the hardware's names. */
const SHARED = ["boot.z80", "hw.inc"];
/** ASM80 by Martin Maly (MIT), pinned to 1.11.14 (see t100/the-machine-and-its-story/ASSEMBLER.md). */
const ASM80 = fileURLToPath(new URL("../../../tools/asm80/asm80.js", import.meta.url));

export interface Assembled {
  bytes: Uint8Array;
  origin: number;
  /** The labels, in lower case. */
  symbols: Map<string, number>;
  listing: string;
}

export function asm(name: string, virtual: Record<string, string> = {}): Assembled {
  const dir = mkdtempSync(join(process.env.RUNNER_TEMP ?? tmpdir(), "t100-xmas-"));
  try {
    for (const f of SHARED) copyFileSync(join(DEMO, f), join(dir, f));
    for (const f of readdirSync(OWN)) copyFileSync(join(OWN, f), join(dir, f));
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

export interface Built {
  boot: Assembled;
  program: Assembled;
  disk: DiskLayout;
  d88: Uint8Array;
  imd: Uint8Array;
}

const LABEL =
  "Toshiba T100 / Pasopia PA7010: The Christmas Player.\r\n" +
  "New software of 2026 from the calculator and computer museum project (MIT; carol 6's notes after the edition by Nicolas Sceaux, CC BY-SA 4.0).\r\n" +
  "Cylinder 1 side 0 record 1 is the boot sector; the program follows from cylinder 1 side 1.\r\n";

/** Where the program's work areas begin (asm/player.z80: SHADOW); the program must end below. */
const WORK = 0xe000;

export function build(carols: readonly Carol[] = CAROLS): Built {
  const boot = asm("boot.z80");
  if (boot.bytes.length !== 256) throw new Error("the boot sector is not 256 bytes");
  const program = asm("player.z80", { "genequ.inc": genEquates(carols), "gen.inc": genInclude(carols) });
  if (program.origin + program.bytes.length > WORK) throw new Error(`the program reaches its work areas at ${WORK.toString(16)}h`);
  const sym = (n: string, a: Assembled) => {
    const v = a.symbols.get(n);
    if (v === undefined) throw new Error(`no label ${n}`);
    return v;
  };
  const disk = makeDisk({
    boot: boot.bytes,
    fields: { load: sym("load", boot), count: sym("count", boot), entry: sym("entry", boot) },
    program: program.bytes,
    load: program.origin,
    entry: sym("start", program),
    label: LABEL,
  });
  return { boot, program, disk, d88: toD88(disk.image, "T100 XMAS 2026"), imd: toImd(disk.image, "Toshiba T100 / Pasopia PA7010: The Christmas Player (2026)") };
}
