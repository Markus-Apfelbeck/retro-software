# A small neural network for an old computer: how it works, how it is taught, how it is tested

*This is the article of the project's News page, with its scripts. [The same as PDF](small-neural-networks.pdf). Text and drawings: CC BY 4.0. Programs: MIT.*

- [1. The number at the end of the search](#1-the-number-at-the-end-of-the-search)
- [2. One position by hand](#2-one-position-by-hand)
- [3. Why it fits a small machine](#3-why-it-fits-a-small-machine)
- [4. Where the weights come from](#4-where-the-weights-come-from)
- [5. Pitfalls, and what each one cost](#5-pitfalls-and-what-each-one-cost)
- [6. Testing](#6-testing)
- [7. Checking](#7-checking)
- [8. Teaching a finished network on](#8-teaching-a-finished-network-on)
- [9. What worked, and what did not](#9-what-worked-and-what-did-not)
- [10. What it takes](#10-what-it-takes)
- [11. The checklist, and how to begin tonight](#11-the-checklist-and-how-to-begin-tonight)
- [12. What should be done differently](#12-what-should-be-done-differently)
- [Ten words](#ten-words)

A chess program of the 1980s judges a position with rules written by hand. A neural network can do that better, even on a ZX Spectrum with 48 KB of memory and a processor that has no instruction for multiplying. This article tells how, from the first addition to a finished file. No knowledge of neural networks is needed; it is enough to know the rules of chess.

Two real networks serve as examples, and both are published: that of [CalcSim Chess ZX Spectrum 48K 2027 RC1](https://github.com/Markus-Apfelbeck/retro-software/releases/tag/zx-calcsim-chess-2027-rc1), 16 sums wide, for the Z80 processor, and that of [Willi V NNUE 96](https://github.com/Markus-Apfelbeck/retro-software/releases/tag/amiga500-calcsim-chess-2027-rc1), 96 sums wide, for the 68000 of the Commodore Amiga 500. What "sums wide" means, part 2 shows.

A later network of the 48K plays in 2027 RC3. That program met another chess program for the same computer, the challenger Quirkafleeg ZX 48K v3.3, and took 56.8 per cent of the points in 3,000 games; 50 would be a tie. [Part 6](#6-testing) tells how the games were counted.

> **If you read only this: five mistakes that cost the most, and how to find each in time**
>
> 1. **The project trusted the training instead of the games.** While a network is taught, the computer prints how far its judgements lie from the teacher's. A smaller number looks like a stronger network, and often it is not. *What helps:* let the old and the new network play each other. No network is chosen because this number is small, and none is thrown away because it is larger. (There is one exception, a rule of caution; [part 8](#8-teaching-a-finished-network-on) names it.)
> 2. **A win against the program's own older version was taken for a win against everybody.** Two versions of one program make the same mistakes. How much of such a gain is left against other programs is not known; the one match that was meant to show it was too short. *What helps:* let programs by other people play against both versions.
> 3. **The test games were played by something other than the program.** They are played on a fast computer by a copy of the program, and once that copy had been built for another network. *What helps:* before every test, replay a known game and compare every move. Then put in a mistake on purpose and see whether the check finds it.
> 4. **A number grew too large on boards with many queens.** The old machine keeps each running total in one byte, which holds only 256 different values. One step too far, and +127 becomes −128: a won position looks lost. *What helps:* try thousands of made-up boards full of queens, and count such cases during the search as well.
> 5. **The test forgot to count some of the time.** A new idea looked better because the copy of the program could work on it for nothing. On the real machine that work takes time. *What helps:* count every clock cycle before the first game, also the cycles for asking a question whose answer is no.
>
> What they cost stands in [part 5](#5-pitfalls-and-what-each-one-cost).

## 1. The number at the end of the search

A chess program does two things. It looks ahead, move by move, and at the end of each line it has to say who stands better. The first is the *search*, the second the *evaluation*. The evaluation gives one number, counted in hundredths of a pawn: +60 means that White is ahead by about six tenths of a pawn. The search compares these numbers and nothing else.

![A small tree. White has three moves, Black has answers to them, and at the ends stand the numbers 40, −35, 15, −5 and 60. Black picks the smaller in each group, White the move whose answer leaves the largest, 60.](figures/01-leaves.svg)

*Fig. 1 — The search looks ahead; at the end of each line the evaluation, here a network, says one number. Thick lines: the best choice of each side.*

Written by hand, an evaluation is a list: a pawn 100, a knight 300, a little more in the centre, a little less for a doubled pawn. Each entry is somebody's opinion, and in the simplest list the entries know nothing of each other. A knight on f5 is good, but it is very good if the black king stands on g8 and the queen can join in. By hand such combinations can be written as well, one by one. A network finds them by itself. It is also a list of numbers, only that nobody has written them. They were found by comparing millions of positions with a judgement that was already there.

**The network replaces the evaluation and nothing else.** The search, the rules of chess, the clock stay as they were. That is why it can be put into an old program, and why it can be tested alone.

## 2. One position by hand

This part follows one position through the published file of the 48K, in four steps. The first column of Fig. 4 can be checked with pencil and paper; a short script does all the others in the same way.

**Step 1: two views.** The network never sees "White" and "Black". It sees "mine" and "yours", and it looks at the board twice, once for each side.

Because both views use the same numbers, a good square for White is a good square for Black. If the king of the side that looks stands on the files e to h, the board is also turned from left to right. That is a trick of the 48K's network. A network of 10 sums won 19.6 Elo [14.8, 24.5] by it in [self-play](#w-self), in 16,000 games (*not released*).[^mirror] [Elo](#w-elo) is the usual measure of playing strength; ten Elo are about 1.4 points in a hundred games. The numbers in square brackets are the [margin](#w-margin): what chance leaves open. Part 6 shows how it is worked out.

![Three boards. The position: White king g1, pawns g2 and h2, rook h5; Black king g6, pawns a7 and g7, rook a6. Below, left, as White looks: the board is turned left to right, and the rook goes from h5 to a5: my rook on a5. Right, as Black looks: the board is upside down, the rook stands on h4, and turned left to right it goes to a4: their rook on a4.](figures/02-views.svg)

*Fig. 2 — One position, two views. The pale rook shows where it stood before the turn from left to right. The position is from [match 1340](https://challenge.calcsim.de/?match=1340), CalcSim Chess ZX Spectrum 48K 2027 RC1 against Quirkafleeg ZX 48K v3.2.*

**Step 2: rows become sums.** There are 12 kinds of men, six of mine and six of yours, and 64 squares. That makes 768 questions of the form "does a rook of mine stand on a5?", and to each belongs a row of 16 small whole numbers, the *weights*. If the answer is yes, the row is added; if no, nothing happens.

![Twelve men in a line, six of mine and six of theirs; my rook, the fourth, is framed. Below it a board with the rook on a5, which is square 33 counted from a1. 3 times 64 and 33 is 225. Row 225 of 768 is printed: −1, −10, −3, 9, 3, 8, 10, 7, −4, 0, −3, 10, 7, 8, 11, 11.](figures/03-pick.svg)

*Fig. 3 — How the rook of Fig. 2 finds its row in the published file.*

![A grid. On top a row of 16 start values, below it the rows of the eight men on the board, each a strip of 16 bars, filled above zero and hollow below. At the bottom the 16 sums. The first column is written out: 18, −10, 9, 12, −1, −8, −6, −3, −8, together 3.](figures/04-rows.svg)

*Fig. 4 — Eight men, eight rows, 16 [sums](#w-sum). The men are named by their real squares. The rows are the ones in the published file.*

Nothing has to be multiplied. The network of the 48K has 768 rows of 16, that is 12,288 weights of one byte each. On the tape that is almost the whole network.

**Step 3: the [clip](#w-clip) and the table.** A sum below 0 counts as 0, a sum above 48 as 48. What is left is looked up in a table.

![A curve. Up to 0 the product is 0. Then it rises, slowly at first: a sum of 5 gives 1, 14 gives 6, 24 gives 17, 48 gives 63. Above 48 it stays at 63.](figures/05-clip.svg)

*Fig. 5 — The table of the 48K. It is only close to a square, and in one place it even falls by one: 42 gives 52, 43 gives 51.*

The clip looks like a loss, but this bend is the point. If each sum were only multiplied by a fixed number, all sums could be added up at the start, and each view would be a list of single opinions again. With the clip a sum can stay silent until several things come together: the rook alone does not wake it, the rook and the king on g8 do. The bend of the table does a part of this too, and so does turning the board by the king's place.

The table stands for a multiplication, for which the Z80 has no instruction: the clipped sum times itself, about the square divided by 36. That is a choice and not a law. Willi's step from 32 to 64 sums was made with it too, while the example of part 11 takes the clipped sum as it is and gives each one a weight. In the 48K one table serves all sums; in Willi each sum has its own, with its weight already multiplied in.

**Step 4: one number.** The products are added up. Sums 3, 6, 9, 12 and 15 count against the side that looks, so their products are subtracted.

![A bar for each of the 16 sums of White's view: 3, −6, 18, 19, −2, −35, −5, 9, −50, 14, −4, 4, 8, 14, 6, 5. After clip and table: 0, 0, −10, 11, 0, 0, 0, 2, 0, 6, 0, 0, 2, 6, −1, 1, together 17; sums 3, 6, 9, 12 and 15 count against the side that looks. Black's view gives 35. 17 less 35 is −18; times 30, divided by 16 it is −33.75, rounded down −34; with 8 for the move −26.](figures/06-number.svg)

*Fig. 6 — From 16 sums to the value of the position. Six sums are silent; two more, 3 and 4, are too small for the table.*

The factor of 30 sixteenths turns the network's units into hundredths of a pawn. The program shifts the bits of the last fraction out, so it always goes to the next lower whole number. The men are counted apart, a pawn 85, a knight 279, a bishop 300, a rook 447, a queen 889; here both sides have the same, so this part is 0.

That is all. A few dozen additions, 32 looks into a table, one small multiplication that is made of shifts and additions.

> **Does the program say the same?** The computation was repeated by a script of forty lines that reads only the published file, and set beside the assembled program. For this position the program also says −26. For 1,002 positions, one from each of the 1,000 games of the match and the two of this part, the program gave a value in 981. In the other 21 the side to move was in check (19) or a king stood alone (2). That does not yet explain them, for 78 more positions with a check did get a value. In 48 of the 981 one side had only its king, and there another rule speaks. Of the remaining 933 the two agreed in 925 to the last unit, after one more rule of the program had been put into the script (it takes a little off a lead when nobody has moved a pawn or captured for some time). The other eight are endings with very few men in which the program adds a bonus for driving the king to the edge, here 104 to 192. The script does not work out this bonus, so for these eight the check is incomplete.[^script]

**One move.** White plays the rook from h5 to c5. Now nothing has to be counted anew.

![Four lines with the first eight sums of White's view. Before: 3, −6, 18, 19, −2, −35, −5, 9. Less the row of the rook on h5: −1, −10, −3, 9, 3, 8, 10, 7. Plus the row of the rook on c5: 0, −9, −8, 8, 5, 3, 6, 5. After: 4, −5, 13, 18, 0, −40, −9, 7.](figures/07-move.svg)

*Fig. 7 — A move changes two rows in each view, a capture three. The same position as in Fig. 2.*

The views become 16 and 21, the value −10 for White, and with 8 for the move Black now reads +18. This cheap update is the reason why such networks can be used in a search at all. It was carried over to networks by Yu Nasu, for shogi programs; the name for such networks, NNUE, is also from that report.[^nasu] It works because the first step is only a sum. The clip and the table have to be done anew each time, but they need no board.

One exception: if White's king crosses the middle, all men change their squares in the turned view, and the sums are made from the board. That costs a row for every man instead of two.

## 3. Why it fits a small machine

An old processor has no fractions, multiplies slowly or not at all, and moves one byte or two at a time. The network of part 2 asks for none of these. All that remains is to add, to look up, and to be short.

![Two columns. Spectrum 48K: 768 questions, 16 sums for White's view and 16 for Black's, a clip and one shared table, one number, 12,288 weights. Willi V: 768 questions, 96 sums for each view, a clip and a table for each sum, one number, 73,728 weights.](figures/08-networks.svg)

*Fig. 8 — The two networks of this article. They have the same plan and differ in width.*

| | ZX Spectrum 48K | Commodore Amiga 500 |
|---|---:|---:|
| Program | 2027 RC1, Xaver V NNUE 16 | Willi V NNUE 96 |
| Processor | Z80, 3.5 MHz | 68000, 7.09 MHz |
| Sums a view | 16 | 96 |
| Weights, a byte each | 12,288 | 73,728 |
| Tables of products | 256 bytes | 98,304 bytes |
| Clock cycles for one sum, on average | 73 | 38 |
| Clock cycles for one position of the search | 14,284 | 12,857 in the middle game, 11,009 in the end |
| Positions in ten seconds, at most | about 2,450 | about 5,500 in the middle game, 6,400 in the end |

*Table 1 — The two machines. The cycles for one sum are counted from the instructions of the published source: a sum is changed by two rows, clipped, looked up and added to the total; what it takes to go on to the next page and to collect the total is shared out among the 16 sums. Those for a position are measured averages and hold the whole search.[^clocks]*

*Those who do not program may go on at "On the 68000".*

**On the Z80** a routine does one view, and it is called twice. Its 16 steps are written out one after the other, in two forms that take turns. Here are the first two:

```
first sum                                          cycles
  ld a,(de)     the old sum                          7
  sub (hl)      less the row that leaves             7
  ld l,c        over to the row that comes           4
  add a,(hl)    plus that row                        7
  inc e         on to the next sum                   4
  set 2,h       on to its page of weights            8
  exx           the second registers                 4
  ld l,a        the sum is the place in the table    4
  ld a,c        the total so far                     4
  add a,(hl)    plus the product                     7
  ld c,a                                             4
  exx           back to the first registers          4
                                                    64
second sum
  ld a,(de)     the old sum                          7
  add a,(hl)    plus the row that comes              7
  ld l,b        back to the row that leaves          4
  sub (hl)      less that row                        7
  inc e         on to the next sum                   4
  set 3,h       on to its page of weights            8
  exx ... exx   as above                            27
                                                    64
```

After the first step L points to the coming row, so the second step begins with that one and ends at the leaving row, where the third begins. That saves one instruction in each step. The page changes with every sum; mostly one bit of H is enough, and at some places it takes up to 16 cycles. With this and with collecting the total a sum takes 73 cycles on average, not 64. Calling the routine and finding the rows are not in this number.

> **For programmers: the registers, and the five sums that are subtracted**
>
> | Register | First set | Second set, behind `exx` |
> |---|---|---|
> | B | place of the row that leaves | |
> | C | place of the row that comes | the total of up to four products |
> | DE | the old sums | the total of the view, 16 bits |
> | H | page of the weights, another for each sum | page of the table |
> | L | B or C, in turns | the new sum |
>
> Five of the 16 sums count against the side that looks. They use the same table, with `sub (hl)` in place of `add a,(hl)` in the second half. A byte cannot go below 0. So the total starts high enough that taking away the largest product, 63, still leaves 0 or more.
>
> After every four sums the total in C is added to the 16 bits of DE and starts anew; that costs 27 cycles. With one subtraction among the four it starts at 63 and stays between 0 and 63 + 3 × 63 = 252. With two it starts at 126 and stays between 0 and 252 as well. What is put in too much is the same in both views and falls out when one is taken from the other.

The new sum is not stored here. It is needed only once, and a level of the search keeps its sums only if positions below it will ask.

The sum itself is the place in the table. Clip and multiplication vanish in one look. The table has 256 entries, one for each value of a byte, and the clip is simply written into it.

**On the 68000** a register holds four bytes, and one `ADD.L` adds four sums at once. But the processor sees one number of 32 bits and not four small ones. If a byte runs over, one is carried into its neighbour. With ordinary signed bytes this happens all the time: −1 is 255, and 255 + 1 is 0 with one carried.

So the bytes hold no negative numbers. Each holds its sum plus a fixed amount, the *offset*, about half of 256. A row is written as one number too: a negative weight borrows from the byte above it. Two sums are enough to see it, with an offset of 128:

| | Upper sum | Lower sum | Two bytes as one number |
|---|---:|---:|---:|
| Before | 5 | −3 | |
| With the offset | 133 | 125 | 133 × 256 + 125 = 34,173 |
| The row to add | +4 | −6 | 4 × 256 − 6 = 1,018 |
| Added at once | | | 35,191 = 137 × 256 + 119 |
| Less the offset | 9 | −9 | |

A row is taken away in the same manner. What has to hold is only that every sum plus its offset lies between 0 and 255 *at the end*. On the way it may step out, for what was carried comes back when the sum returns into its range. That follows from the arithmetic: the 32-bit number itself is always added up exactly, in whatever order. To be sure it was also tried with the rows of Willi V, 4 million random changes of one row for another, in four bytes at a time and beside it in ordinary whole numbers. In all 63,213,130 groups of four whose sums ended inside, the four bytes were right, although in 198,482 of them a sum had been outside on the way. If a sum ends outside, its byte is wrong, and mostly a neighbour's too. So the check of [part 5](#5-pitfalls-and-what-each-one-cost) looks at the finished sums. The trial was made on a present-day computer with random rows and not with moves of a game; the program is published with this article.

Changing four sums takes 52 cycles, 13 for each. Looking up is still done one by one. So a sum costs 38 cycles instead of 73, and the clock runs twice as fast: in the same second the 68000 can afford more than three times as many sums. That is why the wide network pays there and the narrow one on the Z80.

![Above, two bars: on the Z80 one sum costs 73 clock cycles on average, 40 to keep it up to date and 33 to clip, weigh and add; on the 68000 it is 38, 13 and 25. Below, one bar for the 14,284 cycles of a position on the 48K: 2,829 belong to the network, a fifth.](figures/09-clocks.svg)

*Fig. 9 — What a sum costs, and what the network takes of the whole. "Add" keeps the sum up to date; "look up" is the clip, the table and the total.*

**Asking less is the second half.** The 48K's network takes a fifth of the time. It would be more if it were asked at every position. A search always knows bounds: a line that is already worse than another choice need not be valued exactly. Before asking, the program makes a guess: the value of the position one move before, which may itself be such a guess, changed by the man that was taken, if there was one. If the guess lies farther from the bounds than a fixed margin, it is used as it stands. Only near a bound is the network asked, and always after a promotion. This is a shortcut and no proof. One quiet move, or several in a row, can change the value by more than the margin, and then the search goes on with a wrong number. How often that happens has not been counted; that the program plays well with it is all the games show. On average the network speaks at 55 of 100 positions. And the sums are not kept up to date with every move. They are made only when somebody asks, from the last position whose sums stand.

**How wide?** A wider network judges better, and the program sees fewer positions. Nobody can say beforehand where the best width lies. It has to be played, with the same time for both sides.

![Three steps of Willi in self-play: from 16 to 32 sums +88 Elo, from 32 to 64 +50, from 64 to 96 +22. Below, what each step costs at most for each question: 1,216, 2,432 and 2,432 clock cycles. For each 1,000 cycles the gain is 72, 21 and 9 Elo.](figures/10-width.svg)

*Fig. 10 — The later a widening comes, the less it brings. 2,000, 2,000 and 15,120 games. The costs are only illustrative: they are reckoned with the 38 cycles of Willi V, although the older versions had other loops.[^width]*

The next step, 128 sums on a 68040, showed no gain (*not released*). There the widening ended.

Other programs of the project appear below, each with its machine: LEO on the 6502 of the Commodore 64 and 128, Xaver on the Z80 of the Spectrums and the MSX, Willi on the 68000 of the Amiga, Karl on Windows NT, and Simon on small present-day processors.

Can a hand-made evaluation not keep up? Karl, the project's program for Windows NT, played its first network against its own hand-made evaluation: +196 Elo [187, 205] in 5,200 games, at equal time.[^karl] On a small machine there is one such match by the clock. On the ZX Spectrum 128K a network of 32 sums scored +108.3 Elo [78.5, 139.8] in 500 games against the version with the hand-made evaluation, 2026.5; it is in the [table of Xaver's networks](../../networks/xaver/README.md). For the 48K there is no such match. Both are self-play, and what is left of them against others is another question ([part 6](#6-testing)).

## 4. Where the weights come from

The weights are not thought up. A program on a present-day computer finds them, and the old machine only gets the result. Four things are needed: positions, a teacher, a measure of the error, and a rule for making it smaller.

**Positions.** Some hundred thousand for a first try, some millions for a good network. Most come from games. Only quiet ones are kept, in which no capture is due and nobody is in check, because the search finishes the captures before it asks. So positions in the middle of an exchange are left out at first. Others filter in this way too, for Chinese chess for example.[^tan] Part 8 shows that a search asks about untidier positions than this, and tells of files that were taught with them.

**A teacher.** For each position somebody has to say what is right. There are three sources, and they can be mixed: the program's own search a few moves deeper, a stronger program, and the result of the game. That an evaluation can learn from its own deeper search has been shown in chess; there the evaluation was not yet a network.[^veness] That a network can learn chess from the scores of another program alone has been shown at a much larger size.[^ruoss] Willi V learned from 12,451,976 positions scored by [Stockfish 19](https://stockfishchess.org/), an open-source program that was run unchanged; its score counted for eight tenths, the result for two. The 48K's network learned from 8,281,646 positions, with two teachers, Stockfish 19 and Rebel 17, two strong programs run as they are; the result, where a position has one, counted for one tenth. A position from a search has none, for it stood in no game.

*Where the positions come from belongs beside every network.* The network of the 48K learnt from 8,281,646 positions. 83.2 per cent come from games of the project's own programs against themselves and each other, and 2.1 per cent from searches of the project's program for the Spectrum 128K. 7.6 per cent come from games in which other programs played, most of them of the project's ranking: 5.3 per cent from games with Quirkafleeg, 2.3 per cent from games with others, among them The Final ChessCard, Colossus Chess, Cyrus and the ChessMachine. Some of these games, 1.4 per cent of all positions, were between two other programs. The remaining 7.2 per cent lie one or two random moves beside a game position; from which game was not recorded (shares rounded). None is from a game against Quirkafleeg ZX 48K v3.2 or v3.3. The positions that taught Willi V come only from games that two of the project's own programs, Simon and Willi, played against themselves; none comes from a search or from a game against another program. Another 99,163 positions, from Willi's own searches, stood beside them without a score, only to keep the sums in range.

**What a position looks like in the file.** In the project's programs it is 32 bytes: one bit for each occupied square, four bits for each man, the teacher's score, the result of the game, who is to move, and the last digit of the game's number, by which whole games are kept apart. The score and the result are mixed into one *target*: a share of the one and the rest of the other, 0.9 and 0.1 for the 48K, 0.8 and 0.2 for Willi V, 0.7 and 0.3 in the example.

![Two columns. The 48K: 83.2 per cent of the positions from games of the project's own programs, 7.6 from games with others, 7.2 from one or two moves off a game, 2.1 from the search of the 128K's program; 8,281,646 quiet ones taught; the teachers Stockfish 19 and Rebel 17 count 0.9, the result of the game 0.1. Willi V: all from games of Simon and Willi, each against itself; 12,451,976 taught; Stockfish 19 counts 0.8, the result 0.2. The answer is a target between 0 and 1.](figures/11-target.svg)

*Fig. 11 — What the two networks were taught. The answer is the target of the text. Beside the 48K's 8,281,646 positions 184,472 more were kept apart.*

**The error.** A pawn more matters much in a level position and little when one side is a rook up. So values are first turned into a *predicted score*, with a curve that is steep in the middle and flat at both ends:

> predicted score = 1 / (1 + e<sup>−value / S</sup>)

The value is that of the side to move. 1 stands for a win, ½ for a draw, 0 for a loss. So this is a score and not a chance of winning: a position that is always drawn and one that is won and lost equally often both have ½. The target is made in the same way, for the 48K:

> target = 0.9 × predicted score of the teacher + 0.1 × result of the game

Whether ten positions with a predicted score of 0.7 really bring seven points was not checked here.

S says how many hundredths of a pawn mean something. In the example of part 11 it was found from the taught positions by asking which S lets the scores foretell the results best; it came out as 159.6. Every teacher counts in units of its own, so with two teachers each has its own S.

![A curve from 0 to 1 over the value from −600 to +600, steep in the middle and flat at both ends. Its middle is drawn larger: the network's −34 is a predicted score of 0.447, the teacher's 0 is 0.5, and the gap between them is 0.053.](figures/12-chance.svg)

*Fig. 12 — The error of the network on the position of Fig. 2, before the bonus for the move. The teacher is Stockfish 19 with 5,000 positions; the game was drawn. Drawn with the S of the example, 159.6; the 48K was taught with others.*

What the training makes small is the mean of these squared gaps over all positions.

**The rule.** Which weights should change, and which way? The value was too low, so what adds to it should grow. Sum 10 of White's view stood at 14, inside the clip, and counts for White. Each of the eight rows that made it can give a little: the weight for "rook on h5" in sum 10 goes up by a tiny step, and so does that for "king on g1". Sum 9 stood at −50. It is silent, so a small change of it changes nothing, and it learns nothing from this position. This is the direction for one position alone. A real step weighs 16,384 of them and the steps before, and it may go the other way. That is one danger of the clip: a sum that is silent everywhere never wakes again.

![Four boxes in a ring: take 16,384 positions with known targets; ask the network for a predicted score for each; compare, how large is the error and which weight made it; nudge every weight a tiny step the better way; then take the next.](figures/13-loop.svg)

*Fig. 13 — The training. One round is a step; one pass over all positions is an [epoch](#w-epoch), for the 48K some 500 steps.*

The third box is the clever one. The program computes for every weight how much the error changes with it. This list of numbers is the *gradient*, and the way to find it, backwards from the error to the rows, is *backpropagation*. These are the words to look up; the trainers in the repository do it in a few lines of C. The steps become smaller towards the end. The rule used here, which gives every weight a step size of its own, is named Adam.[^adam]

**Positions kept apart.** A network can also learn its positions by heart. So a tenth or a fiftieth of the games is never taught, and the error on them is printed beside the other. As long as both fall, the network is learning chess. Whole games are kept apart and not single positions, because neighbours in one game are almost the same.

**In front of the reader.** The first command of [part 11](#11-the-checklist-and-how-to-begin-tonight) does all this on one processor core. It plays 8,000 short games, keeps 588,242 quiet positions, teaches 471,087 of them to a network of 16 sums, uses 59,125 to decide when to stop, leaves the rest untouched, and lets the pupil play its teacher. Its curve is the upper one here.

![Two charts. Above, the example with 16 sums: both errors fall steeply and flatten after some 20 passes; the error on taught positions ends at about 0.0154, on positions kept apart at 0.0171. Below, Willi's network with 96 sums: both fall over 160 passes to 0.0124 and 0.0129, jump up when the network goes over to whole numbers, and end at 0.0128 and 0.0133.](figures/14-curves.svg)

*Fig. 14 — A network learns. In both charts the taught error is the mean during a pass, the other is taken at its end. The first passes of the example lie above the picture; after the first the errors were 0.083 and 0.072. Willi's curve is that of the network from which Willi V's was made.[^curve]*

In the example the two lines part early. Willi's, with 26 times as many positions and 96 sums, stay closer together. Why, this comparison cannot say, for more than one thing differs. That both curves fall says that the network foretells such positions better. It does not say that it plays better; part 5 has a case where it did not. The jump in the lower chart is the price of whole numbers, together with the pull that is told of next.

**Whole numbers.** Training works with fractions. In the machine a weight is a whole number, and here 48 of its steps make the full way from 0 to the top of the clip. There are two ways to get there. One rounds at the end. The other lets the network compute with rounded weights already while it learns, so that it can make up for the loss. Rounding is a staircase, and on a stair a tiny step changes nothing. So the network computes with the rounded weights, but the error is passed back as if they had not been rounded, and the fractions behind them are what moves. A study of image networks found the first way good enough for large ones and clearly worse for small ones, though their small ones are still far larger than these.[^jacob] Willi's training did it from the first pass for the rows, and in its last 32 passes for the output as well. In the same passes a gentle pull brought every sum back into its byte.

How long all this takes, and how much it costs, is told in [part 10](#10-what-it-takes).

**Then games.** A few numbers at the end, among them the factor and the weights of the output, can be fitted by playing. Many small changes are made at once by lot, on both sides, and the results tell which of them helped. The output of Willi V, in the released RC1, came from 202,500 pairs of such games, and the fitted network passed its test. The next part tells what can go wrong with it.

## 5. Pitfalls, and what each one cost

Every fault here has happened in this project. The price is given where it was measured.

**A sum leaves its byte.** A byte holds 256 values. One step past the edge, and 127 becomes −128. The program then takes a won position for a lost one. Queens have the largest weights, and boards with three of them hardly occur in the games that taught the network. But a search meets them all the time, because it tries every promotion. In a study of another kind of network 1.7 per cent of such sums brought the share of pictures named rightly from 88 to 44 per cent.[^wrapnet]

![A ring of 256 values; beside 127 lies −128. Below, how far the sums of the 48K's network reach on six kinds of boards: from games −84 to 74, with two queens on one side −115 to 102, with three −117 to 106, with two each −115 to 104, with five −105 to 116, with a whole army −112 to 116. The edges lie at −128 and 127. An earlier network for the Amiga left its byte on 2,884 of 3,000 boards with five queens on one side.](figures/15-ring.svg)

*Fig. 15 — The byte, and how near the 48K's sums come to its edge: 1,002 positions from games and 3,000 made-up boards of each other kind.*

- *Symptom:* none in the error, none in ordinary games.
- *Check:* made-up boards with many queens, and a count inside the search itself. The boards alone are not enough. The 48K's network stays inside on all 15,000 boards of Fig. 15, and yet in searches that began from boards with two queens a side 67 of 167,549 positions were outside. From positions of games it was none of 236,694. The file itself does not promise more. Add up, for each sum, the largest weights of any 32 rows: not one of the 16 is sure to stay inside. Allow only the numbers of men and promotions that chess allows: still not one.
- *What it does to the play:* the model was run twice, once with bytes and once with whole numbers, where a sum outside reads the end of the table. On 2,612 boards with two queens a side, searched five moves deep, no move was another, one value was, and 15 searches went another way. On 434 boards, most of them made up, it was 6 other moves, 14 other values and 56 other searches; on 2 more only one of the two runs came to the end of a round of its search. What this costs in games was not measured. Training can also be made to keep the sums within limits from the start;[^colbert] here a pull and a check have to do.
- *Price:* the network of CalcSim Chess Amiga 500 2026.11 was released with this fault. The check, run anew for this article, finds 2,884 of 3,000 boards with five queens outside, and none of 1,002 from games.

**A small step vanishes in rounding.** A finished network is to be changed a little. Each weight moves by a fraction of a step, is rounded, and is back where it was.

![Two bars. Every weight of the 48K's network was to grow by 3 per cent. Rounded each to its nearest whole number, 253 of 12,288 weights move and 29 per cent of the wish arrives. If what rounding cuts off is passed on to the same sum's weight for the next square, 2,044 weights move and 102 per cent arrive.](figures/16-vanish.svg)

*Fig. 16 — The same wish, rounded in two ways, and how much of it reaches the sums on 1,002 positions. Computed with the published file.*

The nearest whole number is best for each weight alone and not for their sum. The second way in Fig. 16 lets the whole wish arrive, but it also brings in more scatter: the sums miss it by 1.23 on average instead of 0.65. A good method chooses the numbers so that the *values* on real boards come out right. For larger networks with weights of only 4 bits it was found too that rounding each weight to the nearest is not the best.[^adaround]

- *Check:* measure the step after rounding, on boards.
- *Price:* one step of 4 hundredths of a pawn changed not one weight of Willi. In games: not measured.

**The factor is wrong.** The factor at the end makes all values larger or smaller. It does not change which of two quiet positions is better, so it seems harmless. But the search compares the network with its own margins and with the worth of the men. On the MSX2 a new factor and margin won at ten seconds a move and lost at one second (*not released*).

- *Check:* play at least one factor to either side, at short and at long times.
- *Price:* a release that would have been weaker at its quick levels; found in time.

**A fault looks like a gain, or like nothing.** Seven series of games for the C64 were played with a program built for 48 sums and given a network of 16. It read the right numbers in the wrong order, on both sides. The scores looked like scores, with margins and all. What gave it away was the games: the kings walked to and fro.

- *Check:* every series first repeats a known game, move by move. Every checking program is first given a planted fault.
- *Price:* seven series. Another time a model still had old values for the men: eight hours of games.

**The board was in the lessons.** If a test starts from an opening that the network was taught, it is examined on its homework.

- *Check:* compare all test openings with all taught positions, and plant a few to see that the comparison finds them.
- *Price:* 27 lines of a finished match had met taught positions. Without them the result was the same, but the match had to be reckoned again.

**Unequal time.** A change that makes the program slower looks better than it is if both sides get the same number of positions. The opposite happens too: whoever takes away time to make both sides equal must know what that costs.

- *Check:* count the cycles of both sides on the same positions, also for questions that lead to nothing. On the C64 some 500 cycles for one question had been missing from the list.
- *Price:* cutting by 4 per cent the time that a program may save up for hard moves cost strength, although both sides used the same time. It had probably spoiled another change that was good.

**The error is believed.** Willi with 96 sums had 4.9 per cent less error than with 64. From such errors it was forecast that the wider network would *lose* 25 Elo or more, because it is slower. The match said **+21.8 [14.9, 28.8]**. Later four files were made from one network of the 48K (*not released*). By error, on ordinary positions kept apart, their order was A, B, C, D. In games it was D, B, C, A (self-play, on openings used before). All four had a smaller error than the network they came from, and three of them lost to it. Others have found something alike where a model predicts how a simulated machine moves: a better model on paper need not act better.[^lambert]

- *Check:* play.
- *Price:* the wider network lay aside for a day before it was played.

**Two errors that are not measured alike.** Taught and kept-apart error stand side by side in a log, and the gap between them seems to say how much was learnt by heart. In the log of the 48K's training the two were 0.0125 and 0.0157. But the second gave less weight to positions that were already decided. Counted alike, they were 0.0123 and 0.0131. Most of the gap had been the way of counting.

- *Check:* measure both once with the same program, with the network standing still.
- *Price:* none; it was found while this article was written.

**The best of many.** Eight networks for the Z80 played the released one. The best had +23.7 Elo on the openings that chose it. On new openings +3.8 [−5.7, +13.4] were left.[^best] Whoever takes the best of several measurements takes, on average, one that was measured too high.[^curse]

- *Check:* choose on one set of openings, measure on another.
- *Price:* 4,000 more games, and a hope.

## 6. Testing

A new network is better if the program with it wins more games. This sounds simple. The trouble is chance.

**[Pairs](#w-pair).** Both versions play each opening twice, with colours exchanged. This takes most of the luck of the opening out of the count. The two games of a pair are alike, so the pair is the unit, not the game. The Stockfish project counts in the same way.[^fishtest]

**The margin, by hand.** CalcSim Chess ZX Spectrum 48K 2027 RC1 played 1,000 games against Quirkafleeg ZX 48K v3.2, 500 openings with both colours. A pair can bring 0 to 2 points:

| Points of a pair | 0 | ½ | 1 | 1½ | 2 |
|---|---:|---:|---:|---:|---:|
| Pairs | 62 | 54 | 194 | 82 | 108 |

1. The mean is (54 × ½ + 194 × 1 + 82 × 1½ + 108 × 2) / 500 = 560 / 500 = **1.12** points of 2, or 56.0 per cent.
2. How far does a single pair lie from the mean? Take the distance of each pair, square it, and take the mean of the squares: 0.394. The root of it is 0.628 points, the *spread*.
3. The mean of 500 pairs is steadier than one pair, by the root of 500, which is 22.4. So 0.628 / 22.4 = 0.0281 points, or 1.40 per cent of a pair's two points.
4. In 95 of 100 such matches the true value lies within 1.96 times this distance: 2.75 per cent.

The result is 56.0 per cent [53.2, 58.8], or +42 Elo [+23, +61]. 50 per cent lies outside, so RC1 came out ahead in this match.

**Why 1,000 games cannot show 5 Elo.** Five Elo are 0.7 points in a hundred. The margin is 2.75, almost four times as wide. To halve it takes four times the games, to make it four times narrower 16 times. Two versions of one program draw more often, so their margin is a little narrower, about ±18 Elo after 1,000 games and ±4.6 after 16,000.[^method] 

![Two pairs of bell curves, one for two equally strong versions, one for a version 5 Elo better. After 1,000 games they lie almost on each other, and only 8 of 100 matches fall outside the margin. After 26,000 games they stand apart, and 8 of 10 do.](figures/17-bells.svg)

*Fig. 17 — A true gain of 5 Elo, seen through 1,000 and through 26,000 games of self-play. Right of the dotted line a result lies outside the margin around zero: the gain is shown. Computed, not played.*

![A falling line on two logarithmic scales: the margin is 18 Elo at 1,000 games, 9 at 4,000 and 4.6 at 16,000. A dashed line marks a gain of 5 Elo; the falling line crosses it at about 13,000 games. There such a gain is shown in half of the matches; for 8 in 10 it takes 26,000 games.](figures/18-games.svg)

*Fig. 18 — The margin of a match in self-play. Both scales are logarithmic: each step to the right is ten times the games.*

**Look once.** Whoever looks after every hundred games and stops when it looks good will find gains that are not there. For tests on web pages it is reported that with constant looking the share of false alarms can easily grow fivefold.[^johari] One can plan for many looks, with a sequential test, as the Stockfish project does;[^fishtest] or one can fix the number of games and read once, as is done here. Both are right. Mixing them is not.

**Write it down first.** Question, versions, openings, number of games and the mark for "passed" are written before the first game. Then the result cannot choose its question.

**[Used and fresh openings](#w-used).** One set of openings serves for trying and choosing. Another has never been played by any version, as far as the records showed, and is read once.[^records] The findings on whether much-used tests mislead differ. In an experiment with made-up data a reused test reported 63 per cent right where only 50 can be had;[^dwork] on two well-known collections of pictures, used for years, the order of the methods hardly changed when new pictures came, though all of them did worse.[^recht] Fresh openings cost little, so the question need not be settled.

> **The rule for telling.** A size, in Elo or in per cent, is told only if it comes from fresh openings or from a counted match. Whatever was played on used openings served a choice, and the choice favours the lucky; so only the order and the sign are told. This article follows the rule from here on, and what had been published before stays as it was printed. It cost some fine figures. **A rule that falls when a figure is pretty is none.**

**Away from home.** Two versions of one program know the same and are blind in the same places. What is a gain between them worth against others?

**How much of a gain against oneself arrives outside is not known in general.** The project has too few comparisons, and their margins are too wide, to give a rate. In one measurement, with one engine and one outside program, extra thinking time shrank by about the same share as three improvements of the engine did. Whether networks lose more than that is open. A single experiment would most likely not settle it; the project collects the comparisons from its next versions instead. Most of the readings so far come from one outside program, which also scored the positions the networks were taught with.

One step of the 48K shows how hard it is to see. From RC1 to RC2 (*not released*) it gained 23.4 Elo [21.3, 25.5] in 80,000 games of self-play. Then both met Quirkafleeg ZX 48K v3.3 in 1,000 games each. RC1 scored 51.15 per cent, RC2 50.6. The difference is −4 Elo [−31, +24]. The margin is so wide that no gain, half of it and all of it fit inside. The match cannot tell them apart.

If less arrives, there are three explanations for it:

- *Luck of the chosen one.* A step is kept because its figure was good, so the figure is a little too good. A final on fresh openings takes this away.
- *Another scale.* Between two versions of one program an advantage may count for more Elo than against a stranger. Then nothing would be lost; only the yardstick would be another. That time shrinks as well points here first, but does not prove it.
- *A true weakness.* The new version may be better only against the faults that it shares with the old one.

**What others have found.** That self-play stretches the scale has been written before. The makers of AlphaGo Zero put two matches against human players into the rating list of their programs, because the ratings would otherwise be "unrealistically high due to self-play bias".[^agz] The Leela Chess Zero project says of its own chart that self-play "tends to exaggerate gains in Elo compared to gains when playing other chess engines".[^lc0] Neither says by how much, and no careful published measurement of the share was found.

For each of the three explanations there is something to read. *Luck:* of 1,026 trials by one product team, 168 were selected because one half of their data seemed to show an effect (p below 0.1); the other half showed that the effects in the first, gains and losses alike, were on average too large.[^deng] *Scale:* a constructed example shows that players can stand in one clear order and Elo can still rank them wrongly. Games between strong human players on Lichess came out as one clear order, where enough games between the same players were counted.[^bertrand] That shows only that this explanation is possible. *A true weakness:* a program trained against KataGo, a Go program stronger than humans, won 97.3 per cent of 1,000 games against it, and 95.7 per cent when KataGo had been given a guard against an earlier attack. By the authors' account it loses to most human amateurs.[^wang] An Elo rating cannot show such a circle: rock, paper and scissors would all get the same one.[^balduzzi]

There is also a hint the other way. The makers of ELF OpenGo doubled the search of their Go program. Against the same network this brought 250 to 400 Elo with White and 35 to 200 with Black. They repeated the test with two different networks of their own and report "a similar trend", about 200 Elo, without a margin.[^elf] A stranger was not tried in this test. None of these works sets a step of a network beside a step of time, before strangers and on the same openings.

![A drawing from top to bottom. From one parent program come two versions: A with a new network, B with more thinking time. The time is chosen so that both gain the same against the parent. Both meet the same outside programs from the same openings. Two possible outcomes: A and B arrive alike, then there is no sign that networks lose more; or the network arrives with less, then networks lose something more. If the margin allows both, the question stays open. The heights are invented.](figures/19-twins.svg)

*Fig. 19 — The project's games can take out the first explanation. They cannot yet separate the second from the third. The drawing shows how networks and time could be compared. No such match has been played, and one alone would most likely leave the question open.*

So a new version first plays before [judges](#w-judge), as a rule programs from other hands. One program that is asked was also the teacher. That is a weakness: it may like best what it has taught, so its word alone is not enough, and it is not among those named in [part 8](#8-teaching-a-finished-network-on). A judge is itself tested first: it must see a step of known size, and it must see nothing between two different versions that are taken to be equally strong. This last question has a weakness of its own, which [chapter 17](https://chess.calcsim.de/book/ch17-testing/) tells. Not every program that was asked passed. One of those that did, Karl, comes from the project itself, and that is said wherever its word is used.

**The programs that were asked.** All of them stand here, not only those that passed. A judge plays two versions of one program under the same conditions; the figure is how much better it finds the newer one, on its own scale, in Elo with a margin. Such scales differ, so the figures of two judges are not compared and never added up.

The columns are three questions. *Known step*: is a known improvement seen? *More time*: what is about 1.4 times the time worth? *No known step*: is a difference seen between two versions without a known one?

| Program | A move | Known step | More time | No known step | Outcome |
|---|---|---:|---:|---:|---|
| [Karl I NN16](https://github.com/Markus-Apfelbeck/retro-software/releases/tag/windowsnt-calcsim-chess-2026.1), **of the project itself** | 11,000 positions | +34.3 [26.7, 41.8] | +72.3 [62.9, 81.7] | −4.0 [−11.3, 3.4] | judge |
| Texel 1.08 | 4,800 positions | +30.5 [22.4, 38.6] | +75.8 [66.0, 85.7] | −0.4 [−8.4, 7.5] | judge |
| Ethereal 12.50 | depth 9 | +26.0 [18.5, 33.6] | +66.3 [57.1, 75.5] | **+13.5 [6.1, 21.0]** | no judge: it saw a difference in the last test, where none was known |
| Fruit 2.1 | depth 5 | seen, but too large; not printed | not played | not played | no judge: it saw the improvement at slightly more than twice the size that two others had measured |
| Stockfish 19 | 580 positions | part of the measure | +42.8 [34.0, 51.7] | −4.0 [−11.2, 3.1] | no judge: it gave the measure for the others and had taught the networks |
| Rebel 17 | – | – | – | – | asked as well; its figures are not printed |

*Table 2 — The tests of the judges, all with test versions of CalcSim Chess for the Commodore 128 (not released). Margins of 95 per cent. Known improvement and last pair: 23,754 games a version; more time: 7,918. A mark was fixed for each test before its first game: the improvement and the extra time have to be seen with the whole margin above zero and at half to twice the size measured before; in the last pair the margin has to hold zero, and the middle to lie within 8 Elo of it.*

**What has to be known with it.** Karl comes from the project itself. It is asked with the search of CalcSim Chess Windows NT 2026.1. Texel was tuned by its author on games of its own versions. Stockfish has scored the positions that taught the networks. The figures of Ethereal and Fruit are results of programs that did not become judges. Fruit's figure for the known step is not printed, because Rebel's could be reckoned from it. The two versions of the last pair hold the same network, with all values 18 per cent higher in one of them; that no difference was *known* does not mean that there is none.

**The same question at the levels of the Spectrums.** A judge tested at one level need not see the same at another. So the last question was put again, with a better pair: two test versions of which one is a little stronger in self-play and the other weaker by as much, both held against the same third one. On the mean of the two nothing should be seen. The mark is narrower here: the whole margin of 90 per cent has to lie within 4 Elo of zero.

| Judge | Machine, setting | Seen where nothing is known | Word by the rule |
|---|---|---:|---|
| Karl, of the project itself | Spectrum 48K, 3,400 positions a move | +0.6 [−1.4, 2.6] | equal |
| Texel 1.08 | Spectrum 48K, 2,400 positions a move | −2.3 [−4.3, −0.3] | open: the margin reaches beyond 4 |
| Karl, of the project itself | Spectrum 128K, 4,800 positions a move | −0.9 [−2.7, 1.0] | equal |
| Texel 1.08 | Spectrum 128K, 2,400 positions a move | −1.5 [−3.4, 0.4] | equal |

*Table 3 — The zero at the levels of the Spectrums. Margins of 90 per cent; 360,000 games a judge on each machine, 30 December 2026. The versions are not released. On the 48K both judges also saw a version that is known to be weaker as weaker. A judge's yes counts only for steps larger than the far end of its margin here, on its own scale: 2.6 Elo for Karl and 4.3 for Texel on the 48K, 2.7 and 3.4 on the 128K. On the 128K the openings had been used before, on purpose: sizes from used openings flatter a version that was chosen on them, and here no version is chosen. The test is of the judge.*

**What the two judges said of release candidate 3.** Its network with the new checks played against the network of release candidate 2, which was never released.

| Judge | Setting | RC3's network and checks over RC2's network |
|---|---|---:|
| Karl, of the project itself | 3,400 positions a move | +36.8 [33.2, 40.3] |
| Texel 1.08 | 2,400 positions a move | +30.1 [26.5, 33.7] |

*Table 4 — Two judges on one step of the Spectrum 48K, in Elo, each on its own scale; not a gain against a challenger. Margins of 95 per cent; 59,976 games a version before each judge. Both lie far above what the same judges see where nothing is known (Table 3).*

**And of the Spectrum 128K.** The network that plays in 2027 RC1 for the 128K was put before the same two judges, against the network before it. Both say yes.

**The challenger** comes last. A counted match has a number of games and rules fixed beforehand, and its result is told whatever it is.

The match of this article is that of CalcSim Chess ZX Spectrum 48K 2027 RC3 against Quirkafleeg ZX 48K v3.3: 3,000 games, 1,500 openings with both colours, both programs at their level of ten seconds a move.

**Openings that had been seen before.** After the last game it turned out that 59 of the 1,500 openings had already stood in older games of the project's programs for other machines (the Amiga, the PC and the Commodore 64). CalcSim Chess ZX Spectrum 48K had played in none of those games. A rule written down before the match says that such openings are left out, and that the result is told in both ways if there are more than 30 of them. Two checks before the match had let these openings pass. When it was decided that they fall under the rule, the running score was already known, but nobody had yet seen how these openings had gone. That is why the table has both counts. Had they led to different verdicts, the weaker one would hold.

| | Without them | With them |
|---|---:|---:|
| Games counted | 2,882 | 3,000 |
| Won | 1,417 | 1,474 |
| Drawn | 440 | 462 |
| Lost | 1,025 | 1,064 |
| Points of RC3, per cent | 56.80 [55.18, 58.42] | 56.83 [55.24, 58.42] |
| Elo | +47.6 [+36.1, +59.1] | +47.8 [+36.5, +59.1] |

Either way RC3 took **56.8 per cent of the points**; 50 would be a tie. Chance leaves open anything from 55.2 to 58.4 per cent, and all of that lies above 50. So RC3 is ahead of Quirkafleeg ZX 48K v3.3 in this match, at ten seconds a move.

108 of the 3,000 games stood at the challenger's limit of 250 half-moves and were stopped there; Stockfish 19 judged them by a rule written down before the match. It had also scored the positions the network was taught. This did not decide the match. Of the 102 judged games among the 2,882 RC3 won 5, drew 79 and lost 18; and even if RC3 had lost every judged game, it would stand at 55.3 per cent in both counts. No game was lost on time by either side.

![A scale from 40 to 60 per cent of the points with a line at 50, a tie. RC3 stands at 56.8, and its bar reaches from 55.2 to 58.4. Below, the 3,000 games: 1,474 won, 462 drawn, 1,064 lost.](figures/20-result.svg)

*Fig. 20 — The match in one picture, all 3,000 games. The bar shows what chance leaves open; it lies wholly right of the line.*

## 7. Checking

Between the trainer and the old machine the network changes its form several times. Each change can go wrong, and the program will still play chess. The last form, the model, is a copy of the program on a fast computer; it plays the many test games.

![Five boxes from top to bottom with a check on each arrow. From fractions to whole numbers: on real boards the sums hardly change. To the file: read back, it gives the same numbers, and on boards with many queens no sum leaves its byte. To the old machine: the same value for 1,000 positions. To the model that plays the many games: to a fixed depth the same moves, values and counts.](figures/21-chain.svg)

*Fig. 21 — The way of a network, and what has to be checked on each step. The picture shows the rule; what was found for the network of this article stands in parts 2 and 5.*

- **Byte for byte.** The trainer's whole numbers, the model and the machine must give the same value on the same positions: not nearly, but the same. The script of part 2 is such a check. A program built twice must be the same file twice.
- **To a fixed depth.** When a program is made faster, its search must not change. If both are stopped after the same number of positions, they will always have looked at the same number. Only a run to a fixed depth proves something: moves, values and the number of positions must agree.
- **With a planted fault.** Change one weight, one byte, one opening, and run the check. If it still says "all well", it is worth nothing. A tool that should do nothing must give back its input unchanged.
- **With two readers.** Whoever has made a thing reads what they meant and not what stands there. A second person repeats the figures from the raw files. In this project that has found faults in a program, in statistics and in texts, among them a false sentence about the origin of positions that two readers had passed. Since then "none" and "never" are counted before they are written.

## 8. Teaching a finished network on

On two machines of the project a network that already played was replaced by a stronger one of the same size, without another byte and without another clock cycle. On the Commodore 64 the same way has not led to one so far. The idea: ask which positions a network is really asked about, and teach it those. Learning from positions of the search is old in chess: in 1998 a program corrected its evaluation at the end of its best line, there by its own later judgement and not by a teacher's score.[^tdleaf]

Games are tidy. A search is not. It asks for a value where a knight hangs, where a side is a rook up, where somebody has tried a line that nobody would play. So the program plays against itself, and some of the positions at which it asks are kept by lot.

![A chart from top to bottom. Left the old positions, 8,238,049 with scores, most of them from games. Right the positions of the network's own search, 1,588,697, scored by Stockfish 19. The pupil gets half new, half old ones for 2,021 small steps; its twin gets the old ones alone, each twice as often. Three lengths of the pupil are rounded and finished. They and the twin play a trial on used openings, where the twin ends; if no length leads clearly, the present network stays. One plays the final on fresh openings, once: +31.0 Elo.](figures/22-teach-on.svg)

*Fig. 22 — The second lesson of the 48K, the way that is recommended. It starts from the network of the first. The old positions are those of [part 4](#4-where-the-weights-come-from) without 43,597 that stand on lines kept for tests. About 2 in 100 of the old positions come from searches too, those of the 128K's program.*

| Program | The new file against the version before it, self-play, fresh openings | Games |
|---|---:|---:|
| Spectrum 48K, first time (*not released*) | +11.7 [10.2, 13.2] | 159,962 |
| Spectrum 48K, second time, with the old positions' part left in (the network of RC3) | +31.0 [29.5, 32.5] | 160,000 |
| Spectrum 128K, first time (*not released*) | +14.2 [12.7, 15.7] | 160,000 |
| Spectrum 128K, second time, in the same way (the network of 2027 RC1 for the 128K) | +21.9 [20.4, 23.4] | 160,000 |

*Table 5 — Teaching on. Each line is one file, from one training, against one other file.*

**What this table shows, and what it does not.** In self-play these files are stronger than the ones before them. It does not show:

- *which part of the way made them so:* the new positions, the longer teaching, the new scores or the choice among several lengths. Only the pupil played the final; no twin has played one yet.
- *that it was the positions and not the teacher.* In both second lessons the two changed together: the new positions were scored by Stockfish 19 alone, the old ones by two programs.
- *that the positions must come from a search.* On the 128K a file taught with old and fresh positions, most of them from games, led as well (used openings). But 5.7 per cent of them had been asked in a search, all of these in the 128K's own. So this file cannot tell whether it matters more that positions are new or where they come from. A later test could, for the 48K; it stands below.
- *what a second training would bring.* It would give another file, and how far that would differ was not measured here. In other fields of machine learning, chance in the choice of data and in the start of a training moved results noticeably.[^bouthillier]

**A test that tells more** was read on 31 December 2026. On the 48K one network was taught further in four ways, six times each. Half of every lesson was the same mixture of ordinary positions; only the other half changed. The lessons with positions from a new search came out ahead of the other three, in self-play on fresh openings: by 8.9 Elo [6.8, 11.1] against ordinary positions alone, by 13.2 [10.8, 15.6] against ordinary ones repeated as often, and by 6.0 [4.2, 7.8] against fresh ones from the program's own games.[^newsearch] So it matters that the positions come from the new search. These are small steps, with one program and one starting network, and against itself. What they are worth against other programs, the test does not say.

**The positions left out.** RC1's network had still been taught the 43,597 of Fig. 22. The two lessons after it left them out: 43,520 in the first, the last 77 in the second. But both went on from RC1's network, so what it had learned from them may still be there.

**On the Commodore 64 no such lesson has reached a program yet.** After the first lessons no file led the standing network clearly. After a later one a file did, again on used openings; its final on fresh openings, as of 30 December 2026, morning, is still to be played.

For the second lesson on both Spectrums, programs that had no part in the training were asked, one of them from the project itself. They too scored worse against the new network than against the old one. That says nothing about programs that were not asked.

[Release candidate 4](https://github.com/Markus-Apfelbeck/retro-software/releases/tag/zx-calcsim-chess-2027-rc4) has been out since 30 December 2026. Its network has beaten the one of release candidate 3 in 160,000 games against itself, by 51.3 to 48.7 per cent. Against two programs without a part in its training it scored better than the network before it, but by too little to be told from a lean of their own (30 December 2026).

**The twin.** Part of a gain may come from teaching at all and not from the new positions. So a [twin](#w-twin) is always taught beside it: the same number of steps with the *old positions alone*. On the Spectrums these are not free of search positions either: about 2 in 100 come from searches of the 128K's program. The twin is not a perfect control, for something has to take the place of the new positions: it sees each old position twice as often as the pupil. So pupil against twin tells whether new and old positions together do better than the old ones alone. How much of the difference comes from the new positions themselves it cannot tell.[^twinfix] So far (30 December 2026, morning) the two were compared on used openings only. In the first lesson of the 48K its effect was only taken out of the pupil and the twin was not played. The first time it was played there, after the second lesson's teaching, it gained as well, though less than the pupil of its own length. The network of the final was longer and had no twin. One round later the old positions alone made the network clearly weaker, with a smaller error and with every check passed. On the Commodore 64 they did harm the very first time. Why is not known. All this is self-play on used openings. So the twin is a control and not a candidate.

**How far, and when to stop.** Nobody knows the right length beforehand, so several are played. It is time to stop when no length leads clearly, when the error falls much more on taught positions than on others, or when the gain is not seen from outside. The second of these is a fixed rule of the project: a network whose error falls more than twice as much on taught positions as on others is not played on. This is a rule of caution, and the one exception to "play it". Nobody has shown yet that 2 is the right mark. A network that stood almost exactly on it, and was let through, won its final; [chapter 17](https://chess.calcsim.de/book/ch17-testing/) tells the case.

Positions can be borrowed too. A file for the C128 that was taught with positions from the search of the C64's program lost in a first trial. In a later one they stood beside the C128's own and the old ones, and the pupil led clearly at both lengths. Both are self-play on used openings; as of 30 December 2026, morning, the final was still to come.

## 9. What worked, and what did not

![Nine matches in self-play with their margins, in Elo. Ahead: second lesson, 48K +31.0; second lesson, 128K +21.9; 96 for 64 sums, Willi +21.8; the board turned, 48K +19.6; first lesson, 128K +14.2; first lesson, 48K +11.7; fitted again, Willi IV.4 +4.1. Not ahead: fitted again, C64 −2.8; 48 for 32 sums, 128K −5.1. By the sign only: 128 for 96 sums and a newer recipe showed nothing; fewer positions, the old positions once more, and a first trial of the C64's positions on the C128 were behind.](figures/23-balance.svg)

*Fig. 23 — Nine matches of finished networks with their sizes, and five of which only the sign is told. The lessons are those of part 8. "Fitted again": the last few numbers of the network were set once more by trying small changes in games. Willi IV.4, with 64 sums, was the step before Willi V and was not released; the released Willi V has a fit of its own. The C64's match was played in the model, with a search rule on both sides that the released versions lacked.*

| What was tried | What the picture cannot say |
|---|---|
| A network for a hand-made evaluation | the largest single step: Karl +196 [187, 205], self-play |
| Positions from the own search on the C64 | after the first lessons no file led clearly; after a later one a file did, on used openings, its final still to be played (30 December 2026, morning); one taught from nothing, half on such positions, won its final |
| Output weights fitted again by games, Willi IV.4 | a first final of 16,000 games missed the mark, −0.3 to 8.5; a second on new openings passed |
| The same a second time on the C64 | promised a gain in the trial, lost as a finished file; 40,000 pairs and thirteen more matches to find out why |
| A newer training recipe | won on two machines, showed nothing on Karl; twelve trainings, 12,000 games |
| More positions, four fifths from games and one fifth from searches | nothing shown: 921,001 beside 7.4 million, 128K |
| Rare endings | the network is worse than old rules; not measured in Elo, the rules were kept |

*Table 6 — What stands behind Fig. 23. Two attempts, as with Willi IV.4's output weights, give chance two attempts as well; the page shown in [chapter 17](https://chess.calcsim.de/book/ch17-testing/) would not have allowed the second. Both finals of Willi IV.4 together give +4.1 [1.6, 6.6]. All Elo figures are self-play at equal time between versions of one program and must not be added up or compared between machines.*

Most ideas do not work, and that is normal. Of 412 networks taught up to 27 December 2026, six play in released programs; the two of this article are younger and not in this count.[^collection]

## 10. What it takes

Less computing than is often thought for the teaching, and more than is often thought for the testing. All times are from present-day computers that had other work beside it, so they are rough.

| | Example of part 11 | Spectrum 48K | Willi V |
|---|---:|---:|---:|
| Sums a view | 16 | 16 | 96 |
| Weights of the rows | 12 KB | 12 KB | 72 KB |
| Positions kept apart | 59,125 | 184,472 | 1,563,794 |
| Positions taught | 471,087 | 8,281,646 | 12,451,976 |
| Positions in one step | 16,384 | 16,384 | 16,384 |
| Passes, then passes with the pull into the byte | 52 + 0 | 160 + 32 | 160 + 32 |
| Steps in all | about 1,500 | about 97,000 | about 146,000 |
| Size of a step (*learning rate*), first and last | 0.001 to 0.0000024 | 0.004 to nearly 0 | 0.004 to nearly 0 |
| The same in the last 32 passes | | 0.0006 to nearly 0 | 0.00009 to nearly 0 |
| Time of the training | part of 7 to 9 minutes, one core | 16 minutes, one core | 19 minutes, a graphics processor |

*Table 7 — The first training of three networks. The size of a step falls along a cosine for the two large ones, slowly at first and at the end. From the logs of the trainings.[^effort]*

**The positions cost more than the teaching.** Each of Willi's 14,015,770 positions was scored by Stockfish 19, which searched 5,000 positions for it. That makes about 70 billion positions searched for 72 KB of weights. (With its tables of products Willi V takes 168 KB.) At the pace measured, about a million scores an hour on one core, it is 14 hours of one core. The teaching took 19 minutes.

**The games cost the most.** Here is one lesson of part 8, the one that brought the 48K +31.0 Elo:

![Five bars, hours of one processor core. Playing for positions 0.7, scoring 2.9 million positions 2.9, teaching a few minutes, the trial with 320,000 games 5.2, the final with 160,000 games 2.6.](figures/24-effort.svg)

*Fig. 24 — Where the time goes in one lesson: about two thirds of it into the test games. The later games before the judges are not in the picture.*

Such games are not played on a Spectrum. A model of the program plays them on a fast computer, about 62,000 an hour on one core, and it counts the clock cycles that the real machine would need. The final alone, 160,000 games at 10 seconds a move and some 60 moves a side, would keep one real Spectrum busy for six years. From RC1 to RC3 the project played more than a million of them. For the last step of Willi V, the fit of its output, there were 405,000 games.

**What a beginner needs is far less:** one computer, the few minutes of part 11, and then an evening for a million positions and some ten thousand games.

## 11. The checklist, and how to begin tonight

**In this order:**

1. Write the evaluation as one routine that can be exchanged. Keep the old one.
2. Take 768 questions, two views, 16 sums, a clip, one weight for each sum. Nothing else.
3. Make the update by rows, and beside it the count from the board. Compare them at every position of a search.
4. Keep whole games apart before the first training.
5. Teach first with the program's own search as the teacher. It shows whether the parts fit.
6. Round. Compare trainer, model and machine on a thousand positions, to the last unit. Plant a fault.
7. Run the byte check with many queens.
8. Count the clock cycles, all of them.
9. Play the hand-made evaluation, at equal time, in pairs, with the number of games fixed.
10. Then widen: 16, 32, 64, until the clock says no.
11. Then a stronger teacher, more positions, several trainings of each recipe. Two trainings of the same recipe can lie ten Elo apart, and a match, however long, compares two files and not two recipes.
12. Then teach on, with the twin.
13. Choose on used openings, measure on fresh ones, once.
14. Ask judges from outside. Then the challenger.
15. Write down what failed.

**The programs are public.** These commands were run from a fresh copy of the repository. They need a C compiler, `make`, a Unix shell and Python 3 with the modules `chess` and `numpy`.

```
git clone https://github.com/Markus-Apfelbeck/retro-software
cd retro-software
sh training/example/first-network.sh
```

This plays the games, teaches the network of Fig. 14 and lets it play its teacher. Run twice for this article, it took seven and nine minutes on one core, with the same result to the last game. The pupil scored 47.0 per cent in 200 games: 73 won, 42 drawn, 85 lost. Those who have read part 6 know that this alone leaves open which of the two is stronger. On another computer the same commands gave 42.8 per cent; the training is not the same there to the last digit. Together, 44.9 per cent in 400 games, the two runs speak for the teacher. The example shows the way and not a strong network.

```
cd training
mkdir check
for c in q2 q3 qq q5 heavy
do python3 bytecheck/make_positions.py $c 3000 1 > check/$c.fen
done
```

A sixth file holds ordinary positions from games, one on each line. Those of part 2 will do. Then ask a network that is known to fail:

```
cp article/data/thousand.fen check/game.fen
python3 bytecheck/check_bytes.py --sums 64 check \
  ../networks/willi/first/sf-wide-64q48s-2-0.8c.h
```

It must complain; with five queens on one side it found 2,884 of 3,000 boards outside. This is the planted fault of the check, and the program ends with an error status on purpose, as the next one does too. The check reads the files of the trainers for 8-bit sums. The network of the first example keeps its sums in 16 bits, so it has no byte to leave and cannot be checked with it.

```
sh gate/example.sh
```

asks whether a network knows what a man won early is worth, in a few seconds. The example, Karl's network, does **not** pass, and the program says so. It was written after that network had been taught.

**Two small checks of this article** can be repeated as well: `tools/packed.c` makes the trial of part 3 with four sums in one number, and `tools/bounds.py` adds up the largest weights as in part 5.

**From the example to a network for the Z80.** The example's trainer, `karl/tools/nettrain.c`, makes sums of 16 bits. The 48K's kind, with sums in a byte, one table of products and the board turned by the king, comes from `training/trainers/nettrain-tables.c`, Willi's from `nettrain8.c`; each explains its switches at its head. The finished file of the 48K is simple:

| Bytes | Content |
|---|---|
| 4 | a head; its first byte is the number of sums, 16 |
| 16 | the start of each sum, with 128 added |
| 12,288 | the rows: man (own pawn to king, then the other side's), square a1 to h8, sum |
| 8,192 | the table of products, 256 entries for each sum of both views; all are the one table of part 2 or its counterpart for the five sums that are subtracted |

The program on the tape keeps one table only.

*Published with this article:* the script that computes Fig. 4 to Fig. 7 from the network's file, the one that counts pairs, and the programs for teaching on (`training/example/teach-on.sh` and what belongs to it). The example for teaching on took eleven minutes of one core in one run and fifteen in another. In the first run no network led clearly, so the old one stayed. In the second the longer pupil led clearly and its twin did not; a final on fresh openings would have to follow. Such small trials are for learning the way, not for a result.

**Where to read on.** [Chapter 17](https://chess.calcsim.de/book/ch17-testing/) of the book *Retro Computer Chess* follows one version from the idea to the release and tells how a change is tested. The project's way from an idea to a release is in [METHOD.md](../../METHOD.md).

**The limits of this article.** All sizes, prices and gains are from one project, its programs and its machines. Nearly all gains are self-play. No published measurement was found of a network of whole numbers with 8 to 128 sums on a processor without an instruction for multiplying; that does not mean there is none.

## 12. What should be done differently

What cost days was seldom the training; it was everything around it that nobody had checked. Next time the checks come first: the known game, the planted fault, the queens and the count of clock cycles stand before the first network is taught. Every network that is not plainly broken is played, at equal time, and none is put aside because its error is larger. The finished, rounded file is what plays, from the first trial on, because a gain promised by a half-made one may not arrive. And a program from outside is asked after the first gain at home, not after the fifth.

## Ten words

- <a id="w-sum"></a>**Sum.** One of the 16 or 96 running totals to which the men on the board add their rows.
- <a id="w-clip"></a>**Clip.** The rule that a sum below 0 counts as 0 and one above the top as the top.
- <a id="w-epoch"></a>**Epoch,** or pass. One run of the training through all its positions.
- <a id="w-elo"></a>**Elo.** The measure of playing strength. Ten more are about 1.4 more points in a hundred games.
- <a id="w-margin"></a>**Margin.** The range in square brackets behind a result. It is made so that it holds the true value in 95 of 100 matches.
- <a id="w-pair"></a>**Pair.** Two games from one opening with colours exchanged. It is the unit of every count.
- <a id="w-twin"></a>**Twin.** A second network taught for just as long, but without the new thing, for comparison. In teaching on, it sees each old position twice as often.
- <a id="w-judge"></a>**Judge.** A program, as a rule from other hands, that plays both versions; its own reliability is tested first.
- <a id="w-used"></a>**Used and fresh openings.** Used ones have served for a choice before. Fresh ones have never been played, as far as the records showed, and are read once.
- <a id="w-self"></a>**Self-play.** Games between two versions of the same program. How much of such a gain arrives against others is not known in general.

## How to redraw and compute it again

In this folder, with Python 3 and, for the first three, the module `chess`:

```
python3 tools/worked.py ../../xaver/engine/data/zx48-net16h.zn     # Fig. 2 to Fig. 7, every row and sum
python3 tools/vanish.py ../../xaver/engine/data/zx48-net16h.zn     # Fig. 16
python3 tools/xaver48.py ../../xaver/engine/data/zx48-net16h.zn < data/thousand.fen     # the network's part of the value, for any positions
python3 tools/pairs.py match1340.pgn     # the margin of part 6, from the games of the match page
python3 tools/figures.py     # all drawings
cc -O2 -I ../../willi/c tools/packed.c -o packed && ./packed     # part 3, four sums in one number
python3 tools/bounds.py ../../xaver/engine/data/zx48-net16h.zn     # part 5, the largest sums the file allows
```

`data/` holds the two curves of Fig. 14 and the 1,002 positions of part 2.

[^mirror]: CalcSim, 'The networks of Xaver', table of matches, <../../networks/xaver/README.md> (accessed 29 December 2026).
[^script]: The script `xaver48.py` and the positions are published with this article. The network's file: `xaver/engine/data/zx48-net16h.zn` in the repository, <https://github.com/Markus-Apfelbeck/retro-software>. Its form is described in `xaver/engine/src/xnet48.asm`.
[^nasu]: Yu Nasu, 'Efficiently Updatable Neural-Network-based Evaluation Functions for Computer Shogi', report for the 28th World Computer Shogi Championship (2018, in Japanese), p. 4, <https://github.com/ynasu87/nnue/blob/master/docs/nnue.pdf>; read in the unofficial English translation by Dominik Klein, <https://github.com/asdfjkl/nnue> (accessed 27 December 2026). The report gives no gain in strength.
[^clocks]: Counted from `xaver/engine/src/xnet48.asm` and `willi/m68k/68000/net.s` in the repository with the processors' tables of instruction times. The average for the 48K comes from a search of 1,050,350 positions, those for Willi V from the project's record of its version. On the Amiga the first 16 sums are mostly silent and are then not looked up, so that the 38 cycles are an upper bound. Positions in ten seconds: clock rate times ten, divided by the cycles of a position.
[^width]: CalcSim, 'The networks of Willi', <../../networks/willi/README.md> (accessed 29 December 2026), for the first step; chapter 13 of *Retro Computer Chess* for the second; the project's record of the match of 96 against 64 sums for the third. The margins: +88 [74, 103], +50 [38, 63], +22 [15, 29].
[^karl]: CalcSim, 'The networks of Karl', <../../networks/karl/README.md> (accessed 29 December 2026).
[^veness]: Joel Veness, David Silver, William Uther, and Alan Blair, 'Bootstrapping from Game Tree Search', *Advances in Neural Information Processing Systems 22* (2009), table 2, p. 7 of the file, <https://proceedings.neurips.cc/paper/2009/file/389bc7bb1e1c2a5e7e147703232a88f6-Paper.pdf> (accessed 29 December 2026).
[^ruoss]: Anian Ruoss and others, 'Amortized Planning with Large-Scale Transformers: A Case Study on Chess', *38th Conference on Neural Information Processing Systems* (2024); text read: <https://arxiv.org/abs/2402.04494>, p. 3 and table 1 (accessed 27 December 2026). These networks have 9 to 270 million weights.
[^adam]: Diederik P. Kingma and Jimmy Ba, 'Adam: A Method for Stochastic Optimization', *International Conference on Learning Representations* (2015), algorithm 1, p. 2, <https://arxiv.org/abs/1412.6980> (accessed 29 December 2026).
[^curve]: The curve of the example: output of `first-network.sh`, run for this article. Willi's: the log of the training, 12,451,976 positions taught and 1,563,794 kept apart, 160 passes and 32 in whole numbers, 19 minutes on a graphics processor. The output was afterwards fitted by games, and for that no error was measured.
[^jacob]: Benoit Jacob and others, 'Quantization and Training of Neural Networks for Efficient Integer-Arithmetic-Only Inference', *2018 IEEE/CVF Conference on Computer Vision and Pattern Recognition* (2018), 2704-2713, <https://doi.org/10.1109/CVPR.2018.00286>; text read: <https://arxiv.org/abs/1712.05877>, section 3, p. 5 (accessed 27 December 2026).
[^wrapnet]: Renkun Ni and others, 'WrapNet: Neural Net Inference with Ultra-Low-Resolution Arithmetic', arXiv:2007.13242 (2020), table 1, p. 3, <https://arxiv.org/abs/2007.13242> (accessed 27 December 2026). Exactly: 1.72 per cent, 88.46 and 44.04.
[^adaround]: Markus Nagel and others, 'Up or Down? Adaptive Rounding for Post-Training Quantization', *Proceedings of the 37th International Conference on Machine Learning*, Proceedings of Machine Learning Research, 119 (2020), 7197-7206; text read: <https://arxiv.org/abs/2004.10568>, p. 6 and tables 5 and 7 (accessed 27 December 2026). The gain was shown for weights of 4 bits, not for 8.
[^lambert]: Nathan Lambert and others, 'Objective Mismatch in Model-based Reinforcement Learning', *Proceedings of the 2nd Conference on Learning for Dynamics and Control*, Proceedings of Machine Learning Research, 120 (2020), 761-770; text read: <https://arxiv.org/abs/2002.04523>, p. 4 and fig. 3, p. 5 (accessed 27 December 2026).
[^best]: CalcSim, 'The neural networks of CalcSim Chess', <../../networks/README.md> (accessed 29 December 2026).
[^curse]: James E. Smith and Robert L. Winkler, 'The Optimizer's Curse: Skepticism and Postdecision Surprise in Decision Analysis', *Management Science*, 52.3 (2006), 311-322 (pp. 311-313), <https://doi.org/10.1287/mnsc.1050.0451> (accessed 29 December 2026).
[^fishtest]: Stockfish project, 'Statistical Methods and Algorithms in Fishtest', <https://official-stockfish.github.io/docs/fishtest-wiki/Fishtest-Mathematics.html> (accessed 29 December 2026). The page shows the practice; it does not prove it.
[^method]: CalcSim, 'From an idea to a stronger chess program', <../../METHOD.md> (accessed 29 December 2026), table of pairs and margins.
[^johari]: Ramesh Johari, Leo Pekelis, and David Walsh, 'Always Valid Inference: Continuous Monitoring of A/B Tests', arXiv:1512.04922v3 (2019), p. 3, <https://arxiv.org/abs/1512.04922> (accessed 29 December 2026). The figure is for 10,000 samples and does not come from chess.
[^dwork]: Cynthia Dwork and others, 'Generalization in Adaptive Data Analysis and Holdout Reuse', *Advances in Neural Information Processing Systems 28* (2015); text read: <https://arxiv.org/abs/1506.02629>, section 5 and fig. 2 (accessed 29 December 2026).
[^recht]: Benjamin Recht, Rebecca Roelofs, Ludwig Schmidt, and Vaishaal Shankar, 'Do ImageNet Classifiers Generalize to ImageNet?', *Proceedings of the 36th International Conference on Machine Learning*, Proceedings of Machine Learning Research, 97 (2019), 5389-5400; text read: <https://arxiv.org/abs/1902.10811>, introduction and section 5.1 (accessed 29 December 2026).
[^collection]: CalcSim, 'The neural networks of CalcSim Chess', as above. A match is marked there as too short if its margin holds zero and is wider than 20 Elo. The six networks are those of Willi in 2026.10 and 2026.11, of LEO, Xaver, Karl and Simon. The networks of the two examples of this article are younger and are not in the count.
[^effort]: CalcSim, logs of the trainings. The time of the 48K is that of one of six networks taught side by side, each on one core; Willi's too was one of six. The passes of the example were set at 60, and the training stopped by itself after 52. Steps: positions taught, divided by 16,384, times the passes. The 4.7 million an hour come from 14,000 games of the 48K's program, played for the lessons of part 8; for the first network this was not logged. A million scores an hour: from 500,000 positions. 62,000 games an hour: a rounded pace from the project's records. The hours of Fig. 24 are reckoned from these paces; for the teaching only the time of eight lessons together was logged, 5.5 minutes.
[^agz]: David Silver and others, 'Mastering the Game of Go without Human Knowledge', *Nature*, 550 (2017), 354-359, <https://doi.org/10.1038/nature24270>; quoted from the authors' manuscript, p. 30, <https://discovery.ucl.ac.uk/id/eprint/10045895/1/agz_unformatted_nature.pdf> (accessed 29 December 2026).
[^lc0]: Leela Chess Zero project, 'FAQ', <https://lczero.org/dev/wiki/faq/> (accessed 29 December 2026).
[^deng]: Alex Deng, Yicheng Li, Jiannan Lu, and Vivek Ramamurthy, 'On Post-selection Inference in A/B Testing', *Proceedings of the 27th ACM SIGKDD Conference on Knowledge Discovery and Data Mining* (2021), <https://doi.org/10.1145/3447548.3467129>; text read: <https://arxiv.org/abs/1910.03788>, p. 2 and fig. 1 (accessed 29 December 2026).
[^bertrand]: Quentin Bertrand, Wojciech Marian Czarnecki, and Gauthier Gidel, 'On the Limitations of the Elo, Real-World Games are Transitive, not Additive', *Proceedings of the 26th International Conference on Artificial Intelligence and Statistics*, Proceedings of Machine Learning Research, 206 (2023); text read: <https://arxiv.org/abs/2206.12301>, pp. 1, 3 and 8-9 (accessed 29 December 2026).
[^wang]: Tony T. Wang and others, 'Adversarial Policies Beat Superhuman Go AIs', *Proceedings of the 40th International Conference on Machine Learning*, Proceedings of Machine Learning Research, 202 (2023); text read: <https://arxiv.org/abs/2211.00241>, pp. 1-3, 6 and 58 (accessed 29 December 2026). The weakness was found by a program trained for it; an ordinary challenger need not find it.
[^balduzzi]: David Balduzzi and others, 'Re-evaluating Evaluation', *Advances in Neural Information Processing Systems 31* (2018); text read: <https://arxiv.org/abs/1806.02643>, pp. 3 and 4 (accessed 29 December 2026).
[^elf]: Yuandong Tian and others, 'ELF OpenGo: An Analysis and Open Reimplementation of AlphaZero', *Proceedings of the 36th International Conference on Machine Learning*, Proceedings of Machine Learning Research, 97 (2019); text read: <https://arxiv.org/abs/1902.04522>, p. 8 (accessed 29 December 2026).
[^tan]: Daniel Tan and Neftali Watkinson Medina, 'Study of the Proper NNUE Dataset' (2024), preprint, <https://arxiv.org/abs/2412.17948>, pp. 4-9 (accessed 29 December 2026). The paper describes a filter; it does not compare filtered with unfiltered positions.
[^tdleaf]: Jonathan Baxter, Andrew Tridgell, and Lex Weaver, 'TDLeaf(lambda): Combining Temporal Difference Learning with Game-Tree Search', *Proceedings of the Ninth Australian Conference on Neural Networks* (1998), 168-172; text read: <https://arxiv.org/abs/cs/9901001>, pp. 3-5 (accessed 29 December 2026).
[^colbert]: Ian Colbert, Alessandro Pappalardo, Jakoba Petri-Koenig, and Yaman Umuroglu, 'A2Q+: Improving Accumulator-Aware Weight Quantization', *Proceedings of the 41st International Conference on Machine Learning*, Proceedings of Machine Learning Research, 235 (2024), 9275-9291, <https://proceedings.mlr.press/v235/colbert24a.html>, pp. 1-3 of the text (accessed 29 December 2026). Shown for image networks.
[^bouthillier]: Xavier Bouthillier and others, 'Accounting for Variance in Machine Learning Benchmarks', *Proceedings of Machine Learning and Systems* (2021); text read: <https://arxiv.org/abs/2103.03098>, pp. 1-4 and 9 (accessed 29 December 2026).
[^records]: Some older records of games were written in forms that the program searching them did not read until 30 December 2026. The five finals of the two Spectrums quoted here have been checked again since: none of their openings had been played before in the project's records; about 4 in 1,000 at most led to a position that an earlier game had also reached.
[^twinfix]: Corrected on 30 December 2026. The passage had said that the twin shows what the new positions add.
[^newsearch]: CalcSim, project measurement, 31 December 2026: 40,000 pairs of games for each training, margins of 98.33 per cent because three questions were asked at once. Of the 40,000 openings 1,708 were later found to meet positions of older games; without them all three results stand. In the half that changed, each position of the search was shown about eleven times, in the first comparison each ordinary one about once; whether such repeating costs anything has not been shown. In that comparison the ordinary positions also carried the result of their game as a tenth of their mark, where they had one; the others carried none. The fresh positions came from several times as many games as those of the search. Of the ordinary positions 5.7 in 100 come from earlier searches, and the starting network had been taught with such positions before. None of these networks is part of a released program; the one they all started from is that of release candidate 3. [Chapter 17](https://chess.calcsim.de/book/ch17-testing/) has a drawing.
