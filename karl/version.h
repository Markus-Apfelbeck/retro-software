/*
 * version.h -- the only place that holds the release's name. The engine (uci/uci.c), the window (window/), its README.TXT and floppy
 * (window/floppy.py), build.sh and test_uci.py take it from here. The engine's version names its search (CHANGELOG.md); the release
 * counts by year and number, as all CalcSim Chess programs do.
 *
 * Our own code, MIT licence.
 */
#ifndef VERSION_H
#define VERSION_H

#define NAME "CalcSim Chess"
#define EDITION "Windows NT"
#define VERSION "2026.1"
#define VERSION_NUMBERS 2026,1,0,0
#define ENGINE "Karl I"
#define PLAYER "Karl"                   /* what the window calls its engine */

#endif
