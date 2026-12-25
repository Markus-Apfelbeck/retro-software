/*
 * config.h -- Karl: the build's settings.
 *
 * Each can be chosen on the compiler's command line. The search is the same in every build: one is correct when it
 * reproduces the bench signatures of tests/signatures.json for its table size.
 *
 *   KARL_TT_MB     the transposition table's default size in megabytes. The bench signatures depend on it.
 *   KARL_TT_KB     the same in kilobytes (if set, it takes the place of KARL_TT_MB).
 *   KARL_PAWN_ENTRIES  the pawn table's entries (a power of two; 64 bytes each). The table caches values computed from
 *                   the pawns alone and keyed by all 64 bits of their key, so its size changes the time a node takes,
 *                   never a node.
 *   KARL_POLL      the nodes between two looks at the clock and the stop request (a power of two). It changes no node.
 *   KARL_INLINE    "__inline__" for GNU C compilers, nothing elsewhere.
 *   KARL_ALWAYS_INLINE, KARL_COLD, KARL_RARE(condition)
 *                  inlined in any case; kept out of line, away from the code that runs often;
 *                  a condition that seldom holds. Hints to GNU C compilers, nothing elsewhere.
 *   KARL_PROFILE   which of the measured changes of Willi, the engine Karl started from, are on from the program's
 *                   start. Each change is a UCI option as well, and the option "Profile" sets them all at once.
 *                   2 (full): every accepted change up to Willi III.3; without Mobility and KingAttack, which cost more
 *                   time than they gained (../../willi/CHANGELOG.md). 1 (light): the same without the quiescence's use of
 *                   the table, the continuation history and the changes of Willi III. 0: Willi I. The two smaller ones
 *                   stay because the tests of the tree cover them.
 *
 * Our own code, MIT licence.
 */
#ifndef KARL_CONFIG_H
#define KARL_CONFIG_H


#ifndef KARL_TT_MB
#define KARL_TT_MB 8
#endif

#define KARL_PROFILE_I 0
#define KARL_PROFILE_LIGHT 1
#define KARL_PROFILE_FULL 2

#ifndef KARL_PROFILE
#define KARL_PROFILE KARL_PROFILE_FULL
#endif
#ifndef KARL_POLL
#define KARL_POLL 1024
#endif
#ifndef KARL_PAWN_ENTRIES
#define KARL_PAWN_ENTRIES 16384
#endif

#ifdef __GNUC__
#define KARL_INLINE __inline__
#define KARL_ALWAYS_INLINE __inline__ __attribute__((always_inline))
#define KARL_COLD __attribute__((noinline, cold))
#define KARL_RARE(x) __builtin_expect((x) != 0, 0)
#else
#define KARL_INLINE
#define KARL_ALWAYS_INLINE
#define KARL_COLD
#define KARL_RARE(x) (x)
#endif

#endif
