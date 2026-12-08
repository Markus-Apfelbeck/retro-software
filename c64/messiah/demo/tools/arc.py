#!/usr/bin/env python3
"""The arc of tension, measured in a render: the loudness (RMS, dB) and a brightness proxy (zero
crossings a second) per bar, against the planned dynamic level and tempo of that bar.

    python3 arc.py <render.wav> <arrangement.json> [--every N]
"""
import array
import json
import math
import sys
import wave


def main():
    wav, js = sys.argv[1], sys.argv[2]
    every = int(sys.argv[sys.argv.index('--every') + 1]) if '--every' in sys.argv else 1
    plan = json.load(open(js))['plan']
    w = wave.open(wav)
    sr, n = w.getframerate(), w.getnframes()
    a = array.array('h', w.readframes(n))
    t, bars = 0.0, []
    for b in range(0, len(plan), 4):
        beats = plan[b:b + 4]
        dur = sum(60 / x['bpm'] for x in beats)
        i0, i1 = int(t * sr), min(int((t + dur) * sr), len(a))
        seg = a[i0:i1]
        if not seg:
            break
        mean = sum(seg) / len(seg)
        rms = math.sqrt(sum((x - mean) ** 2 for x in seg) / len(seg)) or 1e-9
        zc = sum(1 for k in range(1, len(seg)) if (seg[k - 1] - mean) * (seg[k] - mean) < 0)
        bars.append((beats[0]['bar'], t, 20 * math.log10(rms / 32768), zc / (len(seg) / sr),
                     sum(x['level'] for x in beats) / 4, sum(x['bpm'] for x in beats) / 4))
        t += dur
    print(' bar  time   dBFS  zc/s  level  bpm')
    for k, (bar, tt, db, zc, lv, bpm) in enumerate(bars):
        if k % every == 0:
            print(f'{bar:4d} {tt:6.1f} {db:6.1f} {zc:5.0f} {lv:6.2f} {bpm:5.1f}  ' + '#' * max(0, int((db + 40) * 1.5)))
    lv = [b[4] for b in bars]
    db = [b[2] for b in bars]
    ml, md = sum(lv) / len(lv), sum(db) / len(db)
    cov = sum((x - ml) * (y - md) for x, y in zip(lv, db))
    r = cov / math.sqrt(sum((x - ml) ** 2 for x in lv) * sum((y - md) ** 2 for y in db))
    print(json.dumps({'bars': len(bars), 'corr_level_vs_dB': round(r, 3), 'peak_bar': max(bars, key=lambda b: b[2])[0],
                      'dB_range': [round(min(db), 1), round(max(db), 1)]}))


if __name__ == '__main__':
    main()
