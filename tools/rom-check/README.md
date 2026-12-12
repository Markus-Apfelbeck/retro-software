# rom-check: the ROMs a program needs, named and verified

No ROM image is ever part of this repository. A program that needs one declares it instead, in its folder's
`roms/` (the convention is set out in the top-level README, *ROMs and copyrighted material*):

```
<project>/roms/
  manifest.json              what the build checks: for each ROM its name, size, SHA-256, SHA-1, machine, part,
                             role and catalogue entries
  <file>.REQUIRED.md         one placeholder per ROM, for the reader: the same facts, written from the manifest
  <file>                     the user's own ROM, put here by the user; git ignores it
```

`rom_check.py` (Python 3.8 or newer, standard library only) works on that folder and on the repository as a whole.

| Command | What it does |
|---|---|
| `rom_check.py check ROMS [--in DIR] [--only ID] [--exact]` | verifies every ROM of the manifest: size and SHA-256. A missing required ROM or any wrong one ends with status 1 and a message that names the file expected, its catalogue entries and its placeholder. |
| `rom_check.py path ROMS ID [--in DIR]` | prints the absolute path of one verified ROM, for a build script; status 3 when an optional ROM is not supplied |
| `rom_check.py describe FILE...` | prints a file's size, SHA-256 and SHA-1 as manifest fields, so that nobody ever types a checksum |
| `rom_check.py placeholders ROMS [--write]` | checks, or writes, the placeholders from the manifest |
| `rom_check.py lint [ROOT]` | the whole repository: every placeholder current, nothing but the manifest, placeholders and a README tracked in a ROM folder, and no tracked file anywhere with the bytes of a listed ROM, whatever its name |

A ROM is found, in this order, at the path in its environment variable (`"env"` in the manifest), then under its
file name or one of its other names (`"also-known-as"`) in `ROMS`, or in `DIR` with `--in`. A path given in the
environment variable that does not exist is an error, not a reason to look elsewhere.

**Identity.** A dump is known by its bytes, not its name: the catalogues give one image many names, and two
revisions of a part often share one. A ROM is therefore accepted only with the manifest's size and SHA-256. The one
exception is a ROM marked `"identity": "tested-copy"`, where any good copy works and the manifest names the copy the
recorded checks ran on (the HP-41 modules of `next/hp41cv`): another copy is used, with a warning, unless `--exact`
is given.

## In a build script

```sh
# the ROM, if the user supplied one: rom-check prints its path (status 0), says it is absent (3) or wrong (1)
rc=0
ROM=$(python3 -I -B "$ROOT/tools/rom-check/rom_check.py" path "$HERE/roms" c64-character-rom) || rc=$?
case $rc in
  0) ... use "$ROM" ... ;;
  3) ;;              # optional and not supplied: build without it
  *) exit 1 ;;       # wrong: rom-check has said why
esac
```

A required ROM is simpler: `python3 -I -B "$ROOT/tools/rom-check/rom_check.py" check "$HERE/roms"` before the first
step that reads it (`msx/turbor-english-translation/build.sh`).

## A new ROM folder

1. `python3 tools/rom-check/rom_check.py describe <the ROM>` for the size and the digests.
2. Write `roms/manifest.json` (format `retro-software-roms/1`; the four manifests in the repository are examples):
   `project`, and for each ROM `id`, `file`, `size`, `sha256`, `sha1`, `machine`, `part`, `role`, `required`,
   `catalogued` (at least one entry: a MAME set and ROM name, a TOSEC entry, an emulator's data file), and where they
   apply `also-known-as`, `env`, `without` (what the build leaves out when an optional ROM is missing), `identity`,
   `regions` (named parts of the image, with offset, size and SHA-256) and `note`.
3. `python3 tools/rom-check/rom_check.py placeholders --write <project>/roms`.
4. Call the check from the build, and `sh build.sh` (or `rom_check.py lint`) before committing.

A catalogue entry names the dump; it never links to a copy of it.

## Tests

```
python3 -m unittest discover -s tools/rom-check
```

They run on stand-in ROMs of random bytes; no real ROM is needed.
