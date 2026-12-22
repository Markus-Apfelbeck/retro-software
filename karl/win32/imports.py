#!/usr/bin/env python3
"""imports: does a Windows program ask only for functions that Windows NT 4.0 has?

  python3 pc/win32/imports.py OBJDUMP PROGRAM.EXE LIST

LIST has a line "DLL function" for each function the program may import. Each was looked up in the export tables of
the DLL as Windows NT 4.0 Workstation with Service Pack 1 installs it. A program that imports a function its DLL
lacks does not start at all, so a new name has to be looked up there before it is added. The check covers names only;
that a function does what the program expects shows when it runs.

Our own code, MIT licence.
"""
import re
import subprocess
import sys


def imports(objdump, program):
    dll, found = None, set()
    for line in subprocess.run([objdump, "-p", program], capture_output=True, text=True, check=True).stdout.splitlines():
        m = re.match(r"\s*DLL Name: (\S+)", line)
        if m:
            dll = m.group(1).lower()
        elif not line.strip():
            dll = None
        elif dll and (m := re.match(r"\s+[0-9a-f]+\s+(?:<none>\s+)?(?:[0-9a-f]+\s+)?([A-Za-z_]\w*)\s*$", line)):
            found.add("%s %s" % (dll, m.group(1)))
    return found


def main():
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    with open(sys.argv[3]) as f:
        allowed = {l.strip() for l in f if l.strip() and not l.startswith("#")}
    used = imports(sys.argv[1], sys.argv[2])
    if not used:
        raise SystemExit("imports: no import table found in %s" % sys.argv[2])
    extra = sorted(used - allowed)
    for name in extra:
        print("imports: %s is not known to be in Windows NT 4.0" % name)
    if extra:
        return 1
    print("imports: %s asks for %d functions, all in Windows NT 4.0" % (sys.argv[2], len(used)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
