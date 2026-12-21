#!/usr/bin/env python3
"""match.py: Franz against another engine at equal time a move, each on its own processor model with its own clock.

usage: match.py --franz "RUN IMAGE play" --other "COMMAND" --openings FILE --from N --lines N --out FILE.jsonl
                [--ticks 882] [--other-ticks 900] [--franz-hz 1789772.5] [--other-hz 985248] [--workers N]

Each opening line is played twice with the colours exchanged; a game starts with new processes, so nothing is carried from
game to game and the order of the games does not matter. Both programs take the lines  position FEN, go TICKS, move e2e4;
Franz's also answers  state  and  list. A game is one line of JSON. Games already in the output are not played again.
Ends: mate, stalemate, third occurrence of a position, fifty moves, dead material, 300 plies (a draw). Nothing is
adjudicated. The result is computed again from the moves alone by the reference engine (franz referee)."""
import argparse
import concurrent.futures
import json
import os
import subprocess
import threading

START = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1'
MAX_PLIES = 300


class Engine:
    def __init__(self, command, ticks, hz):
        self.ticks, self.hz = ticks, hz
        self.process = subprocess.Popen(command.split(), stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)

    def ask(self, line):
        self.process.stdin.write(line + '\n')
        self.process.stdin.flush()
        answer = self.process.stdout.readline().strip()
        if not answer:
            raise RuntimeError(f'no answer to "{line}"')
        return answer

    def close(self):
        self.process.stdin.close()
        self.process.wait()


def verdict(state, ply):
    """The game's end by the rules, from Franz's answer to `state`, or None."""
    words = state.split()
    moves, check, seen = int(words[1]), int(words[3]), int(words[5])
    fen = words[7:]
    if not moves:
        return ('0-1' if ply % 2 == 0 else '1-0', 'mate') if check else ('1/2-1/2', 'stalemate')
    if seen >= 3:
        return '1/2-1/2', 'repetition'
    if int(fen[4]) >= 100:
        return '1/2-1/2', 'fifty moves'
    if ''.join(c for c in fen[0].upper() if c in 'PNBRQ') in ('', 'N', 'B'):
        return '1/2-1/2', 'dead material'
    return ('1/2-1/2', '300 plies') if ply >= MAX_PLIES else None


def play(a, line, opening, franz_white):
    franz, other = Engine(a.franz, a.ticks, a.franz_hz), Engine(a.other, a.other_ticks, a.other_hz)
    sides = [franz, other] if franz_white else [other, franz]
    moves, searched = opening.split('\t')[0].split(), []
    try:
        for e in sides:
            if e.ask('position ' + START) != 'ok':
                raise RuntimeError('no start position')
            for m in moves:
                if e.ask('move ' + m) != 'ok':
                    raise RuntimeError(f'opening move {m} refused')
        while True:
            end = verdict(franz.ask('state'), len(moves))
            if end:
                break
            mover = sides[len(moves) % 2]
            w = mover.ask(f'go {mover.ticks}').split()
            move = w[1]
            if move not in franz.ask('list').split():
                raise RuntimeError(f'illegal move {move} by {"franz" if mover is franz else "other"} after {" ".join(moves)}')
            searched.append([int(w[3]), int(w[5]), int(w[7]), int(w[9])])
            for e in sides:
                if e.ask('move ' + move) != 'ok':
                    raise RuntimeError(f'move {move} refused after {" ".join(moves)}')
            moves.append(move)
    finally:
        franz.close()
        other.close()
    return dict(line=line, franz='white' if franz_white else 'black', result=end[0], end=end[1], moves=' '.join(moves), searched=searched)


def main():
    p = argparse.ArgumentParser()
    for name in ('--franz', '--other', '--openings', '--out'):
        p.add_argument(name, required=True)
    p.add_argument('--from', dest='first', type=int, required=True)
    p.add_argument('--lines', type=int, required=True)
    p.add_argument('--ticks', type=int, default=882)
    p.add_argument('--other-ticks', type=int, default=900)
    p.add_argument('--franz-hz', type=float, default=28636360 / 16)
    p.add_argument('--other-hz', type=float, default=985248)
    p.add_argument('--workers', type=int, default=1)
    a = p.parse_args()
    with open(a.openings, encoding='utf-8') as f:
        openings = [x for x in f.read().splitlines() if x and not x.startswith('#')]
    done = set()
    if os.path.exists(a.out):
        with open(a.out, encoding='utf-8') as f:
            done = {(g['line'], g['franz']) for g in map(json.loads, f)}
    todo = [(n, side) for n in range(a.first, a.first + a.lines) for side in (True, False)
            if (n, 'white' if side else 'black') not in done]
    lock = threading.Lock()
    with open(a.out, 'a', encoding='utf-8') as out, concurrent.futures.ThreadPoolExecutor(a.workers) as pool:
        def one(job):
            game = play(a, job[0], openings[job[0]], job[1])
            with lock:
                out.write(json.dumps(game) + '\n')
                out.flush()

        for _ in pool.map(one, todo):
            pass


if __name__ == '__main__':
    main()
