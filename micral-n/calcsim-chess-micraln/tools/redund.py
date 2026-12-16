"""Counts redundant LH/LL immediates in a dp2200asm listing: straight-line runs where H (or L) already holds
the value. A run breaks at a label, CALL, RET, JMP, bank switch, POP, or any write to the register."""
import re, sys
lst = sys.argv[1]
lo, hi = int(sys.argv[2], 16), int(sys.argv[3], 16)
known = {'H': None, 'L': None}
red = {'H': 0, 'L': 0}; where = []
VN = ('LDAV', 'STAV', 'LHLDV', 'SDEV', 'LDEV')
vpg = None
if '--check' in sys.argv:
    for l in open(lst.replace('.lst', '.sym')):
        k, v = l.split()
        if k == 'VPAGE': vpg = int(v, 16) >> 8
vcheck = None; bad = 0
for line in open(lst):
    m = re.match(r'^([0-9A-F]{4}) ((?:[0-9A-F]{2} )+)\s*(\S.*)?$', line.rstrip('\n'))
    if not m:
        t = line[14:] if len(line) > 14 else ''
        ff = t.split()
        if vpg is not None and ff and 'MACRO' not in ff and (ff[0] in VN or (len(ff) > 1 and t[:1] not in (' ', '\t') and ff[1] in VN)):
            vcheck = line[:4]; nv = globals().get('nv', 0) + 1; globals()['nv'] = nv
        if t[:1] not in (' ', '\t', '', '\n', '.'):
            known = {'H': None, 'L': None}   # a label on a macro's line (no address of its own)
        continue
    addr = int(m.group(1), 16)
    if not (lo <= addr < hi): known = {'H': None, 'L': None}; continue
    b = [int(x, 16) for x in m.group(2).split()]
    if vcheck is not None:
        if known['H'] != vpg:
            print(f'V-form before {addr:04X}: H not known to be VPG'); bad += 1
        vcheck = None
    # label present?  the text column starts at a fixed offset: listing "AAAA BB BB BB SRC"
    text = line[14:] if len(line) > 14 else ''
    if text[:1] not in (' ', '\t', '') and not text.startswith('.'):
        known = {'H': None, 'L': None}
    op = b[0]
    if op in (0o056, 0o066):           # LH n / LL n
        r = 'H' if op == 0o056 else 'L'
        if known[r] == b[1]: red[r] += 1; where.append(addr)
        known[r] = b[1]; continue
    if op & 0o300 == 0o300 and op != 0o377:   # Lds
        d = (op >> 3) & 7
        if d == 5: known['H'] = None
        if d == 6: known['L'] = None
        continue
    if op & 0o300 == 0o100:
        if op & 1: continue                       # INPUT / EX: no register change but A
        if op & 7 == 0: continue                  # conditional jump: the fall-through keeps H, L
        known = {'H': None, 'L': None}; continue  # JMP, CALL, conditional CALL
    if op in (0o007, 0o020, 0o030, 0o060): known = {'H': None, 'L': None}
if '-v' in sys.argv: print('\n'.join(f'{a:04X}' for a in where))
if vpg is not None:
    print('V-form check:', globals().get('nv', 0), 'uses,', 'OK' if bad == 0 else f'{bad} FAILED'); sys.exit(1 if bad else 0)
print('redundant LH', red['H'], 'LL', red['L'], 'bytes', 2 * (red['H'] + red['L']))
