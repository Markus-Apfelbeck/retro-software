#!/usr/bin/env python3
"""Round-trip proof for the annotated Datapoint FP package listing and its Intel 8008 port.

1. fp-package.asm, assembled with tools/dp2200asm.py (written from the Datapoint 2200 Programmers' Manual,
   Section 4), gives exactly the original bytes of the package as loaded from the tape: 5164 bytes in the
   ranges below, SHA-256 ORIGINAL.
2. fp-package-8008.asm, assembled with asm8008 (the Calculator SIM project's 8008 assembler), gives the same ranges with
   exactly two bytes changed: the parity conditionals at 1093 hex (JTP 170 -> JFP 130) and 16BE hex
   (RTP 073 -> RFP 033). SHA-256 PORT. Skipped when no asm8008 binary is found (set ASM8008=path).

ORIGINAL was computed from BASCAL's load image of the DDHF cassette 0000435 side A tape image (SHA-256
ab25800e57b26f961a5c0d6bb019526b69f1245d1426dddb72843d5e9a200149); the image itself is not needed here.

Run: python3 tests/test_roundtrip.py   (or pytest tests/)
"""
import hashlib, os, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import dp2200asm  # noqa: E402

RANGES = [(0x0200, 0x0223), (0x0245, 0x08a7), (0x0900, 0x0935), (0x0938, 0x0c1e), (0x0d02, 0x0d62), (0x0d6b, 0x1068),
          (0x106d, 0x16ed), (0x171d, 0x1724), (0x172b, 0x172b), (0x172e, 0x1731), (0x1734, 0x174d), (0x175d, 0x17dd)]
ORIGINAL = '94cddf254f6eb8315b78f7db820a2374030a60c1b4ab7a1f16bfad8adb05c197'
PORT = '1bd09132f7683a6337c3a7fe4d7296407300aa27474bb69329fab358a0640f6e'
PARITY = {0x1093: (0o170, 0o130), 0x16be: (0o073, 0o033)}

def cat(mem):
    return b''.join(bytes(mem[a] for a in range(lo, hi + 1)) for lo, hi in RANGES)

def assemble_2200():
    with open(os.path.join(ROOT, 'fp-package.asm'), encoding='ascii') as f:
        out, _, _ = dp2200asm.assemble(f.readlines())
    return out

def test_listing_reassembles_to_the_original():
    out = assemble_2200()
    assert [tuple(r) for r in dp2200asm.ranges(out)] == RANGES or sorted(out) == [a for lo, hi in RANGES for a in range(lo, hi + 1)]
    assert sorted(out) == [a for lo, hi in RANGES for a in range(lo, hi + 1)]
    assert hashlib.sha256(cat(out)).hexdigest() == ORIGINAL

def find_asm8008():
    p = os.environ.get('ASM8008') or shutil.which('asm8008')
    return p if p and os.path.exists(p) else None

def test_8008_port_differs_in_exactly_the_two_parity_bytes():
    exe = find_asm8008()
    if not exe:
        print('skip: asm8008 not found (set ASM8008)'); return
    with tempfile.TemporaryDirectory() as d:
        binf = os.path.join(d, 'port.bin')
        r = subprocess.run([exe, os.path.join(ROOT, 'fp-package-8008.asm'), '-o', binf, '-l', os.path.join(d, 'port.lst')],
                           capture_output=True, text=True)
        assert r.returncode == 0, r.stderr
        port = open(binf, 'rb').read()
    port = port + bytes(0x4000 - len(port))
    orig = assemble_2200()
    diffs = {a: (orig[a], port[a]) for lo, hi in RANGES for a in range(lo, hi + 1) if orig[a] != port[a]}
    assert diffs == PARITY, diffs
    assert not any(port[a] for a in range(0x4000) if a not in orig), 'bytes outside the package ranges'
    assert hashlib.sha256(cat(port)).hexdigest() == PORT

if __name__ == '__main__':
    test_listing_reassembles_to_the_original(); print('2200 listing: 5164 bytes, SHA-256', ORIGINAL, 'OK')
    test_8008_port_differs_in_exactly_the_two_parity_bytes(); print('8008 port: two parity bytes changed, SHA-256', PORT, 'OK')
