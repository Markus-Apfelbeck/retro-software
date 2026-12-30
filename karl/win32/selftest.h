/* selftest.h -- karl.exe selftest (win32/selftest.c). Our own code, MIT licence. */
#ifndef KARL_SELFTEST_H
#define KARL_SELFTEST_H
#include "board.h"
/* bench at this depth, and what it has to give for the engine named; build.sh compares the line with tests/signatures.json. */
#define SELFTEST_DEPTH 6
#define SELFTEST_ENGINE "Karl I NN32"
#define SELFTEST_SIGNATURE 0xb4d5c971
int karl_selftest(int called, int (*bench)(int depth, u64 nodes), const u32 *signature);
#endif
