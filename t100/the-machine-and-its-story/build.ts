#!/usr/bin/env node
// npm run build -w @retro-software/t100-the-machine-and-its-story: assembles the sources and writes the disk image,
// the listings and the symbol tables to dist/. The same sources always give the same bytes.
import { createHash } from "node:crypto";
import { mkdirSync, writeFileSync } from "node:fs";
import { buildDemo, buildHello } from "./src/build.ts";
import { toD88, toImd } from "./src/disk.ts";

const out = new URL("./dist/", import.meta.url);
mkdirSync(out, { recursive: true });
const b = buildHello();
const symbols = (m: Map<string, number>) => [...m].sort((x, y) => x[1] - y[1] || (x[0] < y[0] ? -1 : 1)).map(([n, v]) => `${v.toString(16).toUpperCase().padStart(4, "0")} ${n}`).join("\n") + "\n";
writeFileSync(new URL("t100-hello.img", out), b.disk.image);
const imd = toImd(b.disk.image, "Toshiba T100 / Pasopia PA7010 opening disk (hello)");
writeFileSync(new URL("t100-hello.imd", out), imd);
writeFileSync(new URL("boot.lst", out), b.boot.listing);
writeFileSync(new URL("hello.lst", out), b.program.listing);
writeFileSync(new URL("hello.sym", out), symbols(b.program.symbols));
const sha = createHash("sha256").update(b.disk.image).digest("hex");
console.log(`dist/t100-hello.img  ${b.disk.image.length} bytes  sha256 ${sha}`);
console.log(`dist/t100-hello.imd  ${imd.length} bytes  sha256 ${createHash("sha256").update(imd).digest("hex")}  (the image a Greaseweazle writes)`);
console.log(`boot sector ${b.boot.symbols.get("codeend")! - 0xd000} of 256 bytes; program ${b.program.bytes.length} bytes at ${b.program.origin.toString(16)}h (${b.disk.programTracks} track(s))`);
console.log(`tune: ${b.tune.timeline.filter((s) => s.hz).length} notes, ${b.tune.timeline.reduce((a, s) => a + s.seconds, 0).toFixed(2)} s; furthest from pitch: ${b.tune.worstCents.note} ${b.tune.worstCents.cents.toFixed(1)} cents`);

const d = buildDemo();
writeFileSync(new URL("t100-demo.img", out), d.disk.image);
const demoImd = toImd(d.disk.image, "Toshiba T100 / Pasopia PA7010 opening disk (demo, milestone A2)");
writeFileSync(new URL("t100-demo.imd", out), demoImd);
const demoD88 = toD88(d.disk.image, "T100 STORY 2026");
writeFileSync(new URL("t100-demo.d88", out), demoD88);
writeFileSync(new URL("demo.lst", out), d.program.listing);
writeFileSync(new URL("loader.lst", out), d.stage!.listing);
writeFileSync(new URL("demo.sym", out), symbols(d.program.symbols));
console.log(`dist/t100-demo.img   ${d.disk.image.length} bytes  sha256 ${createHash("sha256").update(d.disk.image).digest("hex")}`);
console.log(`dist/t100-demo.imd   ${demoImd.length} bytes  sha256 ${createHash("sha256").update(demoImd).digest("hex")}`);
console.log(`dist/t100-demo.d88   ${demoD88.length} bytes  sha256 ${createHash("sha256").update(demoD88).digest("hex")}  (the form the emulator loads)`);
console.log(`demo: first stage ${d.stage!.bytes.length} bytes at ${d.stage!.origin.toString(16)}h (track 1); program ${d.program.bytes.length} bytes at ${d.program.origin.toString(16)}h (${d.disk.programTracks} track(s) from track ${d.disk.programTrack})`);
