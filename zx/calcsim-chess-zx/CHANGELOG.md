# Changelog

## 2027 RC4, 30 Dec 2026: release candidate for the 48K, engine Xaver V NNUE 16

The 48K tape `../images/calcsim-chess-zx-2027-rc4.tap` (sha256 105c8c39cfd8...) takes the place of 2027 RC3. The 48K tape 2026.5, the
Interface 2 cartridge and the 128K tapes 2027 RC1 and 2026.6 stay as they are. The released tape is the tape of the match below, byte for byte.

- **What is new against RC3: only the network.** It went on learning; its size stays, 16 sums for each side. Beside its numbers only the name on the title page and two checksums differ. Search, clock, levels and keys are RC3's.
- **What the lesson gave in the project's own trial:** 9.3 Elo over RC3 [+7.8, +10.8], in 80,000 pairs of games of the engine's C model against itself. That is no measure of a gain against another program.
- **What is as before:** keys, screen, board, the eleven levels, take-back, set-up and hints. No opening book.
- **Against Quirkafleeg ZX 48K 3.3:** ahead in this match: 59.65 % of 3,000 games (+1,541 =497 -962), 95 % interval 58.05 to 61.25 %, Elo +68 [+56, +80]. The match was registered before the first game with 3,000 games: AVG10 on both, 1,500 openings of 12 half-moves with both colours, Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off, on emulated Spectrums. The openings are made ones, which the project's programs had not played before: eight half-moves from a free book and four more, each drawn from good moves. They are balanced positions, not openings that people usually play. By a rule written down before the match, a search for older games of the project went on for three hours after the last game; none of the 1,500 openings had to be left out. A wider count, told beside the score, also leaves out 14 openings that meet an older game or a list of openings of any program after nine or ten half-moves; it gives 59.76 % of 2,972 games [58.15, 61.36]. A game that stopped at Quirkafleeg's own limit of 250 half-moves was judged at its last position by Stockfish 19, by a rule fixed before the match. There were 146 such games: 6 judged for CalcSim Chess, 104 level, 36 for Quirkafleeg; without them the score would be 60.67 % of 2,854 games. No game was lost on time. Mean time a move: CalcSim Chess 9.49 seconds, Quirkafleeg 10.36; the longest move of CalcSim Chess took 21.56 seconds, its highest mean of a game was 11.20. The openings of the match of 2027 RC3 were of another kind, so the two scores can't be compared. All games: https://challenge.calcsim.de/?match=1133803296
- **Where the network comes from.** It is RC3's network, taught further. Half of what this lesson used were 16,856,126 positions: 8,237,703 of the stock that taught the networks of RC1 and RC3, and 8,618,423 new ones from games of the project's model of its program for the ZX Spectrum 128K; 961,870 of all of them (5.7 %) are positions which searches of that program asked about. The other half were 3,186,876 positions which searches of the 48K's own two networks before it asked about. Stockfish 19 alone scored the positions of this lesson. RC1's network, where the line begins, learnt from 8,281,646 positions; about 5.3 % of them came from games with Quirkafleeg, none of them against 3.2 or 3.3, and 2.3 % from games with other programs. The new positions hold none from a game with Quirkafleeg. Stockfish 19 and Rebel 17 scored RC1's positions; both were run as separate programs. No code and no network of another program was used, and none is on the tape.
- **What isn't as wished**
  - **New Game doesn't start as after loading.** The program keeps its table of positions and what its search has learned about moves. After another board and New Game, 152 of 200 test boards were searched otherwise than on a freshly loaded tape. It is no fault in the rules of play, and in the match every game began on a freshly loaded tape. For a clean start, load the tape again.
  - **Bishops all on squares of one colour aren't called a draw** when there are two or more of them on one side, though nobody can mate. The game goes on until a repetition or the fifty-move rule ends it.
  - **Keys pressed while the program thinks are not shown, but carried out after its move.** A move typed then and ENTER is played at once, N and ENTER start a new game. Please type only when the program has moved. SPACE alone is meant for that time: it ends the search.
  - **These three are to be cured in the next version.**
  - **King, bishop and knight against a king** is seldom won: 25 of 400 won positions at 3,000 positions a move, as many as with RC3; the others were drawn. The gate asked for 4 of 40 and got 3. The network isn't asked in this ending. Queen, rook and two bishops against a king were mated in 40 of 40 each.
  - **Boards with two queens on each side:** a sum of the network can overflow there. The bar was "at no position"; it was missed, with 2 of 227,399 positions of the search. On 1 of 2,612 such boards it changed the chosen move; both moves mate. On 200 test boards, 26 of them filled with promoted men to break the sums, it happened far more often: at 94,759 of 3,556,974 positions of the search. On boards taken from games it happened at none of 276,550 positions.
  - **Late play at G/5 is weak:** with little time left the search looks about one move ahead.
  - **Two limits of the clock and of INFIN,** as in RC3: at INFIN the engine moves by itself after 655 seconds, and the clocks show the hours with one digit only.
  - **Not measured in games against other programs:** every level but AVG10, and any challenger but Quirkafleeg ZX 48K 3.3.
  - **Never run on a real Spectrum.** Every check ran on the project's emulated machine.
- **Gates on these bytes**
  - **Engine against its C model:** every finished search equal, at fixed depths and in whole games; eight of eight planted faults were found.
  - **Time:** at AVG10, 5 s, 30 s, 60 s and 3 minutes the mean of the moves at full time lies within 6.7 % of the level's name (AVG10: 3.2 %). On four sets of starts with every move driven to its limit, the highest mean of a game was 10.88 seconds and the longest move 11.2 seconds. An old rule of the clock, planted as a fault, was found on one of the two sets meant to show it. A late stop, also planted, was found only when the test was repeated: the first time a helper program had not started.
  - **Long games at G/5 and G/10:** 99 test games, none lost on time; the longest had 153 moves a side. 21 of them began late with nothing but the reserve on both clocks; the least time left was 14.5 seconds.
  - **Tape and program:** eight checks of the finished tape, the keys, all eleven levels, searches stopped by key and by clock without a wrong move.

## 2027 RC1 for the 128K, 30 Dec 2026: release candidate, engine Xaver V NNUE 32

The 128K tape `../images/calcsim-chess-zx128-2027-rc1.tap` (sha256 a725cf612d40...) stands beside 2026.6. The 48K tapes and the Interface 2
cartridge stay as they are. The released tape is the tape of the match below, byte for byte.

- **What is new against 2026.6**
  - **A larger network.** Still 32 sums for each side, but each side sees the board mirrored, so that its king stands on files a to d, and there is a second set of weights for a king who has left his first two ranks. The weights fill three RAM banks (48 KB) instead of two.
  - **Later moves are asked first.** Most later moves at the root are first only tested against the best one so far, and many quiet moves whose position ends the search at once are never made on the board.
  - **Search numbers fitted by games,** in two sets, one for the full middle game, by games of the engine's C model against itself.
  - **Less work beside the search.** While the engine thinks, the frame interrupt does only what is needed, and only squares that changed are drawn anew.
  - **The clock of the 48K's release candidates.** A clearly won or lost game gets a quarter of the usual time while a pawn is on the board, and a move shortened that way books no saving. The account of the average levels counts what a move costs outside the search.
  - **Timed games.** At G/60, G/10 and G/5 five eighths of a second stay back for every move the game can still have, and 12.5 seconds more.
  - **Mates are told from material.** With several queens on the board, a large advantage could be shown as a mate. That is cured.
- **What gave way:** the transposition table has one RAM bank instead of two.
- **What is as before:** keys, screen, board, analysis strip, the eleven levels, take-back, set-up and hints. No opening book.
- **Known limits**
  - **Behind Quirkafleeg 128K 2.1** in the match below.
  - **Single moves can take about 22 seconds at AVG10.** 10 seconds is an average: a move that ends early leaves its time to a later one. The bar for a test that drives every move to its limit was 12.2 seconds. It was missed: one move of four sets of eight games took 20.6 seconds. It kept to its limit; two moves before it a search had seen a mate and ended early.
  - **Rare boards with several promoted pieces can be judged wrongly.** A sum of the network can leave its byte there. The bar was "at no position"; it was missed with three promoted men (3 of 272,020 positions of the search), two queens on each side (2 of 392,109), five queens (3 of 180,748) and a whole army of queens and rooks (60 of 210,695). On boards from games it happened in none of 476,956 positions.
  - **With hardly any time left the program can miss a mate in one** (calcsim #5589).
  - **King, bishop and knight against a king** is seldom won: 3 of 40 won positions at 3,000 positions a move; the others were drawn. Queen, rook and two bishops against a king were mated in 40 of 40 each.
  - **Late play at G/5 is weak:** with little time left the search looks about one move ahead.
  - **Two limits of the clock and of INFIN** (calcsim #4649), as in 2026.6: at INFIN the engine moves by itself after 655 seconds, and the clocks show the hours with one digit only.
  - **Longer loading:** 75,196 bytes instead of 56,907, about eight and a half minutes at the ROM's speed.
  - **Not run on a +2A or +3,** and never on a real Spectrum. Every check ran on the project's emulated Spectrum 128.
  - **Not measured in games against other programs:** every level but AVG10, and any challenger but Quirkafleeg 128K 2.1.
- **Against Quirkafleeg 128K 2.1:** behind in this match: 47.34 % without and 47.45 % with the 307 openings explained below; 95 % intervals 45.54 to 49.14 % in 2,386 games and 45.87 to 49.03 % in 3,000 games. The match was registered before the first game with 3,000 games: AVG10 on both, 1,500 lines of 12 half-moves with both colours (330 played openings and 1,170 made ones), Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off, on emulated Spectrum 128s. By a rule written down before the match, openings that older games of the project's programs had already met are left out. The figures without them: +915 =429 -1,042; with them: +1,155 =537 -1,308. A game that stopped at Quirkafleeg's own limit of 250 half-moves was judged at its last position by Stockfish 19, by a rule fixed before the match; there were 168 such games. No game was lost on time. Mean time a move: CalcSim Chess 9.54 seconds, Quirkafleeg 10.25; the longest move of CalcSim Chess took 21.66 seconds, its highest mean of a game was 11.19. All games: https://challenge.calcsim.de/?match=1225956140
- **Where the network comes from.** It learnt from 10,963,758 positions, in three steps. The first step, on 8,281,646 positions, is the one that also taught the first network of the 48K's 2027 RC1: 83.2 % of them come from games of the project's own programs against themselves and each other, and 2.1 % from this program's own searches. 7.6 % come from games in which other programs played, most of them of the project's ranking: 5.3 % from games with Quirkafleeg, 2.3 % from games with others, among them The Final ChessCard, Colossus Chess, Cyrus and the ChessMachine. Some of these games, 1.4 % of the positions, were between two other programs. The remaining 7.2 % lie one or two random moves beside a game position; from which game was not recorded (shares rounded). Two lessons followed, on 990,480 and 1,691,632 positions from the program's own searches; they are not in these shares. Stockfish 19 and Rebel 17 scored the positions of the first step, Stockfish 19 alone those of the two lessons; both were run as separate programs. In between, the numbers of the network's output were fitted in games of the engine's C model against itself. No code and no network of another program was used, and none is on the tape.
- **Gates on these bytes**
  - **Engine against its C model:** 1,302 searches of whole games at 300, 1,500 and 4,000 positions a move, all equal; searches stopped by key and by clock without a wrong move.
  - **Time:** at AVG10, 5 s, 30 s, 60 s and 3 minutes the mean of the moves at full time lies within 5.3 % of the level's name; the highest mean of a game was 10.92 seconds at AVG10. No move ran more than 26 fiftieths of a second past its limit.
  - **Timed games:** 101 test games at G/5, G/10 and G/60, none lost on time. The longest had 187 moves of the program at G/5, with 30 seconds left. 21 began late with nothing but the reserve on both clocks; the least time left was 18.8 seconds.
  - **Tape and program:** loaded from a cold Spectrum 128 through the menu's Tape Loader and into filled memory; all eleven levels; the keys; the screen after 66 boards drawn anew and 740 looks at the clocks.

## 2027 RC3, 29 Dec 2026: release candidate for the 48K, engine Xaver V NNUE 16

The 48K tape `../images/calcsim-chess-zx-2027-rc3.tap` (sha256 bcb0d3a20f0c...) takes the place of 2027 RC1. The 48K tape 2026.5, the
Interface 2 cartridge and the 128K tape 2026.6 stay as they are.

- **What is new against RC1**
  - **The network had two more lessons,** on positions that the program's own searches ask about. Its size stays: 16 sums for each side.
  - **Quiet checks at the end of a line.** Where RC1 looks at captures alone, the search now also looks at moves that give check without taking anything. A position takes 2.5 % more time for it.
  - **Fewer clocks for a position.** The network's sums are added in larger steps, and code that runs often is shorter. On the same 400 boards a position costs 13,845 T-states, quiet checks included; in RC1 it was 14,101.
  - **More time kept back in timed games.** At G/60, G/10 and G/5 the program keeps 12.5 seconds in reserve, RC1 kept 5. On top of that, as in RC1, half a second stays back for every move the game can still have.
  - **A shortened move no longer counts as saved time.** When a game is clearly won or lost, a move gets a quarter of the usual time. RC1 lent the time saved to later moves. In a test that drives every move to its limit, a move could take 20.9 seconds at AVG10 that way; now the longest takes 11.4. In ordinary games a move can still take up to about twice the level's time when earlier moves ended early: in the match below the longest took 21.5 seconds, with a mean of 9.37.
- **RC2 was not released.** It was a step on the way; what it brought is in RC3.
- **What is as before:** keys, screen, board, the eleven levels, take-back, set-up and hints. No opening book, as in RC1.
- **Against Quirkafleeg ZX 48K 3.3:** ahead in this match: 56.80 % without and 56.83 % with the 59 openings explained below; 95 % intervals 55.18 to 58.42 % in 2,882 games and 55.24 to 58.42 % in 3,000 games. The match was registered before the first game with 3,000 games: AVG10 on both, 1,500 played book lines of 12 half-moves with both colours, Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off, on emulated Spectrums. By a rule written down before the match, 59 openings that had already been seen in older games of the project's programs for other machines (the Amiga, the PC and the Commodore 64) were left out; CalcSim Chess ZX Spectrum 48K had played in none of those games. The figures without them: +1,417 =440 -1,025, Elo +48 [+36, +59]; with them: +1,474 =462 -1,064, Elo +48 [+37, +59]. That these openings fall under the rule was seen only after the last game: it is a decision of the project's own, taken when the interim totals were known, but before anybody had seen a figure for these openings. Where the two scores would give different words, the weaker one is used. A game that stopped at Quirkafleeg's own limit of 250 half-moves was judged at its last position by Stockfish 19, by a rule fixed before the match. Without the 59 openings there were 102 such games: 5 judged for CalcSim Chess, 79 level, 18 for Quirkafleeg; with them 108: 5, 82 and 21. Leaving the judged games out as well, the score would be 57.28 % of 2,780 games. In the 2,882 games the mean time a move was: CalcSim Chess 9.37 seconds, Quirkafleeg 10.38 without its book moves. No game was lost on time.
- **Where the network comes from.** Its network is RC1's with two more lessons, on 1,647,176 and 1,588,697 positions from the program's own searches, scored by Stockfish 19 alone. RC1's network learnt from 8,281,646 positions. 83.2 % of them come from games of the project's own programs against themselves and each other, and 2.1 % from searches of the project's program for the ZX Spectrum 128K. 7.6 % come from games in which other programs played, most of them of the project's ranking: 5.3 % from games with Quirkafleeg, 2.3 % from games with others, among them The Final ChessCard, Colossus Chess, Cyrus and the ChessMachine. Some of these games, 1.4 % of all positions, were between two other programs. The remaining 7.2 % lie one or two random moves beside a game position; from which game was not recorded (shares rounded; the two later lessons are not in these shares). (Corrected on 30 December 2026: before, this text called the 2.1 % the program's own searches.) Stockfish 19 and Rebel 17 scored RC1's positions; both were run as separate programs. No code and no network of another program was used, and none is on the tape.
- **What isn't as wished**
  - **King, bishop and knight against a king:** 25 of 400 won positions were mated at 3,000 positions a move; the others were drawn. Queen, rook and two bishops against a king were mated in 40 of 40 each. With only 250 positions a move, about a second, queen and rook still mate in 40 of 40, two bishops in 34 of 40.
  - **Boards with two queens on each side:** a sum of the network can overflow there. The bar was "at no position"; it was missed, with 4 of 236,280 positions of the search. The search was then run on 3,000 such boards; on the 2,612 where it finished an iteration, no chosen move was changed by it. On 200 test boards, 26 of them filled with promoted men to break the sums, it happened far more often: at 76,634 of 3,624,212 positions of the search, and only on boards of those 26. On 100 boards taken from games it happened at none of 274,822 positions. (Corrected on 30 December 2026: before, this text said "two or more queens"; the boards tested had exactly two.)
  - **The steps to this version were tested without the clock's cure:** the programs that judged them, one of them from the project itself, played test games against the engine's C model in a form in which a shortened move still counted as saved time. The tape has the cure.
  - **Late play at G/5 is weak:** with little time left the search looks about one move ahead.
  - **Two limits of the clock and of INFIN**, as in RC1: at INFIN the engine moves by itself after 655 seconds, and the clocks show the hours with one digit only.
  - **Not measured in games against other programs:** every level but AVG10, and any challenger but Quirkafleeg ZX 48K.
  - **Never run on a real Spectrum.** Every check ran on the project's emulated machine.
- **Gates on these bytes.** The released tape is the tape of the match, byte for byte.
  - **Engine against its C model:** every finished search equal, at fixed depths and in whole games; eight of eight planted faults were found.
  - **Time:** at AVG10, 5 s, 30 s, 60 s and 3 minutes the mean of the moves at full time lies within 3.3 % of the level's name. On four sets of starts with every move driven to its limit, the highest mean of a game was 10.92 seconds and the longest move 11.4 seconds; the old rule, planted, was found.
  - **Long games at G/5 and G/10:** 99 test games, none lost on time. 78 were played from an opening on; two of them went past move 150, the longest with 171 moves. 21 began at move 130 with nothing but the reserve on both clocks; the least time left was 13.7 seconds.
  - **Tape and program:** eight checks of the finished tape, the keys, all eleven levels, searches stopped by key and by clock without a wrong move.

## 2027 RC1, 28 Dec 2026: release candidate for the 48K, with the engine Xaver V NNUE 16 and its neural network

The 48K tape `../images/calcsim-chess-zx-2027-rc1.tap` (sha256 b523708a0928...) is a release candidate. The 48K tape 2026.5, the
Interface 2 cartridge and the 128K tape 2026.6 stay as they are.

- **What is new against 2026.5**
  - **A neural network in 48 KB.** It takes the place of the piece-square tables and the other hand-set terms of 2026.5. A king alone against mating material, and king and pawn against king, are still judged by rule.
  - **Later moves are asked first.** Most later moves at the root are first only tested against the best one so far, and many quiet moves whose position ends the search at once are never made on the board.
  - **Search numbers fitted by games.** The margins and reductions of the search were set together, by games of the engine's C model against itself.
  - **Time where it is needed.** When the game has been clearly won or lost for two moves, a move gets a quarter of the usual time while a pawn is on the board. The other moves get 3.5 % more. So the mean of a whole game can lie below the level's name.
  - **A firm limit for the mean of a game.** The time account now also counts what a move costs outside the search. It is meant to keep the mean of every game below 17/15 of the level, 11.33 seconds at AVG10. In the clock gate the highest mean of a game was 10.67 seconds, in the match 11.31.
  - **Mates are told from material.** With several queens on the board, a large advantage could be shown as a mate. That is cured.
- **Cured: long games lost on time.** At the levels G/60, G/10 and G/5 a move never got less than one second, however little time was left. In long test games at G/5 **the released 2026.5 lost 2 of 6 on time**, after 94 to 98 of its moves. The program now keeps half a second back for every move the game can still have and shares out the rest. In 78 test games of this version and of the match's tape none was lost on time: 52 at G/5 and 26 at G/10, 64 of them against itself with both clocks running. Most ended before move 100. Six went past it, and only one went past move 150: 168 moves a side at G/5, with 13 seconds left. In that game the search was only about one ply deep from move 100 on, so late play at G/5 is weak.
- **Against Quirkafleeg ZX 48K 3.2:** ahead in this match: 56.0 % (+483 =154 -363; 95 % interval 53.2 to 58.8 %) in 1,000 games, registered before the first game: AVG10 on both, 500 played book lines of 12 half-moves with both colours, Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off, two emulated Spectrums. A game that stopped at Quirkafleeg's own limit of 250 half-moves was judged at its last position by Stockfish 19, by a rule fixed before the match. There were 45 such games: 6 judged for CalcSim Chess, 33 level, 6 for Quirkafleeg. Without them the score is 56.3 % of 955. Mean time a move: CalcSim Chess 9.45 seconds, Quirkafleeg 10.58 without its book moves.
- **Practice games before it, not counted.** The network's output was fitted by games, and two lengths of that step were built. An earlier test tape with the full step scored 57.5 % [51.5, 63.5] in 200 games against Quirkafleeg ZX 48K 3.2, on other lines. This version carries the half step: a rule written before those games had chosen it. In 10,000 pairs of games of the engine's model the two were level. No game against Quirkafleeg chose between them, and before the match this version played only three against it, which check that the hosts give equal games.
- **Where the network comes from.** Its network learnt from 8,281,646 positions. 83.2 % come from games of the project's own programs against themselves and each other, and 2.1 % from searches of the project's program for the ZX Spectrum 128K. 7.6 % come from games in which other programs played, most of them of the project's ranking: 5.3 % from games with Quirkafleeg, 2.3 % from games with others, among them The Final ChessCard, Colossus Chess, Cyrus and the ChessMachine. Some of these games, 1.4 % of all positions, were between two other programs. The remaining 7.2 % lie one or two random moves beside a game position; from which game was not recorded (shares rounded). (Corrected on 29 December 2026: the first text said 5.6 % for Quirkafleeg and did not name the other programs; and on 30 December 2026: before, this text called the 2.1 % the program's own searches.) Stockfish 19 and Rebel 17 scored the positions, both run as separate programs. The numbers of its output were then fitted in games of the engine's C model against itself. No code and no network of another program was used, and none is on the tape.
- **What is as before:** keys, screen, board, the eleven levels, take-back, set-up and hints.
- **Known limits**
  - **King, bishop and knight against a king** is seldom won against the best defence: 4 of 40 won positions on this tape's engine at 3,000 nodes a move. Queen, rook and two bishops against a king were mated in 40 of 40 each.
  - **No opening book,** as in 2026.5 on the 48K.
  - **Longer loading:** 36,980 bytes instead of 22,414. At the ROM's speed that is about 3.9 minutes, reckoned from the tape's data.
  - **Decided games:** a clearly lost or won position is thought over for less time, by design.
  - **Two limits of the clock and of INFIN** (calcsim #4649), as in 2026.5: at INFIN the engine moves by itself after 655 seconds, and the clocks show the hours with one digit only.
  - **Not measured in games against other programs:** every level but AVG10, and any challenger but Quirkafleeg ZX 48K 3.2.
  - **Never run on a real Spectrum.** Every check ran on the project's emulated machine.
- **Gates on these bytes:** The whole gate ran on the tape of the match, whose engine, network, tables and level records are the same bytes: the engine's searches equal to its C model's (2,744, 2,735 and 444 lines compared); no wrong move among the searches stopped by key or by the clock; eight checks of the finished tape; all eleven levels; the clock in whole games at five levels, mean of the moves at full time: 5 s 5.28, 10 s 10.44, 30 s 29.73, 60 s 57.41, 3 min 180.51. On this tape itself: the title and help pages looked at, all eleven levels, and a game of ten moves equal in moves, values, times and nodes.
- **The tape of the match** differs only in the engine's name on the screen. Its title page says "Xaver V NN16", this one "Xaver V NNUE 16". Between the two files 16 bytes differ: the name's text (13), the address of that text in the title page's code (2) and the tape block's checksum (1). Engine, network, tables and level records are the same bytes.

## 2026.6, 25 Dec 2026: the 128K tape, with the engine Xaver V NN32 and its neural network

The 128K tape `../images/calcsim-chess-zx128-2026.6.tap` (sha256 1917a066d12f...) replaces 2026.5. The 48K tape and the
Interface 2 cartridge stay 2026.5. Keys, levels, board and analysis strip are 2026.5's.

- **Engine Xaver V NN32.** A small neural network judges the positions in place of the piece-square tables and the other
  hand-set terms. NN32 stands for its 32 sums for each side. The network takes RAM banks 1
  and 3 (32 KB), and 2,048 values already computed are kept in bank 7. The search, the transposition table and the time
  manager are 2026.5's. A king alone against mating material is still judged by rule.
- **Where the network comes from.** It was trained on positions labelled by **Stockfish 19** and **Rebel 17**, both run
  as separate programs. The network learned from 7,360,645 positions; 184,472 more only checked the training. They come
  from games of the project's engines against themselves and each other and from games in which another program played,
  most of them of the project's ranking. At least 473,361 of the positions it learned from (6.4 per cent) were taken
  from games in which another program played: at least 315,627 of these from games of Quirkafleeg, and at least 112,174
  from games between two other programs, some of them with Quirkafleeg. A further 593,653 (8.1 per cent) lie one or two
  random moves beside a game position; from which game was not recorded. (Corrected on 29 December 2026: before, this
  entry did not name the ranking games, the games between two other programs or the positions beside games.) No code and
  no network of another program was used, and none is in this one.
  The network file is `../../xaver/engine/data/zx128-net32.zn`, under the MIT License.
- **Strength against Quirkafleeg 128K 1.2**, registered before the first game: **70.6 % of 977 scored games (+649 =82 -246)**, 95 %
  interval 67.7 to 73.1 %, over the 477 lines with both games scored. Both programs as shipped, Quirkafleeg with its own
  opening book, CalcSim Chess without one, pondering off, AVG10 on both, two emulated ZX Spectrum 128s, 500 opening lines of
  12 half-moves with both colours. 23 of the 1,000 games stopped at Quirkafleeg's limit of 250 half-moves and were not scored;
  CalcSim Chess was ahead in material in 14 of them, level in 1 and behind in 8. With each counted as a draw the score is 70.2 %.
  None of the 500 lines starts from a position in the network's training data; in 3 the position one half-move before the start is there with the
  colours exchanged, and without them it is 70.5 % of 971 games, 67.6 to 73.0 %.
  The tape that played (sha256 a88b32bc8213...) differs from the released one in the title page only, which then said "Xaver V":
  12 bytes there and the addresses of two calls. Engine, network and store are the same bytes; in 20 of the match's games, replayed with the
  recorded replies, the released tape made the recorded move 1,097 times in 1,098. The tape that played makes the one other move too
  when the first key comes 0.007 s later.
  2026.5 scored 59.2 % on other lines (its interval: over the 459
  lines with both games scored); the difference between the two matches is not a measured gain.
- **Strength against 2026.5**, engine against engine on the emulated machine, 10 s a move, no book: 65.1 % of 500 games (+303 =45 -152),
  +108.3 Elo, 95 % interval +78.5 to +139.8. This engine did not have the store in bank 7 yet; it searches the same trees in
  slightly more time. Three of the 250 opening lines start from, or one half-move after, a position the network was trained on; without them it is
  64.9 % of 494 games, +106.6 Elo, +76.7 to +138.2. Without two more, whose position is there with the colours exchanged, it is
  65.1 % of 490 games, +108.3 Elo, +78.3 to +140.0. It is self-play, which says little about other opponents.
- **Known weakness: men still at home.** The network was trained on few positions in which one side is far ahead while most men
  stand on their first squares, and it values such men too low there. With White to move in
  `rnbqkbnr/P1ppppp1/8/7p/8/8/1PPPPPPP/RNBQKBNR` the engine plays Nc3 instead of a7xb8=Q, up to 20,000 nodes; 2026.5 takes the
  knight within 300. A second network, trained against this, was right there but not shown stronger in games: 49.4 % of 4,000
  against this one at 10 s a move, -4.4 Elo [-14.3, +5.5]. So this one stays.
- **End games.** King and queen, king and rook, and king and two bishops against a king were mated in 40 of 40 positions each. King, bishop and
  knight against a king was mated in 1 of 40 (2026.5's evaluation: 3 of 40): the program does not know this mate. In won pawn and rook
  endings it won 52 of 60 with rook and pawn against rook, 56 of 60 with pawn against pawn and 58 of 60 with two pawns against one;
  2026.5's evaluation won 53, 59 and 58.
- **Fewer nodes, longer loading.** A node takes 13,099 T-states on 149 positions from games (3,000 nodes each), against 10,248 for 2026.5
  there. The tape has 56.9 KB instead of 32.9 KB and takes about six minutes at the ROM's speed. Its last three blocks have
  no headers: the program loads them itself.
- **Not measured:** other time controls; other opponents; a real Spectrum. Every test ran in emulation.
- **Gates on these bytes:** the trees of the network's reference model on 149 positions and 8 deep ones, node for node; stops at every step of the
  search's set-up (3,030 by key, 410 by the clock, all right); the same search from memory filled at random as from empty memory;
  the table's banks filled before loading; the network's banks as built after loading; pictures after every kind of move; 2,220 command
  lines in finished games, 64 early shift releases, 20 overlapping pairs and 17 moves typed with such a pair; every key given to the repetition
  test right and no repetition missed in 24 searches of 1,024 nodes, half with each colour to move.

## 2026.5, 25 Dec 2026: the same chess in less time, on both tapes and the cartridge

The images `../images/calcsim-chess-zx-2026.5.tap` (48K, sha256 0d3852d75509...), `calcsim-chess-zx128-2026.5.tap` (128K,
8533cccba2e2...) and `calcsim-chess-zx-2026.5.rom` (Interface 2 cartridge, 0f00baa21cd5...). Levels, keys, screen and program are
2026.4's; the engine is Xaver IV with shorter ways to the same tree.

- **Faster, with the same trees.** From empty memory the engine searches 2026.4's trees, move for move and node for
  node. The 128K's takes 9.7 % fewer T-states a node on 1,000 positions from games (2,048 nodes a position, the engine
  alone); the 48K's 9.1 % fewer. The time goes out of many small places: king moves are tested before they are made, a
  move that leaves a check standing is dropped by two look-ups, a position is valued once, the exchange on a square ends
  at the first bound that decides it, and the attack test and the walks along a rank run without a call.
- **Fixed on the 48K tape and the cartridge: the 40th half-move below the root** (calcsim #5127). The undo record of a
  move at that depth lay on the first 14 bytes of the code that shows the expected line. No search from a real position
  was seen to reach it. The 128K keeps these records elsewhere and never had the fault.
- **Strength, 128K.** 1,000 games registered before the first one, against Quirkafleeg 128K 1.2 (both programs as
  shipped, Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off, AVG10 on both, two emulated
  ZX Spectrum 128s): 59.2 % of 959 scored games (+498 =140 -321), 95 % interval 55.6 to 61.5 %. 41 games stopped at
  Quirkafleeg's limit of 250 half-moves and were not scored. On the lines scored in both matches it scored 3.9 percentage points more than
  2026.4, 95 % interval 0.5 to 7.3 points. The tape played was this one but for the release number on its title page.
- **Not measured:** the strength of the 48K tape 2026.5; a real Spectrum. Every test ran in emulation.
- **Gates on these bytes:** the trees of 2026.4 on 36 + 1,000 positions, on both machines; a stop at every instant of the
  search's set-up on the 48K (2,705 by key, 205 by the clock, all right); the 48K tape and the cartridge started from
  memory filled at random (8 fills each), and the 128K tape's searches from filled memory as from empty memory; all
  3,670,016 table hints on the 48K, none leading out of the engine; the byte of calcsim #4557 at each of its 256 values;
  pictures after 15 typed games, 2,220 command lines in finished games, 64 early shift releases, 20 overlapping pairs and
  17 moves typed with such a pair, on each machine; three whole games typed by hand rules, 48K and cartridge against the
  128K, to mate. The 48K program's stack used 56 of its 80 bytes at most.

## 2026.4, 23 Dec 2026: the 128K tape, with the cure of calcsim #4710

The 128K tape `../images/calcsim-chess-zx128-2026.4.tap` (sha256 20353537f0ee...) replaces 2026.3. It carries the 48K
tape's key repair (calcsim #4611, below) and the engine `zx128ive.bin`, Xaver IV's 128K build with one change
(`-DFTTE=1`). Levels, keys, board and analysis strip are 2026.3's.

- **Fixed: bytes left in the table's banks could steer the search** (calcsim #4710). At the start the 128K's engine
  empties only the depth bytes of its table in banks 4 and 6, and its lookup compared a slot's check bytes before its
  depth: a slot never stored, but holding bytes an earlier program left there, could match a position, and its move was
  tried first. The searched tree and the time to a move changed, and sometimes the move; every move stayed legal.
  `FTTE` reads the depth byte first, and a depth of 0 is an empty slot. The tape 2026.3 keeps the condition.
- **Fixed: every key is taken once** (calcsim #4611), as on the 48K tape 2026.4: a shift let go just before its key, and
  two keys that overlap in fast typing, no longer give an extra or a missing character.
- **Measured on these bytes**, on the emulated Spectrum 128 with its ROMs. With the banks holding a search's own table
  before loading, five positions give the trees and moves of a start in empty memory (2026.3's engine: the tree changed
  in 5 of 5, the move in 1). From empty memory the cured engine searches 2026.3's trees on 36 + 1,000 positions at
  2,048 nodes (56,553 and 1,961,058 nodes), with 0.04 % more T-states.
- **Gates on these bytes:** memory filled at random before loading plays and searches as zeroed memory (the gate's own
  control fails); pictures after every kind of move, 0 remarks; 2,220 command lines of finished games, no search; a
  shift let go early 0 of 64 wrong, overlapping keys 0 of 20, 17 of 17 overlap moves played; a whole game typed by hand
  rules against the 48K tape, 169 plies.
- **Not measured:** the program's stack on the 128K; the strength, against 2026.3 or against another program (2026.3's
  match result stays 2026.3's); a real Spectrum. Every test ran in emulation.

## 2026.4, 20 Dec 2026: the 48K tape, with the engine Xaver IV

The Interface 2 cartridge, `calcsim-chess-zx-2026.4.rom` (03aea982c115...), is a further file of this release since 20 Dec
2026: the same program and engine, byte for byte, with 2026.4 in its title; its gates (random RAM, a typed game, the
stack, the table emptied whole) ran on these bytes. The 128K tape
followed on 23 Dec 2026 (above).

- **Fixed: captures before the first search** (calcsim #4557). The program could overlook captures at its first move when
  memory was not empty at the start, and could refuse a legal capture before it. The engine now clears the byte concerned
  when it starts (`FQS0`).
- **Three corrections.** The fifty-move rule counts inside the search: a position with a half-move clock of 100 is a draw
  unless the side to move is in check (calcsim #4519). King against king, king and one minor piece against king, and king
  and two knights against king are draws in the evaluation (#4520). The guard of the move list asks whether the list of
  the position at hand still fits (#4521).
- **Faster, with the same trees:** 11,703 T-states a node on 1,000 game positions against 12,992 (2,048 nodes a position, the
  engine alone), 9.9 % fewer. A quiet move at the last ply that cannot raise the score is settled without making it on the
  board; a capture's child is checked for check and for its standing score before its search frame is built; the exchange
  on a square ends at the first defender where that decides its sign.
- **Piece tables that know the position's pawn files** (`FRTF`). At the start of each search the rook tables take a bonus
  for files without pawns (28 centipawns) or without pawns of the rook's side (12), and the king tables a penalty for
  missing pawns on the king's file and the two beside it (20 each), in the middle game. The tables keep the files as they
  were at the root. Their gain was measured on the MSX form of the engine; their place in the 48K's is under test.
- **A shorter way past the limit** (`FPOLL`). The engine reads the clock every 32 nodes instead of every 64. The longest time
  between two readings in 1,000 game positions is 0.49 s (2026.3: 0.80 s); with the way out of the search 0.53 s (0.84 s).
- **Room on the 48K.** The engine leaves 370 bytes of its window to the program (2026.3: 562). The opening book's walker and
  the bitbase's probe, which the Spectrum programs never used, are left out of it; the pawn-file code and part of the
  key page stand in their place (`src/textkeys.asm` is new). Keys, screen and levels are unchanged.
- **The 128K tape** was not part of this release; its 2026.4, with the key repair below and the cure of calcsim #4710
  (`FTTE`: an empty slot of the table is never found), followed on 23 Dec 2026 (above).

## 2026.4, continued: every key is taken once (calcsim #4611)

The checks below were made with the key repair on the test images of Xaver III.1 (`zx48t31c.bin`).

- **Fixed: a shift let go before its key was taken as a second key.** An arrow also left a 5, 6, 7 or 8 in the typed line,
  DELETE took two characters and `?` gave "?c".
- **Fixed: keys that overlap in fast typing.** When the second of two keys went up first, the key still held was taken again
  ("e2" became "e2e"), or the second key was missed ("h5" became "h").
- **The cause of both:** the program kept one key, the last found in the matrix, and took every change of it for a new
  key. `KSCAN` (`src/main.asm`) now remembers the eight half-rows and takes a key when its own contact closes. The arrows
  and DELETE repeat as before, while CAPS SHIFT is held with them. 9 bytes more in each program.
- **Checked** on the emulated 48K and 128K, by the screen. Eight keys with a shift, at the board and in the set-up, the shift
  let go 1, 2, 4 and 10 frames before the key: 64 of 64 cases right on each tape (2026.3: 16 of 64). Ten pairs of overlapping
  keys in both orders: 20 of 20 (2026.3: 10 of 20). Held arrows, DELETE and letters, and SPACE in the search: as before.
- **Played:** a whole game on each of the 48K tape, the 128K tape and the cartridge (129 and 148 plies, both to mate), typed
  as a person types: keys rolling and crossing, a shift let go early, DELETE, the last key held for a second and ENTER held
  into the search. Every line right before its ENTER; 2026.2 revision 2 fails at the first crossed pair.
- **In memory that is not empty at the start:** the program on the cartridge and the 48K tape, 8 of 8 random fills each, and
  the 128K tape on four positions play and search as in zeroed memory; older builds with known faults fail the same tests.
- **The 48K's engine gets the cure of #4593 as well** (`-DFTTOB=1`, as the 128K's has it): a leftover entry of the table in
  memory that was not empty at the start cannot lead it to address 0. Four bytes differ; on 1,036 positions moves, scores,
  nodes and T-states are equal. No way into the fault is known on the 48K tape, which clears its whole table at the start.

## 2026.4, measured: the 48K tape and the cartridge

- **Self-play at 30 s a move (AVG30).** The candidate 48K tape a43533bf (this engine before the cure `FTTOB`, the program
  before the key repair) played the unreleased 48K build a4f6f521 (then called 2026.3) over 1,000 pairs of openings, fixed
  before the first game, both colours, on one host; a referee replayed all 2,000 games without a mismatch. One pair is void
  (a game at the record limit of 400 plies), not counted and not replaced. Over the 999 counted pairs: score 0.562 for the
  candidate, +43 Elo, 95 % interval +30 to +56: a gain over 2026.3 at 30 s a move in self-play, which says nothing about its size against another program.
  Scores were seen while the match ran; the sample, the openings, the level and the stopping rule stayed as registered. The
  released tape differs from the candidate by the cure (moves, scores, nodes and T-states equal on 1,036 positions) and the
  key repair.
- **The program's stack** (7FB0h-7FFFh, 80 bytes, the program ending at 7FAFh). Over every gate run of the 48K tape and
  the cartridge (games typed and played, searches, finished games, filled RAM, the 256 values of `QSTG`) the lowest stack
  pointer was 7FC6h, 58 bytes used. From the code (`src/main.asm`, the engine's entries on this stack, the interrupt on
  top; no recursion; computed jumps resolved from their tables) it cannot go below 7FC2h: 62 bytes at most, 18 to spare.
- **The table is emptied whole at the start.** The 48K's table (5B00h-68FFh) is the flat one; bytes planted in it before
  loading were all 0 at the title page, on the tape and on the cartridge.
- **Known point: two limits of the clock and of INFIN** (calcsim #4649), as in 2026.3: at INFIN the engine moves by itself
  after 655 s; the clocks have one digit for the hours, a wrong character from 10 hours on, and the count starts again at
  0 after 18 h 12 min.
- **Not measured:** the strength against another program.

## 2026.3, 20 Dec 2026: the 128K tape, with the engine Xaver IV

The tape `calcsim-chess-zx128-2026.3.tap`, the first release for the ZX Spectrum 128K and +2. The keys, levels and board are
the 48K tape's.

- **The table in two RAM banks:** 32 KB in banks 4 and 6, paged in only inside the table's own routines.
- **The analysis strip** below the board: an evaluation bar with the score, the depth, nodes and seconds, and the moves the
  engine expects. A short tone tells that it has moved.
- **The engine Xaver IV**, new against the Xaver III.1 of CalcSim Chess MSX 2026.6:
  - **Faster, with the same trees:** 13,319 to 11,654 T-states a node on 250 positions from games (12.5 % fewer), contention
    and interrupt counted. Among the steps: a quiet move at the last ply that cannot raise the score is settled without
    making it on the board (`FPMK`); a capture's child is checked for its standing score before its search frame is built
    (`FCH0`); the exchange on a square ends at the first defender where that decides its sign (`FSEEF`); the engine's stack
    lies in memory the ULA does not slow (`FSTK`).
  - **Piece-square tables for the position's pawns and kings** (`FRTB`), filled at the start of each search from table sets
    in RAM bank 3.
  - **Three corrections.** The fifty-move rule counts inside the search: a position with a half-move clock of 100 is a draw
    unless the side to move is in check (calcsim #4519). King against king, king and one minor piece against king, and king
    and two knights against king are draws in the evaluation (#4520). The guard of the move list asks whether the list of the
    position at hand still fits (#4521).
  - **Two corrections for memory that is not empty at the start.** The engine clears the byte that could hide captures
    before its first search (#4557), and a leftover entry of its table no longer leads it to address 0 (#4593).
  - **Not on the Spectrum:** Xaver III.1's avoid list, for which the engine's window has no room, the K+P v K bitbase and the
    opening book.
- **Measured.** Against Quirkafleeg 128K 1.0, 1,000 games at AVG10: 656 of 978 points, +124 Elo, 95 % interval +103 to
  +147. CalcSim Chess ZX Spectrum 128K 2026.3 is stronger than Quirkafleeg 128K 1.0 at 10 s a move under these
  conditions. 22 games stopped at a ply limit were not scored; counted as draws they give +121 (+100 to +142), as losses
  +112 (+91 to +134). Against the project's own previous engine, Xaver III.1 on the same machine (not a released version
  of this program): +77.7 Elo, 95 % interval +64.1 to +91.5 (998 pairs of games, AVG10).
- **Known point: a shift let go before its key is taken as a second key** (calcsim #4611). An arrow then also leaves a 5,
  6, 7 or 8 in the typed line, DELETE takes two characters and `?` gives "?c". No move is made by it; ENTER as a rule answers
  "Not a move or a command" and clears the line. To avoid it, let go of the key first, then the shift. Measured on this tape with
  eight keys at the board and in the set-up: with the shift up 2, 4 or 10 frames early in 48 of 48 cases, with 1 frame in
  none of 16.
- **Known point: keys that overlap in fast typing** (calcsim #4611). When the second of two keys goes up before the first, the
  line can get a character too many or too few: "e2" becomes "e2e", "h5" becomes "h". No move is made by it; ENTER answers
  "Not a move or a command". To avoid it, let go of one key before the next; `0` takes the last character back. Measured on
  this tape: ten pairs of keys, wrong in 10 of 10 cases with the second key up first, in none of 10 with the first key up
  first; 17 moves with such a pair at the end, none played.
- **Two limits of the clock and of INFIN** (calcsim #4649), in both tapes. At INFIN the engine moves by itself after 655 s,
  the end of its time budget. The clocks have one digit for the hours: from 10 hours on a wrong character stands there, and after 18 h 12 min
  the count starts again at 0.
- **The 48K tape stays 2026.2 revision 2.** A 48K tape and an Interface 2 cartridge with Xaver III.1 are built from the same
  source as tests; they call themselves 2026.x and are not released. In them the program's variables moved into the hidden
  rows, its stack is 80 bytes (44 used at most, measured with every command), and the title line and the set-up's FEN writer
  moved into the program (`src/textwarm.asm`).

## 2026.2 revision 2, 20 Dec 2026: the 48K tape, captures before the first search (calcsim #4557)

The tape `calcsim-chess-zx-2026.2-r2.tap`. The engine is 2026.2's byte for byte; the program grows by 4 bytes. The title
still reads "2026.2".

- **Fixed: until the program's first search, captures could be missing from the list of legal moves.** One byte of the
  engine's memory (`QSTG`, C488h, the stage of the move generator) was set only by a search. With any other value than
  0 there, a legal capture was answered "Illegal move" with two players (M) or in a position set up with E, and the
  program's first search from a set-up position did not see its captures. The first search of any kind, a hint
  included, cured it.
  - The 48K's ROM clears the byte at power-on and at a reset, so a tape loaded right after either plays correctly. It
    stays as another program left it when this one is loaded with LOAD "" and no reset between, or after NEW when that
    program had lowered RAMTOP (CLEAR).
  - An ordinary game from the start position is not affected: the program's first reply is a search, and no capture is
    possible before it.
- The program now clears the byte once, after it has started the engine (`src/main.asm`, `START2`).
- **Checked** on the emulated 48K with every byte from 6900h to FF57h random before LOAD "": the tape takes the capture
  that 2026.2 refuses, and in two games against scripted moves (15 and 8 replies) its replies are those of 2026.2.

## 2026.2, 19 Dec 2026: the 48K tape released

The tape `calcsim-chess-zx-2026.2.tap` (retro-software 9b36064). The 128K tape and the Interface 2 cartridge below are
built from the same commit and stay in test: the 128K tape until its self-play test against the 48K tape has a
verdict, the cartridge until the exhibit has its slot (calcsim-native #1048).

- **The engine's transposition table on the 48K** (`xaver/engine`, `-DZXTT=1`): CalcSim Chess C64's 3.5 KB table at
  5B00h-68FFh, node for node the MSX build with the same table on 1,036 test positions; +27.4 Elo [+10.5, +44.4] at
  2,048 nodes a move in self-play against 2026.1's engine on the 48K model (1,030 games).
- **AVG levels as averages:** CalcSim Chess C64's average-time manager (soft and hard limits from a bank of saved
  time); +47.1 Elo [+23.6, +71.0] at 10 s a move against a fixed 10 s limit (self-play, 48K model).
- **The screen:** the program in the upper 17 rows, framed in blue (the rows below hold the variables and the game
  record, unseen): the panel beside the board with the name, clocks, level, sides, the last six moves and two status
  lines; the title and key pages shortened to 17 rows, every key still on the key page; messages shortened.
- The program at 6900h; the title and key pages and the set-up's FEN writer in the engine's free bytes (a third code
  block on the tape).
- Measured at equal time on the 48K model: the table +40.7 Elo [+19.1, +62.7] at 10 s a move (634 games); 2026.2
  against 2026.1 at AVG30 +128.0 [+99.6, +158.1] (400 games); self-play, sequential tests, 95 %.
- **The 128K tape** (`calcsim-chess-zx128-2026.2.tap`, a tape of its own): the engine's 128K build (`MACH 2`) with its
  transposition table in RAM banks 4 and 6 (32 KB; node for node the MSX2 128 KB build on 1,036 test positions); rows
  17-23 an analysis strip (evaluation bar and score, depth, nodes, time, the principal variation); a tone on the AY
  when the engine moves; the record in bank 7, the title and key pages in bank 0; a refusal on a machine without
  paging.
- **The Interface 2 cartridge** (`calcsim-chess-zx-2026.2.rom`, 16 KB): the 48K tape's program and engine
  ZX0-compressed (13,996 bytes) with ZX0's standard decoder and a character set drawn for it. It shows its title
  page 0.7 s after power-on, and its engine is node for node the tape's on 1,036 test positions.
- The title page is drawn before the engine starts (on the 48K about 0.85 s of table building), on the tapes too.

## 2026.1, 19 Dec 2026: the first release

The tape `calcsim-chess-zx-2026.1.tap`: a BASIC loader, the program (6000h) and the engine (8100h).

- **The engine Xaver III**, the engine of CalcSim Chess MSX 2026.5, from the same source (`xaver/engine`) built
  for the Spectrum (`-DMACH=1`: everything 8000h higher, in the uncontended RAM). Without a transposition table, a
  bitbase or a book, as on an MSX with no free memory segment; node for node that MSX build on 1,036 test positions
  at 2,048 nodes and in every port gate.
- **The keys of Quirkafleeg 48K v2.9** (owner's decision, 19 Dec 2026): moves as from and to square, the commands N
  B R S T E H M C F P with ENTER, SPACE to move at once, 0 to delete, its eleven time controls in its order; plus `I`
  (or `?`) for the key page and the cursor keys for moving pieces.
- **The screen:** the board in 16 x 16 squares without attribute clash, the last move, check and cursor marked; both
  clocks; the last ten moves in long algebraic notation; the engine's depth and best move while it thinks.
