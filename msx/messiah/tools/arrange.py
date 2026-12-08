#!/usr/bin/env python3
"""The MSX2+ arrangement (9 FM + 3 PSG voices) of a Messiah piece, from the shared event list.

    python3 arrange.py <events.json> <out.json>

The event list comes from shared/messiah-score/demo-score/events.py (the C64 demo's interpretation: tempo, dynamics, accents).
Here every line of the score gets its own voice: no arpeggios, no line dropped. The output holds the twelve
channel streams and the level stream in the driver's format (driver.py), and a summary.

Music data after the edition by Nicolas Sceaux (CC BY-SA 4.0); this program is MIT.
"""
import json
import sys

import driver

MEL, STAC, ACC = 2, 1, 4

# Voicing: (channel, the part, transposition, instrument, base attenuation, articulation).
# FM instruments: 0 the user patch (the choir), 1 violin, 8 organ, 9 horn. PSG envelopes: 0 oboe, 1 harpsichord.
VOICINGS = {
    'for_unto_us': [
        (0, 'vcanto', 0, 0, 1, 'sung'),
        (1, 'valto', 0, 0, 2, 'sung'),
        (2, 'vtenore', 0, 0, 2, 'sung'),
        (3, 'vbasso', 0, 0, 2, 'sung'),
        (4, 'violino1', 0, 1, 0, 'bowed'),
        (5, 'violino2', 0, 1, 3, 'bowed'),
        (6, 'viola', 0, 1, 3, 'bowed'),
        (7, 'bassi', 0, 1, 2, 'bowed'),
        (8, 'organ_mix', 0, 8, 9, 'organ'),     # the 16 ft bass; a soft held chord tone in the thin bars
        (9, 'oboe1', 0, 0, 2, 'reed'),
        (10, 'oboe2', 0, 0, 7, 'reed'),
        (11, 'bassi', 12, 1, 5, 'pluck'),
    ],
    # the Pifa (the violins an octave down, as the C64 demo's approved C64 reading): the strings, the pifferari's shawms (PSG reeds doubling the violins I and II, soft), the organ's
    # 16 ft drone; violin I leads
    'pifa': [
        (0, 'violino1', -12, 1, 0, 'bowed', 0),
        (1, 'violino2', -12, 1, 2, 'bowed'),
        (2, 'violino3', -12, 1, 4, 'bowed'),
        (3, 'viola', 0, 1, 3, 'bowed'),
        (4, 'bassi', 0, 1, 2, 'bowed'),
        (5, 'bassi', -12, 8, 8, 'organ'),
        (9, 'violino1', -12, 0, 6, 'reed', 0),
        (10, 'violino2', -12, 0, 7, 'reed'),
    ],
    # Glory to God: the choir, the strings, trumpet I on the FM trumpet, trumpet II on the PSG (a square, brassy),
    # the oboe doubling the sopranos, the harpsichord on the bassi
    'glory': [
        (0, 'vcanto', 0, 0, 1, 'sung'),
        (1, 'valto', 0, 0, 2, 'sung'),
        (2, 'vtenore', 0, 0, 2, 'sung'),
        (3, 'vbasso', 0, 0, 2, 'sung'),
        (4, 'violino1', 0, 1, 0, 'bowed'),
        (5, 'violino2', 0, 1, 2, 'bowed'),
        (6, 'viola', 0, 1, 3, 'bowed'),
        (7, 'bassi', 0, 1, 2, 'bowed'),
        (8, 'tromba1', 0, 7, 2, 'bowed'),
        (9, 'tromba2', 0, 2, 4, 'reed'),
        (10, 'oboe', 0, 0, 4, 'reed'),
        (11, 'bassi', 12, 1, 5, 'pluck'),
    ],
    # Rejoice greatly: the soprano on the choir patch (it leads, on the choir's track), the violins, the continuo
    # (bassi, organ 16 ft, harpsichord)
    'rejoice': [
        (0, 'vsoprano', 0, 0, 0, 'sung'),
        (4, 'violino1', 0, 1, 2, 'bowed'),
        (5, 'violino2', 0, 1, 3, 'bowed'),
        (7, 'bassi', 0, 1, 2, 'bowed'),
        (8, 'bassi', -12, 8, 9, 'organ'),
        (11, 'bassi', 12, 1, 6, 'pluck'),
    ],
    # the credits: the chorale quietly, the choir doubled by the instruments colla parte (no PSG)
    'chorale_bwv245': [
        (0, 'S', 0, 0, 6, 'sung'),
        (1, 'A', 0, 0, 7, 'sung'),
        (2, 'T', 0, 0, 7, 'sung'),
        (3, 'B', 0, 0, 7, 'sung'),
        (4, 'S', 0, 4, 8, 'bowed'),
        (5, 'A', 0, 1, 6, 'bowed'),
        (6, 'T', 0, 1, 6, 'bowed'),
        (7, 'B', 0, 1, 5, 'bowed'),
        (8, 'B', -12, 8, 11, 'organ'),
    ],
}


# The orchestra's level track (project decision, 23 Nov 2026, after draft 1: "when the choir enters, the whole
# orchestra is pulled back too much"): the choir follows the planned level (track 0), the orchestra (every voice
# that is not sung, track 1) keeps its level through the choir's piano entries and only rises with the
# Wonderfuls and the summit.
ORCH_LEVEL = {
    'for_unto_us': lambda lv: max(lv, 11),
    'glory': lambda lv: max(lv, 10) if lv >= 7 else lv + 3,    # steady through "peace"; the postlude fades
    'rejoice': lambda lv: max(lv, 10) if lv >= 9 else lv + 2,  # steady under the voice; B a little softer
}
# The choir's track (the same decision: "melody voice and choir always lead dominantly"): the terraces kept but
# compressed, piano (7) to 12, the summit stays 15.
CHOIR_LEVEL = {
    'for_unto_us': lambda lv: min(15, int(12 + (lv - 7) * 3 / 8 + 0.5)) if lv >= 7 else 12,
    'pifa': lambda lv: min(15, lv + 6),
    'glory': lambda lv: min(15, int(12 + (lv - 7) * 3 / 8 + 0.5)) if lv >= 7 else lv + 6,
    'rejoice': lambda lv: min(15, lv + 3),            # track 0 is the melody's here: about two volume steps over the rest
}


# Per-channel changes of the base attenuation and the level track, by bar: {piece: {channel: [(bar, base, track)]}}.
# For unto us: violin I and oboe I are forward everywhere (their bases), so nothing changes in the orchestra when
# the choir enters; in the last ritornello (no entry follows) they take the idle choir track, one step louder.
# Glory: the trumpets "da lontano e un poco piano" at first, forward from the "good will" tutti.
SCHEDULE = {
    'for_unto_us': {4: [(92, 0, 0)], 9: [(92, 2, 0)]},
    'glory': {8: [(1, 5, 1), (22, 2, 1)], 9: [(1, 7, 1), (22, 4, 1)],
              # the postlude (no voice sings): violin I takes the idle choir track, the inner parts a step back
              4: [(43, 0, 0)], 5: [(43, 3, 1)], 6: [(43, 4, 1)], 11: [(43, 7, 1)]},
}


def gate_frames(art, d, flags, sq_frames):
    """Key-on frames of a note that lasts d frames. the C64 demo's articulation: near legato 94 % of the last
    semiquaver, melismas 88 %, staccato half."""
    if art == 'pluck':
        return d                                   # the envelope does the work; damped at the next note
    if flags & STAC:
        return max(1, round(d * 0.5))
    if flags & MEL:
        return max(1, min(d, round(d * 0.88)))
    if art == 'organ':
        return d
    return max(1, d - max(1, round(sq_frames * 0.06)))


PAD_BASE = 6                 # the organ pad's base attenuation in the thin bars (the 16 ft stop: 9)


def thin_bars(ev, parts=('violino1', 'violino2')):
    """Bars in which the violins rest (Handel's thinner texture, e.g. under "and the government")."""
    G = ev['grid']
    busy = set()
    for p in parts:
        for s, d, m, f in ev['lines'][p]:
            busy.update(range(s // G, (s + d - 1) // G + 1))
    return {b for b in range(ev['bars']) if b not in busy}


def organ_mix(ev):
    """The organ's line (project decision 23 Nov after draft 4: "fill the thin bars with a soft sustained organ"):
    the bassi an octave down as the 16 ft stop, but in the bars where the violins rest a held inner chord tone
    (G3-G4), the C64 demo's organ pad: it keeps its pitch while it belongs to the harmony and moves to the nearest
    chord tone when the harmony changes; never the bass's pitch class when another is there."""
    G, B = ev['grid'], ev['beat']
    thin = thin_bars(ev)
    L = ev['bars'] * G
    sounding = {}
    for p, line in ev['lines'].items():
        if p in ('organ_mix',):
            continue
        for s, d, m, f in line:
            for t in range(s, min(L, s + d)):
                sounding.setdefault(t, []).append((p, m))
    out = []
    for s, d, m, f in ev['lines']['bassi']:
        if s // G not in thin:
            out.append([s, d, m - 12, f])
    prev = None
    for bar in sorted(thin):
        for beat in range(G // B):
            t = bar * G + beat * B
            now = sounding.get(t, [])
            if not now:
                prev = None
                continue
            bass = min(now, key=lambda x: x[1])[1] % 12
            pcs = {m % 12 for _, m in now}
            cands = [pc for pc in pcs if pc != bass] or list(pcs)
            if prev is not None and prev % 12 in cands:
                pad = prev
            else:
                ref = prev if prev is not None else 60
                pad = min((m for m in range(55, 68) if m % 12 in cands), key=lambda m: (abs(m - ref), m))
            if out and out[-1][2] == pad and out[-1][0] + out[-1][1] == t and out[-1][3] == 64:
                out[-1][1] += B
            else:
                out.append([t, B, pad, 64])
            prev = pad
    out.sort()
    return out


def build(ev, voicing):
    beats = ev['beats']
    B = ev['beat']
    sched_extra = {}
    if any(v[1] == 'organ_mix' for v in voicing):
        ev['lines']['organ_mix'] = organ_mix(ev)
        # the pad a little forward in the thin bars (still under the choir and the melody), the 16 ft back after
        k8 = next(v[0] for v in voicing if v[1] == 'organ_mix')
        base8 = next(v[4] for v in voicing if v[1] == 'organ_mix')
        thin = sorted(b + 1 for b in thin_bars(ev))
        runs = []
        for b in thin:
            if runs and runs[-1][1] == b:
                runs[-1][1] = b + 1
            else:
                runs.append([b, b + 1])
        sched_extra[k8] = [x for a, b in runs for x in ((a, PAD_BASE, 1), (b, base8, 1))]

    def t_of(g):
        i = min(int(g // B), len(beats) - 1)
        return beats[i]['t'] + (g - i * B) / B * 60 / beats[i]['bpm']

    def F(g):
        return round(t_of(g) * driver.FPS)

    end_g = max(n[0] + n[1] for line in ev['lines'].values() for n in line)
    streams, summary = [[0xFF] for _ in range(12)], []
    for v in voicing:
        k, part, tr, inst, base, art = v[:6]
        track = v[6] if len(v) > 6 else (0 if art == 'sung' else 1)
        out = [0x81, inst, 0x84, base] + ([] if track == 0 else [0x86, 1])
        notes = ev['lines'][part]
        pos = 0
        n_on = 0
        sched = SCHEDULE.get(ev['piece'], {}).get(k, []) + sched_extra.get(k, [])
        cur = (base, track)
        for start, dur, midi, flags in notes:
            bar = start // ev['grid'] + 1
            want = (base, track)
            for b0, b1, t1 in sched:
                if b0 <= bar:
                    want = (b1, t1)
            if want != cur:
                out += [0x84, want[0], 0x86, want[1]]
                cur = want
            if start > pos:
                rest(out, F(start) - F(pos))
            d = F(start + dur) - F(start)
            sq = 60 / beats[min(start // B, len(beats) - 1)]['bpm'] / B * driver.FPS   # a grid unit's frames
            g = gate_frames(art, d, flags, sq)
            if flags & ACC:
                out.append(0x83)
            n = midi + tr - 12
            assert 0 <= n < 0x80, (part, midi)
            if flags & TRILL and d >= 12:
                trill(out, n, upper_neighbour(midi, ev, start) + tr - 12, g, d)
            else:
                note(out, n, g, d)
            n_on += 1
            pos = start + dur
        if end_g > pos:
            rest(out, F(end_g) - F(pos))
        # the final chord: let it ring for two seconds, then the end
        out.append(0xFF)
        streams[k] = out
        summary.append({'ch': k, 'part': part, 'transpose': tr, 'inst': inst, 'base': base, 'notes': n_on,
                        'bytes': len(out)})
    # the level stream, one level a beat for each track
    orch = ORCH_LEVEL.get(ev['piece'], lambda lv: lv)
    choir = CHOIR_LEVEL.get(ev['piece'], lambda lv: lv)
    lv = []
    for i, b in enumerate(beats):
        f0 = F(i * B)
        f1 = F((i + 1) * B) if i + 1 < len(beats) else F(end_g) + round(2 * driver.FPS)
        if f1 <= f0:
            continue
        n = f1 - f0
        while n > 0:
            c = min(n, 255)
            lv += [c, choir(b['level']), orch(b['level'])]
            n -= c
    lv.append(0)
    return streams, lv, summary


TRILL = 16
TRILL_STEP = 6               # frames a trill note: about 10 Hz (the C64 demo's C64 Pifa: a step every 5 ticks of 100 Hz)


def upper_neighbour(midi, ev, start):
    """The diatonic upper neighbour: C major, with F sharp in the Pifa's B part (G major), as the C64 demo's."""
    in_b = ev['piece'] == 'pifa' and 11 * ev['grid'] <= start < 21 * ev['grid']
    scale = {0, 2, 4, 6, 7, 9, 11} if in_b else {0, 2, 4, 5, 7, 9, 11}
    for k in (1, 2):
        if (midi + k) % 12 in scale:
            return midi + k
    return midi + 2


def trill(out, n, upper, g, d):
    """A trill from the upper note, slurred (no new key on), the last step the main note held to the gate."""
    t, first, cur = 0, True, upper
    while d - t > TRILL_STEP * 2:
        if first:
            out += [cur, 0, TRILL_STEP]
            first = False
        else:
            out += [0x85, cur, 0, TRILL_STEP]
        t += TRILL_STEP
        cur = n if cur == upper else upper
    rest_d = d - t
    gg = max(1, min(rest_d, g - t)) if g else 0
    out += [0x85, n, gg, rest_d]


def rest(out, d):
    while d > 0:
        c = min(d, 255)
        out += [0x80, c]
        d -= c


def note(out, n, g, d):
    """A note of d frames, key on for g; chunks of 255 continue with 82 (gate 0 = no key off in the chunk)."""
    first = True
    while d > 0:
        c = min(d, 255)
        gc = g if g <= c else 0
        if g > c:
            g -= c
        else:
            g = 0
        if first:
            out += [n, gc, c]
            first = False
        else:
            out += [0x82, gc, c]
        d -= c


if __name__ == '__main__':
    ev = json.load(open(sys.argv[1]))
    streams, lv, summary = build(ev, VOICINGS[ev['piece']])
    json.dump({'piece': ev['piece'], 'title': ev['title'], 'seconds': ev['seconds'], 'fps': driver.FPS,
               'streams': streams, 'level': lv, 'summary': summary}, open(sys.argv[2], 'w'))
    print(f"{ev['title']}: {sum(len(s) for s in streams) + len(lv)} bytes of streams")
    for s in summary:
        print(' ', s)
