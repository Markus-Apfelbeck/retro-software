#!/usr/bin/env python3
"""netdata_check.py NETDATA GAMES LINES...: the rules of "netdata positions", written a second time.

GAMES are lines of "netdata games", training games first, then validation, then test. This program works out with python-chess
which positions have to stay, and compares them with the records of NETDATA, byte for byte. Of two positions that the
network cannot tell apart (colours exchanged with the side to move, files mirrored) the first stays; a position on one of
the LINES, after any of its moves, never does. Our own code, MIT licence.
"""
import collections
import os
import struct
import subprocess
import sys
import tempfile

import chess

PHASE = {chess.KNIGHT: 1, chess.BISHOP: 1, chess.ROOK: 2, chess.QUEEN: 4}


def key(board):
    """The pieces as the side to move sees them; of the two mirrors the lesser."""
    sets = [board.pieces_mask(kind, colour) for colour in (board.turn, not board.turn) for kind in chess.PIECE_TYPES]
    if board.turn == chess.BLACK:
        sets = [chess.flip_vertical(s) for s in sets]
    return min(tuple(sets), tuple(chess.flip_horizontal(s) for s in sets))


def record(board, score, result, number):
    occupied, pieces, n = 0, bytearray(16), 0
    for square in range(64):
        piece = board.piece_at(square)
        if piece:
            occupied |= 1 << square
            pieces[n >> 1] |= (piece.piece_type - 1 + 6 * (not piece.color)) << 4 * (n & 1)
            n += 1
    white = board.turn == chess.WHITE
    return struct.pack("<Q16shBBB3x", occupied, bytes(pieces), score, result if white else 2 - result, not white, number % 10)


def main():
    tool, games, lines = sys.argv[1], sys.argv[2], sys.argv[3:]
    seen, stands_on_line, count, want = {}, set(), collections.Counter(), []
    for path in lines:
        for line in open(path, encoding="ascii"):
            if line[0] != "#" and line.strip():
                board = chess.Board()
                for move in line.split("\t")[0].split():
                    board.push_uci(move)
                    seen[key(board)] = None
    stands_on_line = set(seen)
    for line in open(games, encoding="ascii"):
        word = line.split()
        number, result, opening = map(int, word[:3])
        board = chess.Board()
        for ply, (text, mark) in enumerate(zip(word[3::2], word[4::2])):
            move = chess.Move.from_uci(text)
            if ply >= opening and not board.is_check():
                score = int(mark.rstrip("!."))
                tactical = mark[-1] == "!" or mark[-1] != "." and (board.is_capture(move) or bool(move.promotion))
                own = (sum(PHASE.get(p.piece_type, 0) for p in board.piece_map().values()) == 0
                       or any(board.occupied_co[c].bit_count() == 1 for c in chess.COLORS))
                if not tactical and abs(score) < 1500 and not own:
                    k, exact = key(board), (board.board_fen(), board.turn)
                    if k in stands_on_line:
                        count["on a line"] += 1
                    elif k in seen:
                        count["again, the same" if seen[k] == exact else "again, exchanged or mirrored"] += 1
                    else:
                        seen[k] = exact
                        want.append(record(board, score, result, number))
            board.push(move)
    with tempfile.TemporaryDirectory() as folder:
        out = os.path.join(folder, "records")
        with open(games, "rb") as f:
            text = subprocess.run([tool, "positions", out, *lines], stdin=f, capture_output=True, text=True, check=True).stdout
        with open(out, "rb") as f:
            have = f.read()
    print(text, end="")
    print("here: kept %d; %s" % (len(want), ", ".join("%s %d" % c for c in sorted(count.items()))))
    if have != b"".join(want):
        print("NOT THE SAME")
        return 1
    print("the same records")
    return 0


if __name__ == "__main__":
    sys.exit(main())
