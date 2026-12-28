#!/usr/bin/env python3
"""make_positions.py CLASS N SEED > CLASS.fen: random legal positions that strain the sums of a network.

Classes. A network's sums are largest or smallest on boards that games hardly show and a search meets all the time:
  q2      a middle game or an ending in which one side has two queens, as after a promotion with pieces still on the board
  q3      one side with three queens
  qq      two queens each
  q5      five queens on one side
  heavy   all the pieces of one side against a king and pawns
The sixth class, "game", is made of positions from the engine's own games and comes from there.

A seed that has given positions for a training must not give those for the check. Needs the module python-chess
(https://python-chess.readthedocs.io).

SPDX-License-Identifier: MIT"""
import random
import sys

import chess

PIECES = [chess.ROOK, chess.ROOK, chess.BISHOP, chess.BISHOP, chess.KNIGHT, chess.KNIGHT]
Q, P = chess.QUEEN, chess.PAWN


def place(rnd, white, black):
    """A legal position with the kings and these men on random squares."""
    while True:
        board = chess.Board(None)
        squares = rnd.sample(range(64), len(white) + len(black) + 2)
        board.set_piece_at(squares[0], chess.Piece(chess.KING, chess.WHITE))
        board.set_piece_at(squares[1], chess.Piece(chess.KING, chess.BLACK))
        possible = True
        for square, (colour, kind) in zip(squares[2:], [(chess.WHITE, k) for k in white] + [(chess.BLACK, k) for k in black]):
            if kind == P and chess.square_rank(square) in (0, 7):
                possible = False
                break
            board.set_piece_at(square, chess.Piece(kind, colour))
        board.turn = rnd.choice([chess.WHITE, chess.BLACK])
        if possible and board.is_valid():
            return board


def some(rnd, men, low, high):
    return rnd.sample(men, rnd.randint(low, min(high, len(men))))


def men_of(rnd, name):
    """The two sides' men besides the kings; the draws' order is part of the result, so that a seed always gives the same file."""
    white, black = [P] * rnd.randint(0, 6), [P] * rnd.randint(0, 6)
    if name == "q2":
        return [Q, Q] + some(rnd, PIECES, 0, 4) + white, rnd.choice([[], [Q]]) + some(rnd, PIECES, 0, 4) + black
    if name == "q3":
        return [Q] * 3 + some(rnd, PIECES, 0, 3) + white, some(rnd, PIECES + [Q], 0, 3) + black
    if name == "qq":
        return [Q, Q] + some(rnd, PIECES, 0, 3) + white, [Q, Q] + some(rnd, PIECES, 0, 3) + black
    if name == "q5":
        return [Q] * 5 + some(rnd, PIECES, 0, 2) + white[:3], some(rnd, PIECES, 0, 2) + black
    return [Q] + PIECES + [P] * rnd.randint(4, 8), black


if __name__ == "__main__":
    if len(sys.argv) != 4 or sys.argv[1] not in ("q2", "q3", "qq", "q5", "heavy"):
        sys.exit(__doc__)
    name, count = sys.argv[1], int(sys.argv[2])
    rnd = random.Random(int(sys.argv[3]) + sum(map(ord, name)))
    for _ in range(count):
        board = place(rnd, *men_of(rnd, name))
        print((board.mirror() if rnd.random() < 0.5 else board).fen())
