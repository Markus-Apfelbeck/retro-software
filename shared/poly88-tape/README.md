# The Poly-88 tape writer

POLYFORMAT records as a cassette signal, in Polyphase (2400 baud) or Byte Standard (300 baud) as
PolyMorphic's interface manual describes them, and that signal as a 16-bit mono WAV. The Poly-88
programs' builds use it to write their `.wav` tapes, and `cas2wav.ts` turns any `.cas` image into one:

    node_modules/.bin/vite-node shared/poly88-tape/cas2wav.ts IN.cas OUT.wav [NAME ...]

(64 sync characters a record, one second of silence around each, 44.1 kHz, 16-bit mono; only the files NAME
when given).

Only the writing half is here. Reading and restoring real tapes is the work of the project's tape service and is
not part of this repository.

**Licence:** MIT (`LICENSE`), the project's own work.

**Provenance:** taken on 25 Nov 2026 from the project's tape components
`periph.tape-codec-poly88` 1.2.11 (`synth.ts`, `output.ts`, two constants of `poly88.ts`) and
`periph.tape-restore` 3.7.0 (`signal.ts`: `makeSignal`, `TapeSignal`), unchanged in behaviour. The tapes
built with it are byte for byte the library packs' (`npm run verify`).
