# Teaching a finished network on

A small network that already plays could be made stronger in self-play on two of the machines tried in the project, and not yet on the Commodore 64, without a new
shape, a new byte or a new processor clock. It is taught a little further, half with the positions it was made from, its *old rows*, half with positions at which its
own search asks it for a value, the *new rows*. A row is one position with a score. This page tells how, with programs that anybody can run. The whole story, from
the first network on, is in [the article on the project's small networks](https://chess.calcsim.de/news/small-neural-networks/).

**Who plays.** Xaver is the project's chess program for the ZX Spectrum, LEO the one for the Commodore 64 and 128, Willi the one for the Amiga, Karl the one for the
PC.

**Five words used below.**

- *Sums*: the numbers that the first layer adds up from the men on the board. A network of 16 sums is a small one.
- *Centipawn*: a hundredth of a pawn, the unit of the scores.
- *Self-play*: games between two versions of the same program.
- *Arms*: several candidates that play side by side against the same network, on the same openings.
- *Standard error*: how far a result strays by chance. If two versions are equal, one of them comes to lead by three standard errors in fewer than one try in three
  hundred.

**What two files made in this way scored.** Two finals between versions of the project's own programs, each on openings that no program had played, as far as
the records showed,[^records] each read once.
They were played against the version before, which had already been taught on once, without the old rows' part (see step 3). The 48K's network plays in release
candidate 3, the 128K's in its 2027 RC1.

| Program | Sums | This file against the version before, self-play, 95 % | Games |
|---|---:|---:|---:|
| Xaver, Spectrum 48K | 16 | +31.0 Elo [+29.5, +32.5] | 160,000 |
| Xaver, Spectrum 128K | 32 | +21.9 Elo [+20.4, +23.4] | 160,000 |

**What these finals show, and what they don't.** They show that these two files are stronger in self-play than the files before them. They don't show which part of
the way made them so: the new positions, the longer teaching, the new scores or the choice of the length. The new positions had one teacher, the old rows two. And
each figure is one file, from one training (the mean of two orders of the same rows), against one other file; how far another training would differ hasn't been
measured. **A later test tells more,** read on 31 December 2026, for the Spectrum 48K only. One network was taught on in four ways, six times each; half of every
lesson was the same mixture of ordinary rows, and only the other half changed. The lessons with rows from a new search came out ahead of all three others, in self-play
on fresh openings, 40,000 pairs for each training: by 8.9 Elo [+6.8, +11.1] against ordinary rows alone, by 13.2 [+10.8, +15.6] against ordinary rows repeated as often,
and by 6.0 [+4.2, +7.8] against fresh rows from the program's own games (margins of 98.33 per cent, since three questions were asked at once). So it matters that the
positions come from the new search. These are small steps, with one program and one starting network, against itself; what they are worth against other programs, the test
doesn't say. Of the 40,000 openings 1,708 were later found to meet positions of older games; without them all three results stand.
Each position of the search was shown about eleven times, each ordinary one of the first comparison about once; whether such repeating costs anything has not been
shown. In that comparison the ordinary rows also carried the result of their game as a tenth of their mark, where they had one; the others carried none. None of these networks is part of a released program. Of the ordinary rows 5.7 per cent come from earlier searches, and the starting network had been taught with such rows before. The Commodore 64 stands on the other side of the scale: there several such lessons brought nothing, and the first file that leads, on openings used before,
hadn't played its final by the morning of 30 December 2026.

For both machines, programs that had no part in the training, one of them from the project itself, also scored worse against the new network than against the old
one. That says nothing about any other program, and neither figure of the table foretells a match against a challenger.

## Try it

    sh training/example/first-network.sh
    sh training/example/teach-on.sh

need a C compiler, `make`, Python 3 and a Unix shell. The first makes a network of 16 sums from nothing. The second teaches it on and makes four finished networks,
two with new rows and two *twins* without them; each plays the first network. That took three and eleven minutes on one core of a modern computer. The four scored
50.7 to 52.4 % in 2,000 games each, the two with new rows ahead of the two twins, but not by more than chance allows, and **none led by three standard errors. So the
example ends with "the standing network stays".** It is left so. In a second run, on another computer, the longer of the two with new rows did lead by more than
three standard errors: at this size two runs can end differently. It shows how the parts fit together, and how much a match of this size can't see. It also plays
what its own programs warn of: with so few old rows the twins learn by heart, and one of them is stretched beyond what was learnt. In earnest neither would be
played.

## The way

| Step | Program | What it answers |
|---|---|---|
| 1. The search's own positions | `rows/asked.c` | Where is the network asked? |
| 2. Their scores | `rows/score-rows.c` with any UCI engine | What would a stronger program say there? |
| 3. Teaching on, and the twin | `trainers/teach-on.c` | What does it learn, and does it only remember? |
| 4. Finished networks at several lengths | `trainers/finish-net.c` | What is left of it in whole numbers? |
| 5. The checks | `trainers/net-check.c`, `bytecheck/` | Does the engine compute the same? Does every sum stay inside its byte? |
| 6. The arms, several candidates side by side | `gate/arms.py` | Which one leads on openings that were played before? |
| 7. The final, at equal time | as in [`METHOD.md`](../METHOD.md) | Is the gain real, on openings nobody has played? |

**1. Ask where the network is asked.** The positions of played games are tidy. Most positions at which a search wants a value are not: a man hangs, one side is a
rook up, a line has been tried that nobody would play. `asked.c` lets the engine play against itself and keeps some of these positions by lot. The project took the
search of the network that stands. In one trial a file taught with another machine's positions, the Commodore 64's for the Commodore 128, lost; in a later one they
stood beside the Commodore 128's own, and the file led (see "What did not work").

**2. Score them, and keep the quiet ones.** `score-rows.c` asks an unchanged UCI engine. The project's networks were scored by [Stockfish
19](https://stockfishchess.org) at 5,000 nodes a position, the older rows also by [Rebel 17](https://rebel7775.wixsite.com/rebel). Positions in check go, and those
whose best move captures or promotes; that is about half. Mates and scores of 15 pawns or more go too. Checks and captures were left out because the network is asked
when the captures are over and should not learn what a capture brings. Whether that is best has not been tried. The score has to be for the side to move;
`teach-on.c` refuses rows that look otherwise.

For the two networks above the quiet positions were not taken as they came. Which positions the search showed at all was left to chance. Doubles, checks and captures
went. Half of what was taught carries no other condition: every such position that was left was taken. A quarter had few men. In the last quarter a capture stood
against the best quiet move. For the 48K 1.6 of 2.9 million scored positions were kept. Whether this mixture matters has not been tried. The example takes them as
they come.

**3. Teach on, half old and half new.** `teach-on.c` starts from the finished network. Only the first layer moves, the weights and the starting values of the sums,
in steps of a sixteenth, at a low rate, for some 2,000 batches of 16,384. The output stays, for the margins of the search, the distances at which it gives a line up,
are fitted to it. Two runs with another order of the rows are averaged; they come out almost alike.

**What a score is made of.** For the Spectrums a row's target is nine tenths the teacher's score and one tenth the result of its game, for Willi on the Amiga eight
and two tenths. A position from a search has no game and so no result; there the teacher's score stands alone. For LEO on the Commodores no row has a result in its
target. So on the Spectrums and the Amiga a file with new positions and its twin differ in this too, unless the twin's second half is taught without results. That
was found late; from now on the twin is taught so. (`teach-on.c` takes other shares unless it is told; see "Where the programs differ" below.)

**The twin always runs beside it:** the same teaching with the old rows alone, so that it sees each of them twice as often. It is needed because a finished network
is not at rest. It has been rounded, resized, perhaps moved by games, and a few more steps with its old rows change it again. Without the twin, all of the gain would
be put down to the new positions. The old rows of the Spectrums hold 2.1 per cent of search positions themselves.

**On fresh openings no twin has played yet (as of 30 December 2026, morning).** So how much of the gain in the table belongs to the new positions is not known. From now on every final has the twin as
its third side. The winner against the network that stands decides whether it passes. The winner against its twin, on the same fresh openings, tells whether new and
old rows together did better than the old rows alone. It doesn't give the share of the new positions, because the twin sees each old row twice as often.
What may be said in each case is written down before the first game.

**The twin may help or harm, even the first time.** It can't be guessed. What was seen, all of it in self-play on openings used before:

- On the Spectrum 48K the twin led too when a network was first taught on with its old rows left in, though by less than the network with the new positions of the
  same length. (The network of the table was longer, and no twin of its length could be made.)
- The 48K's network of the table was then taught its old rows once more, in a shorter and a longer file. Both lost clearly, the longer one by more.
- On the Commodore 64 the twins lost clearly the first time, and here too the longer one by more.

So the twin is a control that has to be played. It is a candidate only where it wins the first time; after that it is a control only, unless its rows are new to the
network. Why it differs is not known. The scores of the old rows also came once from two programs and once from one.

**For the two networks in the table the twin's part stayed in.** It was taken off at first, as if it were a bias. Lessons cut in this way had won at the first try,
+11.7 Elo [+10.2, +13.2] in 159,962 games of self-play on the 48K and +14.2 [+12.7, +15.7] in 160,000 on the 128K. The next ones led by less, on openings used
before, and on the Commodore 64 none led clearly. The files in the table came from the other form, which had been lying beside them, unplayed.

**Does it learn or remember?** `teach-on.c` compares the error on taught rows with the error on *kept-apart* rows, from games that were not taught. If the first
falls more than twice as much, it says *learnt by heart*. More positions or fewer steps are the first things to try. **The mark of 2 is itself on trial.** It was set
beforehand, without games behind it. One network that stood a hair above it (2.0001), the 128K's in the table, was let through, because it had won its place before
the rule was written, and won its final. That doesn't confirm the mark.

**How the mark is read in the project.** The figure decides; its interval, drawn by whole families of openings, stands beside it. It is read on all kept-apart
openings, not on a part of them. With few openings it is a matter of luck, so a fifth of the openings is kept apart from now on, no longer a tenth. How long is
taught is fixed beforehand, or chosen on other openings, so that nothing that chose also judges. A file above the mark may play, but its games don't count for it
until enough such games have judged the mark itself.

**Where the programs differ from this text.** They are older than some of these rules. `teach-on.c` gives the teacher's score seven tenths of the target and the
result three, unless it is compiled with another `MIX`: `-DMIX=0.9f` is the Spectrums' form. The example runs with seven tenths. Its twin keeps the results in its
target. A tenth is kept apart, not a fifth, and it is a tenth of the games, not of the openings; another tenth is neither taught nor read. For its errors it reads
all rows of a file with fewer than 400,000, and of larger files an even selection of 200,000 to 300,000. It draws no interval.

**4. Make finished networks of several lengths.** The length is how far a network moves its own values, in centipawns, on positions of its own games. It can't be
foretold which length is best; the two files above are 16 and 12 long, the longest of those first played. One cannot go farther than was learnt. `finish-net.c` does
three things: it takes out what only makes all values larger or gives the side to move a bonus, it cuts the way to the wanted length, and it rounds so that the
*values* stay near and not each weight by itself. Rounding each weight to the nearest can lose a short lesson whole: a step of 4 centipawns changed not one weight of
Willi's network. With the better rounding, at 4 or 5 centipawns, a quarter to a half of the lesson was lost in the four files measured.

**5 to 7. Check, choose, prove.** `net-check.c` compares every finished network with the engine's own values, position by position, and shows with a planted fault
that it can find one. Then comes the byte check, for sums of eight bits; the example has none, since Karl's sums have sixteen. Then all lengths and the twin play the
standing network on the same openings, which may be used ones. `arms.py` names one only if it leads by three standard errors, and prefers the shorter if two are
level. The best of several always looks better than it is. So its figure is not a result; the final on new openings is, once, whatever it says. It is played at equal
processor time, where the example is content with equal depth. After it stand games from won positions: the new network must not have forgotten how to win them.

## When to stop

- The teaching lowers the error on kept-apart rows by less than 0.3 per cent, old and new: no games. This figure, too, was set beforehand and never tried.
- It learns by heart: more positions first. Such a file may play out of competition, to test the mark (see step 3); it can't go on by these games. If it leads
  clearly, that needs a new page and new games.
- It makes the kept-apart positions of the network's own search worse, by the whole 95 per cent interval, drawn by whole families of openings: a warning, no stop.
  What is expected of the file is written down, and then the games decide.
- No length leads by three standard errors: this lesson is used up.
- If the first final's gain doesn't show against a program from outside: no second round until it is clear why.

How often it can be repeated is not known. On the 48K the file of a second lesson is the one in the table. The file of a third lesson has beaten the network it
started from in 160,000 games of self-play on fresh openings, by 51.3 to 48.7 per cent. It has been
released since, on 30 December 2026, in [2027 RC4](https://github.com/Markus-Apfelbeck/retro-software/releases/tag/zx-calcsim-chess-2027-rc4). Against two programs without a part in its training it scored better than
the network it started from, but by too little to be told from a lean of their own (30 December 2026).

**Fresh rows of mixed origin were tried too.** Networks were also taught on without the new positions of their own search: once with the old rows alone, once with
old and never taught rows together (self-play, openings used before). Neither was free of search positions: they made up 2.1 per cent of the old rows and 5.7 per
cent of the mixture, all of them from searches of the 128K's program. So this trial does not show what a lesson without any search position would do. On the Spectrum
128K the file with the mixture led clearly, the one with the old rows alone lost. On the 48K the file with the same kind of mixture stood about level with the
network it started from, and above the one with the old rows alone. Why it led on the one machine and not on the other is not known: whose games and searches the
fresh rows came from and the network that was taught on both differ. **So this trial can't tell whether it matters more that positions are new or where they come
from.** The later test on the 48K, told under the table at the top, could.

## What did not work

- **A lower error as a judge of strength.** On the Spectrum 48K two files, a shorter and a longer, were taught their old rows once more (step 3). Both lost clearly,
  in self-play on openings used before. Yet both had a smaller error on older kept-apart rows than the network they lost to, and had passed every check. On rows of
  another kind, which neither had been taught, the longer one's error came out slightly higher, but by so little that it may be chance. The shorter one's did not.
- **The network's own search as a stop.** Its kept-apart positions were tried next: a file that makes them clearly worse should not be played. Two files of another
  lesson were read so (self-play, openings used before). The long one fell under the rule and did lose. For the short one it hung on which of the kept-apart openings
  were read, and it stood a little ahead, though not by three standard errors. These are too few cases to forbid a file by, so this error warns and doesn't stop. An
  error can say where to look. Only games choose.
- **A new network that inherits the gain.** In one trial the difference between the improved network and its parent was added to two other networks of the same
  shape. They took over about half of it as values, and only a small part in games (self-play, openings used before). So in this one trial most of the gain didn't go
  over.
- **Another machine's positions** in their first trial, and the lesson without its twin, as told above.
- **Every program alike.** On the Commodore 64 the first lessons brought nothing. One of them had the old rows left in, as in step 3. Both lengths stood a little
  ahead, neither by three standard errors, and both twins lost. So the files with the new positions scored above their twins there too, but that won nothing. The new
  positions came from the search of the network before.
- **The Commodore 64 once more.** A later lesson kept these positions and changed two things. Fresh ordinary rows, from the network's own newer games, took the place
  of the old ones, and the batches were larger. Its files led the standing network by more than three standard errors. The fresh rows alone no longer lost. All this
  is self-play on openings used before, and the final hasn't been played (as of 30 December 2026, morning).
- **The Commodore 128.** The longest of the earlier lessons lost clearly. The latest one had positions from the search on both Commodore machines beside the old
  rows. It stood clearly ahead at both lengths, and the old rows alone lost (self-play, openings used before). Its final on fresh openings has not been played (as of 30 December 2026, morning), and
  which of the changes helped is not known.
- **Willi's network for the Amiga** gained nothing when search positions made up 43 per cent of its rows. That lesson and the earlier ones for the Commodore 128 were
  taught or cut in another way than step 3 tells.

## What must be said with a network made in this way

- Who scored the rows, with the version. Such a program is no neutral judge of the result.
- Whether rows come from games against a program that the network will meet.
- That a gain in self-play is one.
- Whether the "ordinary" rows are free of positions from searches, and if not, how many they hold. Those of the Spectrums are not.
- Whether a game's result stands in the target, and in which rows.
- What a match compared: two files, or two ways of teaching over several trainings.
- How the interval of an error was drawn. **Draw whole families of openings, not single positions.** Positions from one game, and games from one opening, are alike;
  drawn one by one they pass for far more evidence than they are, and the interval comes out much too narrow. It was done wrong here with the ratio of step 3, the
  fall of the error on taught rows divided by its fall on kept-apart ones. For one later lesson it was told as 2.63 [2.00, 3.72]. With whole families it is 2.61
  [1.47, 10.16] on the third of the kept-apart openings that had been read, and 3.65 [2.31, 8.24] on all of them, as the rule now asks. Read either way the lesson
  lies above the mark. Matches are safer: there the pair of games on one opening line is the unit.

For the two networks above: Stockfish 19 scored the new positions, Stockfish 19 and Rebel 17 the old rows. Both programs have licences of their own; nothing of them
is here, and the example doesn't need them. The old rows are one file for both machines. Of the 8,281,646 of its positions that taught the 48K's network before these
lessons, 5.3 per cent (439,215) were taken from games in which the challenger Quirkafleeg played, nearly all of them from 30 matches of the public ranking, with the
versions beta 11, 1.0.3 and 1.0.4 for the C64, 2.9 and 2.94 for the ZX Spectrum 48K, 1.0 and 1.2 for the 128K, and 0.9 for the Amiga 500. None is from a game against
3.2 or 3.3. With all games in which other programs played, those with Quirkafleeg among them, it is 7.6 per cent (626,066). For 593,653 of the whole file's 8,466,118
positions, reached by other moves from game positions, the game was not recorded. 174,160 of the whole file, 2.1 per cent, all of them among the taught ones, were
asked in searches of the 128K's program with an older network; they belong to no game.

**43,597 positions on lines kept for matches and tests** were also among those that taught the 48K's network before these lessons. The first lesson after it left out
all but 77 of them, the second those too. But their effect may remain: a network that is taught on starts from what it learnt before.

## Limits of the programs here

They know one shape: 768 inputs a view, one layer of sums with weights shared by both views, clipped, one weight each at the output, as in Karl. For another shape
four functions in `trainers/net-form.h` have to follow the engine. `finish-net.c` needs memory for the square of the number of weights: 600 MB for 16 sums, 2.4 GB
for 32. Training on a graphics card, as used for the larger networks, is not included. The programs are written anew to the same recipe. They are not the files that
made the networks above, and those networks can't be made again with them alone.

[^records]: Some older records of games were written in forms that the program searching them did not read until 30 December 2026. The finals quoted here have been checked again since: none of their openings had been played before in the project's records; about 4 in 1,000 at most led to a position that an earlier game had also reached.
