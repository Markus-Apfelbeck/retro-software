// node_modules/.bin/vite-node altair/altair-speaks/build.ts <out dir> [version]
// Writes Altair Speaks' media for its RML pack: altair-speaks-<version>.tap (the paper tape) and the
// two listings.
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { build } from "./src/build";

const [out, version = "1.0.0"] = process.argv.slice(2);
if (!out) throw new Error("usage: build.ts <out dir> [version]");
mkdirSync(out, { recursive: true });
const b = build();
writeFileSync(join(out, `altair-speaks-${version}.tap`), b.tape);
writeFileSync(join(out, `altair-speaks-${version}.lst`), b.program.listing);
writeFileSync(join(out, `altair-speaks-${version}-loader.lst`), b.loader.listing);
console.log(`tape ${b.tape.length} bytes (${(b.tape.length / 10 / 60).toFixed(1)} min at 10 cps): loader ${b.loader.bytes.length} bytes at 0100H, program ${b.program.bytes.length} bytes at 0200H to ${(0x200 + b.program.bytes.length).toString(16)}H`);
