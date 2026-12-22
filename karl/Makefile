# Karl: the engine and its command-line program (UCI, bench, perft), built from c/, uci/ and p6/ (build.sh calls this).
#
#   make CC="gcc -m32" CFLAGS=...            C only
#   make ... ASM=-DKARL_ASM                  with the Pentium Pro routines (c/asm.h)
#   make ... ASM="-DKARL_ASM -DKARL_ASM_CHECK"   each routine beside its C on every call
CC ?= cc
CFLAGS ?= -O2 -std=c89 -pedantic -Wall -Wextra -Wno-long-long
ASM ?=
B = build
CORE = board movegen perft see eval eval_tuned kpk_data tt search
PROG = uci main
ROUTINES =
EXTRAOBJS ?=
OBJS = $(CORE:%=$(B)/%.o) $(PROG:%=$(B)/%.o) $(if $(findstring -DKARL_ASM,$(ASM)),$(ROUTINES:%=$(B)/%.o)) $(EXTRAOBJS)
HDRS = $(wildcard c/*.h uci/*.h p6/*.h)

$(B)/karl: $(OBJS)
	$(CC) $(CFLAGS) -o $@ $(OBJS)

$(B)/%.o: c/%.c $(HDRS) | $(B)
	$(CC) $(CFLAGS) $(ASM) -Ic -I. -c $< -o $@

$(B)/%.o: uci/%.c $(HDRS) | $(B)
	$(CC) $(CFLAGS) $(ASM) -Ic -I. -c $< -o $@

$(B)/%.o: p6/%.S $(HDRS) | $(B)
	$(CC) $(CFLAGS) $(ASM) -Ic -I. -c $< -o $@

$(B):
	mkdir -p $@
