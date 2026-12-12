#!/usr/bin/env python3
"""rom_check: the ROM images a program needs, checked before it is built or patched.

This repository holds no ROM image. A program that needs one (a character generator whose font it carries, a
system ROM it patches, firmware its test vectors run on) declares it in its folder's `roms/manifest.json`: the
file's name, its size, its SHA-256 (and the SHA-1 the catalogues identify dumps by), the machine and the part it
comes from, and the catalogue entries under which the dump is known. Next to the manifest, one placeholder per ROM,
`<file>.REQUIRED.md`, says the same to a reader; this tool writes the placeholders from the manifest, so the two
cannot drift apart. The user supplies the ROM itself, from their own hardware or from a source they are entitled to
use, either in the `roms/` folder or by naming it in an environment variable.

A dump is identified by its bytes, never by its name: catalogues give the same image a dozen names, and two
different revisions of a part are often called the same. So a ROM is accepted only when its size and its SHA-256
are the manifest's.

    rom_check.py check ROMS [--in DIR] [--only ID]... [--exact]
                                                        verify every ROM of the manifest in ROMS (exit 1 on a
                                                        missing required ROM or on any wrong one)
    rom_check.py path ROMS ID [--in DIR]                print the path of the verified ROM ID (exit 3 if absent)
    rom_check.py describe FILE...                       print a FILE's size, SHA-256 and SHA-1 as manifest fields
    rom_check.py placeholders ROMS [--write]            check (or write) the placeholders against the manifest
    rom_check.py lint [ROOT]                            every manifest in the repository: placeholders current, no
                                                        ROM tracked by git, under any name

Exit status: 0 all well; 1 a ROM is missing or wrong, or the tree breaks the rules; 2 the manifest or the
command line is wrong; 3 (`path` only) the ROM is optional and not supplied.

Python 3.8 or newer, standard library only, so that every build in the repository can call it.
"""
import argparse
import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

FORMAT = 'retro-software-roms/1'
MANIFEST = 'manifest.json'
SUFFIX = '.REQUIRED.md'
# A roms/ folder holds these and nothing else in git (.gitignore keeps the ROMs themselves out).
TRACKABLE = {MANIFEST, 'README.md'}
OBTAIN = 'Obtain it from your own hardware or from a source you are entitled to use.'

OK, FAULT, USAGE, ABSENT = 0, 1, 2, 3


class ManifestError(Exception):
    """The manifest itself is wrong: a fault of the repository, not of the user's ROM."""


# --------------------------------------------------------------------------------------------------------------
# The manifest

REQUIRED_FIELDS = ('id', 'file', 'size', 'sha256', 'machine', 'part', 'role', 'required', 'catalogued')
HEX_LENGTH = {'sha256': 64, 'sha1': 40}


def load_manifest(roms):
    """Reads and validates roms/manifest.json; returns the parsed manifest."""
    path = Path(roms) / MANIFEST
    try:
        manifest = json.loads(path.read_text(encoding='utf-8'))
    except FileNotFoundError:
        raise ManifestError(f'{path}: no manifest')
    except json.JSONDecodeError as e:
        raise ManifestError(f'{path}: not JSON ({e})')
    if manifest.get('format') != FORMAT:
        raise ManifestError(f'{path}: format is {manifest.get("format")!r}, expected {FORMAT!r}')
    for key in ('project', 'roms'):
        if key not in manifest:
            raise ManifestError(f'{path}: no "{key}"')
    seen = set()
    for n, rom in enumerate(manifest['roms']):
        where = f'{path}: roms[{n}]'
        for key in REQUIRED_FIELDS:
            if key not in rom:
                raise ManifestError(f'{where}: no "{key}"')
        if rom['id'] in seen:
            raise ManifestError(f'{where}: id {rom["id"]!r} given twice')
        seen.add(rom['id'])
        if not isinstance(rom['size'], int) or rom['size'] <= 0:
            raise ManifestError(f'{where}: size must be a positive integer')
        for algo, length in HEX_LENGTH.items():
            value = rom.get(algo)
            if value is not None and (len(value) != length or value.strip('0123456789abcdef')):
                raise ManifestError(f'{where}: {algo} must be {length} lower-case hex digits')
        if rom.get('identity', 'exact') not in ('exact', 'tested-copy'):
            raise ManifestError(f'{where}: identity must be "exact" or "tested-copy"')
        if not rom['catalogued']:
            raise ManifestError(f'{where}: "catalogued" names no catalogue entry')
        if '/' in rom['file'] or rom['file'].endswith(SUFFIX):
            raise ManifestError(f'{where}: file must be a plain file name')
    return manifest


def digests(path):
    """Size, SHA-256 and SHA-1 of a file, read once."""
    sha256, sha1, size = hashlib.sha256(), hashlib.sha1(), 0
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            sha256.update(block)
            sha1.update(block)
            size += len(block)
    return size, sha256.hexdigest(), sha1.hexdigest()


# --------------------------------------------------------------------------------------------------------------
# Finding and verifying a ROM

def locate(rom, roms, search):
    """Where the user put the ROM: the environment variable first, then its names in the search folder.

    Returns (path, how) or (None, None). A path named in the environment variable is returned even when it does
    not exist, so that the mistake is reported rather than silently replaced by another copy."""
    variable = rom.get('env')
    if variable and os.environ.get(variable):
        return Path(os.environ[variable]), f'${variable}'
    folder = Path(search) if search else Path(roms)
    for name in [rom['file']] + rom.get('also-known-as', []):
        candidate = folder / name
        if candidate.is_file():
            return candidate, str(candidate)
    return None, None


def verify(rom, path, exact=False):
    """Compares a file with the manifest's entry. Returns (verdict, message): verdict is 'ok', 'other-copy' (an
    accepted copy that differs from the tested one; never with exact) or 'wrong'."""
    if not path.is_file():
        return 'wrong', f'{path} does not exist'
    size, sha256, _ = digests(path)
    if size == rom['size'] and sha256 == rom['sha256']:
        return 'ok', f'{path}: {rom["file"]}, as expected'
    if size != rom['size']:
        found = f'{size} bytes, expected {rom["size"]}'
    else:
        found = f'sha256 {sha256}, expected {rom["sha256"]}'
    if rom.get('identity') == 'tested-copy' and not exact:
        return 'other-copy', (f'{path}: not the copy the checks were recorded with ({found}); it is used, '
                              f'but a recorded result may differ')
    return 'wrong', f'{path} is not {rom["file"]} ({rom["part"]}): {found}. Another revision or a bad dump?'


def missing_message(manifest, rom, roms):
    """The explanation for a ROM that is not there: what it is, how it is catalogued, where it goes."""
    placeholder = Path(roms) / (rom['file'] + SUFFIX)
    lines = [f'{manifest["project"]} needs {rom["file"]}, which is not supplied:',
             f'  {rom["machine"]}: {rom["part"]} ({rom["size"]} bytes, sha256 {rom["sha256"]})',
             f'  needed for: {rom["role"]}']
    lines += [f'  catalogued as: {entry}' for entry in rom['catalogued']]
    where = f'  put it at {Path(roms) / rom["file"]}'
    if rom.get('env'):
        where += f', or give its path in {rom["env"]}'
    lines += [where, f'  see {placeholder}', f'  {OBTAIN}']
    return '\n'.join(lines)


def check_one(manifest, rom, roms, search, say, exact=False):
    """Verifies one ROM; returns (status, path). say() receives the report lines."""
    path, how = locate(rom, roms, search)
    if path is None:
        if rom['required']:
            say('rom-check: ' + missing_message(manifest, rom, roms))
            return FAULT, None
        say(f'rom-check: {rom["file"]} (optional) is not supplied; without it: {rom["without"]}'
            if rom.get('without') else f'rom-check: {rom["file"]} (optional) is not supplied')
        return ABSENT, None
    verdict, message = verify(rom, path, exact)
    if verdict == 'wrong':
        say(f'rom-check: {message} (from {how}). See {Path(roms) / (rom["file"] + SUFFIX)}')
        return FAULT, None
    say(f'rom-check: {message}')
    return OK, path


# --------------------------------------------------------------------------------------------------------------
# The placeholders

def placeholder_text(manifest, rom):
    """The Markdown placeholder of one ROM, made from the manifest alone."""
    def row(name, value):
        return f'| {name} | {value} |'

    names = f'`{rom["file"]}`'
    if rom.get('also-known-as'):
        names += ' (also found as ' + ', '.join(f'`{n}`' for n in rom['also-known-as']) + ')'
    if rom['required']:
        required = 'yes'
    else:
        required = 'no, optional' + (f'; without it: {rom["without"]}' if rom.get('without') else '')
    rows = [row('File name', names),
            row('Machine', rom['machine']),
            row('Part', rom['part']),
            row('Needed for', rom['role']),
            row('Required', required),
            row('Size', f'{rom["size"]:,} bytes'.replace(',', ' ')),
            row('SHA-256', f'`{rom["sha256"]}`')]
    if rom.get('sha1'):
        rows.append(row('SHA-1', f'`{rom["sha1"]}`'))
    if rom.get('identity') == 'tested-copy':
        rows.append(row('Identity', 'the copy the checks were recorded with; other good copies work as well'))
    out = [f'# `{rom["file"]}` is {"required" if rom["required"] else "optional"}, and not included', '',
           f'This placeholder stands for a ROM image that `{manifest["project"]}` '
           f'{"needs" if rom["required"] else "can use"} and that this repository does not contain: the ROM is '
           f'part of the machine, and its copyright belongs to the machine\'s maker.', '',
           '| | |', '|---|---|', *rows, '',
           '## Where it is catalogued', '']
    out += [f'- {entry}' for entry in rom['catalogued']]
    if rom.get('regions'):
        out += ['', '## Its parts', '', '| Part | Offset | Size (bytes) | SHA-256 | Catalogued as |',
                '|---|---|---|---|---|']
        for r in rom['regions']:
            out.append(f'| {r["name"]} | `{r["offset"]}` | {r["size"]} | `{r["sha256"]}` | {r.get("catalogued", "")} |')
    out += ['', '## How to supply it', '', OBTAIN + f' Put it in this folder as `{rom["file"]}`'
            + (f', or give its path in the environment variable `{rom["env"]}`' if rom.get('env') else '')
            + '. The build checks its size and SHA-256 with `tools/rom-check` before using it, and names the '
            'file it expected when it is missing or different. Git ignores every file in this folder but the '
            'manifest and the placeholders, so the ROM cannot be committed by mistake.']
    if rom.get('note'):
        out += ['', '## Note', '', rom['note']]
    out += ['', '---', '',
            f'*Written by `tools/rom-check/rom_check.py placeholders --write` from `{MANIFEST}`; edit the '
            f'manifest, not this file.*', '']
    return '\n'.join(out)


def placeholders(roms, write):
    """Checks (or writes) every placeholder of a manifest. Returns (stale, surplus): the placeholders that are
    missing or differ from the manifest (written, with write), and those of ROMs the manifest no longer lists."""
    manifest = load_manifest(roms)
    roms = Path(roms)
    expected = {rom['file'] + SUFFIX: placeholder_text(manifest, rom) for rom in manifest['roms']}
    stale = []
    for name, text in expected.items():
        path = roms / name
        if not path.is_file() or path.read_text(encoding='utf-8') != text:
            stale.append(path)
            if write:
                path.write_text(text, encoding='utf-8')
    surplus = [path for path in sorted(roms.glob('*' + SUFFIX)) if path.name not in expected]
    return stale, surplus


# --------------------------------------------------------------------------------------------------------------
# The repository-wide rules

def tracked_files(root):
    out = subprocess.run(['git', '-C', str(root), 'ls-files', '-z'], check=True, capture_output=True).stdout
    return [Path(p) for p in out.decode('utf-8').split('\0') if p]


def lint(root):
    """Every manifest's placeholders are current; a ROM folder tracks nothing but its manifest, placeholders and
    README; and no tracked file anywhere has the bytes of a ROM some manifest lists, whatever it is called."""
    root = Path(root)
    files = tracked_files(root)
    manifests = []
    for f in files:
        if f.name == MANIFEST:
            try:
                data = json.loads((root / f).read_text(encoding='utf-8'))
            except (json.JSONDecodeError, UnicodeDecodeError):
                continue
            if isinstance(data, dict) and data.get('format') == FORMAT:
                manifests.append(f.parent)
    faults = []
    known = {}
    for folder in manifests:
        try:
            manifest = load_manifest(root / folder)
        except ManifestError as e:
            faults.append(str(e))
            continue
        stale, surplus = placeholders(root / folder, write=False)
        for path in stale:
            faults.append(f'{path.relative_to(root)}: not as the manifest writes it '
                          f'(rom_check.py placeholders --write {folder})')
        for path in surplus:
            faults.append(f'{path.relative_to(root)}: a placeholder for a ROM the manifest does not list')
        for rom in manifest['roms']:
            known.setdefault(rom['size'], {})[rom['sha256']] = f'{folder}/{rom["file"]}'
    for f in files:
        if f.parent in manifests and f.name not in TRACKABLE and not f.name.endswith(SUFFIX):
            faults.append(f'{f}: only the manifest, the placeholders and a README belong in a ROM folder')
        full = root / f
        if full.is_file() and not full.is_symlink() and full.stat().st_size in known:
            _, sha256, _ = digests(full)
            if sha256 in known[full.stat().st_size]:
                faults.append(f'{f}: has the bytes of the ROM {known[full.stat().st_size][sha256]}; '
                              f'ROM images are never committed')
    return manifests, faults


# --------------------------------------------------------------------------------------------------------------
# The command line

def main(argv=None):
    parser = argparse.ArgumentParser(prog='rom_check.py', description=__doc__.split('\n\n')[0])
    sub = parser.add_subparsers(dest='command', required=True)
    p = sub.add_parser('check', help='verify the ROMs of a manifest')
    p.add_argument('roms', help='the roms/ folder that holds manifest.json')
    p.add_argument('--in', dest='search', help='look for the ROMs in this folder instead of ROMS')
    p.add_argument('--only', action='append', metavar='ID', help='check only this ROM (may be repeated)')
    p.add_argument('--exact', action='store_true', help='accept only the very copies of the manifest, also where '
                   'it accepts other copies of the same ROM ("identity": "tested-copy")')
    p = sub.add_parser('path', help='print the path of one verified ROM')
    p.add_argument('roms')
    p.add_argument('id')
    p.add_argument('--in', dest='search')
    p = sub.add_parser('describe', help="print files' size, SHA-256 and SHA-1 as manifest fields")
    p.add_argument('files', nargs='+')
    p = sub.add_parser('placeholders', help='check or write the placeholders of a manifest')
    p.add_argument('roms')
    p.add_argument('--write', action='store_true')
    p = sub.add_parser('lint', help='check every ROM folder of the repository')
    p.add_argument('root', nargs='?', default='.')
    args = parser.parse_args(argv)

    def say(line):
        print(line, file=sys.stderr)

    try:
        if args.command == 'check':
            manifest = load_manifest(args.roms)
            wanted = set(args.only or [r['id'] for r in manifest['roms']])
            unknown = wanted - {r['id'] for r in manifest['roms']}
            if unknown:
                raise ManifestError(f'{args.roms}: no ROM with the id {", ".join(sorted(unknown))}')
            status = OK
            for rom in manifest['roms']:
                if rom['id'] in wanted and check_one(manifest, rom, args.roms, args.search, say,
                                                         args.exact)[0] == FAULT:
                    status = FAULT
            return status
        if args.command == 'path':
            manifest = load_manifest(args.roms)
            rom = next((r for r in manifest['roms'] if r['id'] == args.id), None)
            if rom is None:
                raise ManifestError(f'{args.roms}: no ROM with the id {args.id}')
            status, path = check_one(manifest, rom, args.roms, args.search, say)
            if path is not None:
                print(path.resolve())
            return status
        if args.command == 'describe':
            for name in args.files:
                size, sha256, sha1 = digests(name)
                print(json.dumps({'file': os.path.basename(name), 'size': size, 'sha256': sha256, 'sha1': sha1}))
            return OK
        if args.command == 'placeholders':
            stale, surplus = placeholders(args.roms, args.write)
            for path in stale:
                say(f'rom-check: {path}: {"written" if args.write else "differs from the manifest"}')
            for path in surplus:
                say(f'rom-check: {path}: the manifest lists no such ROM; remove the placeholder')
            return FAULT if surplus or (stale and not args.write) else OK
        if args.command == 'lint':
            manifests, faults = lint(args.root)
            for fault in faults:
                say(f'rom-check: {fault}')
            if not faults:
                say(f'rom-check: {len(manifests)} ROM folders, placeholders current, no ROM image tracked')
            return FAULT if faults else OK
    except ManifestError as e:
        say(f'rom-check: {e}')
        return USAGE
    return USAGE


if __name__ == '__main__':
    sys.exit(main())
