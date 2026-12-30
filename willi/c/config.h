/*
 * config.h -- Willi: what differs between the compilers and machines Willi is built with.
 *
 * Every target difference is a setting here, chosen on the compiler's command line; no source
 * file is edited for a port. The search is the same on every target: a build is correct when
 * it reproduces the bench signatures of tests/signatures.json for its table size.
 *
 *   WILLI_HAVE_U64  1: node counters and the key generator use a 64-bit integer type.
 *                   0: for a compiler without one. The 1989 Diab D-CC of the DIAB DS90 accepts
 *                   "unsigned long long" but makes it 32 bits without a word of warning (a
 *                   probe printed 0 for the high word of 0x9E3779B97F4A7C15 >> 30). Counters
 *                   then stay 32 bits, which no search the 68010 can finish ever exceeds, and
 *                   the keys come from the same generator run on two 32-bit words (board.c),
 *                   bit for bit the host's keys.
 *   WILLI_MUL16     1: the evaluation's phase blend multiplies 16-bit values where they fit.
 *                   For a compiler that calls a library routine for every 32-bit multiply
 *                   (D-CC: about 320 cycles on the 68010) but emits the 68000's muls.w for a
 *                   product of two shorts. The result is the same; values that do not fit 16
 *                   bits take the 32-bit line.
 *   WILLI_TT_MB     the transposition table's default size in megabytes (8; 1 on the 4 MB
 *                   DS90-10). The bench signatures depend on it.
 *   WILLI_TT_KB     the same in kilobytes, for a machine with less than a megabyte to give it
 *                   (if set, it takes the place of WILLI_TT_MB).
 *   WILLI_INLINE    "__inline__" for GNU C compilers (NeXT cc is one), nothing elsewhere.
 *
 * The profile: which of Willi II's measured changes a build has on from its start (Willi II,
 * 18 Dec 2026). Each change is a UCI option as well, and the option "Profile" sets them all at
 * once at start-up; the build's default comes from here:
 *   WILLI_PROFILE   2 (full): every accepted change of Willi II. The 68020 and later, and hosts.
 *                   Since Willi III (19 Dec 2026) without Mobility and KingAttack: on the
 *                   68040 they cost more time than they gained, even evaluated lazily
 *                   (-25 Elo at equal 68040 time, CHANGELOG.md); the options remain.
 *                   1 (light): the same without Mobility, KingAttack, QSearchTT and the
 *                   continuation history. For the 68000 and 68010, where a Willi II
 *                   change has to pay for itself in clocks as well as in nodes (Mobility and
 *                   KingAttack triple the clocks a node there; QSearchTT, with the small table
 *                   of a 512 KB machine, lost at equal 68000 time), and for a 512 KB machine.
 *                   0: Willi I, node for node (its signatures, the reference of every test).
 *                   Default: 1 for the DIAB DS90 and for a compiler that targets the 68000 or
 *                   68010, 2 otherwise.
 *   WILLI_SMALL     1 for the 68000 and 68010 targets: the tables that the light profile leaves
 *                   out or makes smaller are left out or smaller in the build as well:
 *   WILLI_CONTHIST  1: the continuation history's table (1,179,648 bytes) is in the build.
 *                   Default: not WILLI_SMALL.
 *   WILLI_PV_MOVES      the moves kept of each principal variation: all (130), or 16 on the
 *                       68000 and 68010 (8,320 bytes instead of 34,060)
 *   WILLI_PAWN_ENTRIES  the pawn table's entries (a power of two; 38 bytes each): 16,384, or
 *                   1,024 when WILLI_SMALL. The pawn table caches values computed from the
 *                   pawns alone and keyed by all 64 bits of their key, so its size changes the
 *                   time a node takes, never a node.
 *
 *   WILLI_NET       0: a build without the network (c/net.c, about 200 KB of tables), for a machine
 *                   with 512 KB, linked without net.s; the option Net is not there. Default: 1.
 *   WILLI_POLL      the nodes between two looks at the clock and the stop request (a power of
 *                   two): 1,024, or 32 when WILLI_SMALL. A 68000 at 7 MHz searches about 280
 *                   nodes a second from the opening position, so 1,024 nodes are 3.7 s, and a
 *                   search given 5 s took 5.4 (m68k-run, 20 Dec 2026); 32 nodes are about 0.1 s.
 *                   The quiescence routine in assembly takes the same interval (search.c's QsEnv,
 *                   poll_mask); with its former fixed 1,024, a search given 10 s on the emulated
 *                   A500 took 11.2 s, with 32 one given 10 s on m68k-run's 68000 took 10.06 s.
 *                   A look costs one clock reading (on the Amiga a call of dos DateStamp()); it
 *                   never changes a node.
 *
 * -DDNIX selects the DIAB DS90's settings (D-NIX 5.3, D-CC MC68000 Rel 2.02).
 *
 * Our own code, MIT licence.
 */
#ifndef WILLI_CONFIG_H
#define WILLI_CONFIG_H

#ifdef DNIX
#ifndef WILLI_HAVE_U64
#define WILLI_HAVE_U64 0
#endif
#ifndef WILLI_MUL16
#define WILLI_MUL16 1
#endif
#ifndef WILLI_TT_MB
#define WILLI_TT_MB 1
#endif
#endif

#ifndef WILLI_HAVE_U64
#define WILLI_HAVE_U64 1
#endif
#ifndef WILLI_MUL16
#define WILLI_MUL16 0
#endif
#ifndef WILLI_TT_MB
#define WILLI_TT_MB 8
#endif

#define WILLI_PROFILE_I 0
#define WILLI_PROFILE_LIGHT 1
#define WILLI_PROFILE_FULL 2

#ifndef WILLI_SMALL
#if defined(DNIX) || ((defined(__mc68000__) || defined(mc68000)) && !defined(__mc68020__) \
    && !defined(mc68020) && !defined(__mc68030__) && !defined(mc68030) && !defined(__mc68040__) \
    && !defined(mc68040) && !defined(__mc68060__) && !defined(NeXT) && !defined(__NeXT__))
#define WILLI_SMALL 1
#else
#define WILLI_SMALL 0
#endif
#endif
#ifndef WILLI_PROFILE
#if WILLI_SMALL
#define WILLI_PROFILE WILLI_PROFILE_LIGHT
#else
#define WILLI_PROFILE WILLI_PROFILE_FULL
#endif
#endif
#ifndef WILLI_CONTHIST
#define WILLI_CONTHIST (!WILLI_SMALL)
#endif
#ifndef WILLI_NET
#define WILLI_NET 1
#endif
/*
 * WILLI_GAME_CLOCK 1: with the time bank, a decided game gets a quarter of the level and every other one more than the
 *                 level (search.c, "The clock by the state of the game"). On in the A500's program (amiga/build.py), off elsewhere.
 */
#ifndef WILLI_GAME_CLOCK
#define WILLI_GAME_CLOCK 0
#endif
/*
 * WILLI_LATE_SUMS 1: a program that always plays with the network. The hand-set evaluation is then asked only for kings
 *                 and pawns or against a king alone, so its material and piece-square sums are counted when it is asked
 *                 (hand_sums()) and not carried through every move. make_move() keeps the place of the next undo record
 *                 instead of working it out from the ply (UNDO_AT, board.h).
 */
#ifndef WILLI_LATE_SUMS
#define WILLI_LATE_SUMS 0
#endif
#if WILLI_LATE_SUMS && !WILLI_NET
#error "WILLI_LATE_SUMS is for programs with the network"
#endif
#ifndef WILLI_POLL
#if WILLI_SMALL
#define WILLI_POLL 32
#else
#define WILLI_POLL 1024
#endif
#endif
#ifndef WILLI_PV_MOVES
#if WILLI_SMALL
#define WILLI_PV_MOVES 16
#else
#define WILLI_PV_MOVES 130
#endif
#endif
#ifndef WILLI_PAWN_ENTRIES
#if WILLI_SMALL
#define WILLI_PAWN_ENTRIES 1024
#else
#define WILLI_PAWN_ENTRIES 16384
#endif
#endif

#ifdef __GNUC__
#define WILLI_INLINE __inline__
#else
#define WILLI_INLINE
#endif

#endif
