# Shared

Code and data that programs on more than one machine use. Each folder has its own README and licence. The chess
engine of the 68k machines, Willi, has a top-level folder of its own: [`../willi/`](../willi/README.md).

| Folder | What | Used by | Licence |
|---|---|---|---|
| [`messiah-score/`](messiah-score/README.md) | the machine-neutral step of the Messiah programs: Nicolas Sceaux's edition of Handel's parts, read into event lists (notes, tempo, level, accents, scenes) that each machine's arrangement voices for its own sound chip | `c64/messiah`, `msx/messiah`, `next/messiah` | the code MIT; the edition's part files CC BY-SA 4.0; the chorale's transcription CC0 (`messiah-score/NOTICE`) |
| [`poly88-tape/`](poly88-tape/README.md) | the Poly-88 tape writer: POLYFORMAT records as a Polyphase or Byte Standard cassette signal, as a WAV (`cas2wav.ts`) | `poly88/` (the carols' tapes, the CHESS51 editions' WAVs) | MIT |
