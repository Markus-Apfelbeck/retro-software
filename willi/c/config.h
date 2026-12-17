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
 *   WILLI_INLINE    "__inline__" for GNU C compilers (NeXT cc is one), nothing elsewhere.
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

#ifdef __GNUC__
#define WILLI_INLINE __inline__
#else
#define WILLI_INLINE
#endif

#endif
