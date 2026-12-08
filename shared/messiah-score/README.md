# The Messiah score (shared)

The machine-neutral step of the project's Messiah programs: the score's note text, read into event lists (notes,
per-beat tempo and level, accents, scenes) that each machine's arrangement voices for its own sound chip. The C64
suite (`../../c64/messiah`), the MSX2+ suite (`../../msx/messiah`) and Messiah.app on the NeXT
(`../../next/messiah`) all read these events, so they play the same reading, beat for beat.

| Path | What |
|---|---|
| `demo-score/lily.py` | a reader for the subset of LilyPond the edition's part files use (Italian note names in absolute octaves, durations, rests, ties, beams, articulations, dynamics) |
| `demo-score/events.py` | score -> event list (JSON): `python3 events.py <piece> <source folder> <out.json>` |
| `demo-score/pieces/` | the readings: for each piece its tempo map, dynamics map, accents and scenes (`for_unto_us`, `pifa`, `glory`, `rejoice`, `chorale_bwv245`) |
| `src-nsceaux/` | the edition's part files the readings use: `AMchorus` (For unto us), `ANpifa` (Pifa), `ASchorus` (Glory to God), `ATairSoprano` (Rejoice greatly); each folder's `COMMIT` and `SHA1SUMS` say where and what they are |

The readings are by Georg, the project's demo artist; "Glory to God" was first read for the MSX2+ suite, and
"Rejoice greatly" agreed for both.

## Licence

The code (`demo-score/*.py`, `demo-score/pieces/*.py`) is MIT; the readings in `pieces/` are part of it. The note text
in `src-nsceaux/` is Nicolas Sceaux's, CC BY-SA 4.0, unchanged; the chorale's transcription in
`pieces/chorale_bwv245.py` is CC0. See [NOTICE](NOTICE).
