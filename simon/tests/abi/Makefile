# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
#
#   make            everything below but `faults`, for the engine in ../../src
#   make native     64-bit desktop, both headers
#   make received   64-bit desktop, openphantom_engine.h alone
#   make m32        32-bit, without any C library (x86 Linux)
#   make sanitize   native, stopping at undefined behaviour
#   make cplusplus  both headers compiled as C++
#   make package    the ESP32 component put together by port/pack.sh, and the
#                   example game loop played on the desktop from it
#   make objects    what the object files need, and how large they are
#   make esp32      on Espressif's emulator of the chip; needs XTENSA and QEMU, below
#   make faults     the test tested: a stand-in engine with 17 built-in errors
#
# ENGINE="files" tests another engine; ENGINE=stand_in.c the stand-in (then
# with a BUILD directory of its own).

ROOT    := ../..
ENGINE  ?= $(wildcard $(ROOT)/src/*.c)
BUILD   ?= $(ROOT)/build/abi
CC      ?= cc
CXX     ?= c++
WARN    := -Wall -Wextra -Wshadow -Wstrict-prototypes -Wdouble-promotion -Wfloat-equal
INCLUDE := -I$(ROOT)/include -I.
CFLAGS  ?= -O2 -g
FREE    := -std=c11 -ffreestanding -fno-common $(WARN) $(INCLUDE)
# No register for floating point: a float in the engine does not compile.
NOFLOAT := -mgeneral-regs-only
TEST    := abi_test.c rules.c
HEADERS := abi_port.h rules.h $(wildcard $(ROOT)/include/*.h $(ROOT)/src/*.h $(ROOT)/src/*.inc)
OBJECTS := $(addprefix $(BUILD)/engine/,$(notdir $(ENGINE:.c=.o)))
FAULTS  := 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17
ifneq ($(filter stand_in.c,$(ENGINE)),)
OBJECTS += $(BUILD)/engine/rules.o
endif
vpath %.c $(sort $(dir $(ENGINE))) .

# The toolchain's prefix and the emulator.  -icount: time follows the instructions
# executed (4 ns each), not the desktop's clock, so every run is the same.
XTENSA  ?= xtensa-esp32-elf
QEMU    ?= qemu-system-xtensa

.PHONY: all native received m32 sanitize cplusplus objects faults esp32 package
all: cplusplus objects native received m32 sanitize package

$(BUILD) $(BUILD)/engine $(BUILD)/faults:
	@mkdir -p $@

# -z now: otherwise the first call of memcpy runs the dynamic linker on the
# measured stack.
$(BUILD)/native: $(ENGINE) $(TEST) port/posix.c $(HEADERS) | $(BUILD)
	$(CC) $(CFLAGS) $(FREE) -o $@ $(ENGINE) $(TEST) port/posix.c -Wl,-z,now
$(BUILD)/received: $(ENGINE) $(TEST) port/posix.c $(HEADERS) | $(BUILD)
	$(CC) $(CFLAGS) $(FREE) -DABI_RECEIVED_ONLY -o $@ $(ENGINE) $(TEST) port/posix.c -Wl,-z,now
$(BUILD)/m32: $(ENGINE) $(TEST) port/linux32.c $(HEADERS) | $(BUILD)
	$(CC) $(CFLAGS) $(FREE) $(NOFLOAT) -m32 -static -fno-pie -no-pie -nostdlib \
	    -fno-stack-protector -fno-tree-loop-distribute-patterns \
	    -o $@ $(ENGINE) $(TEST) port/linux32.c
$(BUILD)/sanitize: $(ENGINE) $(TEST) port/posix.c $(HEADERS) | $(BUILD)
	$(CC) -O1 -g $(FREE) -fsanitize=undefined -fno-sanitize-recover=all \
	    -DABI_STACK_LIMIT=65536u -o $@ $(ENGINE) $(TEST) port/posix.c

$(BUILD)/esp32.elf: $(ENGINE) $(TEST) port/qemu_esp32.c port/xtensa_stack.h $(HEADERS) | $(BUILD)
	$(XTENSA)-gcc -O2 -mlongcalls -std=c11 $(WARN) $(INCLUDE) -o $@ $(ENGINE) $(TEST) port/qemu_esp32.c \
	    -specs=sim.elf.specs -specs=sys.qemu.specs -Wl,--defsym=entire_dram_seg=1
esp32: $(BUILD)/esp32.elf
	@echo "== $@"; $(QEMU) -M esp32 -icount shift=2 -nographic -monitor none -serial none -semihosting -kernel $<

native received m32 sanitize: %: $(BUILD)/%
	@echo "== $@"; $(BUILD)/$@

cplusplus: | $(BUILD)
	@echo "== $@"
	printf '#include "simon.h"\n' | \
	    $(CXX) -std=c++11 -fno-exceptions -fno-rtti -Wall -Wextra -pedantic -Werror $(INCLUDE) \
	    -x c++ -fsyntax-only -

$(BUILD)/engine/%.o: %.c $(HEADERS) | $(BUILD)/engine
	$(CC) -Os $(FREE) $(NOFLOAT) -Werror -fno-pie -fno-stack-protector -c -o $@ $<
objects: $(OBJECTS)
	@echo "== $@"; ./check_objects.sh nm size $(OBJECTS)

# mktemp -u: pack.sh wants to make the directory itself, a new one each time.
package: | $(BUILD)
	@echo "== $@"; set -e; to=`mktemp -u $(abspath $(BUILD))/package.XXXXXX`; $(ROOT)/port/pack.sh $$to; \
	    $(CC) -O2 -std=c11 -Wall -Wextra -Werror -I$$to/src $$to/src/*.c \
	        $$to/examples/board_loop/game_task.c $$to/examples/board_loop/desktop.c -o $$to.loop; \
	    $$to.loop | tail -1

# The intact stand-in must pass, every faulty one must be caught.
faults: | $(BUILD)/faults
	@set -e; for n in 0 $(FAULTS); do \
	    log=$(BUILD)/faults/$$n.log; \
	    $(CC) -O1 -w $(INCLUDE) -DFAULT=$$n -o $(BUILD)/faults/$$n stand_in.c $(TEST) port/posix.c -Wl,-z,now; \
	    if timeout 120 $(BUILD)/faults/$$n > $$log; then passed=1; else passed=0; fi; \
	    if [ $$n = 0 ] && [ $$passed = 0 ]; then echo "the intact stand-in fails:"; grep 'NOT OK' $$log; exit 1; fi; \
	    if [ $$n != 0 ] && [ $$passed = 1 ]; then echo "fault $$n goes unnoticed"; exit 1; fi; \
	    echo "fault $$n: `grep -c 'NOT OK' $$log` checks fail `grep -m1 'NOT OK' $$log || true`"; \
	done
