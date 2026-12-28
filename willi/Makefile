# Willi: the engine and its command-line program (UCI, bench, perft), built from one tree.
#
#   make                      the host build: C only, ./build/willi
#   make CC=cc CFLAGS="-O3 -fomit-frame-pointer -m68040" CODEMODEL=-static ASM68K=-DASM68K
#                             the NeXT build (OPENSTEP 4.2, NeXT cc) with the 68020-040 routines
#   ASMSET=68020-030          the routine set in the forms the 68020 and 68030 run faster (an Amiga
#                             1200 or 3000, the Falcon030); ASMSET=68000 for the 68000 and 68010
#   make ASM68K=-DASM68K_GENCAP ASMOBJS=build/m68k/gencap.o ...
#                             a port that takes the routines one at a time (c/asm68k.h)
# Add -DASM68K_CHECK to ASM68K for the equivalence build: each routine beside its C on every
# call, stopping at the first difference. Target settings (the DIAB DS90's -DDNIX among them)
# are in c/config.h. The DS90 builds with its own scripts (D-CC has no make of this kind).
#
# CODEMODEL: NeXT cc compiles position-independent code by default, which keeps a PC-relative
# base in a5 in every function that touches static data; -static objects address their data
# absolutely and still link into the usual dynamic executable (OPENSTEP 4.2 has no static
# libsys_s). On the emulated NeXTstation that was 13.7 % more nodes a second, the same nodes.
CC ?= cc
CFLAGS ?= -O2 -std=gnu89 -Wall -Wextra -Wno-long-long
CODEMODEL ?=
ASM68K ?=
ASMSET ?= 68020-040
B = build
CORE = board movegen perft see eval eval_tuned kpk_data net tt search
PROG = uci main
ROUTINES = gencap enprise seeatt seege makemove genfull evaluate attacked givescheck pawnfill qsearch qsearchtt \
           checkinfo legalnic legalfilt pseudoleg sortstable pickcap pickquiet mobscan
ALLASM = $(ROUTINES:%=$(B)/m68k/%.o)
ASMOBJS ?= $(if $(findstring -DASM68K ,$(ASM68K) ),$(ALLASM),)
OBJS = $(CORE:%=$(B)/%.o) $(PROG:%=$(B)/%.o) $(ASMOBJS)
HDRS = $(wildcard c/*.h uci/*.h) m68k/layout.h

$(B)/willi: $(OBJS)
	$(CC) $(CFLAGS) -o $@ $(OBJS)

$(B)/%.o: c/%.c $(HDRS) | $(B)/m68k
	$(CC) $(CFLAGS) $(CODEMODEL) $(ASM68K) -Ic -I. -c $< -o $@

$(B)/%.o: uci/%.c $(HDRS) | $(B)/m68k
	$(CC) $(CFLAGS) $(CODEMODEL) $(ASM68K) -Ic -I. -c $< -o $@

$(B)/m68k/%.o: m68k/$(ASMSET)/%.s | $(B)/m68k
	$(CC) -c $< -o $@

$(B)/m68k:
	mkdir -p $@

clean:
	rm -f $(B)/willi $(B)/*.o $(B)/m68k/*.o

.PHONY: clean
