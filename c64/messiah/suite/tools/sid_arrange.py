#!/usr/bin/env python3
"""The SID arrangements of the Messiah suite's movements from the shared, machine-neutral score events
(shared/messiah-score/demo-score: events.py writes them; the MSX2+ sister demo reads the same, so both play the same tempo
and dynamics beat for beat). Three SID voices from many parts, for the shared player (../sid-player/player.asm):

  voice 1, the lead: the top sung line while it sings, otherwise the first violins (the ritornelli);
  voice 2: the next part that sounds (an inner choir voice, or the violins under the soprano), violins an
           octave down (warm, as in For unto us and the Pifa);
  voice 3: the bassi, a soft triangle under everything.

A voice keeps its part while that part sounds (no line chopped between voices). The melody and the choir lead,
always (project decision 23 Nov 2026): voice 1's sustain above the others at every level, the bass a triangle;
measured with ../demo/tools/balance.py on solo renders (SUITE_SOLO=1|2|3). Trills (flag 16) are the note
and its upper neighbour in the key, alternating (the player's arpeggio); fermatas (flag 32) breathe; staccato
(flag 1) is shortened. The note text is after the edition by Nicolas Sceaux (CC BY-SA 4.0), so the music data is
CC BY-SA 4.0; this program is MIT.

    python3 tools/sid_arrange.py <piece> <events.json> <out music.asm> [--sid out.sid]     (run in c64/messiah/suite)
"""
import importlib.util
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_spec = importlib.util.spec_from_file_location('messiah_arrange', os.path.join(HERE, '..', 'demo', 'tools', 'arrange.py'))
_m = importlib.util.module_from_spec(_spec)
sys.path.insert(0, os.path.join(HERE, '..', 'demo', 'tools'))
_spec.loader.exec_module(_m)
sys.path.pop(0)
freq_table, fc_hi, asm_bytes = _m.freq_table, _m.fc_hi, _m.asm_bytes

STAC, TRILL, FERMATA = 1, 16, 32
DYN, VIB, METRIC = 1, 2, 4
INSTRUMENTS = {
    #          wave  AD    SR    flags      gate  pw min max spd vib arp boost
    'voice': (0x40, 0x49, 0x09, DYN | VIB, 0xe8, 7, 7, 8, 2, 16, 5, 0),   # a sung lead: pulse, vibrato
    'vln':   (0x20, 0x39, 0x09, DYN | VIB, 0xe8, 8, 8, 8, 0, 20, 5, 0),   # violins as the lead: sawtooth
    'inner': (0x20, 0x5a, 0x09, DYN | VIB, 0xe8, 8, 8, 8, 0, 34, 5, 1),   # an inner line: a softer sawtooth
    'bass':  (0x10, 0x2a, 0x08, DYN,       0xe8, 8, 8, 8, 0, 0, 0, 0),    # the bassi: triangle, soft underneath
}
INST_ORDER = list(INSTRUMENTS)

# per piece: the parts each voice may take (in order), the parts played an octave down, the key's scale (trills)
PLANS = {
    # the lead is the choir's leading line: the sopranos, or the tenors and basses in "and peace on earth"
    'glory': {'voices': [['vcanto', 'vtenore', 'vbasso', 'violino1'], ['valto', 'vtenore', 'violino2', 'viola'], ['bassi']],
              'down': {'violino1', 'violino2', 'viola'}, 'scale': {1, 2, 4, 6, 7, 9, 11},
              'title': 'Glory to God', 'no': 'HWV 56, No. 17'},
    'rejoice': {'voices': [['vsoprano', 'violino1'], ['violino1', 'violino2'], ['bassi']],
                'down': {'violino1', 'violino2'}, 'scale': {10, 0, 2, 3, 5, 7, 9},
                'title': 'Rejoice greatly', 'no': 'HWV 56, No. 18'},
}
SUNG = {'vcanto', 'valto', 'vtenore', 'vbasso', 'vsoprano'}


def plan_voices(ev, plan):
    """Per grid unit and voice: (part, note) or None. A voice keeps its part while the part sounds."""
    L = max(n[0] + n[1] for notes in ev['lines'].values() for n in notes)
    active = {}
    for part, notes in ev['lines'].items():
        g = [None] * L
        for n in notes:
            for k in range(n[0], n[0] + n[1]):
                g[k] = n
        active[part] = g
    out = [[None] * L for _ in range(3)]
    prev = [None, None, None]
    for t in range(L):
        taken = set()
        for v in range(3):
            choice = None
            if prev[v] and prev[v] not in taken and active.get(prev[v], [None] * L)[t] is not None:
                # keep the part, unless the lead holds an instrument and a singer of its list sings again
                if v == 0 and prev[v] not in SUNG and any(p in SUNG and active.get(p, [None] * L)[t] is not None
                                                          for p in plan['voices'][0]):
                    choice = None
                else:
                    choice = prev[v]
            if choice is None:
                for part in plan['voices'][v]:
                    if part not in taken and active.get(part, [None] * L)[t] is not None:
                        choice = part
                        break
            if choice:
                taken.add(choice)
                out[v][t] = (choice, active[choice][t])
            prev[v] = choice
    return out, L


def states(voice, v, plan):
    L = len(voice)
    st = [None] * L
    for t, x in enumerate(voice):
        if x is None:
            continue
        part, (s, d, midi, flags) = x
        if part in plan['down']:
            midi -= 12
        end = s + d
        if flags & STAC:
            end = s + max(1, d * 6 // 10)
        if flags & FERMATA and d >= 4:
            end = s + d - 1
        if t >= end:
            continue
        inst = 'bass' if v == 2 else ('inner' if v == 1 else ('voice' if part in SUNG else 'vln'))
        pitches = (midi,)
        if flags & TRILL:
            up = next((midi + k for k in (1, 2) if (midi + k) % 12 in plan['scale']), midi + 2)
            pitches = (up, midi)
        st[t] = (inst, pitches, t == s or (t > 0 and voice[t - 1] is not None and voice[t - 1][0] != part), (part, s))
    return st


def encode(st):
    out, last, i, n, L = [], None, 0, 0, len(st)
    while i < L:
        s = st[i]
        j = i + 1
        if s is None:
            while j < L and st[j] is None and j - i < 255:
                j += 1
            out += [0x60, j - i]
        else:
            while j < L and st[j] is not None and not st[j][2] and st[j][:2] == s[:2] and j - i < 255:
                j += 1
            if s[0] != last:
                out.append(0x70 + INST_ORDER.index(s[0]))
                last = s[0]
            if len(s[1]) > 1:
                out += [0xc0 + len(s[1])] + [p - 24 for p in s[1]] + [j - i]
            else:
                out += [s[1][0] - 24, j - i]
            n += 1
        i = j
    out.append(0xff)
    return out, n


def level_tables():
    cut = [900 * (4000 / 900) ** ((lv - 5) / 10) if lv >= 5 else 900 * (lv + 1) / 6 for lv in range(16)]
    return {
        'vol8580': [min(15, round(6 + lv * 0.6)) for lv in range(16)],
        'vol6581': [min(15, round(9 + lv * 0.4)) for lv in range(16)],
        # the melody and the choir lead (project decision 23 Nov 2026)
        'sus1': [min(15, round(3 + lv * 0.85)) for lv in range(16)],
        'sus2': [min(15, round(1 + lv * 0.52)) for lv in range(16)],
        'sus3': [min(15, round(lv * 0.55)) for lv in range(16)],
        'res': [max(1, min(3, lv // 4)) for lv in range(16)],
        'fc8580': [fc_hi(h, '8580') for h in cut],
        'fc6581': [fc_hi(h, '6581') for h in cut],
    }


def psid(body, title, out):
    field = lambda s: s.encode('latin-1')[:32] + bytes(32 - len(s.encode('latin-1')[:32]))
    h = bytearray(0x7c)
    h[0:4] = b'PSID'
    h[4:6] = (2).to_bytes(2, 'big')
    h[6:8] = (0x7c).to_bytes(2, 'big')
    h[0x0a:0x0c] = (0x1000).to_bytes(2, 'big')
    h[0x0c:0x0e] = (0x1003).to_bytes(2, 'big')
    h[0x0e:0x10] = (2).to_bytes(2, 'big')
    h[0x10:0x12] = (1).to_bytes(2, 'big')
    h[0x12:0x16] = (3).to_bytes(4, 'big')
    h[0x16:0x36] = field(title)
    h[0x36:0x56] = field('G. F. Handel, arr. Georg')
    h[0x56:0x76] = field('2026 Georg, after Sceaux')
    h[0x76:0x78] = ((1 << 2) | (3 << 4)).to_bytes(2, 'big')
    open(out, 'wb').write(bytes(h) + (0x1000).to_bytes(2, 'little') + body)


def main():
    piece, evpath, out = sys.argv[1:4]
    sid = sys.argv[sys.argv.index('--sid') + 1] if '--sid' in sys.argv else None
    plan = PLANS[piece]
    ev = json.load(open(evpath))
    voices, L = plan_voices(ev, plan)
    solo = os.environ.get('SUITE_SOLO')
    streams = []
    for v in range(3):
        st = states(voices[v], v, plan)
        if solo and int(solo) != v + 1:
            st = [None] * L
        streams.append(encode(st))
    beats = ev['beats']
    inc = [round(65536 * b['bpm'] / 1500) for b in beats]
    dyn = [max(0, min(15, b['level'])) for b in beats]
    lt = level_tables()
    I = [INSTRUMENTS[k] for k in INST_ORDER]
    asm = [f'; {plan["title"]} (Handel, Messiah {plan["no"]}): the music data, after the edition by Nicolas Sceaux',
           '; (CC BY-SA 4.0); this data: CC BY-SA 4.0. Generated by tools/sid_arrange.py from the shared score events',
           '; (shared/messiah-score/demo-score), A = 440 Hz equal temperament; do not edit by hand.',
           f'NBEATS = {len(beats)}',
           asm_bytes('freqLo', [f & 0xff for f in freq_table()]), asm_bytes('freqHi', [f >> 8 for f in freq_table()]),
           asm_bytes('tempoTab', [x for v in inc for x in (v & 0xff, v >> 8)]), asm_bytes('dynTab', dyn),
           asm_bytes('volTab', lt['vol8580'] + lt['vol6581']), asm_bytes('resTab', lt['res']),
           asm_bytes('susTab', lt['sus1'] + lt['sus2'] + lt['sus3']),
           asm_bytes('fcTab', lt['fc8580'] + lt['fc6581']), asm_bytes('kickTab', [20, 8])]
    for c, name in enumerate(('iWave', 'iAD', 'iSR', 'iFlags', 'iGate', 'iPw', 'iPwMin', 'iPwMax', 'iPwSpd', 'iVib', 'iArp', 'iBoost')):
        asm.append(asm_bytes(name, [x[c] for x in I]))
    for c, (data, _) in enumerate(streams):
        asm.append(asm_bytes(f'stream{c}', data))
    open(out, 'w').write('\n'.join(asm) + '\n')
    size = None
    if sid:
        main_asm = os.path.splitext(out)[0] + '-main.asm'
        open(main_asm, 'w').write(f'!source "../sid-player/player.asm"\n!source "{out}"\n')
        binp = os.path.splitext(out)[0] + '.bin'
        subprocess.run(['acme', '-f', 'plain', '-o', binp, main_asm], check=True)
        body = open(binp, 'rb').read()
        size = len(body)
        psid(body, plan['title'], sid)
    print(json.dumps({'piece': piece, 'seconds': ev['seconds'], 'beats': len(beats), 'notes': [n for _, n in streams],
                      'stream_bytes': [len(d) for d, _ in streams], 'player_and_data_bytes': size}))


if __name__ == '__main__':
    main()
