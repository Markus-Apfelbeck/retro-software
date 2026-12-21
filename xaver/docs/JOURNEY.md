# Xaver: the journey

This file is the running chronicle of Xaver, the Z80 chess engine, from Santa Week 2026 on. It is written for developers
who need to know what was tried, what it cost, what was measured and why each verdict fell as it did. Failures carry the
same weight as successes. The engine's history up to Xaver IV, with every feature and its measured effect, is told in
`engine/src/core.asm`; this file does not repeat it.

Conventions: times UTC. "SPRT [0, 10]" is a GSPRT on pentanomial game pairs (normal approximation) between the hypotheses
of 0 and 10 logistic Elo, alpha = beta = 0.05, decided no earlier than 200 pairs. Every screen is registered, with its
builds' sha256, opening lines and stop rule, before its first game. Each pair plays one opening line twice with colours
exchanged, at equal emulated time (`hard:500`: 500 frames of 1/50 s, 10 s a move) on the emulated ZX Spectrum 128 (Z80 at
3.5469 MHz with the ULA's contention). Elo figures come with their 95 % interval in brackets. "H0" means that no effect of
10 Elo or more was shown, not that there is no effect. Every game is replayed by an independent referee (python-chess).

---

## Part 1. Santa Week: the question (21 December 2026)

The aim for the week was a stronger Xaver on the ZX Spectrum 48K and 128K. The released 128K engine, Xaver IV (build
`zx128iv`, engine sha256 `ce2da361f772…`), is the reference of every screen below.

### 1.1 Where Xaver loses

Stockfish 19 at 150,000 nodes judged every Xaver move in the games of the 1,000-game match P14 (Xaver IV 128K against
Quirkafleeg 128K 1.0) that Xaver did not win, plus 20 games of the 48K: 25,409 positions.

- Errors of at least 10 % in win probability: 16.3 % of middle-game moves, 12.3 % of opening moves, 5.3 % of end-game
  moves (on the first 12,501 moves judged). The rate rises with the number of legal moves: 4.8 % below 20, 19 to 22 %
  at 30 and more.
- 68 of the 203 games not won had stood at +300 or better for Xaver at some point; 31 were lost, 16 drawn by
  threefold repetition, 9 by the fifty-move rule, 4 by stalemate, 3 by insufficient material.

### 1.2 More search or a better evaluation?

450 of those errors, sampled, were replayed with Xaver IV 128K at 2,600 nodes (about its budget at 10 s), 5,200, 10,400
and 20,800 nodes, each chosen move judged again.

- At 2,600 nodes 79 % of the errors recur (depth 3 to 4).
- Of these, twice the nodes cure 12 %, four times 28 %, eight times 37 %.
- 56 % remain at eight times the nodes: errors of the evaluation, not of the depth.
- A per-routine profile of 300 positions is flat (the largest routine, MKCORE, 7.5 % of the cycles): there is no single
  hot spot whose speed-up would buy a ply.
- A search for one static feature (king zone, pieces left hanging, and others) that separates Xaver's move from
  Stockfish's in 200 of those positions found none.

Two levers followed: the selectivity of the search, tuned earlier at 16,384 nodes (the R800's budget) and never at the
Z80's 2,600; and new evaluation terms. A refit of the existing tables alone had already been tried before the week
(`xnn-lean3-2k`, lower held-out loss, then H0 at −8.7 [−22.0, +4.6] in play), so the second lever had to be new terms.

---

## Part 2. Selectivity at the Z80's budget (21 December)

Commit `65145f8` on `xaver-v/engine` added three knobs, each defaulting to the released value so that every released
build keeps its signature: `RFPD`, the deepest depth at which reverse futility pruning cuts (released 3); `RFPM`, its
margin a ply (released 100); `LMRK`, ten times the divisor k of the late-move reduction R = floor(0.75 + ln d · ln m / k)
(released 25). Each screen changed one knob against the released engine, registered at 06:02.

| Screen | Change | Pairs | Score | Elo | Verdict |
|---|---|---|---|---|---|
| zx5-rfpd4-10s | RFPD 4 (prune one ply deeper) | 200 | 0.4875 | −8.7 [−22.0, +4.6] | H0, 06:56 |
| zx5-rfpm75-10s | RFPM 75 (smaller margin) | 457 | 0.4841 | −11.0 [−25.4, +3.3] | H0, 07:41 |
| zx5-lmrk20-10s | LMRK 20 (more reduction) | 1,041 | 0.4928 | −5.0 [−16.4, +6.4] | H0, 08:22 |
| zx5-lmrk30-10s | LMRK 30 (less reduction) | 668 | 0.5026 | +1.8 [−12.1, +15.7] | stopped without a verdict, 09:46 (LLR −0.63) |

Readings:

- RFPD 4 acts only in iterations of depth 5 and more, which are rare at 2,600 nodes: 172 of its 200 pairs were drawn
  1–1. The knob barely touches the search at this budget.
- Pruning more (RFPD 4, RFPM 75) and reducing more (LMRK 20) all lean negative; none reaches a verdict of harm, but
  none shows a gain. The released values were not tuned at the Z80's budget, yet no change of them in either
  direction has shown a gain so far.
- LMRK 30 was stopped by the coordinator without a verdict at 668 pairs, +1.8 [−12.1, +15.7], LLR −0.63 (bounds ±2.94).
  At about 350 games an hour it would have held its place for hours, its trend ran toward 0, and the three
  neighbouring screens showed the knob flat; the place went to the evaluation screen FRTM (part 4), the only lead with
  a measured signal. Neither H0 nor H1 is claimed. Its last chunk had not started when it was cancelled; no game was
  lost.
- LMRK 35 and 40 (still less reduction) were built (commit `3222b8a`) and not registered: LMRK 30 gave no direction
  to follow.
- Late-move pruning (`FLMP`) does not fit the 128K's program window and was dropped without a screen.
- A contempt term (draws scored below zero for the side that leads) was considered for the 16 + 9 + 4 drawn games of
  1.1 and not built: in a match against the released engine it would be measured against an equal opponent, where its
  effect is not expected to show; it needs a design against a weaker opponent first.

---

## Part 3. The evaluation fit (21 December)

### 3.1 Method

The data are Xaver's own judged positions only; no other program's code, tables or weights were read.

- From the 25,409 positions: 16,079 quiet ones (not in check, Stockfish's best move not a capture or promotion, no
  winning capture of more than a pawn pending, both scores within ±15 pawns).
- 80 % of the games for the fit (13,134 positions), 20 % held out by game (2,945 positions from 76 games).
- The target: Stockfish's win probability from its score, 1 / (1 + 10^(−cp/400)).
- The base model: a logistic regression on Xaver's own static score after its root fill, read from the emulated
  engine. Held-out cross-entropy 812.1 millibits a position.
- Each candidate term (side to move less opponent) was added to the base model alone, in a middle-game half (times the
  phase) and an end-game half. The gain is the drop of the held-out cross-entropy; its interval is a bootstrap over
  the 76 held-out games (1,000 resamples).

### 3.2 Result

| Term | Held-out gain, millibits | Weight in Xaver's centipawns |
|---|---|---|
| Mobility, middle game (knights, bishops, rooks, queens to squares no enemy pawn attacks) | +4.90 | +6.8 a square |
| Mobility, end game | +2.32 | +8.0 a square |
| Attackers on the opponent king's zone, middle game | +1.80 | +7.6 a unit |
| Bishop pair, end game | +1.64 | +80 |
| Own piece en prise, middle game | +1.56 | +11 a pawn of value |
| Doubled pawns, middle game | +1.18 | +28 |
| Bishop pair, middle game | +1.00 | +24 |
| Isolated pawns, rooks on open files, passed pawns, king shelter, either phase | −1.5 to +0.6 | |
| All 20 halves together | +7.73 (+10.63 in the fit's own positions) | |

With the bootstrap:

| Term | Held-out gain | 95 % interval |
|---|---|---|
| Mobility (middle + end game) | +5.15 | [+1.63, +9.05] |
| Skeleton mobility (only the pawns block; see 3.3) | +3.24 | [−1.27, +8.95] |
| King attack, middle game | +1.80 | [−0.39, +4.02] |
| Bishop pair | +1.56 | [−0.26, +3.38] |

The finding: all classical terms together reduce the held-out cross-entropy by 7.73 of 812.1 millibits, about 1 %.
Mobility is the only term whose interval lies above zero.

### 3.3 The form that costs nothing a node

Full mobility at every leaf would cost about as much as the whole present node (part 4.3). Its cheap relative is the
reach of each piece type from each square with only the pawns as blockers: it depends on the piece's square and the
pawns alone, so it can be written into the piece-square tables that Xaver fills at the root from the root's pawns and
kings (`FRTB`). It keeps about 60 % of the full term's gain, but its own interval includes zero.

A second fit (`fit3`) took each type's mean reach off the counts, leaving only the positional part. That form keeps
+1.94 [−1.98, +7.33]; with the material of each type as separate terms, +2.88 [−2.38, +9.23]. Part of the raw term's gain
is a constant a piece, which acts as a change of the pieces' values against the pawns. The screen runs the raw form, the
fit's best.

---

## Part 4. FRTM: reach past the pawns in the root tables (21 December)

### 4.1 The change

Commit `02836c7` on `xaver-v/engine`, option `FRTM` (default 0). The fill routine `rtfill.asm` gains `MOBIL`. On each
square no pawn holds, it counts the squares a knight, a bishop and a rook there would reach with only the pawns as
blockers, less own pawns' squares and squares an enemy pawn attacks. A queen's reach is the bishop's plus the rook's.
Each square of reach adds 6 centipawns to the piece's middle-game and end-game tables (the fit: +5.9 and +5.8;
`data/rtmob.txt`). An end game takes the plain set without terms, as before.

### 4.2 Room

- The 128K program window is unchanged (338 bytes free).
- The fill routine grows from 1,225 to 1,535 bytes. `RTBLKS` goes from 20 to 24 blocks of 64 bytes, which takes the
  routine up to the move stack's limit: one byte is left. Any further root-fill term needs new room first.
- `tools/rtimage.py` proves that no table byte can wrap, using the reach on a board without pawns as the bound. The
  largest span is 246 of 255 (the rook, middle game).
- Every build without the option keeps its signature (19 of 19), and the released 128K bank images are byte-identical.

### 4.3 Cost

Measured with the per-PC cycle profile over 200 positions at 2,048 nodes each, a fresh engine per position:

- The fill costs 175,940 T-states a search on average without FRTM, 500,969 with it.
- On the 99 middle-game positions that run the terms, FRTM adds about 0.66 M T-states (about 185 ms, about 1.9 % of a
  10 s move). The fill runs only when the root's pawns or kings have changed since the last search.
- The search pays nothing a node. Because the screen runs at equal time, the 1.9 % is included in its result.
- For comparison, not built: counting full mobility for both sides at every leaf would cost about 8,000 to 12,000
  T-states (the move generator's knight, bishop, rook and queen parts take 4,206 T a call for quiet moves and 1,705 for
  captures), about the whole present 11,100 T a node. The search would run at roughly half the nodes.

### 4.4 Check

FRTM's static score less the released engine's was compared with 6 × (reach of the side to move − reach of the opponent)
computed independently in python-chess, on 200 positions:

- Exactly equal on all 99 middle-game positions.
- 0 on the 101 that Xaver treats as end games.
- The first run differed by a few centipawns on 6 positions. All 6 had a non-zero half-move clock: Xaver scales its
  score down as the clock rises. With the clock set to 0 every position agreed.

### 4.5 Screen

`zx5-frtm-10s`: FRTM against the released 128K engine, SPRT [0, 10], opening lines 48,375 to 49,874 of set 2, at most
1,500 pairs, registered on 21 December at 08:53:04 before its first game. Its source is commit
`02836c710b5d7e1631faa07c13a4c81d520679cb` (pushed before the first game), and the registered build rebuilds from it.

If the screen ends in H0, the evaluation line stops for this week. If it ends in H1, a confirmation follows on the exact
bytes of the release candidate against the released engine, and only the confirmation's figures are quoted.

Started on 21 December at 09:46. Result: **void** (4.6). The corrected build's screen: **H0** (4.7).

### 4.6 Void: an invariant that was not checked

The first chunk came back at 132 pairs with a score of 0.3939, Elo −74.8 [−116.3, −35.4], LLR −2.05. That is far outside
anything the fit allows for a term of a few millibits. The screen was stopped at 10:56 and declared void as a suspected
build defect; its second chunk was cancelled while in progress and none of its games is used. The 132 pairs stay in the
record as void, not as a result about the term.

The cause was found offline the same hour:

- Under `FVD8` (on in every Xaver IV build), MAKE takes a move's change of each score from the low bytes of the value
  tables and extends the sign. A move's step must therefore lie in −128..127. `tools/stepbound.py` proves this over every
  possible root, and `build.sh` runs it for the released profiles; the released 128K image reaches 122 of 127.
- FRTM's builds were made outside `build.sh`, and the bound was never run on their image. It would have refused it: the
  bound does not know the reach term.
- The filled value pages of 1,017 sampled roots were read back from the emulated engine. With the released image no
  step leaves the byte. With FRTM, 8 steps of legal root moves do (in 4 roots), and 178 roots (17.5 %) hold a move of
  some piece whose step does (the largest: queen 185, rook 170, knight 148). Such a move changes the score by 256
  centipawns in the wrong direction, without any sign.
- A second witness: over 200 test searches the FRTM build with `FVD8` and the same build without it (16-bit steps)
  search different trees, while the released engine with and without `FVD8` searches the same tree node for node.

Two consequences:

- `tools/rtimage.py` now writes an image only when the step bound is proved for it. Any term the bound does not know
  is refused, and a test plants the case (retro-software #113).
- The corrected FRTM is built without `FVD8`. Measured on the 128K model (200 positions at 2,048 nodes), dropping `FVD8`
  costs 1.8 % a node (11,099.4 → 11,298.1 T-states) and leaves the released engine's trees unchanged. A clamp of the
  term that keeps `FVD8` would change the term itself, so it was not chosen. A new screen needs a new registration on
  new lines.

### 4.7 Second screen: rejected

`zx5-frtm16-10s`: the corrected build (FRTM with `FVD8` off; source commit `55821ce` on `xaver-v/engine`, pushed; image
built through `tools/rtimage.py` with the step-bound check) against the released 128K engine. SPRT [0, 10], opening lines
63,500 to 64,999 of set 2, at most 1,500 pairs, registered on 21 December at 11:16:24 before its first game. The image
passed the bound before registration.

| Chunk | Pairs in the prefix | Score | Elo [95 %] | LLR |
|---|---|---|---|---|
| 1 | 290 | 0.4422 | −40.3 [−66.8, −14.3] | −2.59 |
| 2 | 349 | 0.4477 | −36.5 [−60.1, −13.1] | −2.95 |

Result: **H0** at 349 pairs (698 games), score 0.4477, Elo −36.5 [−60.1, −13.1], LLR −2.95 (bound −2.94). All 1,380 games
of both chunks were replayed by the referee without a mismatch. One pair in the prefix (and one after it) was void
because a game reached the 400-ply limit, the known class of the harness, about one pair in 300.

The interval lies wholly below zero: in play, the term as built costs strength. The fit's gain of a few millibits did
not carry into the search at this weight. Two readings are open and neither was tested: the raw reach carries a
constant a piece (3.3), which shifts the pieces' values against the pawns; and the 1.8 % a node of 16-bit steps plus
the fill's 1.9 % a move cost time. A centred form (each type's mean reach taken off) would be a new term with a
registration of its own. By the rule set before the first screen, the evaluation line stops for this week.

---

## Failures register

- **H0:** RFPD 4 (−8.7), RFPM 75 (−11.0), LMRK 20 (−5.0), FRTM with 16-bit steps (349 pairs, 0.4477, −36.5 [−60.1, −13.1]); before the week, the refit of the existing tables
  (`xnn-lean3-2k`, −8.7).
- **Stopped without a verdict:** LMRK 30 at 668 pairs, +1.8 [−12.1, +15.7], LLR −0.63 (the place went to FRTM).
- **Dropped before a screen:** `FLMP` (does not fit the window); contempt (no fair opponent for a screen); LMRK 35
  and 40 (no direction from LMRK 30).
- **Build mistakes:** the first builds of the knob screens carried `FTTE=1` by mistake. They were rebuilt without it
  before any game.
- **Void:** the first FRTM screen (132 pairs, −74.8 [−116.3, −35.4]): its image broke `FVD8`'s step bound, which was
  never checked for it (4.6). The term's own exactness had been checked; the invariant of the 8-bit step had not.
- **Process:** the first four registrations took opening lines that the MSX lane had planned to use. That lane moved its
  lines, and from then on lines were claimed before registration. A pause signal was sent by mistake to a process of
  another lane's referee for about two minutes and then lifted; signals now go only to processes whose parent has been
  checked.
- **Wrong expectations:** that re-tuning the selectivity at the Z80's own budget would gain (three of four knobs H0, one
  stopped without a verdict); that the classical evaluation terms would explain a large part of the errors (about 1 % of the cross-entropy); that the fit's one clear term would gain in play (FRTM H0, interval below zero).

## Update log

- 21 Dec 2026, 08:57 UTC: file started; Santa Week parts 1 to 4 (selectivity screens, evaluation fit, FRTM registered).
- 21 Dec 2026, 09:47 UTC: LMRK 30 stopped by the coordinator without a verdict at 668 pairs, +1.8 [−12.1, +15.7], LLR −0.63; FRTM's screen started.
- 21 Dec 2026, 11:05 UTC: FRTM's first screen void (build defect: `FVD8`'s step bound unchecked and broken); cause confirmed offline; rtimage.py now refuses an unproved image (#113); the corrected build drops `FVD8` (+1.8 % a node).
- 21 Dec 2026, 13:09 UTC: FRTM's second screen (FVD8 off) H0 at 349 pairs, 0.4477, −36.5 [−60.1, −13.1], LLR −2.95; the evaluation line stops for this week (4.7).
