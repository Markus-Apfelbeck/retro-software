// node_modules/.bin/vite-node altair/altair-programs/build.ts <out dir> [program ...]
// Writes, for each program, <file>.tap (the paper tape for the Teletype tape bootstrap), <file>.lst
// (the assembler's listing) and <file>.bin (the image at 0100h); and boot.bin, boot.lst, boot.txt (the
// bootstrap's 39 bytes, its listing, and the octal listing for keying it in).
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { asm, bootstrap, build, loadSeconds, octalListing, PROGRAMS, type Program } from "./src/build";

const [out, ...which] = process.argv.slice(2);
if (!out) throw new Error("usage: build.ts <out dir> [program ...]");
mkdirSync(out, { recursive: true });
const boot = bootstrap();
writeFileSync(join(out, "boot.bin"), boot);
writeFileSync(join(out, "boot.lst"), asm("boot.a80").listing);
writeFileSync(join(out, "boot.txt"), octalListing(boot) + "\n");
console.log(`boot: ${boot.length} bytes`);
for (const p of (which.length ? which : Object.keys(PROGRAMS)) as Program[]) {
  const b = build(p);
  const f = PROGRAMS[p].file;
  writeFileSync(join(out, `${f}.tap`), b.tape);
  writeFileSync(join(out, `${f}.bin`), b.image);
  writeFileSync(join(out, `${f}.lst`), b.program.listing);
  console.log(`${p}: ${b.program.bytes.length} bytes, ${b.image.length / 16} blocks, tape ${b.tape.length} bytes = ${loadSeconds(b.tape).toFixed(0)} s at 10 cps`);
}
