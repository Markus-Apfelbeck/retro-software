#!/usr/bin/env python3
"""draw_positions.py: draws the three position files that early_men.py needs, anew from a seed.

  draw_positions.py --engine 'ENGINE' --out DIR [--seed 1] [--limit 'depth=6'] [--games 40] [--lines 60] [--early 60]

ENGINE is any UCI program. It plays the games, says which boards are quiet, and scores the early positions; its strength matters little, for the bar of
early_men.py rests on the network's own values. Draw a set of your own before you rely on the gate, and keep it out of every training: a network that has seen
the positions passes for the wrong reason.

  games.txt   from GAMES games of the engine against itself, each opened by 8 random sane plies: positions with 24 men or more and even material
  probe.txt   LINES openings of 12 random sane plies, each followed by the same board without one man, for every kind of man at home and moved;
              kept where the engine's best move is no capture on either board, because there the man's worth is not at stake at once
  early.txt   EARLY quiet positions of each of three kinds with 80 centipawns of material or more on one side, and the engine's score from White's view:
              played    a side makes a move that loses material, and the other takes it
              removed   men are taken off the board
              promoted  a pawn has become a queen where a man of the other side stood at home

"Sane" is a move that loses nothing by static exchange. Needs python-chess.

SPDX-License-Identifier: MIT"""
import argparse
import os
import random
import shlex

import chess
import chess.engine

VALUE = {chess.PAWN: 100, chess.KNIGHT: 300, chess.BISHOP: 320, chess.ROOK: 500, chess.QUEEN: 950, chess.KING: 10000}
HOME_FILES = {chess.KNIGHT: (1, 6), chess.BISHOP: (2, 5), chess.ROOK: (0, 7), chess.QUEEN: (3,)}
# What the kind "removed" takes away, with its weight: capitals from one side, small letters from the other, so "Rn" is the exchange.
REMOVALS = {"N": 20, "B": 20, "P": 10, "R": 15, "Q": 10, "PP": 5, "Rn": 10, "Rb": 5, "Qr": 5, "Qn": 3, "Qb": 2}
LOSS = 80           # centipawns: from here on a capture counts as winning something


def gain(board, move):
    """Static exchange on the move's target square: what the side that moves wins if both sides may stop."""
    if not board.is_capture(move):
        won = 0
    elif board.is_en_passant(move):
        won = VALUE[chess.PAWN]
    else:
        won = VALUE[board.piece_type_at(move.to_square)]
    after = board.copy(stack=False)
    after.push(move)
    answers = after.generate_legal_captures(to_mask=chess.BB_SQUARES[move.to_square])
    cheapest = min(answers, key=lambda m: VALUE[after.piece_type_at(m.from_square)], default=None)
    return won if cheapest is None else won - max(0, gain(after, cheapest))


def best_capture(board):
    """(gain, move) of the capture that wins most; (0, None) if there is none."""
    captures = [(gain(board, m), m.uci()) for m in board.generate_legal_captures()]
    if not captures:
        return 0, None
    best = max(captures)
    return best[0], chess.Move.from_uci(best[1])


def leaves_nothing_hanging(board, move):
    after = board.copy(stack=False)
    after.push(move)
    return best_capture(after)[0] < LOSS


def sane_plies(rnd, board, plies):
    """Play PLIES random moves that lose nothing; what hangs is taken first. False if no such move was left."""
    for _ in range(plies):
        won, move = best_capture(board)
        if won < LOSS:
            moves = list(board.legal_moves)
            rnd.shuffle(moves)
            move = next((m for m in moves[:15] if not m.promotion and gain(board, m) >= 0 and leaves_nothing_hanging(board, m)), None)
        if move is None:
            return False
        board.push(move)
    return True


def opening(rnd, plies):
    while True:
        board = chess.Board()
        if sane_plies(rnd, board, plies) and not board.is_check():
            board.clear_stack()
            return board


def balance(board):
    return sum(VALUE[p.piece_type] * (1 if p.color else -1) for p in board.piece_map().values() if p.piece_type != chess.KING)


def played(rnd, board):
    moves = list(board.legal_moves)
    rnd.shuffle(moves)
    for move in moves:
        if gain(board, move) >= 0 or not board.is_capture(move):
            after = board.copy(stack=False)
            after.push(move)
            won, answer = best_capture(after)
            if won >= LOSS and rnd.random() < won / 500:        # the dearer man the likelier: pawns hang everywhere
                board.push(move)
                board.push(answer)
                return True
    return False


def removed(rnd, board):
    side = rnd.random() < .5
    for letter in rnd.choices(list(REMOVALS), list(REMOVALS.values()))[0]:
        piece = chess.Piece.from_symbol(letter)
        squares = list(board.pieces(piece.piece_type, side if letter.isupper() else not side))
        if not squares:
            return False
        board.remove_piece_at(rnd.choice(squares))
    return True


def promoted(rnd, board):
    side = rnd.random() < .5
    rank = chess.BB_RANK_8 if side else chess.BB_RANK_1
    targets = [s for s in chess.SquareSet(rank) if board.color_at(s) == (not side) and board.piece_type_at(s) in (chess.KNIGHT, chess.BISHOP, chess.ROOK)]
    pawns = list(board.pieces(chess.PAWN, side))
    if not targets or not pawns:
        return False
    target = rnd.choice(targets)
    board.remove_piece_at(min(pawns, key=lambda s: abs(chess.square_file(s) - chess.square_file(target))))
    board.set_piece_at(target, chess.Piece(chess.QUEEN, side))
    return True


def is_quiet(board):
    return (board.is_valid() and not board.is_check() and any(board.legal_moves) and best_capture(board)[0] < LOSS
            and not any(m.promotion for m in board.legal_moves))


class Judge:
    """The engine, asked for its best move and its score."""

    def __init__(self, command, limit):
        self.engine = chess.engine.SimpleEngine.popen_uci(shlex.split(command))
        self.limit = limit

    def play(self, board):
        return self.engine.play(board, self.limit).move

    def look(self, board):
        """(is the best move a capture or promotion?, score from White's view or None for a mate)"""
        info = self.engine.analyse(board, self.limit, game=object())
        move = info["pv"][0]
        return board.is_capture(move) or bool(move.promotion), info["score"].white().score()


def draw_games(rnd, judge, count):
    fens = []
    for _ in range(count):
        board = opening(rnd, 8)
        while not board.is_game_over(claim_draw=True) and len(board.piece_map()) >= 24 and board.ply() < 100:
            board.push(judge.play(board))
            if board.ply() % 7 == 0 and len(board.piece_map()) >= 24 and abs(balance(board)) <= 150 and not board.is_check():
                fens.append(board.fen())
    return fens


def draw_probe(rnd, judge, count):
    rows = []
    for number in range(1, count + 1):
        board = opening(rnd, 12)
        while judge.look(board)[0]:
            board = opening(rnd, 12)
        rows.append((number, "base", "-", board.fen()))
        for kind in HOME_FILES | {chess.PAWN: ()}:
            for home in (True, False):
                squares = [s for s in chess.SquareSet(board.pieces_mask(kind, True) | board.pieces_mask(kind, False))
                           if home == (chess.square_file(s) in HOME_FILES.get(kind, ()) and chess.square_rank(s) == (0 if board.color_at(s) else 7))]
                rnd.shuffle(squares)
                for square in squares:
                    without = board.copy(stack=False)
                    side = without.color_at(square)
                    without.remove_piece_at(square)
                    without.clean_castling_rights()
                    if without.is_valid() and not without.is_check():
                        if not judge.look(without)[0]:
                            place = ("home" if home else "moved") + ("-w" if side else "-b")
                            rows.append((number, chess.piece_name(kind), place, without.fen()))
                        break
    return rows


def draw_early(rnd, judge, count):
    rows, seen = [], set()
    for kind in (played, removed, promoted):
        found = 0
        while found < count:
            board = opening(rnd, rnd.randrange(2, 13))
            if not kind(rnd, board):
                continue
            board.clean_castling_rights()
            if not board.is_valid() or not sane_plies(rnd, board, rnd.randrange(0, 5)):
                continue
            board.clear_stack()
            if board.epd() in seen or abs(balance(board)) < LOSS or not is_quiet(board):
                continue
            capture, score = judge.look(board)
            if not capture and score is not None:
                seen.add(board.epd())
                rows.append((kind.__name__, score, board.fen()))
                found += 1
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--engine", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--limit", default="depth=6", help="depth=N or nodes=N for every search")
    parser.add_argument("--games", type=int, default=40)
    parser.add_argument("--lines", type=int, default=60)
    parser.add_argument("--early", type=int, default=60)
    args = parser.parse_args()
    rnd = random.Random(args.seed)
    what, number = args.limit.split("=")
    judge = Judge(args.engine, chess.engine.Limit(**{what: int(number)}))
    os.makedirs(args.out, exist_ok=True)
    try:
        for name, rows in (("games.txt", [(fen,) for fen in draw_games(rnd, judge, args.games)]),
                           ("probe.txt", draw_probe(rnd, judge, args.lines)),
                           ("early.txt", draw_early(rnd, judge, args.early))):
            with open(os.path.join(args.out, name), "w") as f:
                f.writelines("\t".join(map(str, row)) + "\n" for row in rows)
            print("%s: %d lines" % (name, len(rows)))
    finally:
        judge.engine.quit()


if __name__ == "__main__":
    main()
