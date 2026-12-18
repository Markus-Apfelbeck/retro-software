# layout.py SRC OUT [SYM]: the build's layout pass over the concatenated engine source.
#   - ";@gap NAME" .. ";@endgap" blocks move to the end of the source, each gap's blocks behind ".org NAME", with a
#     label GAPEND_NAME after them (the build checks it against the gap's limit);
#   - every top-level label that follows an unconditional transfer (RTN, JMP, BCH) gets a split label SPLIT_n before
#     it; with SYM (a first assembly's symbols) the last split below 4000h becomes ".org R2CODE": the code continues in
#     the PC-1500A's own RAM after BASIC's reserve area.
import re, sys
src, out = sys.argv[1:3]
sym = {}
if len(sys.argv) > 3:
    for l in open(sys.argv[3]):
        k, v = l.split('=')
        sym[k.strip()] = int(v, 16)
lines = open(src).read().split('\n')
body, gaps, cur, floats, fcur = [], {}, None, [], None
for l in lines:
    if l.startswith(';@float'):
        fcur = []
        continue
    if l.startswith(';@endfloat'):
        floats.append(fcur)
        fcur = None
        continue
    if fcur is not None:
        fcur.append(l)
        continue
    m = re.match(r'^;@gap\s+(\w+)', l)
    if m:
        cur = m.group(1)
        gaps.setdefault(cur, [])
        continue
    if l.startswith(';@endgap'):
        cur = None
        continue
    (gaps[cur] if cur else body).append(l)
# split points: in the code stream only (between ".org CODE" and "CODEEND:")
res, n, last, incode = [], 0, '', False
for l in body:
    code = l.split(';')[0].rstrip()
    if re.match(r'^\s*\.org\s+CODE\s*$', code, re.I):
        incode = True
    if code.strip().upper().startswith('CODEEND:'):
        incode = False
    m = re.match(r'^([A-Za-z_][\w]*):', code)
    if incode and m and re.match(r'^\s*(RTN|JMP|BCH)\b', last, re.I):
        lab = f'SPLIT_{n}'
        n += 1
        res.append(f'{lab}:')
    res.append(l)
    if code.strip() and not code.strip().endswith(':'):
        last = re.sub(r'^[A-Za-z_][\w]*:\s*', '', code.strip())
if sym:
    skip = int(sys.argv[4]) if len(sys.argv) > 4 else 0
    cands = sorted(((v, k) for k, v in sym.items() if k.startswith('split_') and v <= 0x4000), reverse=True)
    chosen = cands[skip][1]
    print(f'layout: R1 ends at {chosen} ({cands[skip][0]:04X})')
    res = [('CODEEND1:\n        .org R2CODE\n' + l) if l.lower() == chosen + ':' else l for l in res]
# the floating blocks: into R1's tail (after the split, while they fit below 4000h), the rest at the code's end
size = {}
if sym:
    for i in range(len(floats)):
        size[i] = sym['floatend_%d' % i] - sym['float_%d' % i]
tail, rest = [], []
if sym:
    room = 0x4000 - sym.get(chosen, 0x4000) if False else None
for i, bl in enumerate(floats):
    blk = [f'FLOAT_{i}:'] + bl + [f'FLOATEND_{i}:']
    rest.append((i, blk))
if sym:
    split_at = cands[skip][0]
    room = 0x4000 - split_at
    keep = []
    for i, blk in rest:
        if size[i] <= room:
            tail += blk
            room -= size[i]
        else:
            keep.append((i, blk))
    rest = keep
    print(f'layout: R1 tail {0x4000 - split_at - room} B of floating routines, {room} B left')
# the tail goes in front of the split (R1), the rest before CODEEND (R2)
outl = []
for l in res:
    if l.startswith('CODEEND1:'):
        outl += tail
    if l.strip().upper().startswith('CODEEND:'):
        for i, blk in rest:
            outl += blk
    outl.append(l)
res = outl
for g, bl in gaps.items():
    res.append(f'        .org {g}')
    res += bl
    res.append(f'GAPEND_{g}:')
open(out, 'w').write('\n'.join(res) + '\n')
