#!/usr/bin/env python3
"""genhdr: the header comment of a generated source, kept in one place so that its generator writes it and a
regenerated file keeps it. In this release one generated source uses it: src/book/book2.a, written by
tools/book/emit.py, whose first line is the counts line, with BOOK_HEADER after it. (The other generated sources,
the figurines and the title screen, carry their headers in their own generators.)"""
BOOK_HEADER = """\
; Generated (do not edit by hand): the lines are text files of coordinate moves (tools/book), sorted and
; front-coded by emit.py. Format, read by BOOK in engine.a: per line a byte k (plies shared with the line
; before), then the further moves as (from, to) 0x88 bytes, from | $08 marking a path-only move (matched, never
; offered), then $FF; $FE ends the book. BOOKW is used when the program plays White, BOOKB when it plays Black.
; In the exhibit the books are relocated under I/O (BOOKREL, BOOKIO; docs/DESIGN.md).
"""
