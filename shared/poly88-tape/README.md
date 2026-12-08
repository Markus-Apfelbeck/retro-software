# The Poly-88 tape writer

POLYFORMAT records as a cassette signal, in Polyphase (2400 baud) or Byte Standard (300 baud) as
PolyMorphic's interface manual describes them, and that signal as a 16-bit mono WAV. The Poly-88
programs' builds use it to write their `.wav` tapes.

Only the writing half is here. Reading and restoring real tapes is the museum's tape clinic's work and is
not part of this repository.

**Licence:** MIT (`LICENSE`), our own work.

**Provenance:** taken on 25 Nov 2026 from the calculator and computer museum project's components
`periph.tape-codec-poly88` 1.2.11 (`synth.ts`, `output.ts`, two constants of `poly88.ts`) and
`periph.tape-restore` 3.7.0 (`signal.ts`: `makeSignal`, `TapeSignal`), unchanged in behaviour. The tapes
built with it are byte for byte the library packs' (`npm run verify`).
