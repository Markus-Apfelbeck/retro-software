# CalcSim Chess Jupiter Ace

A chess program for the Jupiter Ace (Jupiter Cantab, 1982) with a 48K memory pack. Its engine is **Xaver V NNUE 16**, the engine of CalcSim Chess ZX Spectrum 48K 2027 RC3, from the
same source (`../../xaver/engine`); screen, keyboard, clock and the way to and from Forth were written for this machine.

**2027 alpha 3** (30 Dec 2026) is an alpha version. **It has never run on a real Jupiter Ace,** only on an emulated one. Reports from real machines are very welcome: see
[What would help](#what-would-help).

![A game after the first moves](docs/shots/calcsim-chess-ace-2027-alpha.3-game.png)

More pictures: [the title](docs/shots/calcsim-chess-ace-2027-alpha.3-title.png), [the keys](docs/shots/calcsim-chess-ace-2027-alpha.3-keys.png), [the set-up](docs/shots/calcsim-chess-ace-2027-alpha.3-setup.png), [stopped clocks](docs/shots/calcsim-chess-ace-2027-alpha.3-clocks-off.png).

## Run it

You need a Jupiter Ace with a **48K memory pack** and a cassette recorder, or something that plays a sound file. With less memory the program says NEEDS A 48K PACK and stops.

1. Take the file you can use: `../images/calcsim-chess-ace-2027-alpha.3.tap` for devices that read tape files, or the sound of the cassette, `chess.wav`,
   among the files of the release.
2. Switch the Ace on. Type this one line, **in small letters**, and press ENTER:

       load chess chess ace

3. Start the tape. After some seconds the Ace says LOADING CALCSIM CHESS. Loading takes **about four minutes** (3:58) in all; then the title page appears; press a key.

Load it on a freshly switched on Ace, if you can. Words of your own may be there, but no more than **about 550 bytes** of them; with more it says NOT ENOUGH ROOM, and your words stay
as they are.

**If it doesn't load**

- **ERROR 10** means that a sound was missed. Rewind, type `chess ace` and ENTER, and start the tape again. If it happens twice, change the volume.
- **It listens and nothing comes:** the name was typed wrongly or in capitals. Press SHIFT and SPACE together; the Ace answers ERROR 3, and that is right. Rewind, and type the line
  again.
- **The line comes back with a `?`,** for example `?ches ace`: the Ace doesn't know the word behind the question mark; what stood before it is done. Stop the tape and rewind it. SHIFT
  and 1 together (DELETE LINE) empty the line. Type the rest rightly, here `chess ace`, press ENTER and start the tape. Or put the line right: SHIFT with 8 or 5 moves the cursor,
  SHIFT with 0 (DELETE) deletes the character to its left.
- When `chess` isn't known, the first small part is missing: rewind to the beginning and type the whole line.

## Play

**Press ENTER after every move and after every letter,** also after `q`. You have White.

| You type | It does |
|---|---|
| `e2e4` | the move from e2 to e4; castling is `e1g1` |
| `e7e8` | the pawn becomes a queen; with `e7e8n`, `e7e8r` or `e7e8b` another man |
| `i` | shows all keys |
| `n` | a new game; two players stay two |
| `b`, `r` | a move back, a move ahead |
| `s` | swaps sides |
| `t` | the next time level; both clocks begin anew and run |
| `h` | a hint |
| `m` | two players, and with `m` again the Ace plays |
| `f` | turns the board |
| `c` | stops or starts the clocks; the panel says CLOCKS OFF as long as they stand. `t` and a new game start them |
| `e` | sets up a position, see below |
| `q` | back to Forth |

- **0** deletes the last character.
- **The arrows** (SHIFT with 5, 6, 7, 8) move the dotted frame. ENTER takes a man, ENTER again puts him down.
- **After `q`** Forth is back, with the words you had made. **`go`** and ENTER goes on with your game, without the tape. If you make many new words in between, `go` may say NOT ENOUGH
  ROOM. FORGET the newest of them and type `go` again: your game goes on, unless the words had reached into the program. Then it says LOAD IT AGAIN: rewind, type `chess ace` and ENTER,
  and start the tape. That begins a new game, and the old one is lost; the words you haven't forgotten stay.
- **A set-up** begins with `e`; the panel then shows its keys. Each needs ENTER.
    - `e4wn` puts a white knight on e4. The third letter is `w` or `b`, the fourth the man: `k`, `q`, `r`, `b`, `n` or `p`.
    - `e4` alone empties the square, `c` clears the board, `i` puts all men on their first squares.
    - `w` or `b` ends the set-up and says who moves. If the position can't be, it says ILLEGAL POSITION.
    - `e` gives you the old game back. `n` and `q` work as always.

**While the Ace thinks**

- **SPACE** makes it move at once, without ENTER.
- **`n` and `q`,** each with ENTER, act at once. Its move is not played. After `q` the game stands as it was, and `go` lets it begin its move again.
- **Every other key** is shown behind MOVE: and obeyed after its move.

**The levels:** AVG10 is 10 seconds a move on average, and is set when you start; AVG5S, AVG30 and AVG60 are 5, 30 and 60 seconds, AVG3M three minutes. INFIN thinks until you press SPACE.
40/2H and 40/1H are 40 moves in two hours or in one. G/60, G/10 and G/5 are whole games of 60, 10 and 5 minutes a side. **These are averages:** a single move can take twice as long.

**Marks on the board:** grey squares are the last move, stripes the man you have taken, the dotted frame is the cursor. A king in check blinks.

The commands are those of Quirkafleeg 48K by Anders Strange (2026), so that a player of one program finds the other's keys where they expect them.

## Known limits

- **It has never run on a real Jupiter Ace,** nor with a real cassette recorder or television.
- **48K alone:** it doesn't run in 16K or less.
- **No sound, no opening book, no saving of games.**
- **Nothing is known about its strength:** it has played no match.
- **Two or more bishops that all stand on squares of one colour,** against a bare king: nobody can mate, but the program doesn't call it a draw.
- **From move 10 on** the move list has no room for the letter of Black's promotion: it shows `A2A1`, whatever man the pawn becomes. The board is right.
- **`16384 CALL` typed by hand** isn't the way back into the program. When your own words nearly fill Forth's memory, Forth itself has overwritten that place, and the machine can freeze.
  `go` looks first.
- **An Ace with a 60 Hz picture** wasn't tried; the clocks count pictures and would run fast.

## The engine and its network

The engine is that of CalcSim Chess ZX Spectrum 48K 2027 RC3 with one difference: the Spectrum's takes the 768 bytes of its hash keys from that machine's ROM; here the engine's own
generator makes them when the program starts (`KTRAM` in `../../xaver/engine/src/vars.asm`). Rules of play, levels and commands are that program's too. Other keys can give another
move now and then; no figure measured for the Spectrum is a figure for the Ace.

**The network** is `../../xaver/engine/data/zx48-net16t.zn`, the same file as in ZX Spectrum 48K 2027 RC3: 768 pairs of a man and a square, 16 sums for each side. **Its teachers were
Stockfish 19 and Rebel 17,** both run as separate programs. It learned from positions of games, 8,281,646 in its first step: 83.2 % from games of the project's own programs against themselves and
each other, 2.1 % from searches of the project's program for the ZX Spectrum 128K, 7.6 % from games in which other programs played, 5.3 % of all from games with **Quirkafleeg** and 2.3 % from games with others, and 7.2 % one or
two random moves beside a game position. Its output numbers were then fitted in games of the engine's C model against itself, and two more lessons followed, on 1,647,176 and 1,588,697 positions from
searches of the program for the ZX Spectrum 48K, scored by Stockfish 19 alone. No code and no network of another program was used, and none is on the tape. More: `../../xaver/NOTICE`, section 4.

## Memory

The map is at the head of `src/main.asm`. The program needs all of 4000h to FFFFh and keeps clear of Forth: its words lie below 4000h, and what Forth has at the top of memory is put aside
while the game runs. The letters and men are this program's own; when you leave, it reads the shapes of the letters from the ROM in the machine and puts them back.

**For whoever changes the program's variables:** the engine keeps code of its own at 55C0h-55FDh and 57DEh-57FEh, among them. `src/main.asm` stops the build when a variable or the game record
reaches one of these places.

## Build it

    sh build.sh

It builds the engine and the tape from this repository and compares the tape with `../images/SHA256SUMS`. It needs **sjasmplus 1.21.0** and **Python 3.10 or newer** as `python3`, and no ROM.

The first part of the tape, `src/word.tap`, is the Forth word CHESS as an Ace saved it; its text is `src/word.fs`. To make it anew, type that text on an Ace, or on an emulated one with a ROM
of your own. The sound file is the finished tape turned into sound; the build doesn't make it.

## What would help

If you have a Jupiter Ace with a 48K pack, a few words on any of these are welcome in this repository's [issues](https://github.com/Markus-Apfelbeck/retro-software/issues), where there is a form for
reports from real machines:

1. **Loading:** did it load at the first try? What played the tape? Did it break off, and where?
2. **The picture:** can you tell all the men apart? Is the grey of the last move calm, or does it flicker?
3. **The keys:** does every key answer, also SHIFT with 5 to 8? Is a key taken twice or lost?
4. **The clock:** does it run like your watch?
5. **Back in Forth after `q`:** are the letters as they were, and does `go` go on with the game?
6. **Anything odd:** the position, the level and the last keys, please, and which memory pack you have.

## Licence

The program is MIT, with the MicroChess notice (`LICENSE`); `NOTICE` names its parts. The texts are CC BY 4.0. No ROM is here or on the tape.
