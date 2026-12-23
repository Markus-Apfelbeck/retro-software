# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
#
# make esp32  the loops in assembly against their C twins on the emulated chip
#             (XTENSA=xtensa-esp32-elf QEMU=qemu-system-xtensa)
ROOT   := ../..
BUILD  := $(ROOT)/build
XTENSA ?= xtensa-esp32-elf
QEMU   ?= qemu-system-xtensa
FLAGS  := -O2 -std=gnu11 -Wall -Wextra -I$(ROOT)/include -I$(ROOT)/src -I$(ROOT)/sim
OTHERS := $(filter-out %/simon_search.c %/simon_hot.c,$(wildcard $(ROOT)/src/*.c))

esp32:
	mkdir -p $(BUILD)
	$(XTENSA)-gcc $(FLAGS) -mlongcalls twins.c $(OTHERS) -specs=sim.elf.specs \
	    -specs=sys.qemu.specs -Wl,--defsym=entire_dram_seg=1 -o $(BUILD)/twins.elf
	$(QEMU) -M esp32 -nographic -monitor none -serial none -semihosting -kernel $(BUILD)/twins.elf

.PHONY: esp32
