# FPBENCH 1.0

A floating-point benchmark for PolyMorphic BASIC, written in 2026: five kernels (a sum of 1/I, multiply and
divide, Newton square roots, SIN, and a small Mandelbrot set in characters), each timed by BASIC itself where the
BASIC has a clock. Three listings for three BASICs:

| Listing | For | Timing |
|---|---|---|
| `fpbench.bas` | System 88 BASIC C04 on the System 8813 (Exec), with or without North Star's FPB-A floating-point board | `TIME(0)` resets the 60 Hz clock, `TIME(1)` reads it |
| `fpbench-a00.bas` | the 16K cassette BASIC A00 on the Poly-88 | the same `TIME` functions |
| `fpbench-8v27.bas` | the 8K cassette BASIC 8V27 on the Poly-88 | no `TIME`: time each kernel by when its line appears |

The two cassette BASICs need small changes, each marked in a `REM`: no `AND` inside `IF` (erratum E1 of those
versions; two `IF`s instead), `G$(K,K)` for `MID$` in A00, and in 8V27 no strings (the Mandelbrot's characters come
from `ON K GOTO`) and no `END`.

## Run it

FPBENCH is a BASIC program to type in: there is no tape or disk image, the listing is the program. The BASICs
themselves are PolyMorphic's and are not part of this repository.

**In the exhibit** (the public Poly-88 exhibit at exhibit.nullo.de):
- **BASIC C04 on the System 8813:** choose the System 8813 model, boot an Exec 96 system disk, start BASIC C04,
  type `fpbench.bas` in and `RUN`. For the board: Machine › Hardware add-ons, the North Star FPB-A (on or off),
  before the machine starts.
- **BASIC A00 or 8V27 on the Poly-88:** load the BASIC from the Library's tape (*BASIC A00 with BPRINT* or *BASIC
  8V27*), type the matching listing in and `RUN`. For 8V27 on a 16K Poly-88, BASIC's end of memory is set to
  5FFFH as its manual's Appendix II describes.

**On the real machine:** the same: load the BASIC from its own disk or cassette, type the listing in, `RUN`.

**What it shows:** a title line (`FPBENCH 1.0   ticks of 1/60 s`), then one line per kernel with its ticks and its
result, e.g. `A sum 1/I, 300    189   S= 6.2826641`, and the Mandelbrot set in characters. Measured on the
emulated machines at 1.8432 MHz, in seconds of machine time (ticks of 1/60 s in brackets):

| Kernel | 8K BASIC 8V27 | 16K BASIC A00 | C04, no FPB-A | C04 with FPB-A |
|---|---|---|---|---|
| A sum 1/I, 300 | 7.3 | 7.4 (441) | 8.2 (490) | 3.2 (189) |
| B multiply and divide, 300 | 9.2 | 9.4 (564) | 10.3 (618) | 3.5 (207) |
| C Newton square root, 30 x 6 | 7.3 | 7.5 (448) | 8.2 (494) | 3.1 (187) |
| E SIN, 30 | 3.5 | 3.5 (208) | 10.8 (646) | 2.3 (138) |
| D Mandelbrot 32 x 7 | 123.0 | 128.6 (7718) | 148.9 (8931) | 98.0 (5879) |
| total | 150.3 | 156.3 (9379) | 186.3 (11179) | 110.0 (6600) |
| SIN(3) printed | .14111996 | .14111996 | .14112 | .14112001 |

![The four runs side by side](shots/fpbench-four-way.png)

The FPB-A board makes BASIC C04 1.69 times faster over the whole run, 2.6 to 3.0 times on the pure + - * / loops
and 4.7 times on SIN; the Mandelbrot kernel is bound by the interpreter (`IF`, `AND`, `K=K+1`) and gains 1.52
times. The cassette BASICs are faster than C04 without the board: C04 is the larger interpreter, with variable
precision and files, and its software SIN is three times slower but more accurate (the true SIN(3) is .1411200081). The
board was emulated microcycle by microcycle from North Star's microprogram listing.

## Build it

Nothing to build: the three listings are the program, typed in as they stand. To check a copy against this
repository: `sha256sum -c SHA256SUMS` in this folder.

| File | SHA-256 |
|---|---|
| `fpbench.bas` | `da413721c8f3f7dc33d4507840042ec2ad6178e945903be359205f096c8c6edb` |
| `fpbench-a00.bas` | `6a0018c0380cc07b264136df810f91c71681c2835c1243e2ec116d672d421c91` |
| `fpbench-8v27.bas` | `95189587bdc9f3cfee87b3322622e6b4c5f509fa0e84a7b7040a81875d11965c` |

The listings differ from the library pack's in their first line only, which named the project by its short name;
here it reads `(MIT)`.

## Licence

MIT (`LICENSE`), the project's own work of 2026. The screens in `shots/` and this text are CC BY 4.0.

## Provenance

`PROVENANCE`.
