"""score_time.py ENGINE FENS NODES: how long a UCI program takes for a sample of positions, in processor time of one thread."""
import subprocess, sys, resource, time
fens = [l.strip() for l in open(sys.argv[2]) if l.strip()]
def run(fens):
    p = subprocess.Popen([sys.argv[1]], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True); nodes = 0
    def say(s): p.stdin.write(s + "\n"); p.stdin.flush()
    def until(w):
        nonlocal nodes; last = 0
        for l in p.stdout:
            if " nodes " in l: last = int(l.split(" nodes ")[1].split()[0])
            if l.startswith(w): nodes += last; return
    say("uci"); until("uciok"); say("setoption name Threads value 1"); say("setoption name Hash value 16"); say("isready"); until("readyok")
    for f in fens: say("ucinewgame"); say("position fen " + f); say(f"go nodes {sys.argv[3]}"); until("bestmove")
    say("quit"); p.wait(); return nodes
def cpu(): r = resource.getrusage(resource.RUSAGE_CHILDREN); return r.ru_utime + r.ru_stime
a = cpu(); run([]); b = cpu(); t = time.time(); n = run(fens); w = time.time() - t; c = cpu(); s = (c - b) - (b - a)
print(f"{len(fens)} positions, {n / len(fens):.0f} searched for each, {s:.1f} s of processor time ({w:.1f} s on the clock), {len(fens) / s * 3600:,.0f} an hour on one core")
