# MITS Altair 8800

The MITS Altair 8800 (1975) and 8800b, Intel 8080 at 2 MHz, with a Teletype ASR-33 on an 88-SIO serial card as the
console (ports 00H/01H, 110 baud). The programs here load from paper tape through the Teletype's reader, by a
39-byte bootstrap keyed in on the front panel. Two of them drive add-on cards: PAiA's 8780 Equally Tempered D/A on
an 88-PIO (music) and PAiA's SS-100 with the Votrax SC-01 (speech).

## Programs

| Program | What it does | Image (`images/`) | Run it | Build it |
|---|---|---|---|---|
| Altair Sings Christmas Carols | Handel's "For unto us" on PAiA's 8780 at the 88-PIO | `altair-play.tap` | [Run it](altair-programs/README.md#altair-sings-christmas-carols-run-it) | [Build it](altair-programs/README.md#build-it) |
| The Altair's Christmas Card | a tree in overstrikes, big letters and the bell on the Teletype | `christmas-card.tap` | [Run it](altair-programs/README.md#the-altairs-christmas-card-run-it) | [Build it](altair-programs/README.md#build-it) |
| Teletype Compositions | generative art, one composition for each setting of the sense switches | `teletype-compositions.tap` | [Run it](altair-programs/README.md#teletype-compositions-run-it) | [Build it](altair-programs/README.md#build-it) |
| The Altair at Ten Characters a Second | the Altair prints its own front panel in overstrikes | `altair-at-ten-cps.tap` | [Run it](altair-programs/README.md#the-altair-at-ten-characters-a-second-run-it) | [Build it](altair-programs/README.md#build-it) |
| The Paper-Tape Banner | a message punched along the tape in letters of holes | `tape-banner.tap` | [Run it](altair-programs/README.md#the-paper-tape-banner-run-it) | [Build it](altair-programs/README.md#build-it) |
| Teletype tape bootstrap | the 39-byte loader for all of these, keyed in at 0000H | `teletype-tape-bootstrap.bin` | [Key it in](altair-programs/README.md#the-teletype-tape-bootstrap) | [Build it](altair-programs/README.md#build-it) |
| Altair Speaks | English to speech on PAiA's SS-100 (the Votrax SC-01), two voices | `altair-speaks.tap` | [Run it](altair-speaks/README.md#run-it) | [Build it](altair-speaks/README.md#build-it) |

The five Teletype programs and the bootstrap share one source tree and one build (`altair-programs/`); Altair
Speaks (`altair-speaks/`) uses the engine of Poly-88 Speaks (`../poly88/poly-88-speaks`).

Every program runs in the browser on the public Altair exhibit at exhibit.nullo.de: each *Run it* section has a
link that opens the exhibit with the program loaded and started.

## Images

`images/` holds the ready-to-run paper tapes (`.tap`: the bytes as punched, blank leader and trailer included) and
the bootstrap (`.bin`: 39 bytes for 0000H). Their SHA-256 are in `images/SHA256SUMS`.

`sh build.sh` builds every program from this repository and checks every image byte for byte (Node.js 22.18 or newer; nothing
to install: the assembler is in `../tools/asm80`).

## Documents

- `docs/how-the-programs-were-made.md`: the build notes of each program: the rules in the programs, the Teletype's
  limits they keep, the pictures, the measurements.

## Licence

The programs are MIT. Altair Sings Christmas Carols carries the note events of Handel's chorus after Nicolas
Sceaux's edition, under CC BY-SA 4.0 (`altair-programs/README.md`, *Licence*). The documents are CC BY 4.0.
