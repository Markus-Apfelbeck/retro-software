# Changelog

Release 2026.1 was the first public release of the program; 2026.2 brought the engine LEO VII, 2026.3 LEO VII.1,
2026.4 LEO VII.2; 2026.5 keeps LEO VII.2 and changes how the program uses the disk; 2026.6 brings LEO VII.4 to the
match and bot forms, while the exhibit keeps LEO VII.2; 2026.7 brings LEO VII.5 to the same two forms; 2026.8 brings
LEO VIII, with a neural network, to the match form, and 2026.8.1 to the bot form; 2026.9 brings LEO VIII.1 to the match form, and 2026.9.1 to the bot form; 2026.10 brings LEO VIII.2 to the match form, and 2026.11 LEO VIII.3. The engine went
through six named versions in five days up to 2026.1, LEO I to LEO VI.1; each was a cut of the development line that passed the full set of release tests and went
into the museum's exhibit. The Elo figures are self-play results of sequential probability ratio tests (SPRT) with
their 95 % intervals, each against the version or the reference before it; the time control is 15 s a move unless
stated. `docs/HISTORY.md` tells the story behind them.

## 2026.11, 29 Dec 2026: the match form with the engine LEO VIII.3

The match form as one file, `calcsim-chess-c64-2026.11.prg`, on a play disk, `-2026.11.d64`, and on a tape, `-2026.11.tap`. The files of 2026.10 stay beside them; the bot form stays 2026.9.1's,
the exhibit 2026.5's. A version of repairs: the network and the numbers of the search are those of 2026.10.

- **What is new against 2026.10**
  - **The turn marker after a guessed move.** With pondering on, as delivered, the program thinks about the reply to the move it expects. If that move was typed, the marker `>` stayed beside
    the player's clock until the reply came. Now it moves at once. Checked on 166 guessed moves each on PAL and NTSC, both clock rows compared, without a fault.
  - **A mate in one with little time.** 2026.10 looked for a mate in one with its last seconds only when it already stood clearly won. Now it always looks when the time ends before it has seen two
    half-moves ahead. On 1,617 test boards with a mate in one, on which the other side had been given two queens and a rook more, it plays 1,606 of the mates with .1 to .3 s a move, 2026.10 1,343. A mate given by a line laid open can still be missed.
    The look costs .04 s in the mean. The move pays for it: with under 60 s left on the clock the shortest moves get .08 s less.
  - **Game in 60 min.** 90 seconds are kept back for a long endgame, and the time a move falls by 2.5 %. In 88 test games drawn out on purpose, played before the two last changes (the mate in one and its time), the clock never ran out; without the reserve it ran out in 12 of 88, all beyond move 200.
  - **Passed pawns remembered.** The program keeps the passed pawns of 64 pawn structures instead of looking for them again. The moves at the same depth are the same, in .7 to 3 % less time.
- **Played against 2026.10 to see that nothing is worse.** Games of emulated C64s on opening lines used before, each with both colours, books and pondering off:

  | Level | Games | Score of the new version |
  |---|---|---|
  | game in 5 min, the released file | 500 | 50.90 % [49.10, 52.70] |
  | 15 s a move, before the two last changes | 2,000 | 50.20 % [49.27, 51.15] |
  | game in 5 min, before the two last changes | 500 | 50.90 % [49.30, 52.50] |
  | game in 60 min, before the two last changes | 500 | 49.20 % [45.80, 52.80] |

  95 % intervals. No harm was seen and no gain in strength is claimed; a small loss could hide in these figures. **Two points of the checks of the released file were not met.** It was to lose
  no more games on time than 2026.10. In these 500 games in 5 min 2026.11 lost one on time, at move 153, 2026.10 none. The last two changes touch only moves made when the time is short.
  And it was to overstep the time no more often than 2026.10 on boards with a mate in one to three. With less than one second left, 2026.11 oversteps the time slightly more often than 2026.10 (41 against 33 to 39 of 80 moves).
  With 2, 5 or 20 s left neither version did.
- **Levels and time.** The eight levels of 2026.10. At 15 s a move the mean was 14.71 s in these games, the highest mean of one game 16.73 s and the longest move 32.0 s.
- **The network** is the one of 2026.10. The positions that taught it come only from games of CalcSim's own programs against themselves and each other; none comes from a game against another program.
  In test games against other chess programs, on opening lines used before, it did better than the same network before its fit by games. For the margins of the search, set anew in 2026.10, neither a gain
  nor a loss could be shown in these games, so no gain is claimed for them.
- **The disk** has a name and an ID of its own, LEO VIII.3 and 6B.
- **What is as before:** loading (from power-on the board stands after about 93 s from disk and 10 minutes from tape), the keys, the opening book, hints, taking back, pondering and sound.
- **Known limits**
  - **Very long games in 5 min can still run out of time.** In 500 games 2026.11 lost one on time at move 153, 2026.10 none. In 200 test games kept going on purpose the clock ran out in five, at moves 154 to 158.
  - **Late in a long game a win can still slip away.** At game in 60 min, in test games drawn out beyond move 200, the program with the reserve no longer lost on time, but it kept 34 of 49 won positions, without the reserve 36 of 47,
    and nine of its wins ended in stalemate against two. The numbers are too small to tell which is better.
  - **As in 2026.10:** a mate in two with 5 s or less left is often missed; king, bishop and knight against a king is often not won; the small faults of the move list, the colours between board and border and
    the material lead from 100 on; on made-up boards with many heavy pieces the evaluation can be wrong.
  - **Checked in emulation only,** never on a real C64.
- **Not claimed:** anything about other programs.

## 2026.10, 29 Dec 2026: the match form with the engine LEO VIII.2

The match form as one file, `calcsim-chess-c64-2026.10.prg`, on a play disk, `-2026.10.d64`, and on a tape, `-2026.10.tap`. The files of 2026.9 stay beside
them; the bot form stays 2026.9.1's, the exhibit 2026.5's.

- **What is new against 2026.9**
  - **A larger neural network.** It has 16 sums for each side in place of 8, sees the board mirrored so that its own king always stands on the files e to h, and
    puts every sum through one curve of 33 points.
  - **Fitted by games.** After the training, the network was improved by 600,000 pairs of games of the engine against itself, and then the margins of the search were set the same way.
  - **Time where it is needed.** While a pawn stands on the board, a clearly won game gets a third of the usual time a move and a clearly lost one a quarter. The time saved goes to the other moves.
    So the mean of a whole game can lie below the level's name.
  - **The board in characters** in place of the bitmap, in the same style. The king in check is marked, and the move list, the clocks and the message line are laid out anew.
- **Levels and time.** The eight levels are those of 2026.9. Measured before the last two cures (the guessed move and the mate in one), which leave the levels as they are, PAL and NTSC, from RETURN to the reply on the screen:

  | Level | Mean of the moves | Longest move | Games or moves |
  |---|---|---|---|
  | 5 s a move | 4.6 to 4.8 s | 4.99 s | 242 moves |
  | 15 s a move | 14.95 s PAL, 14.80 s NTSC | 31.98 s | 200 games; highest mean of one game 16.72 s |
  | 60 s a move | 59.6 s PAL, 60.0 s NTSC | 60.14 s | 80 moves |
  | game in 5 min | keeps its time for about 150 moves | | 134 long games; none lost on time up to move 150, 12 after it, the earliest at move 151 |
  | 15 min + 10 s | no loss on time | | 24 games; least time left 10.9 s |
  | game in 60 min | no loss on time | | 5 games; least time left 23.6 s |
  | 40 moves in 2 h | no loss on time | | 4 games, none as long as 80 moves; least time left 144.6 s |

  The eighth level searches to depth 4 and has no clock.
- **Stronger than 2026.9 in self-play.** In a match of whole emulated C64s it scored 1,493 of 2,000 points against 2026.9 (1,383 won, 220 drawn, 397 lost): 74.65 % [72.9, 76.4], +188 Elo
  [+172, +204]. 1,000 opening lines, each with both colours, 15 s a move, PAL, books and pondering off; number of games and rule were fixed beforehand, and no game had a fault. The match was played by the file before the cure of the mate in one (below). 200 of its games, played again with this one, have the same moves and results to the end. It used 14.33 s a move,
  2026.9 14.24 s. Both programs are of one family, and such figures flatter: against other programs a gain is smaller.
- **What the fit of the network brought, tested in self-play of the engine's C model.** The fitted network scored +33.9 Elo [+31.7, +36.1] over the same network before the fit, in 40,000 pairs of games of the
  engine's C model; a second test with another match program gave +31.0 [+26.7, +35.4] in 10,000 pairs. 95 % intervals.
  The margins of the search are set anew as well. In self-play on openings used before they measured +3.7 Elo [+1.5, +5.9] in 36,000 pairs. Games against other programs, read after the release, did
  not show a gain, so none is claimed. (Corrected on 29 December 2026.)
  All three figures, +33.9, +31.0 and +3.7, were measured in the C model, on both sides with a search rule that the released program does not yet contain. (Correction of 30 December 2026.)
- **Where the network comes from.** It learned from the scores of Stockfish 19, run as a program, on positions from games of the project's own engines, and was then
  fitted by games of LEO against itself. No code and no network of another program was read or is in this one. `../../leo/net/CD00A680-ORIGIN.md` tells the steps.
  The network is published under CC BY 4.0, the program under the MIT License.
- **Loading.** The title screen says "LOADING, ABOUT 90 SECONDS ON A 1541", and the player's name is no longer asked: this form has no use for it. In
  emulation the board stands about 91 s after power-on (PAL; NTSC 90 s) from a disk that starts by itself, 2026.9 after 96.9 s, 17 of them the wait for a name.
  The load itself takes about 11 s longer than 2026.9's. From tape the board stands after 10 minutes; the tape has no title screen.
- **The disk** has a name and an ID of its own, LEO VIII.2 and 6A. All C64 disks before had the ID C6, and a drive tells disks apart by it.
- **Keys without a function are silent.** F3, F4, `l` and `s` answered "not yet built" or "no coprocessor"; now nothing happens. Loading and saving a game is
  planned for a later version.
- **Cured**
  - **Long games in 5 minutes.** The program no longer spends its last seconds one at a time. An earlier build with the old rule ran out of time at moves 127 to 147.
  - **Stalemate in the last seconds of a won game.** At game in 5 min, with less than about half a second a move left, the program could end a won game by stalemate, even with
    four queens on the board. It now looks whether its move leaves the other side a legal move, and takes the next best one if not. On 3,000 won
    test boards with almost no time left it gave stalemate 706 times before and 4 times after.
  - **A mate in one with little time.** When the time ends before the program has looked two half-moves ahead and it stands won, it now looks for a mate in one and plays it. On 40 test boards with 5 s or less left it plays the mate on 39 when it already stood won the move before, on 32 when it stood even; 2026.9 on 28.
  - **Many queens.** With seven or more queens against the bare king the program could take a large lead for a mate found, stop thinking at once and give
    stalemate. The limits for a mate now lie further out, and it mates.
  - **Very many queens.** With several queens on each side the list of moves could run past its memory and overwrite a part of the network, which then
    stayed wrong until the program was loaded again. In tests this happened on the C64 only when it was brought about on purpose; the list now stops at its end.
  - **A move the program had guessed** came onto the board only with the reply. With pondering on, as delivered, the program thinks about the reply to the move it expects. If that
    move was then typed, the board stayed as it was for ten seconds and more, and the opening book was not asked. Now the move is on the board at once and "Thinking" stands in the status row, and
    while the book still answers there is no pondering.
- **What is as before:** the keys that have a function, the levels, the opening book, hints, taking back, pondering and sound.
- **Known limits**
  - **Late in a long game a win can still slip away**. The program spends about a thirtieth of its remaining time on each move, so very late moves are searched for a second or less. In
    72 long test games three won ones ended in stalemate because a queen offered for it was taken: two at game in 5 min, one at game in 60 min, at move 161. On the final file one more did, at game in 60 min, at move 83. With so little time a mate in one can still be missed now and then.
  - **Game in 5 min beyond move 150.** One test game had .1 s left at move 150: from move 151 on the clock can run out.
  - **A mate in two with 5 s or less left** is found less often than by 2026.9: on 7 of 20 test boards against 11. 2026.9 thinks longer there and runs out of time earlier.
  - **King, bishop and knight against a king** is often not won: in one test 44 of 100 won positions, in another, against the best defence, 15 of 100. Queen, rook and two bishops mated in 100 of 100 each.
  - **The move list:** a move of six characters other than castling has no gap in front of it (White's from move 100 on: none behind it); after White's castling long with check there is none behind it;
    with six characters on both sides in one row from move 100 on, White's last character is covered; a move of seven characters is cut to six.
  - **The switch of the colours between board and border** comes late now and then, by at most about one screen line, and not while a move is typed.
  - **The material lead** beside the clock has two digits; from 100 on, which takes nine queens and all other pieces, its first one is wrong.
  - **Many heavy pieces.** On made-up boards with many queens a sum of the network can leave its byte inside the search, and the evaluation is then wrong for that line of play. In positions from
    games this was never seen.
  - **Checked in emulation only,** never on a real C64. One of the checks, the engine's moves inside whole games against its moves on its own, ran on PAL only.
- **Not claimed:** anything about other programs.

## 2026.9.1, 26 Dec 2026: the bot form with engine LEO VIII.1 NN8

A release of the bot form only, `calcsim-chess-c64-2026.9.1-bot.prg`: the program that plays online through a relay. The match form, its disk and its
tape stay 2026.9's, the exhibit 2026.5's.

- **Engine LEO VIII.1 NN8,** the engine of 2026.9, in place of LEO VIII: the same moves at the same depth in about 3.6 % less time. Of the avoid list's 17
  moves none is played in 34 tries at 9 and 18 s a move.
- **The status line** no longer keeps saying "Book move" after a new game or a step back or forward, as in 2026.9.
- **Tested,** in emulation: 400 positions, in which it gives the same move, score, depth and number of nodes as LEO VIII.1's engine on its own; repetitions,
  the ends of games and 83 screens (the same as 2026.9's); and four complete games through the bot's client, offline: two at 5 min + 3 s in real time with
  pondering, two at 15 min + 10 s in machine time, all without a fault.
- **Not tested:** its playing strength. The match in which 2026.9 was stronger than 2026.8 was played by the match forms; the bot form has no match of its own.

## 2026.9, 26 Dec 2026: engine LEO VIII.1 NN8 in the match form

A release of the match form only: `calcsim-chess-c64-2026.9.prg`, the same program on a play disk, `-2026.9.d64`, and on a tape,
`-2026.9.tap`. The bot form stayed 2026.8.1's with this release, the exhibit 2026.5's.

- **Engine LEO VIII.1 NN8** (`LV` 81 of `leo/engine`). The network, the evaluation and the search are LEO VIII's: at the same depth it
  gives the same moves. It gets there in about 3.6 % less time (150 positions from middle games 3.57 %, 600 mixed positions 3.56 %,
  positions from lost games 3.60 %, mates 2.67 %).
- **The time saved is used** (`FTSL`). On the average level of 15 s a move the program spends what it saved on earlier moves, and it starts no
  further depth that would mostly be cut off.
- **Repaired:** the status line could go on saying "Book move" after F7 (new game) and after `-` and `+` (one move back or forward) when the
  last move of the game before had come from the opening book and thinking on the opponent's time was switched off (key `p`). It now says "Your move".
  The fault was in 2026.8, too.
- **Stronger than 2026.8.** In 10,000 games between the two released programs 2026.9 scored **51.79 % [50.95, 52.59]** (+4,019 =2,319 −3,662),
  +12.4 Elo [+6.6, +18.0]; 95 % interval, the opening lines drawn again. Emulated PAL C64s in machine time, both at 15 s a move, books and pondering
  off; 5,000 opening lines, each played with both colours. The conditions and the rule were written down before the first game: released at half the points
  or more, called stronger only if the whole interval lies above 50 %. The score was read once, with all games there. 600 of the games were played again
  because the computer that ran them had lost its network before it sent a record; without them the score is 51.84 %. How much of the gain comes from the
  speed and how much from the use of the clock was not measured, nor were other time controls.
- **Measured against Quirkafleeg C64 1.3.1:** a test version that differs from this release only in the status line's correction scored
  54.49 % [53.06, 55.91] in 4,000 games (+1,910 =539 −1,551) under the same conditions. 2026.8 had scored 53.19 % [51.75, 54.65] on other opening lines; the
  two intervals overlap, so this comparison alone does not show a gain.
- `build.sh` builds 2026.9, and from the same sources 2026.8.1, 2026.8 and the older releases, every product byte for byte.

## 2026.8.1, 25 Dec 2026: the bot form with engine LEO VIII NN8

A release of the bot form only, `calcsim-chess-c64-2026.8.1-bot.prg`: the program that plays online through a relay. The match form, its disk and its
tape stay 2026.8's, the exhibit 2026.5's.

- **Engine LEO VIII NN8,** the engine and the network of 2026.8 (`leo/net/README.md`), in place of LEO VII.5. In 400 test positions it gives the same
  move, score, depth and number of nodes as LEO VIII's engine on its own.
- **The avoid list for LEO VIII.** The bot form does not play 17 moves in 17 positions, moves with which the bot lost earlier online games, each of
  them at least two. The positions and moves come from the bot's own lost games on lichess.org and are those of 2026.7. LEO VIII numbers positions in
  another way than LEO VII, so the list was made again for it. Tried at 9 and 18 s a move: none of the 17 moves is played; 2026.8 without the list plays
  the old move in 8 of the 34 tries.
- **Repetitions.** The bot form of 2026.7 could end a game by a fivefold repetition that was not on the board, and its search could overlook a real
  repetition. Both corrections are in this form, as in 2026.8.
- **Pondering** takes the expected reply from the table of positions, as the match form does.
- **Tested:** the 400 positions, repetitions, the ends of games and 83 screens (the same as 2026.8's), and four complete games through the bot's client,
  offline: two at 5 min + 3 s in real time with pondering, two at 15 min + 10 s in machine time, all without a fault.
- **Not tested:** its playing strength against other programs, and what pondering is worth with this engine. No figure of strength is given for this form.

## 2026.8, 25 Dec 2026: engine LEO VIII NN8, with a neural network; one file to load, from disk or tape

A release of the match form with a new engine: `calcsim-chess-c64-2026.8.prg`, the same program on a play disk,
`-2026.8.d64`, and on a tape, `-2026.8.tap`. The museum's exhibit stays on 2026.5 (LEO VII.2) and the bot form on 2026.7
(LEO VII.5).

- **Engine LEO VIII NN8** (`LV` 80 of `leo/engine`; 23-24 Dec). A small neural network judges the position in place of the
  piece-square tables and the other hand-made terms: two views of the board, eight sums each, 6,144 weights of one byte,
  computed by the 6510 itself (`leo/engine/nnet.a`). Passed pawns and the mop-up of LEO VII stay for end games.
  NN8 stands for the network's 8 sums for each side; the panel beside the board has 14 columns and says "CHESS LEO VIII". The
  network's tables take the room of the second table bank, so the transposition table has 512 entries again.
- **Where the network comes from.** It was trained on positions labelled by **Stockfish 19** and **Rebel 17**, both run as programs. Of the 2,717,016 positions it learned from,
  79.1 % come from games of the project's own programs against themselves and each other. 6.5 % come from games in which other programs played, most of them of the project's
  ranking: 4.1 % from games with Quirkafleeg, 2.4 % from games with others, among them The Final ChessCard, Colossus Chess, Cyrus and the ChessMachine. Some of these games, with
  1.7 % of all positions, were between two other programs. The remaining 14.3 % lie one or two random moves beside a game position; from which game was not recorded (shares
  rounded). (Corrected on 29 December 2026.) No code and no network of another program was read or is in this one. The network file, its description and the tool that turns it
  into source are in `leo/net/`, under the MIT License.
- **Faster, the same moves at the same depth.** In this release: the key of a position is no longer kept in the last two
  plies (`FKL`); passed pawns, making and unmaking moves with less work (`FPPX`, `FSMK`); captures that surely lose are
  left out without working through the exchange (`FSURE`); four cells more in zero page (`FZP3`); the network's sums are
  handed on without copying (`FNNT`). Together 2.4 to 4.6 % less time. The steps of the same kind that came
  before them are in it too (`FMIC`, `FZPL`, `FINK`, `FSTP`, `FAQP`, `FVQR`, `FABT`, `FSLP`, `FSEX`, `FSPA`, `FADY` and, in the
  display, `FQIRQ` with `FSPMV`: fewer interrupts and no sprites on the input line while the program thinks).
- **One file, packed.** The program is 26,517 bytes instead of 45,057 and unpacks itself. The board stands about 72
  seconds after the start of loading from disk, and after about 8 minutes from tape.
- **Draws by the rules.** This form now ends a game itself at the fifth repetition and after 75 moves without a capture
  or a pawn move, and "=" claims the third repetition, as in the exhibit.
- **Repaired:** SPACE ("move now") was sometimes not taken (calcsim #5126); "Book move" could stand in the status line at the
  start; after a short game, F6 left lines of the statistics under the move list (calcsim #5141); the bottom border could
  open for a moment while the cursor stood on the board. After the match: LEO's search could
  overlook a draw by repetition, with Black, or with White after an odd number of promotions, because one key
  was read from the BASIC ROM at the start (calcsim #5174; in every version since 2026.1). The announcement of draws was right before, too.
- **Measured in self-play,** 15 s a move, every program paying for its own code, registered before the first game, 95 %
  intervals: LEO VIII's engine before the last speed steps against LEO VII.5 with the earlier ones, 2,000 games:
  52.92 % [50.92, 54.93], +20.3 Elo [+6.4, +34.3].
- **Measured against Quirkafleeg C64 1.3.0** as released, on emulated PAL C64s in machine time, both at 15 s a move, books and
  pondering off. Every opening line, 8 moves a side, was played with both colours; draws by the FIDE rules, and at 400 plies.
  The conditions were written down before the first game, each score was read once, with all games there; no game was
  void. 95 % intervals, the lines drawn again. They hold for these conditions; other time controls were not measured:
  - A first match of 2,000 games, played by the engine before its last finish and without a rule to pass: 52.62 % [50.65, 54.62] (+914 =277 −809).
  - The deciding match, with this program before the last correction (file `9d374bba`), on 2,000 opening lines kept back for it, one attempt, won only if
    the whole interval lies above 50 %: **won, 52.66 % [51.25, 54.11]** in 4,000 games (+1,811 =591 −1,598), +18.5 Elo [+8.7, +28.6].
  - The released file differs from that program by one correction in its start code, ten bytes (see "Repaired"). The two
    then played 200 games (100 opening lines, both colours, 15 s a move, registered before the first game): 53.25 %
    [48.75, 57.75] for the released file (+82 =49 −69). No loss is shown, and no gain either; 200 games cannot show a
    small loss. NN8 was added to the name afterwards, only on the loading screen, in the disk's title and in the texts.
- **Not in this release, and waiting for the next:**
  - a second form of the network, added to the whole hand-made evaluation instead of replacing it. In its own match
    against the same reference it scored 53.87 % [51.85, 55.90], +27.0 Elo [+12.8, +41.2], 2,000 games. The two forms have not
    played each other, and that form had no room yet for all the speed steps;
  - a faster change of the clocks between two moves (`FTSL`);
  - clearing the values of the transposition table when the end-game terms are switched on (calcsim #5135).
- **Tried and left out:** a network trained further on more games (+3.0 Elo [−10.6, +16.5], 2,000 games at equal nodes) and
  searching a node without a table move one ply less deep (+2.9 Elo [−5.9, +12.0], 4,000 games): neither showed a gain.
- **What this form does not have:** no score file after the game, unlike the exhibit; and no loss on time: its clocks run,
  but neither side's flag ends the game.
- `build.sh` builds 2026.8, and from the same sources 2026.7, 2026.6, 2026.5, its held first form, 2026.4 and 2026.3, every
  product byte for byte.

## 2026.7, 22 Dec 2026: engine LEO VII.5 in the match and bot forms; the exhibit keeps LEO VII.2

A release of the match form and the bot form, `calcsim-chess-c64-2026.7-match.prg` and `calcsim-chess-c64-2026.7-bot.prg`,
and of the test core. **The exhibit is unchanged:** the play disk and its PRG are 2026.5's, byte for byte, with LEO VII.2.

- **Engine LEO VII.5** (`LV` 75 of `leo/engine`; 21-22 Dec). The piece-square tables, the piece values and the weights
  of the tables made at the root (`RCSET` 5) were refitted together, by least squares with a ridge towards the old
  values, on 103,847 quiet positions from 4,224 of LEO VII.4's own recorded test games, labelled by Stockfish 19 at
  20,000 nodes. Only data changed: no byte of code and no cycle more.
- **The castled rook** (`FCASR` 1, calcsim #4775). The match and bot forms draw the rook on its new square as soon as
  a side castles. Until now it was missing from their picture until its square was drawn again; the board in memory
  and the game were right. The exhibit has had this since 2026.4.
- **Measured in self-play,** at 2026.6's level and conditions, pre-registered before the first game, 95 % intervals:
  - LEO VII.5 against LEO VII.4: 1,076/1,978 (+855 =442 −681), +30.6 Elo [+17.1, +44.3] at the verdict, after 989 pairs of games
    (SPRT [0, 5], H1), on opening lines no LEO version had played. All 1,472 pairs delivered, reported only:
    +29.8 [+18.6, +41.1]. A test that stops at a lead tends to overstate the gain; the figure over all pairs is
    given beside it for that reason.
  - The screen before it (SPRT [0, 10]) was passed after 784 pairs, +22.4 [+7.3, +37.6].
- **Measured against another program,** as a condition of the release: against the results of earlier games with other
  programs the refit had fitted slightly worse than LEO VII.4 (loss +0.35 %). LEO VII.5 and LEO VII.4 each played 4,000
  games against Willi III.2, the project's 68000 engine, at 3,300 nodes a move, on the same 2,000 opening lines:
  LEO VII.4 scored 2,094.5/4,000 (+1,779 =631 −1,590), LEO VII.5 2,177.5/4,000 (+1,834 =687 −1,479);
  the difference is +14.5 Elo [+1.4, +27.6]. The rule, set before the first game: the interval of the difference must lie above −20 and reach above 0.
  One opponent, from the same project.
- **Checked on the two released forms,** PAL and NTSC: the move list and the memory at power-on as for 2026.6; the
  picture after every kind of move against a full redraw (177 pictures for each form and video standard, all equal; 2026.6's match form, built with another build id, fails this test at each
  castling and nowhere else); the clocks (the match form at 15 s a move, 6 games on each video standard, own
  clock 13.74 s a move on average and 26.28 s at most on PAL, 13.46 s and 20.00 s on NTSC; at 15 min + 10 s, 2 games
  each, no flag; the bot form at 15 s, 2 games each, at most 19.73 s; every game to a FIDE end).
- `build.sh` builds 2026.7, and from the same sources 2026.6's two forms and core (`LV` 74), 2026.5, its held first
  form, 2026.4 and 2026.3, every product byte for byte; the images of 2026.1 to 2026.6 stay in `c64/images/`.

## 2026.6, 21 Dec 2026: engine LEO VII.4 in the match and bot forms; the exhibit keeps LEO VII.2

A release of the match form and the bot form. **The exhibit is unchanged:** the play disk and the exhibit's PRG are
2026.5's, byte for byte, and the exhibit still plays with LEO VII.2. LEO VII.4 does not fit the exhibit's memory: its
code window has 1 byte free, and the score file the exhibit writes reads the move texts whose pages the match and bot
forms give to the second table bank. Making that room is open work (calcsim #4757). The match and bot forms are new images,
`calcsim-chess-c64-2026.6-match.prg` and `calcsim-chess-c64-2026.6-bot.prg`, and the test core is LEO VII.4's.

- **Engine LEO VII.4** (`LV` 74 of `leo/engine`; 20-21 Dec). LEO VII.3, cut on the way and never released, added two
  steps to LEO VII.2; LEO VII.4 adds a third:
  - **Losing captures last** (S1, `FSEEO`): a capture whose exchange loses, by a piece worth more than its victim
    onto a defended square, waits until the quiet moves have been searched, instead of coming before them in the
    order of the victim's value. Code no path of these forms reaches was left out to make the room (`FROOM`); it
    changes no tree.
  - **Twice the transposition table** (S2, `TTNB` 2): 1,024 entries instead of 512. The second bank takes the pages
    of the record's move texts, which now keeps one byte a ply and writes each text from it (`SAN1`), and two pages
    that the key tables no longer need (`ZROOM`: the 64 entries of each of four piece codes that do not exist).
    With it, the table's age is set at the start (`TTG0`), and a table move whose from-square lies off the board is
    no longer read from the board (`FTTSQ`, calcsim #4594).
  - **Piece tables made at the root** (T, `FRCT` 2): before each search the knight's, bishop's, rook's and queen's
    tables of both colours are made anew from what the root's pawns and kings leave each piece: the squares it
    reaches past the pawns, the squares near the enemy king, and outposts. The weights were fitted offline on
    positions from the project's own engines' games. The search reads the tables as before, at no cost a node; the
    game's keys are kept as a ring of 256 positions (`ZGKR`) to free the RAM they take.
  - **The bot form's avoid list** has one entry more (17): 6.Bg5 in a position from which the bot lost two
    games with that move.
- **Measured.** Self-play only, between versions of one engine, both sides at the same level: an average of 1,440
  ticks a move (24 s at 60 Hz), at most 3,600 (60 s) for one, pondering on both sides in lockstep, books off, openings
  of eight moves each played with both colours; games that reach 300 plies count as draws. Pre-registered before the
  first game, pentanomial sequential test (SPRT) on pairs of games, 95 % intervals:
  - LEO VII.4 against LEO VII.3: 696.5/1,228, +47.0 Elo [+29.8, +64.4] at the verdict, after 614 pairs of games
    (SPRT [0, 5], H1). Such figures overstate what holds against other programs; no game against another program
    was played for this release.
- **The bytes.** The match and bot forms are the development tree's builds at 9fae9e3 byte for byte; its core,
  laid out for the test harness, searches the same trees as the core that played the measurement (every line equal
  on the bench at depth 5 and on 918 further gate positions: 150 middle-game positions at depth 5, 600 from
  LEO VII.1's games at depth 4, 83 end-game positions at depth 6 and 49 from lost games at depth 5).
- `build.sh` builds 2026.6, and from the same sources 2026.5 (`LV` 72), the held first form of 2026.5, 2026.4 and
  2026.3, every product byte for byte; the images of 2026.1 to 2026.5 stay in `c64/images/`.

## 2026.5, 21 Dec 2026: the disk (calcsim #4674), engine LEO VII.2 unchanged

A release of the program's disk code only. The engine, the bot and match forms, the loader and the test core are
2026.4's byte for byte (the same build id, 373ca1c); the exhibit and its two overlays change. Every case below was
measured in the project's emulator with a true 1541 (the drive's own 6502 and DOS ROM, the disk as flux), PAL and
NTSC, on the play disk and on copies of it given a fault, and with the disk changed at fixed moments of the save.

- **A load that hung for ever now ends** (calcsim #4674). When a block in the middle or at the end of `CHESS64.SAV`
  or `CHESS64.STA` cannot be read, the KERNAL's `LOAD` asks the drive for the next byte again after every time-out and
  never gives up; only the STOP key ends it, and the program's own interrupt routine, which stands in for the
  KERNAL's while the overlays load, never scanned the keyboard. With the last block of `CHESS64.SAV` unreadable
  2026.4 hung after the game until the machine was reset; the same disk hangs a plain `LOAD"CHESS64.SAV",8,1` in a
  second emulator with Commodore's ROMs and its true-drive emulation, so the KERNAL, not the emulator, is the cause.
  The interrupt routine now presses STOP itself once a time limit has run out: 1,025 to 1,280 of the program's
  raster interrupts, 20.5 to 25.6 s on PAL and 17.1 to 21.3 s on NTSC as a count, longer in practice because the
  KERNAL's serial code holds interrupts off (the hung loads ended 32.0 s after they began on PAL, 27.5 and 27.7 s on
  NTSC). The program then shows its disk note and the game goes on. The longest load of a sound file measured is
  13.3 s on PAL and 13.1 s on NTSC (`CHESS64.STA` from a disk whose BAM block is unreadable, where the drive
  retries), less than half the time the limit took; a load from a sound disk takes 2.2 to 3.1 s between 285 and
  310 rpm. No load the limit could end was found that 2026.4 completed.
- **The disk is checked before every file the save writes, by the drive's own record of a change.** The 1541's DOS
  compares its write-protect sense with the last state at the end of every interrupt and sets a flag (WPSW, $1C) on
  each change; a disk going in or coming out moves its body past the sense and changes it twice. Only the DOS's
  initialisation clears the flag: the automatic one on the next command that names a file, which reads the BAM of
  the disk now in the drive, and "I0". At the start of the score file's work, before the new game file `S-n` is
  opened, before `SCORE.N` is scratched and before it is written again, the program reads the flag ("M-R" of
  $001C, one byte, no disk access). At the start a set flag makes the drive read the BAM of the disk in it ("I0"),
  and an error there ends the save with "disk error"; after that, a flag that differs from the first reading ends
  the save with "disk error", and nothing more is written. In 2026.4 a disk changed between two files of the save
  was taken by the DOS for the one it had read: it wrote the old disk's BAM and directory block over the new disk's,
  and a disk with the same ID lost the entries of its own files. The reads cost 23 ms at the start; the later ones
  wait for the drive's own work and add nothing measurable: the save takes 9.008 s against 2026.4's 9.005 s on PAL
  and 9.008 s on both on NTSC at 300 rpm, and on PAL 9.322 s and 8.686 s at 285 and 310 rpm (2026.4: 9.309 s and
  8.688 s). The overlay `CHESS64.SAV` grows from 658 to 754 bytes of the 768 it may fill, still three blocks.
- **The first form of 2026.5, held.** The form measured first (20-21 Dec, switch `FDSK` 1) sent "I0" before each
  file and compared the disk's name and ID ("M-R" of the BAM's bytes $90-$A3) with the first ones. "I0" itself
  reads the disk for 0.3 s and clears the flag: a disk changed while it read, or in the 0.25-1.05 s between its end
  and the next OPEN, passed the check, and the DOS's automatic initialisation then took the new disk for the file.
  Each check cost about 0.2 s, and the save 0.8 s more than 2026.4's, so every later write moved by as much. It was
  held on 21 Dec 2026 and is not released; `build.sh` rebuilds it byte for byte (`build/fdsk1/`), so that its
  measurements can be repeated on the very disk they used.
- **What no check can catch.** A disk changed while a file of the save is open for writing, from its OPEN to its
  CLOSE, when the drive's light is on: the DOS writes the old disk's BAM and directory at the CLOSE, and nothing the
  program sends before can see the change. As on any 1541, the disk must not be changed while the drive's light is
  on. The same holds while the drive still carries out the scratch of `SCORE.N`, when no file is open but the
  light is still on. Between the flag's last reading and the command that follows it a few milliseconds remain, in
  which the DOS takes a new disk for one it must initialise; the file then goes onto that disk, whole.
- **Measured, 2026.4 against 2026.5** (147 cases each on PAL and on NTSC at 300 rpm, the disk faults and the
  moments of the change as in calcsim #4674; a case counts as harm when the program hung, a disk kept blocks
  allocated to no file or lost blocks still in use, an old file changed or went, a disk not played from got a new or
  changed file, or a file was left open). The moments "n frames into the save" are counted from the save's first
  OPEN in both builds (calcsim #4746: the first count started at a moment that depended on the build's code, 32
  frames later in 2026.4 than in 2026.5, and counted every changed file as a hang):
  - harmed: on PAL 42 of 147 cases on 2026.4 and 20 on 2026.5, on NTSC 45 and 22. In no case does 2026.5 harm a
    disk that 2026.4 left alone; 2026.4 harms a disk that 2026.5 leaves alone in 22 cases on PAL and 23 on NTSC;
  - on the tool as first published, with its moments counted from where it first saw the program in the save's
    code (32 frames apart between the builds), the harmed cases are 48 against 20 on PAL and 46 against 24 on NTSC,
    and 2026.5 harms a disk that 2026.4 left alone in 4 runs: 074, 093 and 097 on PAL, 059 on NTSC, every one with
    the disk changed while `S-2` was open for writing, the drive's light on (the first form: 33 harmed, 7 such
    runs). The tool's fault is calcsim #4746;
  - hangs: 2026.4 hangs in 1 case on PAL and 2 on NTSC (the load of #4674), 2026.5 in none; an old file changed or
    gone: 10 against 9 on PAL, 10 against 10 on NTSC, every one of 2026.5's with the disk changed while the drive's
    light was on;
  - by the phase of the save at the change, harmed of cases, 2026.4 against 2026.5, PAL then NTSC: a file open for
    writing 25 of 65 against 12 of 45, 22 of 65 against 12 of 49; no file open 11 of 39 against 3 of 59, 16 of 43
    against 5 of 59 (2026.5's: the scratch of `SCORE.N`, when the light is on, and a copy whose every block is
    unreadable); the copies with a fault, before the loads, 4 of 20 on both on PAL, 5 against 4 on NTSC; between
    the loads 2 of 11 against 1 on both; after the save no harm on either. The phases are the program's: 2026.5
    opens `SCORE.N` after the scratch, 2026.4 while the drive still scratches, so the same moment can carry another
    name in the two builds while the drive does the same;
  - every 0.2 s of the save (PAL, 61 moments from 0 to 12 s, four kinds of change: taken out, a foreign disk with
    another ID, one with the same ID, a second play disk): 2026.4 harms the disk at 59 of the 244, 2026.5 at 37,
    and at none where 2026.4 does not. By kind, 2026.4 against 2026.5: another ID 11 against 0, the same ID 28
    against 18, a second play disk 20 against 19, taken out 0 and 0. The held first form harmed at 50, 26 of them
    moments at which 2026.4 does not;
  - saves: in 6 cases on PAL and 7 on NTSC 2026.4 saved onto a second play disk put in during the save, and 2026.5
    says "disk error" and writes nothing; the reverse never;
  - a build of 2026.5 with the check switched off, planted as a control, harmed the changed disk in 36 of the 43
    changes between files (a foreign disk or a second play disk) that 2026.5 refuses, among the 136 cases it was
    run on (on PAL the moments of the save and the short gaps between files, on NTSC 30 of the 40 gap cases); over
    those 136 cases the control harms 51 disks and 2026.5 15. The check, not the save's timing, is what spares them.
- **Unchanged:** the program's play, its screens and texts, the score file's format and the statistics.
- `build.sh` builds 2026.5, and from the same sources 2026.4 (`FDSK` 0, the older disk code) and 2026.3 (`LV` 71,
  `FDSK` 0), every product byte for byte; the images of 2026.1 to 2026.4 stay in `c64/images/`.

## 2026.4, 20 Dec 2026: engine LEO VII.2

- **Engine LEO VII.2** (19-20 Dec): LEO VII.1, faster, with three corrections (below). Every speed change alters only
  how many cycles a node takes, never which nodes are searched: the same move, score and node count on the bench and on 918
  further gate positions (150 middle-game positions, 600 positions from LEO VII.1's own games, 83 end-game positions,
  49 positions from lost games), checked for each change and for every form.
  - The capture generator's slot loop unrolled: 16 copies with no count and no end test in the match form, 4 copies in
    the exhibit and the bot.
  - The exchange evaluation's attacker list reads the attack table before the board: a slot whose square no piece of
    any kind could use is rejected after 15 cycles instead of 30.
  - The passed-pawn term scans only the slots that held a pawn at the root, keeps each pawn's file and rank, tests the
    white pawns in the same pass, and lists the passed pawns of the last full test, so that a king move does not test
    every pawn again; the match form reads the king distances from a table.
  - Loop ends as patched immediates, and the hottest cells of the exchange evaluation and the passed-pawn term in
    zero page.
  - Time at fixed depth against LEO VII.1 in the same form (bench, middle game, game positions, end game): match form 3.4,
    3.8, 5.7 and 10.7 % less, bot 2.6, 3.1, 4.6 and 8.5 %, exhibit 2.3, 2.7, 4.1 and 8.0 %, measured before the three
    corrections were added; they take back up to 0.1 %.
  - Measured at the 15 s level (an average of 14.0 s of credit a move, at most 31 s for one), both programs with the
    same emulated time, pondering on, books off, openings from the CC0 ECO list each played with both colours, the
    bot form's engine on both sides, LEO VII.2's with the bot's avoid list; pre-registered, fixed length, 95 %
    intervals. These figures belong to LEO VII.2 without the three corrections, which were added afterwards; 2026.4 as
    released has not been played against 2026.3:
    - against LEO VII.1: 1,039/2,000 (+755 =568 −677), +13.6 Elo [+1.9, +25.2];
    - against LEO VII: 517.5/1,000 (+378 =279 −343), +12.2 Elo [−4.1, +28.5]; the interval holds 0, so no difference
      is shown at this length.
  - Self-play between versions of one engine: LEO VII.2 as a whole gained on LEO VII.1 at equal time; such figures
    overstate what holds against other programs. No game against another program was played for this release.
- **Three corrections.** An independent review of 19 December 2026 found three defects in every released form. Each
  correction changes a search only where the defect could act:
  - **Pondering and repetitions** (calcsim #4516): a search on the opponent's time looked up the game's earlier
    positions one ply off and so could not see a repetition of them; after a correctly guessed reply its move was
    played. On 563 positions from match games that ended by repetition, LEO VII.1's ponder search and its game search
    disagreed on 318; with the correction they agree on all.
  - **The fifty-move rule** (calcsim #4517): the search now scores the hundredth half-move without a capture or a pawn
    move as a draw, unless the side to move is in check, so that a mate on that move still counts.
  - **Dead material** (calcsim #4517): king against king, king and one minor piece against king, and king and two
    knights against king are draws in the evaluation; a bishop alone had been valued at about three pawns.
  - On 1,918 gate positions the move, score and node count are those of the build without the corrections, except on
    22, in each of which a draw by one of the two rules lies inside the search tree: with that one correction switched
    off, the earlier result returns (dead material in 21, the fifty-move rule in 1; the chosen move changes in 6 of
    them, the fifty-move rule's one included): in positions from real games both rules can change the move of a
    fixed-depth search. Both rules are also tested on 19 positions made for them. They cost 41 bytes and up to 0.1 %
    of the time on positions where they change nothing.
  - Measured against LEO VII.2 without them at the 15 s level, pondering on, the match form's engine on both sides,
    pre-registered, fixed length: 2,020/4,000 (+1,465 =1,110 −1,425), +3.5 Elo [−3.6, +10.6]. The interval
    holds 0 and excludes a loss of 10 Elo, the bound set before the match.
- **The castled rook on the screen** (calcsim #4569). In 2026.2 and 2026.3 the rook vanished from the picture when a
  side castled, until the board was next drawn as a whole; the game itself was right. The routine that draws a square
  works in the zero-page cell in which the caller kept the rook's new square. The exhibit now asks for that square
  again; the fix takes the same 19 bytes, so no other byte of the program moves, and the engine is untouched. A new
  release test compares the picture after every move with a full redraw of the same position.
- **The bot's avoid list.** The online bot's form takes 16 moves out of the root list in exactly the 16 positions
  where the bot lost more than one game with that move (44 lost games, of which 28 repeated the first error of an
  earlier one); every other search is unchanged. In 6,698 self-play games it measured −2.7 Elo [−8.0, +2.6], read as no loss by the rule
  registered before the test; it acts only in positions the bot has already lost from, so self-play cannot show a gain.
  The exhibit and the match form do not carry it.
- **Room.** The speed parts need bytes. They come from moves that change no behaviour: the game's cells into the
  unused tail of the killer table, the type-ahead queue into unused engine cells, and the move notation (match form)
  or its parser (exhibit, bot) out of the code window. With them the exhibit unrolls all eight attack rays again and
  the bot the rooks'.
- **Tried and not kept** in this cycle (self-play SPRTs, 6,698 games each): more time in the end game and after a
  change of the best move, −0.5 [−6.2, +5.3]; a different book reply against 1.e4 d5, +1.5 [−5.9, +8.9]. Two loss
  patterns (an early king move, an early queen move) were still being measured when LEO VII.2 was cut, and the test of a
  cheaper passed-pawn term in the quiescence search had not started.
- **Release tests** on the LEO VII.2 play disk, PAL and NTSC, passed: 10 boots each, the evaluation tables at start
  and after a search (byte for byte VII.1's), every key, the reference game, the trays, the 506-ply game, pondering
  with hits and misses, the score file with a full, write-protected or missing disk, the statistics overlay (shown,
  another build's file, no file), the screen borders, and two matches at the 15 s level of 6 games each (3 distinct
  games, each played with both colours), all to a FIDE end: own clock 13.53 s a move on average (PAL), 13.29 s
  (NTSC), at most 31.82 s; in machine time the running mean at most 14.65 s (PAL) and 14.69 s (NTSC).
- **The disk taken out before the last move** (the program then loads its statistics overlay): all eight cases, four
  moments each on PAL and NTSC, end as they should on the exhibit's machine with the 1541 correction of calcsim #4509.
  They pass on the machine without it as well, but only by the timing of this build: the defect lies in that machine
  (without a disk its 1541 stopped reading), and LEO was not changed for it.
- The loader and the score file read "CHESS64 LEO VII.2"; the panel keeps "CHESS64 LEOVII".
- **The source.** LEO VII.2 is version `LV = 72` of LEO's one source, `../../leo/engine`, for the C64 so far; the
  C128, VC 20, PET and NES programs stay at their releases' engines, byte for byte.
- `build.sh` reproduces the play disk `calcsim-chess-c64-2026.4.d64`, the PRG and the other forms byte for byte, and
  from the same sources at `LV` 71 every product of 2026.3; the images of 2026.1 to 2026.3 stay in `c64/images/`.

## Source, 19 Dec 2026 (no new release)

- The engine and the SAN module moved unchanged to `../../leo/engine`, LEO's one source for the C64, C128, VC 20, PET
  and NES programs; the build finds them through ACME's search path. Every product of 2026.3 is byte for byte the
  same, and 2026.2's forms are rebuilt byte for byte from the same tree at LEO VII (LV 70).

## 2026.3, 19 Dec 2026: engine LEO VII.1

- **Engine LEO VII.1** (19 Dec): LEO VII with two corrections, kept for correctness:
  - **The e.p. square** (calcsim #4189): a double pawn step sets the e.p. square, and keys it, only when an enemy
    pawn stands beside the target square. A position repeated after a double step that allowed no e.p. capture is
    then the same position, as the FIDE Laws (9.2.3) count it, in the search's repetition test and in the game's
    threefold count; before, the claim could come one ply late.
  - **Two cells read before they were written** (calcsim #4224): the first iteration of each search read the
    root's depth cell and quiescence-ply cell, which nothing wrote, so their contents came from the load image and
    the power-on RAM. The search now zeroes both at its start, and every machine searches the first iteration as the
    test harness always did. With it, the passed-pawn term kept between positions also records the side to move it
    was made for, which the pawn endings' rule of the square reads.
  - Self-play against LEO VII at 24 s a move, two runs of 6,698 games each with different seeds: −6.5 Elo
    [−12.8, −0.3] and +0.1 [−6.0, +6.1] (95 %). No difference in strength is claimed.
  - Against Quirkafleeg C64 v1.0.4 by Anders Strange (its author's D64), the match form at 15 min + 10 s, both
    programs with their own books and pondering, emulated PAL C64s with a 1541, 300 games from 150 set openings of
    8 moves with colours swapped: 167/300 (+140 =54 −106), +40 Elo [+4, +76] (95 %). One measurement at one time
    control.
    Correction, 20 December 2026: both programs were to think on their opponent's time. A fault in the project's
    match program gave Quirkafleeg only about three quarters of that time (share 0.77; CalcSim Chess 0.99). The
    result favours CalcSim Chess by an unknown amount and does not show which program is stronger. The games
    stay public. Follow-up, 20 December 2026: a repeat of a shorter series with the fault repaired (198 scored
    games of 200, two void, at 15 s per move, LEO VII against Quirkafleeg v1.0.4) scored 0.075 points a game
    less for CalcSim Chess than with the fault (95 % interval: 0.161 less to 0.011 more); this series has not
    been repeated.
- **The forms.** The corrections take 52 bytes, so the exhibit and the match form now unroll ATTKD's rays for the
  rooks only, and the bot form unrolls none: the same search in all three, a little slower. The loader and the
  score file read "CHESS64 LEO VII.1"; the panel keeps "CHESS64 LEOVII", as the point releases kept their panels.
  The match form is the build the 300 games above were played with, with this release's build id.
- **Release tests** on the LEO VII.1 play disk, PAL and NTSC, passed: 10 boots each, the tables at start, every key,
  the reference game, the trays, the 506-ply game, pondering with hits and misses, the score file and statistics
  overlays, also with the disk taken out during the game: the note "insert the CHESS64 disk" at the game's end, then
  F7 a new game, on the museum's emulator (PAL; the exhibit's own Eject). The release first reported that case as a
  hang on PAL; the hang came from the 1541 model of an older test tool, not from the program (calcsim #4449, closed;
  the tool moves to the museum's emulator, calcsim #4452). Passed as well: the screen borders, and the two 6-game matches at the 15 s level, all to a FIDE end: own clock
  13.65 s a move on average (PAL), 13.60 s (NTSC), at most 31.82 s; in machine time the running mean at most
  14.65 s (PAL) and 14.70 s (NTSC).
- `build.sh` reproduces the play disk `calcsim-chess-c64-2026.3.d64`, the PRG and the other forms byte for byte; the
  images of 2026.1 and 2026.2 stay in `c64/images/`.
- The loader's line that ranks the program among the C64's chess programs is unchanged; it is not a measured claim.

## 2026.2, 15 Dec 2026: engine LEO VII

- **Engine LEO VII** (15 Dec): LEO VI.1 with these steps, all in the three forms:
  - kept after a self-play test that gained: the kings' distances to each passed pawn's stop square in the end
    game's passed-pawn term (the defender's king counts twice); no late move reduction for a quiet move that
    threatens a winning capture; the checks of a futile node one ply from the horizon searched;
  - kept after a self-play test that showed no loss: pawn-ending knowledge (in pure king-and-pawn endings the pawn
    count, and the rule of the square for a passed pawn the defending king cannot catch);
  - kept after a check that the search stays the same, node for node: a cache for the passed-pawn term across king
    moves, the attack geometry from one table of the 0x88 board (SATK) in the exchange evaluation and the threat
    test, the exchange evaluation's two most-read cells in zero page, and the late move reductions' table as
    thresholds.
  Measured figures from the release series follow on Thursday.
- **The forms.** The exhibit as before (the books in RAM, the 15 s average level, pondering on at start, no 1541
  co-processor); the panel reads "CHESS64 LEOVII", the loader and the score file "CHESS64 LEO VII". The bot form
  unrolls ATTKD's rays for the rooks only (all eight do not fit beside its code): the same search, a little slower.
  The match form is the frozen LEO VII match build of 15 Dec 2026 (with its build id from this release's commit),
  which also allots its clock differently from move 40 on (the remaining time / 12.8 plus the increment) and keeps
  no 16-bit game keys (the arbiter counts repetitions).
- `build.sh` reproduces the play disk `calcsim-chess-c64-2026.2.d64`, the PRG and the other forms byte for byte; the
  images of 2026.1 stay in `c64/images/`.
- The loader's line that ranks the program among the C64's chess programs is unchanged here; it is not a measured
  claim, and it goes in the next release.

## 2026.1, 13 Dec 2026: the first public release, engine LEO VI.1

- **Engine LEO VI.1** (13 Dec): LEO VI with three changes, together **+13.2 Elo [+4.8, +21.5]** against LEO VI in
  4,332 games at a time control like the match's:
  - the check extension only for a check whose piece the side in check cannot simply win (by exchange), or a
    discovered check;
  - a middle-game penalty for pushing the pawns in front of the castled king (the "ks" table set);
  - the static exchange evaluation through attacker lists built once per call: the same trees, about 3 % less time a
    node.
  The clock, the hint and the statistics' counting moved into a resident block at $8C80 to make room.
- **No 1541 co-processor any more.** The exhibit before LEO VI.1 could load a helper program into the 1541 and serve
  further opening moves from a book on the disk. The new search code needed the room, and the stronger engine was
  chosen over the helper. The opening books in RAM are unchanged; the status row no longer shows "1541", F4 only
  reports that there is no drive helper, and the play disk holds the loader, the program and its two overlays.
- The three forms (exhibit, bot, match) built from one source; `build.sh` reproduces the play disk, the PRG and the
  other forms byte for byte.

## Engine versions within 2026.1

### LEO VI, 12 Dec 2026

- A speed bundle that searches the same trees (a sentinel board and SBX steps for the rays, an inline move pick).
- The program's move time ends when its reply is on the board, not after a captured piece has slid into its tray;
  NTSC machines count the clock at 59.826 frames a second.
- The ponder search takes the expected reply from the transposition table when it holds a legal one: **+18.3 Elo
  [+8.2, +28.5]** in self-play with pondering on.
- Against LEO V.1 in self-play: **+33.0 Elo [+18.9, +47.2]**. In a 100-game rehearsal against Quirkafleeg beta 11
  at 15 min + 10 s it scored 44 of 100.
  Correction, 20 December 2026: both programs were to think on their opponent's time. A fault in the project's
  match program gave Quirkafleeg only about three quarters of that time (share 0.78; CalcSim Chess 0.99). The
  result favours CalcSim Chess by an unknown amount and does not show which program is stronger. The games stay
  public. Follow-up, 20 December 2026: a repeat of a shorter series with the fault repaired (198 scored games
  of 200, two void, at 15 s per move, LEO VII against Quirkafleeg v1.0.4) scored 0.075 points a game less for
  CalcSim Chess than with the fault (95 % interval: 0.161 less to 0.011 more); this series has not been
  repeated.

### LEO V.1, 11 Dec 2026

- The time per move as an average with a bounded debt (the 15 s level: 13.5 s of credit, at most 32 s for one move),
  pondering on by default (**+12.2 Elo [+4.3, +20.2]** with pondering against LEO V), and the increment level
  "15 min + 10 s" on the machine's own clock, tuned for matches under an arbiter.

### LEO V, 11 Dec 2026

- Static exchange evaluation in the capture search: **+35.6 Elo [+20.9, +50.5]** against LEO IV.
- Null-move pruning (R = 2, from depth 2): **+12.9 Elo**; the null move's saved cells on the 6510 stack.
- A stronger mop-up of a lone king (no harm in self-play, faster mates: K+Q in 13 plies instead of 21).
- Speed work that searches the same trees (vertical rays by SBX, LAX in the slot loops).
- The moves appear at once instead of gliding; the bytes went to the engine.

### LEO IV, 11 Dec 2026

- The transposition table uses its corrected bounds at any window, exact entries only at a null window, and keeps a
  replaced entry in its second slot: **+31.6 Elo [+17.8, +45.5]** against LEO III.

### LEO III, 11 Dec 2026

- Texel-tuned tapered evaluation (middle-game and end-game tables blended by the material): **+79.5 Elo
  [+56.5, +103.3]**.
- The aspiration window at the root: **+15.8 Elo [+6.5, +25.1]**.
- Fixed: the transposition table had stored a wrong bound since its first version (the bound came from the wrong
  byte); found when the MSX engine was matched node for node against this one.
- The interface of 10 Dec: the last move and the hint marked on the board, the thinking information, the statistics
  after a game, the player's name and the score file on the play disk. (These were developed as "LEO II", which was
  never released on its own.)

### LEO I, 10 Dec 2026

- A code-efficiency pass that searches the same trees with 27.1 % fewer cycles a node: **+60.3 Elo [+40.6, +80.5]**
  at 15 s.
- The conversion package: the mop-up of a lone king and a pressure against the 50-move rule when ahead (conversion
  suite 45 of 50 won positions won).
- The title screen and boot loader; the clock checked at every node; the 1541 co-processor with the disk book.
- The search as kept from the first two days (9-10 Dec, each step an SPRT at 5 s): repetitions as draws (+28.2),
  quiescence pruning (+37.3), staged move generation (+13.8), reverse futility pruning (+42.2), late-move reductions
  (+45.0), the transposition table (+10.3), and passed pawns, checks at the quiescence frontier, the whole move time
  and the history heuristic together (+27.4).

### B0, 9 Dec 2026

- The first 6510 engine: a native rewrite of CHESS8080-2026 that searches its trees exactly (perft 24 of 24; the
  same move, score and node count on 36 positions at depths 2 and 3, 102,608 nodes).
