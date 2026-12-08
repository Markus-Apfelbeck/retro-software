// node_modules/.bin/vite-node poly88/poly-88-speaks/build.ts <out dir> [version]
// Writes Poly Speaks' media for its RML pack: poly-speaks-<version>.cas (the Poly-88 tape), .wav (the
// same records in Polyphase for a real recorder), .dsk (the Exec disk for the System 8813) and the
// two programs' listings.
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { build } from "./src/build";

const [out, version = "1.0.0"] = process.argv.slice(2);
if (!out) throw new Error("usage: build.ts <out dir> [version]");
mkdirSync(out, { recursive: true });
const tape = build("tape");
const disk = build("disk");
writeFileSync(join(out, `poly-speaks-${version}.cas`), tape.media);
writeFileSync(join(out, `poly-speaks-${version}.wav`), tape.wav!);
writeFileSync(join(out, `poly-speaks-${version}.dsk`), disk.media);
writeFileSync(join(out, `poly-speaks-${version}-tape.lst`), tape.program.listing);
writeFileSync(join(out, `poly-speaks-${version}-disk.lst`), disk.program.listing);
console.log(`tape ${tape.media.length} bytes (program ${tape.program.bytes.length} at ${tape.program.origin.toString(16)}H), disk ${disk.media.length} bytes`);
