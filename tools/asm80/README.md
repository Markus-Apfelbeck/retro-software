# ASM80 1.11.14, pinned copy

The 8080 assembler of the Node-built programs (the Altair programs, Altair Speaks, Poly-88 Sings Christmas Carols,
Poly-88 Speaks), copied here unchanged so the repository builds from itself alone. Third-party: see `NOTICE` and the
licence files; the package's own README is `README.upstream.md`.

The builds run it as `node tools/asm80/asm80.js -m I8080 -t bin -o out.bin SOURCE.a80` (from each program's
`src/build.ts`). `sha256sum -c SHA256SUMS` in this folder checks the copy.

**What is not copied, and why.** The repository's tests (`npm test`) use vitest, which depends on vite, esbuild and
rollup; esbuild and rollup ship a native binary per operating system and processor, so they cannot be pinned as one
copy here. They are pinned by `package-lock.json` and installed with `npm ci` for the tests only. No build needs
them: Node.js 22.18 or newer runs the TypeScript build scripts as they are.
