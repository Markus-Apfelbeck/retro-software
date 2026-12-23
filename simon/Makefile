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

build/perft build/game build/api: build/%: tests/core/%.c $(SRC) $(HDR)
	@mkdir -p build
	$(CC) $(CFLAGS) $(WARN) -fsanitize=undefined,address -Iinclude -Isrc $< $(SRC) -o $@

build/perft-fast: tests/core/perft.c $(SRC) $(HDR)
	@mkdir -p build
	$(CC) -O2 $(WARN) -Iinclude -Isrc $< $(SRC) -o $@

test: build/perft-fast build/perft build/game build/api
	$(MAKE) -s -C book
	build/api build/simon.book
	build/perft 3
	build/perft-fast 5
	build/game

clean:
	rm -rf build

.PHONY: all test clean
