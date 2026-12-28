#!/usr/bin/env python3
"""bookfix.py BOOK.bin WRONG.txt OUT.bin: the opening book with the wrong moves of WRONG.txt replaced by the judge's best moves.

A wrong move is found by its position, so every order of moves that leads to it is met. It gets the path-only bit (bit 3 of the from square,
src/book.asm): the walker goes through it but never offers it. The better move is entered as a line of its own beside the line that shares most
with it. What the program can no longer reach, because one of its own wrong moves stood before it, is left out, and so is the rest of a line
after its last offer. The proof runs with it: the file is read back, and every position offers its old moves without the wrong ones, with the
old chances, and the better move where there was a wrong one. Otherwise the tool stops and writes nothing.

Needs python-chess. The build does not run it: the result is in the repository. The method and the first form of this tool are the project's
book study's (calcsim #5470)."""
import collections
import sys

import chess

PATH = 8                                        # the bit in a from square
OFFERS = 16                                     # the walker keeps the first 16 offers


def num(s):
    return ord(s[0]) - 97 | int(s[1]) - 1 << 4


def move(u):
    return num(u[:2]), num(u[2:])


def epd(line):
    b = chess.Board()
    for f, t, *_ in line:
        b.push(chess.Move(chess.square(f & 7, f >> 4), chess.square(t & 7, t >> 4)))
    return b.epd()


def read(book, at):
    """One list as lines of (from, to, path-only)"""
    line, out = [], []
    while book[at] != 0xFE:
        line, at = line[:book[at]], at + 1
        while book[at] != 0xFF:
            line, at = line + [(book[at] & 0x77, book[at + 1], bool(book[at] & PATH))], at + 2
        at += 1
        out.append(line)
    return out


def write(lines):
    """Front coding; the bits belong to a ply, so only plies equal in them too are shared"""
    out, before = bytearray(), []
    for line in lines:
        k = next((i for i, (a, b) in enumerate(zip(before, line)) if a != b), min(len(before), len(line)))
        out.append(k)
        for f, t, path in line[k:]:
            out += bytes([f | (PATH if path else 0), t])
        out.append(0xFF)
        before = line
    return out + b'\xfe'


def answers(lines, side):
    """The moves before a position -> what is offered there, in the walker's order"""
    out = collections.defaultdict(list)
    for line in lines:
        for i, (f, t, path) in enumerate(line):
            if i % 2 == side and not path:
                out[tuple(p[:2] for p in line[:i])].append((f, t))
    return dict(out)


def chances(offers):
    c = collections.Counter(offers[:OFFERS])
    return {m: n / sum(c.values()) for m, n in c.items()}


def mend(lines, side, bad, better):
    """The new lines of one side, and what they have to offer"""
    better = {k: g for k, g in better.items() if len(k) % 2 == side}
    want = {k: [m for m in v if (epd(k), m) not in bad] for k, v in answers(lines, side).items()}
    new = []
    for line in lines:
        line = [(f, t, path or (i % 2 == side and (epd(line[:i]), (f, t)) in bad)) for i, (f, t, path) in enumerate(line)]
        while line and ((len(line) - 1) % 2 != side or line[-1][2]):
            line.pop()                          # nothing is offered from here on
        if line:
            new.append(line)
    # behind a wrong move of the program's own: the shortest beginnings that can no longer arise
    stems = {k[:i + 1] for k in better for i in range(side, len(k), 2) if k[:i] in better and k[i] != better[k[:i]]}
    gone = lambda k: any(k[:len(s)] == s for s in stems)
    want = {k: v for k, v in want.items() if not gone(k)}
    new = [line for line in new if not gone(tuple(p[:2] for p in line))]
    for k, best in sorted(better.items(), key=lambda x: len(x[0])):
        if gone(k) or best in want.get(k, []):
            continue

        def shared(line):
            return next((i for i, (p, m) in enumerate(zip(line, k)) if p[:2] != m), min(len(line), len(k)))
        near = max(range(len(new)), key=lambda j: (shared(new[j]), j))
        n, entry = shared(new[near]), []
        for i, (f, t) in enumerate(k):
            # an offer may stand twice where it is the only one: no chance changes, and the beginning is shared
            path = new[near][i][2] if i < n else i % 2 == side
            if i < n and not path and not (i and set(want.get(k[:i], [])) == {(f, t)}):
                path = i % 2 == side
            entry.append((f, t, path))
        new.insert(near + 1, entry + [(*best, False)])
        want.setdefault(k, []).append(best)
    return new, {k: v for k, v in want.items() if v}


def main(src, wrong, dst):
    book, bad, better = open(src, 'rb').read(), set(), {}
    for row in open(wrong):
        if row.strip() and row[0] != '#':
            worse, best, _, before = (x.strip() for x in row.split('|'))
            k = tuple(move(u) for u in before.split())
            bad.add((epd(k), move(worse)))
            better[k] = move(best)
    assert book[:4] == b'FBK2'
    lists, wants = [], []
    for side, head in ((0, 4), (1, 6)):
        lines, want = mend(read(book, int.from_bytes(book[head:head + 2], 'little')), side, bad, better)
        lists.append(write(lines))
        wants.append(want)
    at = 8, 8 + len(lists[0])
    out = b'FBK2' + b''.join(a.to_bytes(2, 'little') for a in at) + lists[0] + lists[1]
    for side in (0, 1):
        got = answers(read(out, at[side]), side)
        assert got.keys() == wants[side].keys()
        for k in got:
            assert chances(got[k]) == chances(wants[side][k]), k
            assert not any((epd(k), m) in bad for m in got[k]), k
    open(dst, 'wb').write(out)
    entered = sum(k in w and better[k] in w[k] for w in wants for k in better)
    print(f'{len(book)} -> {len(out)} bytes; {len(bad)} wrong moves out, the better move stands in {entered} positions, {len(better) - entered} no longer arise; '
          f'{sum(map(len, wants))} beginnings have an answer')


if __name__ == '__main__':
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])
