#!/usr/bin/env python3
"""The sound driver of the MSX2+ Messiah demo: its data format, and its reference model.

The Z80 driver (asm/driver.z80) plays exactly this; its register writes are checked against this model.
One call a frame (the VDP's vertical blank, 59.92 Hz: 262 lines of 228 CPU clocks).

Channels: 0-8 the YM2413's nine melody channels (rhythm mode off), 9-11 the PSG's tones A, B, C.
Every channel has its own byte stream:
  n, g, d     (n 00-7F) a note: midi = n + 12; key on now, key off after g frames (g = 0: none in this
              chunk), the next command after d frames (1 <= d <= 255, g <= d)
  80 d        a rest of d frames
  81 i        instrument: FM, the patch (0 = the user patch, 1-15 ROM); PSG, the envelope (PSG_ENVS)
  82 g d      the current note goes on (no new key on): key off after g frames (0: none), next after d
  83          an accent on the next note (+ACCENT_STEPS volume steps, back one step every ACCENT_DECAY frames)
  84 a        the channel's base attenuation (0-15)
  85 n g d    a slurred note: as a note, but no new key on when the channel sounds (FM: only F-number and
              block change; PSG: only the period, the envelope goes on): trills and slurs
  FF          the end: the channel is silent from here
  86 s       the channel follows level track s (0: the choir's, 1: the orchestra's; 0 at the start)
The level stream: triples d, l0, l1: the levels (0-15) of track 0 and track 1 for d frames (1-255); 00 the end.
(Two tracks: the orchestra keeps its level when the choir enters piano; project decision, 23 Nov 2026.)

The volume (FM: attenuation 0-15, 3 dB steps; PSG: amplitude 0-15) of a channel each frame:
  FM   att = clamp(base + FM_LATT[level] - accent, 0, 15)
  PSG  amp = clamp(env[t] - base - PSG_LATT[level] + accent, 0, 15)
Registers are written only when their value changes (the Z80 keeps the same shadow copies).

MIT licence (the code). Our own work, from the YM2413 and AY-3-8910/YM2149 data sheets.
"""
import math

CPU = 3_579_545
FRAME_CLOCKS = 228 * 262
FPS = CPU / FRAME_CLOCKS          # 59.92 Hz
FSAM = CPU / 72                   # the YM2413's sample rate
PSG_CLOCK = CPU / 2

# level (0-15) -> attenuation steps of 3 dB: p (7) is 9 dB under the summit (15); 13-14 one step under it
FM_LATT = [6, 6, 5, 5, 4, 4, 4, 3, 3, 3, 3, 2, 2, 1, 1, 0]
PSG_LATT = FM_LATT
ACCENT_STEPS = 2
ACCENT_DECAY = 6

# The PSG's software envelopes: (attack amplitudes, the sustain amplitude, its fall: one step every n frames
# (0: held), the release amplitudes after the key off).
PSG_ENVS = [
    # 0: the oboe: a soft reed onset, held, a short release
    ([8, 11, 13], 13, 0, [10, 6, 3, 0]),
    # 1: the harpsichord: struck, then falling; a quick damper
    ([15, 14], 13, 5, [7, 2, 0]),
    # 2: the natural trumpet: a quick bright onset, held, a short release
    ([12, 15, 14], 13, 0, [9, 4, 0]),
]

# The user patch (registers 00-07): one "choir" voice for the four sung lines.
#   00 mod: VIB, sustained, MUL 1     01 car: VIB, sustained, MUL 1
#   02 mod: KSL 1, TL 18 (18 dB: brighter, the choir leads; was 1C)      03 car KSL 0, FB 5
#   04 mod AR 5 DR 3   05 car AR 6 DR 2   06 mod SL 2 RR 5   07 car SL 1 RR 6
USER_PATCH = [0x61, 0x61, 0x58, 0x05, 0x53, 0x62, 0x25, 0x16]


def fm_fnum(midi):
    """(block, fnum) for the YM2413: f = fnum * FSAM * 2^(block-19), fnum 9 bits."""
    f = 440.0 * 2 ** ((midi - 69) / 12)
    for block in range(8):
        fn = round(f * 2 ** (19 - block) / FSAM)
        if fn < 512:
            return block, fn
    return 7, 511


def psg_period(midi):
    f = 440.0 * 2 ** ((midi - 69) / 12)
    return max(1, min(4095, round(PSG_CLOCK / (16 * f))))


class Chan:
    def __init__(self, k, data):
        self.k, self.data, self.p = k, data, 0
        self.wait, self.gate = 0, 0
        self.inst, self.base, self.accent_next, self.accent, self.acc_t = 0, 0, False, 0, 0
        self.on, self.ended = False, False
        self.lvsel = 0
        self.note = None
        self.env_t, self.rel_t, self.amp, self.env = 0, -1, 0, 0     # PSG


def run(streams, level_stream, frames=None):
    """Play the streams; yield, per frame, the list of register writes [(chip, reg, value)] in order.
    chip 'fm' (YM2413 register, value) or 'psg' (AY register, value). The first frame starts with the init."""
    ch = [Chan(k, s) for k, s in enumerate(streams)]
    shadow = {}
    lv_p, lv_wait, level = 0, 0, (0, 0)
    frame = 0

    def w(out, chip, reg, val):
        if shadow.get((chip, reg)) != val:
            shadow[(chip, reg)] = val
            out.append((chip, reg, val))

    # the init: every register the driver uses, written unconditionally (the shadows then hold them)
    init = []

    def force(chip, reg, val):
        shadow[(chip, reg)] = val
        init.append((chip, reg, val))
    for r, v in enumerate(USER_PATCH):
        force('fm', r, v)
    force('fm', 0x0E, 0x00)
    for base, v in ((0x10, 0), (0x20, 0), (0x30, 0xFF)):
        for r in range(9):
            force('fm', base + r, v)
    for r in range(11):
        force('psg', r, 0xB8 if r == 7 else 0)
    first = True
    while True:
        out = init if first else []
        first = False
        # the level stream
        if lv_wait == 0 and lv_p < len(level_stream) and level_stream[lv_p] != 0:
            lv_wait, level = level_stream[lv_p], (level_stream[lv_p + 1], level_stream[lv_p + 2])
            lv_p += 3
        if lv_wait:
            lv_wait -= 1
        for c in ch:
            step_channel(c, out, w)
            volume(c, level[c.lvsel], out, w)
        yield out
        frame += 1
        if frames is not None and frame >= frames:
            return
        if all(c.ended and not c.on and (c.k < 9 or c.amp == 0) for c in ch) and frames is None:
            return


def key_off(c, out, w):
    c.on = False
    if c.k < 9:
        block, fn = fm_fnum(c.note)
        w(out, 'fm', 0x20 + c.k, 0x20 | (block << 1) | (fn >> 8))   # SUS on: the voice dies away softly
    else:
        c.rel_t = 0


def slur(c, out, w):
    if not c.on:
        return key_on(c, out, w)
    if c.k < 9:
        block, fn = fm_fnum(c.note)
        w(out, 'fm', 0x10 + c.k, fn & 0xFF)
        w(out, 'fm', 0x20 + c.k, 0x30 | (block << 1) | (fn >> 8))
    else:
        per = psg_period(c.note)
        r = (c.k - 9) * 2
        w(out, 'psg', r, per & 0xFF)
        w(out, 'psg', r + 1, per >> 8)


def key_on(c, out, w):
    if c.k < 9:
        block, fn = fm_fnum(c.note)
        if c.on:
            # still sounding (a legato join): key off first, so that the chip sees a new key on
            key_off(c, out, w)
        w(out, 'fm', 0x10 + c.k, fn & 0xFF)
        w(out, 'fm', 0x20 + c.k, 0x30 | (block << 1) | (fn >> 8))
    else:
        per = psg_period(c.note)
        r = (c.k - 9) * 2
        w(out, 'psg', r, per & 0xFF)
        w(out, 'psg', r + 1, per >> 8)
        c.env_t, c.rel_t = 0, -1
    c.on = True


def step_channel(c, out, w):
    """One frame. A note read in frame F with gate g and wait d keys off in frame F+g (g > 0) and
    reads the next command in frame F+d (a key off and the next key on in the same frame when g = d)."""
    if c.ended:
        return
    if c.wait:
        c.wait -= 1
        if c.gate:
            c.gate -= 1
            if c.gate == 0 and c.on:
                key_off(c, out, w)
        if c.wait:
            return
    d = c.data
    while True:
        op = d[c.p]
        if op < 0x80:
            c.note = op + 12
            c.gate, c.wait = d[c.p + 1], d[c.p + 2]
            c.p += 3
            if c.accent_next:
                c.accent, c.acc_t, c.accent_next = ACCENT_STEPS, 0, False
            key_on(c, out, w)
            return
        if op == 0x80:
            c.gate, c.wait = 0, d[c.p + 1]
            c.p += 2
            if c.on:
                key_off(c, out, w)
            return
        if op == 0x81:
            c.inst = d[c.p + 1]
            c.p += 2
            continue
        if op == 0x82:
            c.gate, c.wait = d[c.p + 1], d[c.p + 2]
            c.p += 3
            return
        if op == 0x83:
            c.accent_next = True
            c.p += 1
            continue
        if op == 0x84:
            c.base = d[c.p + 1]
            c.p += 2
            continue
        if op == 0x86:
            c.lvsel = d[c.p + 1]
            c.p += 2
            continue
        if op == 0x85:
            c.note = d[c.p + 1] + 12
            c.gate, c.wait = d[c.p + 2], d[c.p + 3]
            c.p += 4
            if c.accent_next:
                c.accent, c.acc_t, c.accent_next = ACCENT_STEPS, 0, False
            slur(c, out, w)
            return
        if op == 0xFF:
            c.ended = True
            if c.on:
                key_off(c, out, w)
            return
        raise ValueError(f'channel {c.k}: bad command {op:02x} at {c.p}')


def volume(c, level, out, w):
    if c.accent:
        c.acc_t += 1
        if c.acc_t >= ACCENT_DECAY:
            c.acc_t, c.accent = 0, c.accent - 1
    if c.k < 9:
        att = max(0, min(15, c.base + FM_LATT[level] - c.accent))
        w(out, 'fm', 0x30 + c.k, (c.inst << 4) | att)
        return
    att_k, sus, fall, rel = PSG_ENVS[c.inst]
    if c.on:
        t = c.env_t
        e = att_k[t] if t < len(att_k) else max(0, sus - ((t - len(att_k)) // fall if fall else 0))
        c.env = e
        c.env_t += 1
    elif c.rel_t >= 0:
        e = min(rel[c.rel_t], c.env) if c.rel_t < len(rel) else 0
        c.rel_t += 1
    else:
        e = 0
    amp = max(0, min(15, e - c.base - PSG_LATT[level] + c.accent)) if e else 0
    c.amp = amp
    w(out, 'psg', 8 + c.k - 9, amp)
