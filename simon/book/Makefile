# The opening book: lines.txt (hand-written) -> build/simon.book (bytes for the firmware)
CC     ?= cc
CFLAGS ?= -O2
WARN    = -std=c11 -Wall -Wextra
B      ?= ../build

all: $(B)/simon.book

$(B)/mkbook: mkbook.c book_probe.c book_probe.h ../tools/rules.c ../tools/rules.h
	mkdir -p $(B)
	$(CC) $(CFLAGS) $(WARN) -o $@ mkbook.c book_probe.c ../tools/rules.c
$(B)/simon.book: lines.txt $(B)/mkbook
	$(B)/mkbook lines.txt $@ $(B)/book-ends.txt

.PHONY: all
