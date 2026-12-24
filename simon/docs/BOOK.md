# The opening book

The engine plays its first moves from a book, if it is given one: at once, with variety, and in
openings a person knows. The book is written by hand, line by line, and compiled into bytes that
stay in flash. It takes nothing from the engine's working memory.

## Three sizes

`make -C book` builds all three. The firmware hands one of them to `simon_set_book`.

| Book | Lines | Positions | Bytes | Without names | What it is for |
|---|---|---|---|---|---|
| `simon-small.book` | 40 | 298 | 4,479 | 2,704 | main openings only, six moves deep |
| `simon.book` | 175 | 1,663 | 20,624 | 14,552 | every sensible first move answered |
| `simon-large.book` | 339 | 2,840 | 36,244 | 25,320 | second and third choices, longer lines |

A look-up halves the list and costs about twelve steps, whatever the size.

## What it chooses

- **Variety.** A move is drawn by weight, and the weight is the number of lines that go through
  it. With the setting `variety` off, the heaviest move is played every time.
- **Depth by level.** A weak level knows the first two half-moves, a strong one the whole line.
  Whoever starts out does not meet twenty moves of theory. The numbers are in the table of levels
  (`src/simon_level.c`).
- **Repertoires.** Every line belongs to one or more of four: `c` classical, `s` sharp, `q` quiet
  and `o` off the beaten track. The setting `repertoire` chooses one: `Any`, `Classical`,
  `Sharp`, `Quiet`, `Rare`. Where the chosen one has no answer, the others help out: a person who
  opens in another spirit is not left without a book.
- **Doubtful moves are answered, not played.** In the lines they carry a question mark.

## Names for a display

The book knows the names of the openings: "King's pawn", "Sicilian", "Sicilian, Dragon".
`simon_opening()` tells the present one after every move; it becomes more exact as the game goes
on. The bytes are described in [FORMAT.md](../book/FORMAT.md). The names are plain ASCII, since a
small display rarely has more letters.

A name is reached by position, not by move order: a game that begins 1.Nf3 and turns into a
Queen's Gambit is called a Queen's Gambit from there on.

## Lines of one's own

`book/lines.txt` is a text file, one line of play each:

```
Sicilian, Dragon [cs] x2: e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 g6
```

| Part | Meaning |
|---|---|
| `Sicilian, Dragon` | the name; its parts run from the family to the variation, with commas between |
| `[cs]` | the repertoires; without them a line is classical |
| `x2` | counts twice when a move is drawn; without it once |
| after the colon | the moves in the usual short notation; signs for check may be left out |
| `d4?` | this move is answered but never played by the engine |
| `~` before the name | arrives in another opening by its own way: gives moves, no name |
| `= Name: moves` | only names the position after the moves |
| `#` | a remark |

Then:

```
make -C book
build/mkbook -p 16 -x 1 my.book my-lines.txt      # another size, another file
```

`-p` ends every line after so many half-moves, `-x` leaves out lines that count less often. The
compiler plays every move on its own board and names the line and the move that is not legal, so
a slip of the pen never reaches the engine. A frequent one: a pinned knight does not make a move
ambiguous, so with the knight on c3 pinned the other one goes to `Ne2`, not `Nge2`.

A good line reaches a sound position that shows something typical, and stops there. Length is no
merit: after the book the person and the engine should have a game to play.

## How the lines are checked

- The rules: by the compiler, as above.
- The end of every line: the engine looks at 300,000 positions from it and says who stands
  better. The two sides are within a third of a pawn in half of the lines. The largest
  differences are in the gambits, where a pawn is given for something the engine counts lower.
- Origin: the lines are written by hand from general knowledge of the openings. No collection of
  games, no other program's book and no other program's judgement went into them.
