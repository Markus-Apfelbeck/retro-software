# kimrun.py KEYS [LEVEL]: the 1976 MicroChess (pet/microchess-pet/kim1/) on the minimal 6502 interpreter of mini6502.py, the KIM-1
# monitor's two routines stubbed, the scripted keys each followed by "no key" (15) as a released key; prints the zero
# page 50-FF. LEVEL: normal (the default), blitz or superblitz (the manual's two level bytes).
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
LEVEL = sys.argv[2] if len(sys.argv) > 2 else 'normal'
keys = [int(k, 16) for k in sys.argv[1].split()]
KIM = os.path.join(HERE, '..', '..', '..', 'pet', 'microchess-pet', 'kim1')
sys.argv = ['mini6502.py', os.path.join(KIM, 'microchess-kim1-0000-03ff.bin'),
            os.path.join(KIM, 'microchess-kim1-1780-17e5.bin'), LEVEL]
src = open(os.path.join(HERE, 'mini6502.py')).read()
src = src[:src.index('def press(')]  # the interpreter only
g = {}
exec(compile(src, 'mini6502', 'exec'), g)
seq = []
for k in keys: seq += [k, 0x15]
g['keys'][:] = seq
r = g['run'](10**10)
print('instrs', g['instrs'])
print('page', ' '.join(f'{v:02x}' for v in g['mem'][0x50:0x100]))
