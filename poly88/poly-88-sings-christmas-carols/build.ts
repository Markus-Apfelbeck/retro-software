// node_modules/.bin/vite-node build.ts <out dir> [version] [--score <file> --title <T> --credit <C> --source <S> --id <id>]
// Writes the Christmas player's media for the RML pack: christmas-player-<version>.cas (the Poly-88
// tape), .wav (the same records in Polyphase for a real recorder), .dsk (the Exec disk for the
// System 8813, 350 sectors of 256 bytes), and the two programs' listings. With --score, one more
// carol (a score file in this package's notation) is added after the five public ones, for a pack
// that carries its own melody; the public pack never uses it.
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { build } from "./src/build";
import { CAROLS, type Carol } from "./src/carols";

const args = process.argv.slice(2);
const opt = (k: string) => {
  const i = args.indexOf(k);
  return i >= 0 ? args[i + 1] : undefined;
};
const pos = args.filter((a, i) => !a.startsWith("--") && !(i > 0 && args[i - 1].startsWith("--")));
const out = pos[0];
const version = pos[1] ?? "1.0.0";
if (!out) throw new Error("usage: build.ts <out dir> [version] [--score <file> --title --credit --source --id]");
const carols: Carol[] = [...CAROLS];
const score = opt("--score");
if (score) carols.push({ id: opt("--id") ?? "extra", title: opt("--title") ?? "", credit: opt("--credit") ?? "", source: opt("--source") ?? "", citation: "", score: readFileSync(score, "utf8") });
mkdirSync(out, { recursive: true });
const base = opt("--name") ?? "christmas-player";
const tape = build("tape", carols);
const disk = build("disk", carols);
writeFileSync(join(out, `${base}-${version}.cas`), tape.media);
writeFileSync(join(out, `${base}-${version}.wav`), tape.wav!);
writeFileSync(join(out, `${base}-${version}.dsk`), disk.media);
writeFileSync(join(out, `${base}-${version}-tape.lst`), tape.program.listing);
writeFileSync(join(out, `${base}-${version}-disk.lst`), disk.program.listing);
console.log(`tape ${tape.media.length} bytes (program ${tape.program.bytes.length} at ${tape.program.origin.toString(16)}H), disk ${disk.media.length} bytes`);
