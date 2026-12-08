"""The interpretation of "For unto us a child is born" (Handel, Messiah HWV 56, No. 12), draft 3.

the C64 demo's tables from c64/demos/messiah/tools/arrange.py (draft 3, 22 Nov 2026; INTERPRETATION.md explains
every choice): the home tempo (crotchet 82), the relative tempo map, the dynamics map (level 0-15) and the
five acclamations of every "Wonderful, Counsellor" block. Copied, not changed: both demos play the same reading.
"""

TITLE = 'For unto us a child is born'
SOURCE_DIR = 'AMchorus'          # Nicolas Sceaux, nenuvar, Haendel/Oratorio/Messiah/AMchorus (CC BY-SA 4.0)
BARS = 99
GRID = 16                        # grid units per bar (semiquavers in 4/4)
BEAT = 4                         # grid units per beat (a crotchet)
PARTS = ('vcanto', 'valto', 'vtenore', 'vbasso', 'bassi', 'violino1', 'violino2', 'viola', 'oboe1', 'oboe2')
TUNING = 'A440 equal'

HOME_BPM = 82
TEMPO = [
    (1, 1, 100), (6, 2, 100), (6, 4, 92),
    (7, 1, 100), (13, 4, 100), (17, 4, 103),
    (18, 1, 100), (23, 4, 103), (25, 4, 101),
    (26, 1, 101), (31, 2, 104), (31, 4, 98),
    (32, 1, 98), (32, 4, 96), (33, 1, 95), (36, 4, 95),
    (37, 1, 93), (37, 3, 90), (37, 4, 84),
    (38, 1, 100), (46, 4, 103), (47, 2, 102), (47, 4, 97),
    (48, 1, 97), (48, 4, 95), (49, 1, 95), (52, 4, 95),
    (53, 1, 93), (53, 3, 90), (53, 4, 86),
    (54, 1, 100), (65, 4, 104), (66, 2, 103), (66, 4, 97),
    (67, 1, 96), (67, 4, 95), (68, 1, 94), (71, 4, 94),
    (72, 1, 92), (72, 3, 88), (72, 4, 78),
    (73, 1, 100), (79, 4, 104), (83, 4, 102),
    (84, 1, 98), (84, 3, 96), (84, 4, 80),
    (85, 1, 93), (88, 4, 92), (89, 4, 90), (90, 4, 88),
    (91, 1, 86), (91, 2, 82), (91, 4, 72),
    (92, 1, 100), (97, 4, 100), (98, 1, 98), (98, 4, 90), (99, 1, 86), (99, 4, 68),
]

DYNAMICS = [
    (1, 1, 11), (6, 4, 11),
    (7, 1, 7), (11, 4, 7), (12, 1, 8), (17, 4, 9),
    (18, 1, 8), (25, 4, 10),
    (26, 1, 9), (31, 4, 12),
    (32, 3, 13), (33, 1, 14), (36, 4, 14), (37, 4, 12),
    (38, 1, 7), (46, 4, 10), (47, 4, 11),
    (48, 3, 13), (49, 1, 14), (53, 4, 13),
    (54, 1, 8), (60, 4, 11), (61, 1, 9), (66, 4, 11), (67, 1, 12),
    (67, 3, 14), (72, 4, 13),
    (73, 1, 11), (77, 4, 13), (78, 1, 12), (83, 4, 13),
    (84, 1, 14), (85, 1, 15), (91, 4, 15),
    (92, 1, 12), (97, 4, 12), (99, 4, 10),
]

WONDERFUL = [33, 49, 68, 85]
ACCENT_SHAPE = [(0, 1), (1, 1), (2, 3), (3, 1), (4, 1)]
ACCENTS = sorted({(w + db, beat) for w in WONDERFUL for db, beat in ACCENT_SHAPE} | {(91, 1)})

# The story both demos tell (the C64 demo's scene timing, 23 Nov 2026), by bar and beat.
SCENES = [
    (1, 1, 'ritornello'), (7, 1, 'voices'), (12, 1, 'waves'), (26, 1, 'lines'),
    (32, 3, 'wonderful-1'), (38, 1, 'lens'), (48, 3, 'wonderful-2'), (54, 1, 'scroller'),
    (67, 3, 'wonderful-3'), (73, 1, 'dissolved'), (84, 1, 'wonderful-4'), (92, 1, 'ritornello-last'),
    (99, 1, 'converge'),
]
