/* selftest.h -- karl.exe selftest (win32/selftest.c). Our own code, MIT licence. */
#ifndef KARL_SELFTEST_H
#define KARL_SELFTEST_H
#include "board.h"
/* bench at this depth, and what it has to give for the engine named; build.sh compares the line with tests/signatures.json. */
#define SELFTEST_DEPTH 6
#define SELFTEST_ENGINE "Karl I NN16"
#define SELFTEST_SIGNATURE 0x61f78276
int karl_selftest(int called, int (*bench)(int depth, u64 nodes), const u32 *signature);
#endif
