# Karl: changes

A version of Karl names a search, as Willi's do (`../willi/README.md`, "Versions and signatures"). The release for Windows NT counts by
year and month since January 2027 (27.1, then 27.1.1), before by year and number: CalcSim Chess Windows NT 27.1 has the engine Karl I NN32, 2026.1 had Karl I NN16.

## Karl I NN32, in CalcSim Chess Windows NT 27.1 (2 January 2027)

- **A larger network, Karl I NN32** (`net/`): 32 sums a side in place of 16, trained on 600,000 games of Karl and its own earlier programs with Karl's own scores. It
  costs about 8 % more clocks a node on the project's models of the Pentium Pro, and in every match it had that many nodes fewer. Against Stockfish 19 set to
  2800, over 1,400 games on a modern computer, it scored 28.3 % where 2026.1 had 21.9 %: 6.4 points in a hundred more, 95 % interval 3.8 to 9.0. Against
  2026.1 itself it scored 71.8 % of 8,000 games at 200,000 nodes a move for the older version; a match against its own earlier version overstates a gain. The opening lines had been chosen
  as balanced, those of the first match with Stockfish 19 as the judge and those of the second by Karl itself. No figure is a rating. README, "The network", has all matches. `bench 9` has the signature e175aae1.
- **A better move is kept when time runs out** (UCI option `ProvenRoot`, on). If the search has shown a move to be better than all before it and is stopped while it works out by how much,
  that move is played. At 1,852,680 nodes a move the version with it scored 53.8 % of 2,000 games against the same version without it, 95 % interval 52.5 to 55.2 %.
- **Bishop and knight against the bare king.** Karl drove the king to any edge, but the mate is possible only in the two corners of the bishop's colour. Against a perfect
  defender it now mates from 398 of 400 won positions at 185,268 nodes a move, before from 29. One of the other two ended by the fifty-move rule, one in stalemate.
- **An opening book from Karl's own searches** (`book/`, UCI option `OwnBook`). `book/grow.py` grows a tree from the starting position,
  each position searched by Karl itself; no other program's book, games or scores are used. At full strength it is off at the start, for a
  weaker Karl on, so that not every game begins alike; the window keeps the two choices apart, and the Level menu switches the one that applies. The four weakest of the eight never use it. The book has 40,052 moves in 9,053 positions, none later than the eighth half-move. It was grown with the network of 2026.1.
  A test looked for harm: Karl with the book against the same Karl without it, 200,000 nodes a move for both, on a modern computer. It
  began from the book's own positions after 4 and 5 half-moves, each played with both colours, and its rule was written down before the
  first game. With the network of 2026.1 it ended after 3,400 games with 50.2 % for the book, 95 % interval 49.0 to 51.4 %: no harm of 10 Elo or more. With the
  larger network, the same test ended after 1,400 games with 47.4 %, 45.6 to 49.3 %: the book costs strength. In a second attempt the larger network searched the same
  positions again; the book made from that ended by the same rule after 4,000 games with 48.5 %, 47.4 to 49.6 %, and costs strength too. So the window starts with it off at full strength, and
  the book of 2026.1's network stays in the program. The score was looked at again and again, which makes such figures a little too high or too low.
- **Eight weaker opponents** (`uci/skill.c`, UCI option `Skill`; Level, Weaker Play). A weak Karl looks at each move only a few plies
  deep and misjudges it by chance. In Karl's own games, 200 for each pair of neighbours, `Skill` 2 to 8 scored 78 to 91 % against the
  one below (+222 to +407 Elo), and Karl at 20,000 nodes a move scored 93 % against `Skill` 8 (+443). These are differences among Karl's own
  levels, not ratings. The menu counts the other way: 1 is a little weaker, 8 the weakest.
- **German, French and Japanese** (`window/texts.def`; View, Language). The window starts in the language of Windows. Japanese needs a
  Windows that can show it. Moves have the language's own letters on the screen and English ones in files.
  The Japanese texts were reviewed by a second AI model, 26 Dec 2026, all but the three later ones of the Notation menu and the
  readme's sentence on playing strength; no Japanese reader has checked any of them.
- **Two faults mended, both in `karl.exe` under another chess interface.** A hash table (`Hash`) larger than the memory that was free ended
  the program; Karl now takes a smaller one and says so. After 888 half-moves Karl thought about an earlier position of the game;
  games of any length are read now. The window sets no table and ends a game after 800 half-moves, so neither happened there.
- **A won game is no longer given away by stalemate in the last moment.** With about .65 s or less left in a game by the clock, Karl
  could end its search after the first depth, which does not see a stalemate. On a clock reckoned for a Pentium Pro that happened on 65
  of 3,000 won positions, and now on none. The levels with a fixed time a move were not affected.
- **New pieces on the board** (`window/shapes.py`, `window/shapes.c`): clear shapes in the style of the project's analysis boards, with smooth edges
  at every size. The program draws them itself, dot by dot; the old ones left the outline to Windows and lost part of it
  on ReactOS 0.4.16. The last move has a warm green frame.
- **Moves with figurines** (`window/moves.c`; View, Notation): small signs of the pieces in place of the letters, in the list and in Karl's
  line, drawn from the same shapes as the board's pieces. Files and the clipboard keep the letters. White's and Black's moves
  stand in columns of their own.
- **A serial number of its own for every version's floppy** (`window/floppy.py`), made from the version number: 2027-1001 for 27.1. The
  build fails if a released version has it (`tests/serials.py`). It is a precaution; in one trial on the project's emulated machine
  Windows NT 4.0 also told two versions with the same number apart.

## Karl I NN16, in CalcSim Chess Windows NT 2026.1 (25 December 2026)

The starting point was the search of Willi III.3, node for node, as a 32-bit x86 console program for the Pentium Pro
without MMX and SSE, for Linux and, as `karl.exe`, for Windows NT 4.0 (first run there on
23 Dec 2026, on the project's emulated PC). The UCI name is "Karl I NN16"; the number is that of
the network's sums a side.

- **A window for Windows NT 4.0** (`window/`, `cschess.exe`): board, clocks, move list, eight levels, taking back, both sides or two players, games
  as PGN, the clipboard. Karl is a process of its own behind it.
- **Karl listens while it thinks** (`uci/input.c`): `stop` ends a search, `isready` is answered, and `go infinite` thinks until it is
  asked for its move. The nodes of a search with a limit are the same.
- **A network evaluates** (`net/`): 768 inputs, 16 sums a side, whole numbers, trained on 200,000 games of Karl against itself with
  Karl's own scores. Against its own previous version, at equal clocks on the project's own model of the Pentium Pro and
  not a rating: 5,200 games, score 0.755, +196 Elo [+187, +205]; planned as at most 20,000 pairs and decided at the first look.
  Against Willi III.2 with twice the nodes it scored 1,476
  points of 2,000, the version before it 1,025. Karl now searches a tree of its own: `bench 8` 326,720 nodes, signature 32104137. `make NET=` builds
  the evaluation before it, with Willi III.3's nodes. The UCI options of the terms that the network replaced are gone.
- **Won endings against a bare king are won.** Played from 719 positions with the pawn on the seventh rank, at 30,000 nodes a move, two ended
  in a draw by the fifty-move rule: Karl's own evaluation, which it keeps for a bare king, put the pawn above the queen
  and hardly asked the king to come nearer. Both are changed (`net/net.c`), and `tests/endings.py` plays such endings. Of
  the 24 bench lines only two that search far more nodes than the program does by itself meet a bare king and change.
- **Own sources.** The C, the UCI program and the tests are in this folder; Willi's 68000 routines and the settings for
  other machines are left out. The same nodes.
- **Assembly for the Pentium Pro** (`p6/`): the exchange evaluation, the test for attacked pieces, the attack test, the
  captures and the move generator, make and unmake, the tests for checks and legality, the evaluation's common
  way. The same nodes. Each routine has its C twin beside it in a check build, and faults planted in it are found.
- **Piece lists by kind.** A word a kind holds the list slots of its pieces, so that captures, pawns and threatened
  pieces are gone through kind by kind. The order inside a kind is the old one, and the nodes are the same.
- **The quiescence search's next capture** is looked for when it is wanted, without jumps, instead of sorting them all
  first. The same order and nodes.
- **The quiescence search in assembly** (`p6/qsearch.S`), with its probe and store of the hash table, and the legality of a
  move out of check. The table's entry is asked for before the network's step, whose time covers the wait for memory.
  5 % fewer clocks a node on both models; the same nodes, compared one by one.
- **The main search's choice of moves.** The quiet moves are put in order in assembly (`p6/picker.S`), each as one word of
  score and place; the search is compiled a second time with the build's own options as constants; a capture's exchange
  is calculated when its turn comes, not for all of them first. 11 % fewer clocks a node on both models; the
  same nodes with every option.
- **C arranged for the Pentium Pro.** The pawn table keeps the king shield and the kings' distances to passed pawns for
  the kings that asked last; pawns are gathered as sets of ranks; the rook and bishop-pair terms are computed without
  branches; one table tells which piece reaches the king. The same values and nodes.
- **A clock model** (`tools/p6sim.c`), after Intel's optimisation manual and published measurements. It shows where time
  goes and compares versions of a routine; it has not been compared with a real Pentium Pro.
