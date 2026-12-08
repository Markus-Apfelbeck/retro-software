# Pifa (Pastoral Symphony) on one SID

G. F. Handel, Messiah HWV 56, No. 13, complete with its *da capo* (A, B, A), on a stock C64's three SID voices,
with the shared player of the C64 demos (`../sid-player/player.asm`). The second movement of the Messiah
Christmas suite (after "For unto us a child is born"; then "Glory to God" and "Rejoice greatly").

## Credits and licences
- **Music:** G. F. Handel (1741), public domain.
- **Note text:** after the LilyPond edition by Nicolas Sceaux, **CC BY-SA 4.0**
  (https://github.com/nsceaux/nenuvar, `Haendel/Oratorio/Messiah/ANpifa`, commit
  4a3ac1ba199209636d5db9e9012a9ec4f6cccc44). The generated music data is CC BY-SA 4.0 as well.
- **Code** (`tools/`, the shared player): **MIT**.

## Files
| File | What |
|---|---|
| `tools/arrange.py` | the reader (32nds, trills, fermatas), the arrangement and the interpretation: violin 1 and 2 an octave down in thirds on voices 1 and 2, the drone on voice 3; A, B, A; the tempo and dynamics maps; the trills as the player's arpeggio |
| `tools/build.py` | arrangement + `acme` + PSID header: `build/pifa.sid` (song 1 voiced for the 8580, song 2 the 6581 fallback) |

The note text is read from a local copy of the edition (`PIFA_SRC`, by default
`shared/messiah-score/src-nsceaux/ANpifa` in this repository).

## Build and render
```
cd c64/messiah/pifa
python3 tools/build.py
cd ../..                                    # c64/
```
