# "Ach Herr, lass dein lieb Engelein" on one SID

J. S. Bach, St John Passion BWV 245, No. 40, the closing chorale, complete (the Stollen twice, then "Alsdann vom Tod erwecke mich"), on a stock C64's three SID voices, with the shared player of the C64 demos (`../sid-player/player.asm`).

## Credits and licences
- **Music:** J. S. Bach (1724), public domain.
- **Note text:** transcribed for this project from the Bach-Gesellschaft-Ausgabe, Jahrgang XII/1 (ed. W. Rust, Leipzig 1863), pp. 131-132, public domain (archive.org item `bach-gesellschaft-ausgabe`, `BGA Band 12.pdf`, SHA-1 27e4df82b389a26003140d1afa239ad901a70b20). The transcription (`chorale.py`) and the generated music data are offered under **CC0 1.0**.
- **Code** (`tools/`, the shared player): **MIT**.

## Files
| File | What |
|---|---|
| `chorale.py` | the four voices as transcribed (bar by bar), the form (the repeat), a bar-sum check |
| `tools/arrange.py` | the arrangement and the interpretation: the inner voice chosen beat by beat, the tempo map with the fermatas, the dynamics map, the instruments; writes `build/music.asm` and `build/arrangement.json` |
| `tools/build.py` | arrangement + `acme` + PSID header: `build/chorale.sid` (song 1 voiced for the 8580, song 2 the 6581 fallback) |


## Build and render
```
cd c64/messiah/bach-chorale
python3 tools/build.py
cd ../..                                    # c64/
```

## Measurements (22 Nov 2026, draft 2: crotchet 74, fermatas a breath)
- Note-ons reaching the SID equal the arrangement's notes (114 / 129 / 124).
- Voice 2 holds the alto or the tenor; it changes 32 times in 112 beats, and 2 beats lack a chord tone the other inner voice had.
- Player: 657 cycles a call on average, 2,432 at most.
