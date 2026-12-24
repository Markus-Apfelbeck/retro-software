/*
 * version.h -- the only place that holds the release's name. The engine (uci/uci.c) and the window (window/) take it from here, and
 * by version.py README.TXT, the floppy, build.sh and test_uci.py.
 *
 * The engine's version names its search, and NN with a number the sums a side of its network, which is read from the network itself.
 * The release counts by year and number, as all CalcSim Chess programs do.
 *
 * Our own code, MIT licence.
 */
#ifndef VERSION_H
#define VERSION_H

#include "net/weights.h"

#define NAME "CalcSim Chess"
#define EDITION "Windows NT"
#define VERSION "2026.1"
#define VERSION_NUMBERS 2026,1,0,0
#define PLAYER "Karl"                   /* what the window calls its engine */
#define SEARCH "Karl I"                 /* the name without a network (make NET=) */
#define AS_TEXT_(x) #x
#define AS_TEXT(x) AS_TEXT_(x)
#define ENGINE SEARCH " NN" AS_TEXT(NET_H)

#endif
