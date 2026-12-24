#!/usr/bin/env python3
"""disk.py COCOSCREEN BUILD ROM DISKROM: the disk version on the emulated Color Computer 3, with the machine's own ROMs.

Start by RUN "CHESS", games saved and loaded, and what can go wrong: no such game, a full disk, no disk, a damaged file. The disk that
the program leaves is read here by Tandy's description of its structure, and every other file on it must be untouched."""
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'tools'))
sys.dont_write_bytecode = True
import mkdisk  # noqa: E402

FORMS = (('coco1', '6309'), ('coco0', '6809'))
RELOAD = 150    # fields from the command's first letter to the prompt, for 64 half-moves


def files(path):
    """The files of a disk by name; stops at anything that Tandy's rules forbid."""
    with open(path, 'rb') as f:
        d = f.read()
    sector = lambda t, s: d[(t * 18 + s - 1) * 256:(t * 18 + s) * 256]
    fat, used, out = sector(17, 2), set(), {}
    assert not any(fat[68:]), 'bytes behind the allocation table'
    for k in range(72):
        e = sector(17, 3 + k // 8)[32 * (k % 8):32 * (k % 8) + 32]
        if e[0] == 0xFF:
            break
        if not e[0]:
            continue
        g, data = e[13], b''
        while True:
            assert g < 68 and g not in used, 'a granule out of range or in two files'
            used.add(g)
            v = fat[g]
            n = v & 63 if v >= 0xC0 else 9
            data += b''.join(sector((g >> 1) + (g >= 34), 1 + 9 * (g & 1) + i) for i in range(n))
            if v >= 0xC0:
                break
            g = v
        out[e[:8].decode().strip() + '/' + e[8:11].decode()] = data[:len(data) - 256 + int.from_bytes(e[14:16], 'big')]
    assert used == {g for g in range(68) if fat[g] != 0xFF}, 'granules in use that belong to no file'
    return out


def main():
    program, build, rom, disk_rom = os.path.abspath(sys.argv[1]), sys.argv[2], *map(os.path.abspath, sys.argv[3:5])
    failures = 0
    start = ['wait=180', "type=RUN'CHESS", 'until=3000', 'type=hand', 'until=100']

    def run(form, cpu, disk, *words):
        done = subprocess.run([program, rom, form + '.rom', cpu, f'disk={disk_rom},{disk}', *words], cwd=build, capture_output=True, text=True)
        return done.stdout + done.stderr

    def expect(what, text, **wanted):
        nonlocal failures
        got = {k: re.findall(rf'^{k} ?(.*)$', text, re.M) for k in wanted}
        if got != wanted:
            failures += 1
            print(f'disk: {what}: {got}, wanted {wanted}\n{text[-600:]}')

    before = files(os.path.join(build, 'chess.dsk'))
    for form, cpu in FORMS:
        text = run(form, cpu, 'chess.dsk', *start, 'type=e2e4', 'type=e7e5', 'type=g1f3', 'type=time 7', 'type=save 1', 'wait=500', 'says=yes', 'type=b8c6',
                   'type=save 1', 'wait=500', 'says=yes', 'type=save 9', 'wait=500', 'says=yes', 'type=new', 'wait=60', 'type=load 9', 'wait=400',
                   'moves=yes', 'type=load 3', 'wait=400', 'says=yes', 'type=save 0', 'wait=30', 'says=yes', 'type=f1b5', 'wait=30', 'moves=yes',
                   f'out={form}.dsk')
        expect(cpu, text, says=['Game saved', 'Game saved', 'Game saved', 'No such game', 'Say save 1 to save 9'],
               moves=['e2e4 e7e5 g1f3 b8c6', 'e2e4 e7e5 g1f3 b8c6 f1b5'])
        after = files(os.path.join(build, form + '.dsk'))
        if set(after) - set(before) != {'GAME1/CHS', 'GAME9/CHS'} or any(after[k] != before[k] for k in before):
            failures += 1
            print(f'disk: {cpu}: files {sorted(after)}')
    # each processor reads the other's game after a new start; Franz then plays 60 half-moves, which needs all of the engine's memory whole;
    # the long game is saved and comes back the same, and without a long wait
    for (form, cpu), (other, _) in zip(FORMS, reversed(FORMS)):
        text = run(form, cpu, other + '.dsk', *start, 'type=load 1', 'wait=400', 'moves=yes', 'type=time 1', 'wait=30', 'auto=60', 'moves=yes', 'type=hand', 'until=100',
                   'type=save 2', 'wait=500', 'type=new', 'until=100', 'type=load 2', 'until=2000', 'board=yes', 'moves=yes')
        moves = re.findall(r'^moves (.*)$', text, re.M)
        fields = int(re.findall(r'^prompt after (\d+) fields$', text, re.M)[-1])
        said, board = re.search(r'^said (\d)\n.*\Z', text[text.rfind('moves '):], re.M | re.S), re.search(r'^board (.*)$', text, re.M)
        end = subprocess.run([os.path.join(build, 'franz'), 'referee'], input=(moves or ['?'])[-1] + '\n', capture_output=True, text=True).stdout.strip()
        if len(moves) != 3 or moves[1] != moves[2] or fields > RELOAD or moves[0] != 'e2e4 e7e5 g1f3 b8c6' or len(moves[1].split()) < 44 or not said or not board or end.split('\t')[1:] != [board[1]]:
            failures += 1
            print(f'disk: {cpu} plays on from the other\'s game: {moves}, the referee {end}, loaded in {fields} fields\n{text[-500:]}')
        else:
            print(f'disk: {cpu}: saves and loads, reads the other\'s game and plays on: {len(moves[1].split())} half-moves, the referee agrees; '
                  f'loaded again in {fields} fields')
    # a full disk, a damaged game, no disk
    full = mkdisk.Disk()
    with open(os.path.join(build, 'chess.dsk'), 'rb') as f:
        full.image = bytearray(f.read())
    base = 17 * 18 * 256
    full.fat, full.entries = bytearray(full.image[base + 256:base + 324]), [bytes(full.image[base + 512 + 32 * i:base + 544 + 32 * i]) for i in range(4)]
    full.add('FILL', 'DAT', 1, 0, bytes(full.fat.count(0xFF) * 9 * 256))
    full.write(os.path.join(build, 'full.dsk'))
    with open(os.path.join(build, 'coco1.dsk'), 'rb') as f:
        damaged = bytearray(f.read())
    at = damaged.index(b'FRANZ1') + 25
    damaged[at] ^= 1
    with open(os.path.join(build, 'damaged.dsk'), 'wb') as f:
        f.write(damaged)
    for form, cpu in FORMS:
        text = run(form, cpu, 'full.dsk', *start, 'type=e2e4', 'type=save 1', 'wait=500', 'says=yes', 'type=e7e5', 'wait=30', 'moves=yes', 'out=full1.dsk')
        expect(f'{cpu}, full', text, says=['The disk is full'], moves=['e2e4 e7e5'])
        with open(os.path.join(build, 'full.dsk'), 'rb') as f, open(os.path.join(build, 'full1.dsk'), 'rb') as g:
            if f.read() != g.read():
                failures += 1
                print(f'disk: {cpu}: a full disk was written to')
        text = run(form, cpu, 'damaged.dsk', *start, 'type=e2e4', 'type=load 1', 'wait=400', 'says=yes', 'moves=yes')
        expect(f'{cpu}, damaged', text, says=['Disk error'], moves=['e2e4'])
        text = run(form, cpu, 'chess.dsk', *start, 'type=e2e4', 'eject=yes', 'type=save 1', 'wait=1500', 'says=yes', 'type=e7e5', 'wait=30', 'moves=yes')
        expect(f'{cpu}, no disk', text, says=['Disk error'], moves=['e2e4 e7e5'])
        # RESET leads to BASIC; started again, the program still has the game
        text = run(form, cpu, 'chess.dsk', *start, 'type=e2e4', 'type=e7e5', 'reset=yes', 'wait=300', "type=RUN'CHESS", 'until=3000', 'moves=yes')
        expect(f'{cpu}, RESET', text, moves=['e2e4 e7e5'])
    # LOADM takes a file of several segments (measured; the manuals show one)
    segments = mkdisk.Disk()
    segments.add('SEG', 'BIN', 2, 0, mkdisk.machine_file([(0x3000, bytes([1, 2, 3])), (0x3100, bytes(range(200)) * 3), (0x3800, b'\x39')], 0x3800))
    segments.write(os.path.join(build, 'segments.dsk'))
    text = run('coco0', '6809', 'segments.dsk', 'wait=180', "basic=LOADM'SEG':EXEC", 'peek=3000,3', 'peek=3355,3', 'peek=3800,1', 'text=yes')
    if [x[1] for x in re.findall(r'^([0-9A-F]{4}): (.*)$', text, re.M)] != ['01 02 03', 'C5 C6 C7', '39'] or 'ERROR' in text:
        failures += 1
        print(f'disk: several segments:\n{text}')
    if not failures:
        print('disk: a full disk, a damaged game, no disk, RESET and a file of three segments: right')
    return failures != 0


if __name__ == '__main__':
    sys.exit(main())
