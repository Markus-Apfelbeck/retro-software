# The opening books: hand-written lines -> bytes for the firmware. Three sizes, see docs/BOOK.md.
CC     ?= cc
CFLAGS ?= -O2
WARN    = -std=c11 -D_DEFAULT_SOURCE -Wall -Wextra
B      ?= ../build
MK      = $(B)/mkbook

all: $(B)/simon.book $(B)/simon-small.book $(B)/simon-large.book $(B)/simon_book_data.c

$(MK): mkbook.c book_probe.c book_probe.h ../tools/rules.c ../tools/rules.h
	mkdir -p $(B)
	$(CC) $(CFLAGS) $(WARN) -o $@ mkbook.c book_probe.c ../tools/rules.c
$(B)/simon-small.book: lines.txt $(MK)
	$(MK) -x 2 -p 12 $@ lines.txt
$(B)/simon.book: lines.txt $(MK)
	$(MK) $@ lines.txt
$(B)/simon-large.book: lines.txt more.txt $(MK)
	$(MK) -e $(B)/book-ends.txt $@ lines.txt more.txt

# The same book as a C array, for a firmware that cannot take in files.
$(B)/simon_book_data.c: $(B)/simon.book Makefile
	{ echo '/* simon_book_data.h - made from simon.book by book/Makefile */'; \
	  echo '#ifndef SIMON_BOOK_DATA_H'; echo '#define SIMON_BOOK_DATA_H'; \
	  echo '#ifdef __cplusplus'; echo 'extern "C" {'; echo '#endif'; \
	  echo 'extern const unsigned char simon_book_data[];'; \
	  echo 'extern const unsigned int simon_book_data_bytes;'; \
	  echo '#ifdef __cplusplus'; echo '}'; echo '#endif'; echo '#endif'; } > $(B)/simon_book_data.h
	{ echo '/* made from simon.book by book/Makefile */'; echo '#include "simon_book_data.h"'; \
	  echo 'const unsigned char simon_book_data[] = {'; \
	  od -An -v -tu1 $(B)/simon.book | sed 's/  *\([0-9][0-9]*\)/\1,/g'; echo '};'; \
	  echo 'const unsigned int simon_book_data_bytes = sizeof simon_book_data;'; } > $@

.PHONY: all
