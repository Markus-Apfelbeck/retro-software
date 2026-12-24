# SPDX-License-Identifier: MIT
# make esp32  the network's assembly against its C twin on the emulated chip
#             (XTENSA=xtensa-esp32-elf QEMU=qemu-system-xtensa NET=weights.h)
ROOT   := ../..
BUILD  := $(ROOT)/build
XTENSA ?= xtensa-esp32-elf
QEMU   ?= qemu-system-xtensa
NET    ?= $(ROOT)/src/simon_net_weights.h
FLAGS  := -O2 -std=gnu11 -Wall -Wextra -DNET_FILE='"$(abspath $(NET))"' \
          -I$(ROOT)/include -I$(ROOT)/src

esp32:
	mkdir -p $(BUILD)
	$(XTENSA)-gcc $(FLAGS) -mlongcalls weigh.c $(ROOT)/src/*.c -specs=sim.elf.specs \
	    -specs=sys.qemu.specs -Wl,--defsym=entire_dram_seg=1 -o $(BUILD)/weigh.elf
	$(QEMU) -M esp32 -nographic -monitor none -serial none -semihosting -kernel $(BUILD)/weigh.elf

.PHONY: esp32
