# mkshell.py SYM IN OUT: the BASIC shell with the engine's addresses (EBASE, BRD) written in
import sys
sym = {l.split('=')[0].strip(): int(l.split('=')[1], 16) for l in open(sys.argv[1])}
t = open(sys.argv[2]).read().replace('@EBASE@', '%04X' % sym['ebase']).replace('@BRD@', '%04X' % sym['brd'])
open(sys.argv[3], 'w').write(t)
