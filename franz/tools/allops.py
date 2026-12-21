#!/usr/bin/env python3
"""allops.py CPU: a source with every instruction of the processor (6809 or 6309) in every addressing mode, for `run6809 clocks`,
which runs each one alone on the processor model and compares its clocks and length with the assembler's table."""
import os
import sys

TABLE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'tools', 'asm6309', 'opcodes.tsv')
INDEXED = [',X', '5,Y', '-16,U', '100,X', '1000,Y', 'A,X', 'B,Y', 'D,U', ',X+', ',Y++', ',-U', ',--X', '<*+20,PCR', '*+20,PCR', '[,X]',
           '[100,Y]', '[1000,U]', '[A,X]', '[B,Y]', '[D,U]', '[,X++]', '[,--Y]', '[<*+20,PCR]', '[*+20,PCR]', '[$3000]']
INDEXED_6309 = ['E,X', 'F,Y', 'W,U', ',W', '1000,W', ',W++', ',--W', '[E,X]', '[F,Y]', '[W,U]', '[,W]', '[1000,W]', '[,W++]', '[,--W]']
SKIP = {'SYNC', 'CWAI', 'LDMD'}         # they wait, or change the mode


def main():
    cpu = int(sys.argv[1])
    names = {'TFM++': 'TFM X+,Y+', 'TFM--': 'TFM X-,Y-', 'TFM+0': 'TFM X+,Y', 'TFM0+': 'TFM X,Y+'}
    print(f'        CPU {cpu}\n        SETDP $20\n        ORG $4000')
    with open(TABLE, encoding='ascii') as f:
        for line in f:
            if line.startswith('#'):
                continue
            _op, name, mode, need, length = line.split('\t')[:5]
            if int(need) > cpu and cpu == 6809 or name in SKIP:
                continue
            if need == '6309' and cpu == 6809:
                continue
            args = {'inh': [''], 'dir': ['<$2010'], 'ext': ['>$2010'], 'rel': ['*'], 'bit': ['CC.0,<$2010.3'],
                    'idir': ['#1,<$2010'], 'iext': ['#1,>$2010'], 'iidx': ['#1,' + i for i in INDEXED], 'tfm': [''],
                    'idx': INDEXED + (INDEXED_6309 if cpu == 6309 else []), 'stk': ['A', 'D,X', 'CC,D,DP,X,Y'],
                    'reg': ['A,B', 'X,Y'], 'imm': ['#$12345678' if name == 'LDQ' else '#$1234' if int(length) > 2 + (len(_op) > 2) else '#$12']}
            for a in args[mode]:
                print(f'        {names.get(name, name)} {a}')


if __name__ == '__main__':
    main()
