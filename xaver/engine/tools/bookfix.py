#!/usr/bin/env python3
"""bookfix.py BOOK.bin WRONG.txt OUT.bin: the opening book without the moves of WRONG.txt.

A move stays in its line and gets the path-only bit (bit 3 of the from square, src/book.asm): the walker goes through it but never offers it. So the
file keeps its size and its lines, and no other answer changes. A wrong move is found by the position, not by the order of the moves before it.
The proof runs with it: for every position of the book the answers are the old ones without the wrong moves, or the tool stops.

Needs python-chess. The build does not run it: data/book-sound.bin is in the repository."""
import sys

import chess

PATH = 8                                        # the bit in a from square


def sq(x):
    return chess.SQUARE_NAMES[(x >> 4) * 8 + (x & 7)]


def lines(book, at):
    """The lines of one list as (address of the from byte) for every ply; a shared ply has the address of the line it was written in."""
    line, out = [], []
    while book[at] != 0xFE:
        line = line[:book[at]]
        at += 1
        while book[at] != 0xFF:
            line = line + [at]
            at += 2
        at += 1
        out.append(line)
    return out


def walk(book):
    """(mover, position, move, address, path-only) of every ply that the program could be asked for, with its line's weight"""
    assert book[:4] == b'FBK2'
    for mover, head in ((chess.WHITE, 4), (chess.BLACK, 6)):
        for line in lines(book, int.from_bytes(book[head:head + 2], 'little')):
            b = chess.Board()
            for a in line:
                m = b.parse_uci(sq(book[a] & ~PATH) + sq(book[a + 1]))      # (a king's castling is his two-square move; no line promotes)
                if b.turn == mover:
                    yield mover, b.epd(), m.uci(), a, bool(book[a] & PATH)
                b.push(m)


def answers(book):
    """What is offered: position -> the moves, once for every line, as the walker counts them"""
    out = {}
    for _, epd, m, _, path in walk(book):
        out.setdefault(epd, [])
        if not path:
            out[epd].append(m)
    return {k: sorted(v) for k, v in out.items()}


def main(src, wrong, dst):
    book, bad = bytearray(open(src, 'rb').read()), set()
    for l in open(wrong):
        if l.strip() and l[0] != '#':
            move, _, _, before = (x.strip() for x in l.split('|'))
            b = chess.Board()
            for m in before.split():
                b.push_uci(m)
            assert b.is_legal(chess.Move.from_uci(move)), l
            bad.add((b.epd(), move))
    old, hit = answers(book), set()
    for _, epd, m, at, _ in list(walk(book)):
        if (epd, m) in bad:
            book[at] |= PATH
            hit.add((epd, m))
    new = answers(book)
    for epd, was in old.items():
        assert new[epd] == [m for m in was if (epd, m) not in bad], epd
    assert not bad - hit, f'not in the book: {bad - hit}'
    open(dst, 'wb').write(book)
    gone = sum(bool(old[k]) and not new[k] for k in old)
    print(f'{len(hit)} moves taken out, {len(old)} positions: {sum(old[k] != new[k] for k in old)} changed, {gone} of them without a book move now')


if __name__ == '__main__':
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])
