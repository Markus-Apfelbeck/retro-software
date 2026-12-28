# From an idea to a stronger chess program

This is the method by which the chess engines in this repository are improved. It answers three questions: how an idea is
tried in minutes and not in weeks, how chance is kept from looking like progress, and what has to be true before a
change is released.

The steps with a C model need the engine's folder `model/`; the commands and the numbers of one engine are in the
`README.md` there. A model is published together with the release that contains its rules. Where an engine has no
`model/` yet, it follows with its next release.

## The way in short

| Step | Question it answers | Who |
|---|---|---|
| 1. Idea | What should become better, and why? | anybody |
| 2. Model | Does the C model still equal the machine code before the change? | anybody |
| 3. Cost | How many processor clocks does the change cost? | anybody, for engines with a measuring program; otherwise a maintainer |
| 4. Registration | What will be played, and what counts as passed? | anybody, before the first game |
| 5. Screen | Is the idea worth a long test? | anybody |
| 6. Final | Is the gain real? | anybody |
| 7. Machine code | Does the change work on the machine, in its memory and time? | the author or a maintainer |
| 8. Games against other programs | Does the gain hold outside the family? | a maintainer |
| 9. Release | Is everything built, tested and written down? | a maintainer |

Most ideas end at step 5. That is normal and no failure: a result that says "not shown" is recorded like any other.

## Why a C model

The engines are written in machine code for processors of the 1970s and 1980s. Playing thousands of test games in an
emulated machine takes days. The model is the same engine in C: the same rules, the same tables, the same limits. It runs
many times faster on a present-day computer, so an idea can be tried in minutes. The machine code gets only what has won.

**The model is only worth something if it is equal.** "About the same strength" is not enough, because a small difference
hides the effect of a small change. Equal means that for the same position, depth and settings the model and the machine
code give

- the same number of positions visited,
- the same value and the same best move,
- the same transposition table, the memory in which the engine keeps positions it has already seen. Its contents are
  compared directly, or by further searches that start on the table the last search has left.

The program in `model/proof/` compares them. It asks both sides the same questions and writes their answers as text; the
two texts must be the same. The positions include rare ones: many queens, crowded boards, promotions, en passant, lost
castling rights, a fifty-move count close to its end, and a table filled with old entries. Single positions are not
enough: the proof also plays whole games, because some differences show only after many moves.

**When they differ,** the first differing line shows where to look. The machine code is the reference. A peculiarity of
the machine code belongs in the model too, even when it looks like a mistake. Its repair is a change of its own and
goes through the same steps.

## 1. The idea

One idea changes one thing. Good sources are a lost game, a position the engine misjudges, a well-known technique from
the literature, or a rule that costs much time. The idea is written down in two sentences: what changes, and why it
should help.

## 2. The model with the change

A rule in the model has the same name as in the machine code and is a switch, set when the program is built. First the
proof runs without the change. Then the model is built twice: once as it is, called the *base*, and once with the change.

If the machine code already has the switch, the proof is run with the switch on as well. If it does not, the equality of
the changed form is proven in step 7.

## 3. What the change costs

A better rule that needs more time can make the program weaker. So the test games are played on a clock that counts
processor clocks, not seconds: each side pays, for every position it visits, the average its machine code needs.

- The average is measured on the assembled machine code, for the base and for the changed engine.
- At least 200 positions are used, one from each of 200 games, from openings to end games. The program `fromgames` draws
  them from the games that `match -g` has written.
- The search depth is the one the engine reaches in its games.
- The average is an estimate. Its uncertainty is found by drawing the same number of positions again at random from the
  list, with repetition, a thousand times: the middle 95 % of the averages are its interval.

If the machine code of the change does not exist yet, its cost is estimated and the estimate is named as such. An honest
way is to play twice, with a low and a high estimate. Equal costs for both sides answer only the question which rule is
better at the same number of positions.

## 4. The registration

A test is written down before its first game. This is the most important step. Whoever looks at results first and chooses
the rule afterwards will always find a gain somewhere.

A registration is a short text in the issue of the idea. GitHub keeps its time. It names

```
Question:      Is ENGINE stronger with CHANGE, at LEVEL?
Base:          version or commit
Change:        the switch and its value, or the commit
Clocks:        base ..., changed ..., measured on ... positions, intervals ...
Level:         average time a move, longest time a move
Start lines:   how they were made, how many, the file's SHA-256
Games:         ... pairs, all played
Passed when:   the 95 % interval lies wholly above 0
Read:          once, when all pairs have ended
Not covered:   what this test cannot say
```

After the first game nothing in it is changed. If a mistake is found later, the test is stopped, the mistake is named, and
a new test with new start lines begins.

## 5. and 6. Screen and final

**Pairs.** The two engines play each start position twice, with colours exchanged. This removes most of the advantage a
position gives to one side. The unit of all counting is the pair, not the game, because the two games of a pair are not
independent.

**Start lines.** `starts` makes them: some random moves from the first position, kept when the position is about level, no
position twice. A line is used for one test only. The final has new ones.

**Controls.** Before the first test on a computer, the base plays against itself. With equal clocks, both games of every
pair must be the same game, and the score is exactly 50 %. A second control makes one side 5 % more expensive and shows
how much a percent of time is worth. The control also shows how much time a move really took: positions a move times
clocks for each position, divided by the clock rate of the processor. It must agree with the level.

**Screen.** The change plays a first match, for example 4,000 pairs. It has passed when the whole 95 % interval lies above
0. Otherwise the test is over.

**Final.** Only what passed the screen plays a second match, for example 8,000 pairs, on new lines. It has passed under the
same condition. The gain that is reported is the one from the final. The gain from the screen is usually too high,
because a change that had good luck is more likely to get through.

**Several changes.** Two changes that win alone can disturb each other. Changes that have passed are built together and play
the best single one on new lines before they go in together.

### Reading a result

`match` prints one line: games, score, Elo with its 95 % interval, how many pairs ended with 0, 1/2, 1, 1 1/2 and
2 points, how many pairs were the same game twice, and how many positions each side visited for a move.

*Elo* is the usual measure of playing strength; 10 Elo correspond to a score of 51.4 %. The interval says how far the true
value may be from the measured one by chance. In matches between two close versions it is about this wide:

| Pairs | Interval, Elo |
|---:|---:|
| 500 | ±18 |
| 1,000 | ±13 |
| 2,000 | ±9 |
| 4,000 | ±6.5 |
| 8,000 | ±4.6 |
| 16,000 | ±3.3 |

Four times the games halve the interval. A gain of 3 Elo is real progress, but 1,000 pairs cannot show it.

| Interval | Meaning |
|---|---|
| +9 [+3, +15] | passed: stronger in this test |
| +4 [-2, +10] | not shown; this means neither "no gain" nor "probably a gain" |
| -8 [-14, -2] | weaker in this test |

**Why the result is read only once.** Whoever looks again and again and stops at the first good moment will stop at a lucky
one. A result is read when all registered games have been played. A match is not extended because it was close.

**Why there is a final.** A useless change passes one test by chance in about 2.5 % of cases. Among ten useless changes, at
least one passes with a chance of about 22 %. That a useless change passes both screen and final happens in about 0.06 %
of cases.

**Faults.** If a game cannot be played to its end, or an engine makes an illegal move, the pair is not simply left out. The
reading waits until the cause is known.

## 7. Machine code

The rule is written in the assembler source as a switch that is off by default, so that every released program is still
built byte for byte. It has to pass

- the build of all older versions, unchanged;
- the proof against the model, now with the switch on;
- a comparison of the measured clocks with those the test was played with. If the machine code is more expensive, the final
  is played again with the true figure, on new lines;
- the memory limit of the machine;
- the engine's own tests: counting all legal moves to a given depth, making and taking back moves, mates, repetition and
  stalemate, time limits.

## 8. Other opponents

A match between two versions of the same engine usually shows more than the change is worth against others: both know
the same and make the same mistakes. Before a release the new version therefore plays other programs, on the emulated
machine, under the same rules: conditions registered, all games played, read once.

These games need a test system that is not part of this repository. A maintainer runs them and reports the result in the
issue, whatever it is.

## 9. The release

A version is released when it builds from the sources, passes its tests, and its result has been registered and read. The
`CHANGELOG.md` of the program names the change, the number of games, the score and the interval.

## Errors are named

Mistakes happen: a wrong setting, a counting error, a test that measured something else. They are written down where the
result stands, with what was wrong, which results are affected and what was repeated. A result is not deleted because its
test had a fault. This costs a few lines and saves others the same mistake.

The same holds for tests that were not passed. They are reported with the same figures as those that were.

## What a model cannot say

- Games between two versions overstate a gain and say nothing about another opponent.
- The clocks for each position are an average. The real program is slower in some positions and faster in others.
- Start lines from random moves are not the openings of real games.
- The model has no screen, keyboard, disk or interrupts, and usually no opening book. Faults there show only on the
  machine.
- A model that stops every search after a fixed number of positions cuts nearly every search in the middle. The real
  program may stop between two depths. A rule about unfinished searches then looks better in the model than it is. A model
  should therefore use the program's own time rule where it can.
- A 95 % interval is wrong in one case out of twenty. It covers chance only, not a wrong clock or a mistake in the test.

## A first try

1. Clone the repository and open `model/README.md` in the folder of an engine that has one.
2. Follow *Build* and *First example*. The result must agree with the one printed there.
3. Choose one rule from *Rules and their names*, change its value, and play 500 pairs. That is no proof, but it shows
   how everything works.
4. If the idea looks interesting, open an issue with the form *Engine idea*, write the registration, and make new lines.
