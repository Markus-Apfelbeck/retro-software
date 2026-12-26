# Karl: the engine and its command-line program (UCI, bench, perft), built from c/, uci/ and p6/ (build.sh calls this).
#
#   make CC="gcc -m32" CFLAGS=...            C only
#   make ... ASM=-DKARL_ASM                  with the Pentium Pro routines (c/asm.h)
#   make ... ASM="-DKARL_ASM -DKARL_ASM_CHECK"   each routine beside its C on every call
#   make ... NET=                            the earlier evaluation, Willi III.3's, in place of the network
CC ?= cc
CFLAGS ?= -O2 -std=c89 -pedantic -Wall -Wextra -Wno-long-long
ASM ?=
B = build
CORE = board movegen perft see eval eval_tuned kpk_data tt search
PROG = uci main input book skill
ROUTINES = checks evaluate exchange make moves picker qsearch
EXTRAOBJS ?=
# The evaluation is the network of net/. NET= builds the one before it, so that their match can be repeated.
NET ?= -DKARL_NET
NETOBJS = $(if $(NET),$(B)/net.o $(if $(findstring -DKARL_ASM,$(ASM)),$(B)/net_p6.o))
OBJS = $(CORE:%=$(B)/%.o) $(PROG:%=$(B)/%.o) $(if $(findstring -DKARL_ASM,$(ASM)),$(ROUTINES:%=$(B)/%.o)) $(NETOBJS) $(EXTRAOBJS)
HDRS = version.h $(wildcard c/*.h uci/*.h p6/*.h net/*.h book/*.h)

$(B)/karl: $(OBJS)
	$(CC) $(CFLAGS) -o $@ $(OBJS)

$(B)/%.o: c/%.c $(HDRS) | $(B)
	$(CC) $(CFLAGS) $(ASM) $(NET) -Ic -I. -c $< -o $@

$(B)/%.o: uci/%.c $(HDRS) | $(B)
	$(CC) $(CFLAGS) $(ASM) $(NET) -Ic -I. -c $< -o $@

$(B)/%.o: p6/%.S $(HDRS) | $(B)
	$(CC) $(CFLAGS) $(ASM) $(NET) -Ic -I. -c $< -o $@

$(B)/%.o: net/%.c $(HDRS) | $(B)
	$(CC) $(CFLAGS) $(ASM) $(NET) -Ic -I. -c $< -o $@

$(B)/%.o: net/%.S $(HDRS) | $(B)
	$(CC) $(CFLAGS) $(ASM) $(NET) -Ic -I. -c $< -o $@

$(B):
	mkdir -p $@

# The same objects without a C library or a system (bare/): bare-linux for tools/p6sim.c, bare-pc for a bare PC.
# PAGING=-DKARL_PAGING: karl-pc under 4 KB pages, with the translation misses that a program under Windows has.
PAGING ?=
BARE = gcc -m32 -march=pentiumpro -O2 -Wall -Wextra -ffreestanding -fno-pie -fno-stack-protector -fno-asynchronous-unwind-tables -Wno-builtin-declaration-mismatch
$(B)/bare-%.o: bare/%.c bare/sys.h | $(B)
	$(BARE) $(PAGING) -c $< -o $@

$(B)/karl-linux: $(OBJS) $(B)/bare-libc.o $(B)/bare-linux.o
	gcc -m32 -nostdlib -static -no-pie -o $@ $^

$(B)/karl-pc: $(OBJS) $(B)/bare-libc.o $(B)/bare-pc.o bare/pc.ld
	gcc -m32 -nostdlib -static -no-pie -Wl,--build-id=none -T bare/pc.ld -o $@ $(OBJS) $(B)/bare-libc.o $(B)/bare-pc.o

# Every routine beside its C with all arguments (tests/twins.c); for the check build.
$(B)/twins: tests/twins.c $(CORE:%=$(B)/%.o) $(ROUTINES:%=$(B)/%.o) $(NETOBJS)
	$(CC) $(CFLAGS) $(ASM) $(NET) -Ic -I. -o $@ $^

# The quiescence search with every kind of argument (tests/qnodes.c); for the two builds that tests/qtrace.py compares.
$(B)/qnodes: tests/qnodes.c c/search.c $(filter-out $(B)/uci.o $(B)/main.o $(B)/input.o $(B)/search.o,$(OBJS))
	$(CC) $(CFLAGS) $(ASM) $(NET) -Ic -I. -o $@ tests/qnodes.c $(filter-out $(B)/uci.o $(B)/main.o $(B)/input.o $(B)/search.o,$(OBJS))

# The staged picker against its specification, lists asked for to their end (tests/picks.c).
$(B)/picks: tests/picks.c c/search.c $(filter-out $(B)/uci.o $(B)/main.o $(B)/input.o $(B)/search.o,$(OBJS))
	$(CC) $(CFLAGS) $(ASM) $(NET) -Ic -I. -o $@ tests/picks.c $(filter-out $(B)/uci.o $(B)/main.o $(B)/input.o $(B)/search.o,$(OBJS))

# The network's training data (tools/netdata.c).
$(B)/netdata: tools/netdata.c $(filter-out $(B)/uci.o $(B)/main.o $(B)/input.o,$(OBJS))
	$(CC) $(CFLAGS) $(ASM) $(NET) -Ic -I. -o $@ $^
