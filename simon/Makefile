# Desktop build and tests of the engine itself.  tools/ and port/ have their own.
CC      ?= gcc
CFLAGS  ?= -O2 -g
WARN     = -std=c11 -Wall -Wextra -Wshadow -Wconversion -Wno-sign-conversion -pedantic
SRC      = $(wildcard src/*.c)
HDR      = $(wildcard src/*.h include/*.h)

all: build/libsimon.a

build/%.o: src/%.c $(HDR)
	@mkdir -p build
	$(CC) $(CFLAGS) $(WARN) -ffreestanding -Iinclude -c $< -o $@

build/libsimon.a: $(SRC:src/%.c=build/%.o)
	rm -f $@
	ar rcs $@ $^

build/perft build/game build/api build/timeuse: build/%: tests/core/%.c $(SRC) $(HDR)
	@mkdir -p build
	$(CC) $(CFLAGS) $(WARN) -fsanitize=undefined,address -Iinclude -Isrc $< $(SRC) -o $@

build/clock build/together: build/%: tests/clock/%.c $(SRC) $(HDR)
	@mkdir -p build
	$(CC) $(CFLAGS) $(WARN) -fsanitize=undefined,address -Iinclude $< $(SRC) -o $@

build/pgn: tests/pgn/pgn.c $(SRC) $(HDR)
	@mkdir -p build
	$(CC) $(CFLAGS) $(WARN) -fsanitize=undefined,address -Iinclude $< $(SRC) -o $@

build/coach: tests/coach/coach.c $(SRC) $(HDR)
	@mkdir -p build
	$(CC) $(CFLAGS) $(WARN) -fsanitize=undefined,address -Iinclude $< $(SRC) -o $@

build/perft-fast: tests/core/perft.c $(SRC) $(HDR)
	@mkdir -p build
	$(CC) -O2 $(WARN) -Iinclude -Isrc $< $(SRC) -o $@

test: build/coach build/pgn build/perft-fast build/perft build/game build/api build/timeuse build/clock build/together
	$(MAKE) -s -C book
	build/api build/simon.book
	build/coach
	build/clock 20000
	build/pgn 100
	build/together 3
	build/timeuse 3
	build/perft 3
	build/perft-fast 5
	build/game

# The tests tested: errors planted into copies of simon_clock.c and simon_pgn.c.
faults: all
	tests/clock/faults.sh
	tests/pgn/faults.sh

# The documents against headers and code; needs python3.
build/tables: tests/docs/tables.c $(SRC) $(HDR)
	@mkdir -p build
	$(CC) $(CFLAGS) $(WARN) -Iinclude $< $(SRC) -o $@
docs: build/tables
	python3 tests/docs/check_docs.py build/tables

# The clock's test on Espressif's emulator of the chip, see tests/abi/Makefile.
XTENSA  ?= xtensa-esp32-elf
QEMU    ?= qemu-system-xtensa
build/clock.elf: tests/clock/clock.c src/simon_clock.c $(HDR)
	@mkdir -p build
	$(XTENSA)-gcc -O2 -mlongcalls -std=c11 -Iinclude -o $@ $< src/simon_clock.c \
	    -specs=sim.elf.specs -specs=sys.qemu.specs -Wl,--defsym=entire_dram_seg=1
clock-esp32: build/clock.elf
	$(QEMU) -M esp32 -icount shift=2 -nographic -monitor none -serial none -semihosting -kernel $<

clean:
	rm -rf build

.PHONY: all test faults docs clock-esp32 clean
