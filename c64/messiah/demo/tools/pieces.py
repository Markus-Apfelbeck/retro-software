"""The Messiah suite's movements as the demo plays them, in Handel's order (project decision 23 Nov 2026): For unto
us, Pifa, Glory to God, Rejoice greatly; then the credits. Per movement its visual chapter, read by the engine
from a header at $6000 that each movement's data file brings (the engine itself stays resident):

  sections: (bar, beat, mode, D, back, open, sprites), the same columns as For unto us' storyboard
            (mode 0 planes, 1 the light; D the dissolution; back the stacked fields; open the borders)
  ranges:   per SID voice the pitch range (MIDI, as played) mapped onto the panel's height range
  final:    (bar, beat) of the last chord: the ending starts there
  ending:   1 the planes close in on the light-yellow field (For unto us' alone, kept exactly), 2 the planes
            vanish one by one (the later movements, as in the sister demo)
  step:     frames an ending step
  family:   the light's colour family (an index into the slams) when no acclamation sets one
  per_bar:  player beats a bar (4 in 4/4; 12 in 12/8, where a player beat is a quaver)
  colours:  the three panels' colours (lead, inner, bass) and the two overlaps' clashing third colours: each
            movement its own chapter in the same language

The timeline matches the MSX2+ sister demo's (shared/messiah-score/demo-score; msx/messiah/tools/scenes.py).
"""

HEIGHTS = [(48, 190), (32, 160), (16, 128)]      # pixel heights per voice (25 rows = 200 px)

PIECES = {
    'unto': {
        'title': 'For unto us a child is born',
        'per_bar': 4,
        'sections': [
            (1, 1, 0, 0, 1, 0, 1), (7, 1, 0, 0, 0, 0, 1), (12, 1, 0, 1, 0, 0, 1), (18, 1, 0, 1, 0, 0, 1),
            (26, 1, 0, 2, 0, 1, 1), (32, 3, 1, 0, 0, 1, 0), (38, 1, 0, 1, 0, 1, 2), (48, 3, 1, 0, 0, 1, 2),
            (54, 1, 0, 2, 2, 1, 3), (67, 3, 1, 0, 0, 1, 0), (73, 3, 0, 3, 0, 1, 1), (84, 1, 1, 0, 0, 1, 0),
            (92, 1, 0, 0, 1, 0, 1)],
        'ranges': [(50, 88), (43, 79), (36, 64)],
        'final': (99, 1), 'ending': 1, 'step': 20, 'family': 0,
        'colours': (6, 8, 2, 4, 7),            # blue, orange, red; purple, yellow (as approved)
    },
    'pifa': {
        'title': 'Pifa',
        'per_bar': 12,
        # the shepherds' night: warm planes, still; the B part deeper and the edges waving; the da capo warm again
        'sections': [(1, 1, 0, 0, 2, 0, 1), (3, 1, 0, 1, 2, 0, 1), (12, 1, 0, 1, 0, 0, 1), (22, 1, 0, 0, 2, 0, 1),
                     (24, 1, 0, 1, 2, 0, 1)],
        'ranges': [(55, 72), (52, 67), (36, 60)],
        'final': (32, 7), 'ending': 2, 'step': 20, 'family': 6,
        'colours': (14, 3, 6, 13, 4),          # the night: light blue, cyan, blue; light green, purple
    },
    'glory': {
        'title': 'Glory to God',
        'per_bar': 4,
        # light breaking in on "Glory"; "and peace on earth" deep and still; "good will" in lines; the last tutti
        # the light again; the postlude calm
        'sections': [(1, 1, 1, 0, 0, 1, 0), (5, 1, 0, 0, 0, 0, 0), (8, 1, 0, 0, 1, 1, 1), (10, 1, 1, 0, 0, 1, 0),
                     (14, 1, 0, 0, 0, 0, 0), (17, 1, 0, 1, 1, 1, 1), (18, 1, 0, 2, 1, 1, 1), (22, 1, 1, 0, 0, 1, 0),
                     (32, 1, 0, 1, 1, 1, 1), (35, 1, 1, 0, 0, 1, 0), (43, 1, 0, 0, 1, 0, 1)],
        'ranges': [(50, 80), (43, 74), (36, 66)],
        'final': (45, 1), 'ending': 2, 'step': 170, 'family': 2,
        'colours': (7, 13, 14, 15, 3),         # the light: yellow, light green, light blue; light grey, cyan
    },
    'rejoice': {
        'title': 'Rejoice greatly',
        'per_bar': 12,
        # the ritornello's planes; the soprano's coloratura as waving edges; B (from 91.25) deep and calm; the da
        # capo (from 114) bright, the borders open
        'sections': [(1, 1, 0, 0, 2, 0, 1), (8, 7, 0, 1, 2, 0, 1), (36, 1, 0, 2, 2, 1, 1), (43, 1, 0, 1, 1, 1, 1),
                     (92, 4, 0, 0, 0, 0, 1), (114, 1, 0, 1, 1, 1, 1), (150, 1, 0, 2, 2, 1, 1), (160, 1, 0, 1, 1, 1, 1)],
        'ranges': [(50, 80), (45, 74), (36, 63)],
        'final': (205, 1), 'ending': 2, 'step': 24, 'family': 4,
        'colours': (10, 8, 4, 7, 2),           # the joy: light red, orange, purple; yellow, red
    },
}
ORDER = ['unto', 'pifa', 'glory', 'rejoice']


def header_asm(name):
    """The movement's header at $6000 (ACME)."""
    p = PIECES[name]
    pb = p['per_bar']
    beat = lambda bar, bt: (bar - 1) * pb + (bt - 1)
    secs = [(beat(b, bt), m, d, k, o, sp) for b, bt, m, d, k, o, sp in p['sections']]
    assert len(secs) <= 16
    pad = lambda xs: xs + [0] * (16 - len(xs))
    fb = beat(*p['final'])
    line = lambda xs: '        !byte ' + ','.join(f'${x & 0xff:02x}' for x in xs)
    a = [f'; the movement header of "{p["title"]}" (tools/pieces.py)', '        * = $6000',
         line([len(secs), fb & 0xff, fb >> 8, p['ending'], p['step'], p['family']] + [0] * 10)]
    for col in range(6):
        vals = [s[0] & 0xff for s in secs] if col == 0 else [s[col] for s in secs]
        if col == 0:
            a.append(line(pad(vals)))
            a.append(line(pad([s[0] >> 8 for s in secs])))
        else:
            a.append(line(pad(vals)))
    for v in range(3):
        lo, hi = p['ranges'][v]
        h0, h1 = HEIGHTS[v]
        tab = []
        for idx in range(96):
            m = min(hi, max(lo, idx + 24))
            tab.append(round(h0 + (m - lo) / (hi - lo) * (h1 - h0)))
        for i in range(0, 96, 32):
            a.append(line(tab[i:i + 32]))
    # the colour RAM per column at $61a0 (the panels' columns as in tools/demo_tables.py PANELS)
    lead, inner, bass, ov1, ov2 = p['colours']
    cols = []
    for c in range(40):
        if 12 <= c <= 14:
            cols.append(ov1)
        elif 24 <= c <= 26:
            cols.append(ov2)
        elif 2 <= c <= 14:
            cols.append(lead)
        elif 12 <= c <= 26:
            cols.append(inner)
        elif 24 <= c <= 37:
            cols.append(bass)
        else:
            cols.append(0)
    a.append('        * = $61a0')
    a.append(line(cols[:20]))
    a.append(line(cols[20:]))
    a.append('        * = $6200')
    return '\n'.join(a) + '\n'
