"""reltest.py A.img B.img ("NAME" "ENGINE") ("NAME" "ENGINE"): two builds whose RELEASE differs, with texts of the same lengths: every byte that differs has to lie in one of those
texts (or in a sum or a file time that follows from them: --sums lists those places). Prints them; 1 when another byte differs."""
import sys

a, b = (open(f, 'rb').read() for f in sys.argv[1:3])
A, B = (tuple(t.encode() for t in sys.argv[i:i + 2]) for i in (3, 5))
assert len(a) == len(b) and [len(t) for t in A] == [len(t) for t in B], 'the lengths differ'
free = set()
for x, y in zip(A, B):
    at = a.find(x)
    while at >= 0:
        if b[at:at + len(y)] == y:
            free.update(range(at, at + len(x)))
        at = a.find(x, at + 1)
d = [i for i in range(len(a)) if a[i] != b[i]]
other = [i for i in d if i not in free]
print(f'{len(d)} bytes differ, {len(other)} outside the texts:', [f'{i:06X}' for i in other[:20]])
sys.exit(bool(other))
