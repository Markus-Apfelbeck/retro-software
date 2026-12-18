// lhasm.mts SRC OUT.bin: assembles with a copy of the museum's LH5801 assembler; prints origin, size, labels.
import { readFileSync, writeFileSync } from "node:fs";
import { assemble } from "./asm.ts";
const [src, out] = process.argv.slice(2);
const r = assemble(readFileSync(src, "utf8"));
writeFileSync(out, r.bytes);
const labs = [...r.labels.entries()].sort((a, b) => a[1] - b[1]);
writeFileSync(out.replace(/\.bin$/, ".sym"), labs.map(([k, v]) => `${k} = ${v.toString(16).toUpperCase().padStart(4, "0")}`).join("\n") + "\n");
console.log(`origin ${r.origin.toString(16)} bytes ${r.bytes.length}`);
