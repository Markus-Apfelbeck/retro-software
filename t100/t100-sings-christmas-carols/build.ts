// ./run.sh build.ts [out dir] [version]: the Christmas Player's disk as the pack holds it
// (christmas-player-<version>.d88.bin for the emulator, .imd for a Greaseweazle, .img the raw
// sectors) and the program's listing and symbols. The same sources always give the same bytes.
import { createHash } from "node:crypto";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { build } from "./src/build.ts";
import { PLAYER_TABLE } from "./src/pitch.ts";

const out = process.argv[2] ?? new URL("./dist/", import.meta.url).pathname;
const version = process.argv[3] ?? "1.0.0";
mkdirSync(out, { recursive: true });
const b = build();
const base = `christmas-player-${version}`;
const sha = (x: Uint8Array) => createHash("sha256").update(x).digest("hex");
const symbols = [...b.program.symbols].sort((x, y) => x[1] - y[1] || (x[0] < y[0] ? -1 : 1)).map(([n, v]) => `${v.toString(16).toUpperCase().padStart(4, "0")} ${n}`).join("\n") + "\n";
writeFileSync(join(out, `${base}.d88.bin`), b.d88);
writeFileSync(join(out, `${base}.imd`), b.imd);
writeFileSync(join(out, `${base}.img`), b.disk.image);
writeFileSync(join(out, `${base}.txt`), b.program.listing);
writeFileSync(join(out, `${base}.sym`), symbols);
for (const [f, x] of [[`${base}.d88.bin`, b.d88], [`${base}.imd`, b.imd], [`${base}.img`, b.disk.image]] as const) console.log(`${f}  ${x.length} bytes  sha256 ${sha(x)}`);
console.log(`program ${b.program.bytes.length} bytes at ${b.program.origin.toString(16)}h, ${b.disk.programTracks} track(s); furthest from pitch in the melody's range (C3-C6): ${Math.max(...PLAYER_TABLE.slice(24, 61).map((s) => Math.abs(s.cents))).toFixed(1)} cents`);
