// lhrun.mts BIN SYM KEYS: runs the MicroChess LH5801 port on the copy of the museum's LH5801 core with a
// plain 64 KB bus. KGET returns the scripted keys (hex, space separated); when they run out, the data page
// (D+50..D+FF) is printed as hex. KOUT returns at once. Prints the instructions and machine cycles run.
import { readFileSync } from "node:fs";
import { Lh5801 } from "./lh5801.ts";
const [binF, symF, keyStr] = process.argv.slice(2);
const sym = new Map(readFileSync(symF, "utf8").trim().split("\n").map((l) => { const [k, v] = l.split(" = "); return [k.toLowerCase(), parseInt(v, 16)] as [string, number]; }));
const mem = new Uint8Array(0x10000);
mem.set(readFileSync(binF).subarray(0x40c5), 0x40c5); // the image: 40C5 up, the data page included
const kim = readFileSync(new URL("../../../pet/microchess-pet/kim1/microchess-kim1-0000-03ff.bin", import.meta.url));
const D = 0x4100;
if (process.env.ROM) mem.set(readFileSync(process.env.ROM).subarray(0, 0x4000), 0xc000);
if (process.env.KIMPAGE) for (let i = 0x50; i < 0x100; i++) mem[D + i] = kim[i];
const bus = { read: (a: number) => mem[a & 0xffff], write: (a: number, v: number) => { mem[a & 0xffff] = v; }, read1: () => 0xff, write1: () => {}, input: () => 0 };
const cpu = new Lh5801(bus as any);
cpu.s = 0x7f00; cpu.p = sym.get("start")!;
const keys = keyStr.trim().split(/\s+/).map((k) => parseInt(k, 16));
const KOUT = sym.get("kout")!;
// with PCKEYS the system ROM's wait-for-key (E243) is the one intercepted, and the KIM-1 codes become PC-1500 keys
const PCK = !!process.env.PCKEYS;
const KGET = PCK ? 0xe243 : sym.get("kget")!;
const pc = (k: number) => (k <= 7 ? 0x30 + k : k === 0x0c ? 0x43 : k === 0x0e ? 0x45 : k === 0x0f ? 0x46 : k === 0x14 ? 0x0d : k);
let steps = 0;
const ret = () => { cpu.s = (cpu.s + 1) & 0xffff; const hi = mem[cpu.s]; cpu.s = (cpu.s + 1) & 0xffff; cpu.p = (hi << 8) | mem[cpu.s]; };
for (;;) {
  if (cpu.p === KGET) { if (!keys.length) break; cpu.a = PCK ? pc(keys.shift()!) : keys.shift()!; ret(); continue; }
  if (cpu.p === KOUT) { ret(); continue; }
  cpu.step(); steps++;
  if (steps > 2e9) { console.log("TIMEOUT"); break; }
}
const page = [...mem.subarray(D + 0x50, D + 0x100)].map((v) => v.toString(16).padStart(2, "0")).join(" ");
console.log(`steps ${steps} cycles ${cpu.cycles}`);
console.log(`page ${page}`);
{ let lo = -1; for (let i = 0x17; i < 0x50; i++) if (mem[D + i] !== 0) { lo = i; break; } console.log(`lowest touched below D+50: ${lo < 0 ? "none" : "D+" + lo.toString(16)}`); }
if (process.env.ROM) {
  // the LCD as text: columns from 7600/7700 (lcd.ts columnAddress), glyphs matched against the ROM font at FCA0
  const col = (c: number) => { const hi = c >= 78; const rest = hi ? c - 78 : c; const b = rest >= 39 ? 1 : 0; const k = rest - b * 39; const a = 0x7600 + b * 0x100 + 2 * k; const u = hi ? mem[a] >> 4 : mem[a] & 15; const l = hi ? mem[a + 1] >> 4 : mem[a + 1] & 15; return u | ((l & 7) << 4); };
  const glyph = new Map<string, string>();
  for (let ch = 0x7f; ch >= 0x20; ch--) glyph.set([0, 1, 2, 3, 4].map((i) => mem[0xfca0 + (ch - 0x20) * 5 + i]).join(","), String.fromCharCode(ch));
  let t = "";
  for (let p = 0; p < 26; p++) t += glyph.get([0, 1, 2, 3, 4].map((i) => col(p * 6 + i)).join(",")) ?? "?";
  console.log(`lcd |${t}|`);
}
