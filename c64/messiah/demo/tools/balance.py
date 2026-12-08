#!/usr/bin/env python3
"""The melody leads (project decision 23 Nov 2026: "melody voice and choir always lead dominantly"): each voice
rendered alone (the arrangers' ARRANGE_SOLO / PIFA_SOLO), its loudness per second (EBU R128 momentary, K-weighted; --rms for plain RMS), and for every
second in which voice 1 sounds, by how much it stands above voices 2 and 3.
    python3 tools/balance.py <solo1.wav> <solo2.wav> <solo3.wav>
"""
import json
import math
import sys
import wave


def loudness_per_second(path):
    """EBU R128 momentary loudness (K-weighted, as the ear weighs frequencies: a bass of the same energy as
    the tune sounds softer), from ffmpeg's ebur128 filter, every 100 ms, the loudest of each second (LUFS)."""
    import re
    import subprocess
    r = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', '-v', 'verbose', '-i', path, '-af', 'ebur128=framelog=verbose', '-f', 'null', '-'],
                       capture_output=True, text=True)
    per = {}
    for m in re.finditer(r't:\s*([0-9.]+)\s+TARGET:[^M]*M:\s*(-?[0-9.]+|-inf)', r.stderr):
        t, v = float(m.group(1)), m.group(2)
        v = -120.0 if v == '-inf' else float(v)
        k = int(t)
        per[k] = max(per.get(k, -120.0), v)
    return [per.get(k, -120.0) for k in range(max(per) + 1)] if per else []


def rms_per_second(path):
    w = wave.open(path)
    rate, n, ch, sw = w.getframerate(), w.getnframes(), w.getnchannels(), w.getsampwidth()
    data = w.readframes(n)
    import array
    a = array.array('h', data)
    if ch == 2:
        a = a[::2]
    out = []
    for s in range(0, len(a), rate):
        seg = a[s:s + rate]
        if not seg:
            break
        m = math.sqrt(sum(x * x for x in seg) / len(seg))
        out.append(20 * math.log10(m) if m > 0 else -120)
    return out


v = [(loudness_per_second if '--rms' not in sys.argv else rms_per_second)(p) for p in sys.argv[1:4]]
n = min(len(x) for x in v)
rows = [(v[0][i], v[1][i], v[2][i]) for i in range(n) if v[0][i] > -50]
lead2 = sorted(a - b for a, b, c in rows)
lead3 = sorted(a - c for a, b, c in rows)
q = lambda xs, p: round(xs[int(p * (len(xs) - 1))], 1)
print(json.dumps({'seconds_with_voice1': len(rows),
                  'voice1_over_voice2_dB': {'min': q(lead2, 0), 'p10': q(lead2, 0.1), 'median': q(lead2, 0.5)},
                  'voice1_over_voice3_dB': {'min': q(lead3, 0), 'p10': q(lead3, 0.1), 'median': q(lead3, 0.5)},
                  'share_voice1_on_top': round(sum(1 for a, b, c in rows if a > b and a > c) / len(rows), 3)}))
