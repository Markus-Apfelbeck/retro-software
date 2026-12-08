"""Handel, Messiah HWV 56, No. 17, "Glory to God in the highest": D major, 4/4, Allegro, 49 bars.

A first reading by the MSX2+ demo's author for the MSX2+ demo (23 Nov 2026), agreed in outline with the C64 demo's author, who may
overrule it for the SID. It follows "For unto us" (crotchet 82, the large-choir breadth) and the Pifa's stillness:
- crotchet 92: an Allegro with the same breadth; "and peace on earth" (bars 5-7, 14-16) a little broader (88);
- the first "Glory" forte, light breaking in after the Pifa (the C64 demo's thought); terraces after the edition's marks
  (p 7.3, f 10.2, p 16.3, p 31.3, f 33.2, p 45.1, pp 47) and the text: the upper voices' "Glory" f, the low
  "peace on earth" p, the "good will" fugato building (18-28), the last tutti the summit (38-42);
- the postlude fading to pp with the violins, easing at the very end (80).
The trumpets "da lontano e un poco piano" are an orchestral matter (their attenuation in the MSX arrangement).
"""

TITLE = 'Glory to God'
SOURCE_DIR = 'ASchorus'
BARS = 49
GRID = 16
BEAT = 4
PARTS = ('vcanto', 'valto', 'vtenore', 'vbasso', 'bassi', 'violino1', 'violino2', 'viola', 'oboe', 'tromba1', 'tromba2')
TUNING = 'A440 equal'

HOME_BPM = 92
TEMPO = [
    (1, 1, 100), (4, 4, 100),
    (5, 1, 96), (7, 4, 96),                       # and peace on earth
    (8, 1, 100), (13, 4, 100),
    (14, 1, 96), (16, 4, 96),                     # and peace on earth
    (17, 1, 100), (41, 4, 100), (42, 3, 97),      # good will; the last tutti
    (43, 1, 100), (47, 1, 98), (49, 1, 94), (49, 4, 87),   # the postlude, easing at the end
]
DYNAMICS = [
    (1, 1, 12), (4, 4, 12),                       # Glory: light breaking in
    (5, 1, 7), (7, 2, 7),                         # and peace on earth: p
    (7, 3, 7), (9, 4, 10),                        # the orchestra rises (f at 10.2)
    (10, 1, 13), (13, 4, 13),                     # Glory
    (14, 1, 7), (16, 4, 7),                       # peace
    (17, 1, 9), (21, 4, 11),                      # good will: the fugato builds
    (22, 1, 13), (28, 4, 14),
    (29, 1, 12), (31, 2, 12), (31, 3, 9), (32, 4, 9),   # p 31.3
    (33, 1, 10), (34, 4, 12),
    (35, 1, 13), (37, 4, 14), (38, 1, 14), (42, 4, 15),  # the last tutti, the summit
    (43, 1, 12), (44, 4, 10), (45, 1, 7), (46, 4, 6), (47, 1, 4), (49, 4, 3),  # p 45, pp 47
]
ACCENTS = []

SCENES = [
    (1, 1, 'glory-1'), (5, 1, 'peace-1'), (8, 1, 'interlude-1'), (10, 1, 'glory-2'), (14, 1, 'peace-2'),
    (17, 1, 'interlude-2'), (18, 1, 'good-will'), (22, 1, 'tutti'), (32, 1, 'interlude-3'), (35, 1, 'tutti-last'),
    (43, 1, 'postlude'),
]
