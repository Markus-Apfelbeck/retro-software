"""Tests of rom_check.py, on stand-in ROMs made of random bytes (no real ROM is needed or used).

    python3 -m unittest discover -s tools/rom-check
"""
import contextlib
import io
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import rom_check


def run(*argv):
    """Runs the command line; returns (status, stdout, stderr)."""
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        status = rom_check.main(list(argv))
    return status, out.getvalue(), err.getvalue()


class Fixture(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix='rom-check-test-'))
        self.addCleanup(shutil.rmtree, self.tmp)
        self.roms = self.tmp / 'project' / 'roms'
        self.roms.mkdir(parents=True)
        self.good = os.urandom(2048)
        self.optional = os.urandom(1024)
        size, sha256, sha1 = rom_check.digests(self.write(self.tmp / 'good.bin', self.good))
        osize, osha256, _ = rom_check.digests(self.write(self.tmp / 'optional.bin', self.optional))
        self.manifest = {
            'format': rom_check.FORMAT, 'project': 'machine/project',
            'roms': [
                {'id': 'system', 'file': 'system.rom', 'also-known-as': ['SYS.BIN'], 'size': size, 'sha256': sha256,
                 'sha1': sha1, 'machine': 'A Machine (1980)', 'part': 'the system ROM', 'role': 'the patch',
                 'required': True, 'env': 'TEST_SYSTEM_ROM', 'catalogued': ['A catalogue: `system.rom`']},
                {'id': 'font', 'file': 'font.rom', 'size': osize, 'sha256': osha256, 'machine': 'A Machine (1980)',
                 'part': 'the character ROM', 'role': 'the full build', 'required': False,
                 'without': 'the build leaves the font out', 'catalogued': ['A catalogue: `font.rom`']}]}
        self.save()
        self.env = mock.patch.dict(os.environ, {}, clear=False)
        self.env.start()
        self.addCleanup(self.env.stop)
        os.environ.pop('TEST_SYSTEM_ROM', None)

    @staticmethod
    def write(path, data):
        path.write_bytes(data)
        return path

    def save(self):
        (self.roms / rom_check.MANIFEST).write_text(json.dumps(self.manifest), encoding='utf-8')


class Check(Fixture):
    def test_a_missing_required_rom_names_the_file_its_catalogue_entry_and_the_placeholder(self):
        status, _, err = run('check', str(self.roms))
        self.assertEqual(status, rom_check.FAULT)
        self.assertIn('needs system.rom', err)
        self.assertIn('A catalogue: `system.rom`', err)
        self.assertIn('system.rom.REQUIRED.md', err)
        self.assertIn(rom_check.OBTAIN, err)

    def test_the_rom_in_the_folder_is_accepted(self):
        self.write(self.roms / 'system.rom', self.good)
        status, _, err = run('check', str(self.roms))
        self.assertEqual(status, rom_check.OK, err)
        self.assertIn('font.rom (optional) is not supplied; without it: the build leaves the font out', err)

    def test_another_name_from_the_catalogues_is_accepted(self):
        self.write(self.roms / 'SYS.BIN', self.good)
        self.assertEqual(run('check', str(self.roms))[0], rom_check.OK)

    def test_the_environment_variable_wins_over_the_folder(self):
        self.write(self.roms / 'system.rom', os.urandom(2048))
        os.environ['TEST_SYSTEM_ROM'] = str(self.tmp / 'good.bin')
        self.assertEqual(run('check', str(self.roms))[0], rom_check.OK)

    def test_a_named_file_that_does_not_exist_is_an_error_not_a_fallback(self):
        self.write(self.roms / 'system.rom', self.good)
        os.environ['TEST_SYSTEM_ROM'] = str(self.tmp / 'nowhere.bin')
        status, _, err = run('check', str(self.roms))
        self.assertEqual(status, rom_check.FAULT)
        self.assertIn('does not exist', err)

    def test_a_wrong_size_and_a_wrong_hash_are_told_apart(self):
        self.write(self.roms / 'system.rom', self.good[:-1])
        self.assertIn('2047 bytes, expected 2048', run('check', str(self.roms))[2])
        self.write(self.roms / 'system.rom', bytes(reversed(self.good)))
        status, _, err = run('check', str(self.roms))
        self.assertEqual(status, rom_check.FAULT)
        self.assertIn('expected ' + self.manifest['roms'][0]['sha256'], err)

    def test_a_wrong_optional_rom_is_an_error(self):
        self.write(self.roms / 'system.rom', self.good)
        self.write(self.roms / 'font.rom', os.urandom(1024))
        self.assertEqual(run('check', str(self.roms))[0], rom_check.FAULT)

    def test_a_tested_copy_rom_that_differs_is_used_with_a_warning(self):
        self.manifest['roms'][0]['identity'] = 'tested-copy'
        self.save()
        self.write(self.roms / 'system.rom', os.urandom(2048))
        status, _, err = run('check', str(self.roms))
        self.assertEqual(status, rom_check.OK)
        self.assertIn('not the copy the checks were recorded with', err)
        self.assertEqual(run('check', str(self.roms), '--exact')[0], rom_check.FAULT)

    def test_the_roms_may_be_looked_for_in_another_folder(self):
        elsewhere = self.tmp / 'elsewhere'
        elsewhere.mkdir()
        self.write(elsewhere / 'system.rom', self.good)
        self.assertEqual(run('check', str(self.roms), '--in', str(elsewhere))[0], rom_check.OK)

    def test_only_the_named_rom_is_checked(self):
        self.write(self.roms / 'font.rom', self.optional)
        self.assertEqual(run('check', str(self.roms), '--only', 'font')[0], rom_check.OK)
        self.assertEqual(run('check', str(self.roms), '--only', 'nothing')[0], rom_check.USAGE)


class PathCommand(Fixture):
    def test_path_prints_the_verified_file(self):
        self.write(self.roms / 'font.rom', self.optional)
        status, out, _ = run('path', str(self.roms), 'font')
        self.assertEqual((status, out.strip()), (rom_check.OK, str(self.roms / 'font.rom')))

    def test_path_tells_an_absent_optional_rom_from_a_wrong_one(self):
        self.assertEqual(run('path', str(self.roms), 'font')[:2], (rom_check.ABSENT, ''))
        self.write(self.roms / 'font.rom', os.urandom(1024))
        self.assertEqual(run('path', str(self.roms), 'font')[:2], (rom_check.FAULT, ''))


class Manifest(Fixture):
    def test_a_manifest_without_a_catalogue_entry_is_refused(self):
        self.manifest['roms'][0]['catalogued'] = []
        self.save()
        status, _, err = run('check', str(self.roms))
        self.assertEqual(status, rom_check.USAGE)
        self.assertIn('names no catalogue entry', err)

    def test_an_upper_case_or_short_hash_is_refused(self):
        self.manifest['roms'][0]['sha256'] = self.manifest['roms'][0]['sha256'].upper()
        self.save()
        self.assertEqual(run('check', str(self.roms))[0], rom_check.USAGE)

    def test_describe_gives_the_fields_of_a_file(self):
        status, out, _ = run('describe', str(self.tmp / 'good.bin'))
        fields = json.loads(out)
        self.assertEqual(status, rom_check.OK)
        self.assertEqual((fields['size'], fields['sha256']), (2048, self.manifest['roms'][0]['sha256']))


class Placeholders(Fixture):
    def test_placeholders_are_written_from_the_manifest_and_then_current(self):
        self.assertEqual(run('placeholders', str(self.roms))[0], rom_check.FAULT)
        self.assertEqual(run('placeholders', str(self.roms), '--write')[0], rom_check.OK)
        self.assertEqual(run('placeholders', str(self.roms))[0], rom_check.OK)
        text = (self.roms / 'system.rom.REQUIRED.md').read_text(encoding='utf-8')
        for fact in ('`system.rom`', '`SYS.BIN`', self.manifest['roms'][0]['sha256'],
                     self.manifest['roms'][0]['sha1'], 'A catalogue: `system.rom`', 'TEST_SYSTEM_ROM',
                     rom_check.OBTAIN):
            self.assertIn(fact, text)
        self.assertIn('is optional', (self.roms / 'font.rom.REQUIRED.md').read_text(encoding='utf-8'))

    def test_a_placeholder_edited_by_hand_or_left_over_is_reported(self):
        run('placeholders', str(self.roms), '--write')
        with open(self.roms / 'system.rom.REQUIRED.md', 'a', encoding='utf-8') as f:
            f.write('an edit\n')
        self.write(self.roms / 'gone.rom.REQUIRED.md', b'')
        status, _, err = run('placeholders', str(self.roms))
        self.assertEqual(status, rom_check.FAULT)
        self.assertIn('system.rom.REQUIRED.md: differs', err)
        self.assertIn('gone.rom.REQUIRED.md: the manifest lists no such ROM', err)


@unittest.skipIf(shutil.which('git') is None, 'git is not installed')
class Lint(Fixture):
    def git(self, *args):
        subprocess.run(['git', '-C', str(self.tmp), *args], check=True, capture_output=True)

    def setUp(self):
        super().setUp()
        run('placeholders', str(self.roms), '--write')
        for stand_in in ('good.bin', 'optional.bin'):     # the stand-in ROMs are not part of this tree
            (self.tmp / stand_in).unlink()
        self.git('init', '-q')

    def test_a_clean_tree_passes(self):
        self.git('add', '.')
        self.assertEqual(run('lint', str(self.tmp))[0], rom_check.OK)

    def test_a_rom_in_its_folder_is_found(self):
        self.write(self.roms / 'system.rom', self.good)
        self.git('add', '-f', '.')
        status, _, err = run('lint', str(self.tmp))
        self.assertEqual(status, rom_check.FAULT)
        self.assertIn('only the manifest, the placeholders and a README belong', err)

    def test_a_rom_under_another_name_elsewhere_is_found_by_its_bytes(self):
        self.write(self.tmp / 'innocent.dat', self.good)
        self.git('add', '.')
        status, _, err = run('lint', str(self.tmp))
        self.assertEqual(status, rom_check.FAULT)
        self.assertIn('innocent.dat: has the bytes of the ROM project/roms/system.rom', err)


if __name__ == '__main__':
    unittest.main()
