#!/usr/bin/env python3
"""net_pack.py WEIGHTS.h [SCALE] > c/net_weights.h: the trainer's weights as the long words of c/net.c.

SCALE multiplies the output's weights and bias (1.15: every score 15 % larger), which costs the engine nothing.

A long word holds four sums of 8 bits, the first in the highest byte. A row is the arithmetic sum of its weights in their
places; a negative weight borrows from its neighbour there, and the sum of all rows is right again (c/net.c). The rows are
White's view, a piece's 64 squares from a1 on, the pieces in the order black king .. black pawn, white pawn .. white king.
Our own code, MIT licence."""
import hashlib, re, sys
raw = open(sys.argv[1], "rb").read()
text = raw.decode("ascii")
val = lambda n: int(re.search(r"#define %s (-?\d+)" % n, text).group(1))
ints = lambda s: [int(x) for x in re.findall(r"-?\d+", s)]
head, body = text.split("#ifdef NET_ROWS")
flags = set(re.findall(r"#define (\w+)", head))
unknown = flags - set("NET_H NET_Q NET_SHIFT NET_OUT_BIAS NET_OFFSET NET_BIAS NET_OUT0 NET_OUT1 NET_MIRROR NET_SQUARE".split())
if unknown:
    raise SystemExit("net_pack.py: unknown in the weights file: %s" % ", ".join(sorted(unknown)))
H = val("NET_H")
if val("NET_SHIFT") != 5 or H not in (16, 32, 48, 64):
    raise SystemExit("net_pack.py: c/net.c wants NET_SHIFT 5 and 16, 32, 48 or 64 sums")
line = lambda n: head.split("#define %s(X)" % n)[1].split("\n")[0]
bias = ints(line("NET_BIAS"))
out = [[int(v) for g in re.findall(r"X\((-?\d+),(-?\d+),(-?\d+)\)", line("NET_OUT%d" % k)) for v in g[1:]] for k in (0, 1)]
scale = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0
out = [[round(w * scale) for w in o] for o in out]
out_bias = round(val("NET_OUT_BIAS") * scale)
offset = ints(line("NET_OFFSET")) if "#define NET_OFFSET(X)" in head else [96] * H     # the trainer's, or one for all
if re.search(r"#define NET_MIRROR [^0]", head):
    raise SystemExit("net_pack.py: a mirrored network; c/net.c does not mirror")
rows = [ints(l) for l in body.splitlines() if l.startswith("{")]
assert len(rows) == 768 and len(bias) == H and all(len(r) == H for r in rows) and all(len(o) == H for o in out) and len(offset) == H
assert all(0 <= b + o <= 255 for b, o in zip(bias, offset))
# c/net.c's products and total are words
top = [[max(0, (w * val("NET_Q") + 512) >> 10) for w in o] for o in out]     # the largest value, squared or not
low = [[min(0, (w * val("NET_Q") + 512) >> 10) for w in o] for o in out]
total = [sum(map(sum, t)) + (out_bias >> 2) for t in (low, top)]
if min(map(min, low)) < -32768 or max(map(max, top)) > 32767:
    raise SystemExit("net_pack.py: a product does not fit a word")
if total[0] < -32768 or total[1] > 32767:
    print("net_pack.py: warning: the total could reach %d .. %d, more than a word" % tuple(total), file=sys.stderr)
pack = lambda v: ["0x%08xu" % (sum(x << (24 - 8 * i) for i, x in enumerate(v[j:j + 4])) & 0xffffffff) for j in range(0, H, 4)]
print("/* Packed by tools/net_pack.py from weights with sha256\n * %s; %sdo not edit. */"
      % (hashlib.sha256(raw).hexdigest(), "" if scale == 1 else "the output's weights times %g; " % scale))
print("#define NET_H %d\n#define NET_Q %d\n#define NET_PARTS 8                  /* the products in eighths of a centipawn: c/net.c */\n#define NET_OUT_BIAS %d" % (H, val("NET_Q"), out_bias))
print("#define NET_SQUARE %d" % ("NET_SQUARE" in flags))
print("#define NET_START %s" % ", ".join(pack([b + o for b, o in zip(bias, offset)])))
print("#define NET_OUT { %s }, \\\n    { %s }" % tuple(", ".join(map(str, o)) for o in out))
print("#define NET_OFFSET %s" % ", ".join(map(str, offset)))
print("#ifdef NET_ROWS")
for piece in (11, 10, 9, 8, 7, 6, 0, 1, 2, 3, 4, 5):     # the trainer has White's pawn .. king, then Black's
    for r in rows[64 * piece:64 * piece + 64]:
        print("{%s}," % ",".join(pack(r)))
print("#endif")
