# The desktop programs around the engine. The engine is every file of ../src, compiled as it is.
#
#   make            simon-fen, simon-uci, match and the engine as a library, below ../build
#   make lib TAG=x  only the library, as ../build/simon-x.so, for a match between versions
#   make check      the tests of the referee and of the statistics
CC      ?= cc
CFLAGS  ?= -O2
WARN     = -std=c11 -Wall -Wextra -D_DEFAULT_SOURCE -D_DARWIN_C_SOURCE
B       ?= ../build
TAG     ?= now
SRC      = $(wildcard ../src/*.c)
HDR      = $(wildcard ../include/*.h ../src/*.h) $(wildcard *.h)
MATCH    = match.c player.c player_lib.c player_uci.c rules.c stats.c

all: $(B)/simon-fen $(B)/simon-uci $(B)/match $(B)/speed lib

lib: $(B)/simon-$(TAG).so

$(B):
	mkdir -p $@
$(B)/simon-fen: fen_main.c $(SRC) $(HDR) | $(B)
	$(CC) $(CFLAGS) $(WARN) -I../include -o $@ fen_main.c $(SRC)
$(B)/simon-uci: uci_main.c $(SRC) $(HDR) | $(B)
	$(CC) $(CFLAGS) $(WARN) -I../include -o $@ uci_main.c $(SRC)
$(B)/simon-$(TAG).so: $(SRC) $(HDR) Makefile | $(B)
	$(CC) $(CFLAGS) $(WARN) -DSIMON_TUNE $(DEFS) -fPIC -shared -I../include -o $@ $(SRC)
$(B)/match: $(MATCH) $(HDR) | $(B)
	$(CC) $(CFLAGS) $(WARN) -I../include -o $@ $(MATCH) -lm $(LDL)
$(B)/speed: speed.c $(filter-out match.c stats.c,$(MATCH)) $(HDR) | $(B)
	$(CC) $(CFLAGS) $(WARN) -I../include -o $@ speed.c $(filter-out match.c stats.c,$(MATCH)) $(LDL)
$(B)/rules_test: rules.c rules_test.c rules.h | $(B)
	$(CC) $(CFLAGS) $(WARN) -o $@ rules.c rules_test.c

$(B)/stats_test: stats.c stats_test.c stats.h | $(B)
	$(CC) $(CFLAGS) $(WARN) -o $@ stats.c stats_test.c -lm

# Fitting the evaluation: positions from games, then the fit (see ../tune)
tune: $(B)/positions $(B)/fit $(B)/mistakes $(B)/openings
$(B)/openings: ../tune/openings.c $(HDR) $(filter-out match.c stats.c,$(MATCH)) | $(B)
	$(CC) $(CFLAGS) $(WARN) -I../include -o $@ ../tune/openings.c $(filter-out match.c stats.c,$(MATCH)) $(LDL)
$(B)/positions: ../tune/positions.c rules.c rules.h | $(B)
	$(CC) $(CFLAGS) $(WARN) -o $@ ../tune/positions.c rules.c
$(B)/mistakes: ../tune/mistakes.c $(HDR) $(filter-out match.c stats.c,$(MATCH)) | $(B)
	$(CC) $(CFLAGS) $(WARN) -I../include -o $@ ../tune/mistakes.c $(filter-out match.c stats.c,$(MATCH)) $(LDL)
$(B)/fit: ../tune/fit.c $(SRC) $(HDR) | $(B)
	$(CC) $(CFLAGS) $(WARN) -DSIMON_TUNE -I../include -o $@ ../tune/fit.c $(SRC) -lm

check: $(B)/rules_test $(B)/stats_test
	$(B)/rules_test
	$(B)/stats_test

.PHONY: all lib tune check
