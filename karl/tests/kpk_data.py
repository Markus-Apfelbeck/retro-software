#!/usr/bin/env python3
"""kpk_data.py KARLS WILLIS: Karl's tables of king and pawn against king hold the values of Willi's generator.

The heads of both files name the SHA-256 of the two tables that Willi's tools/kpkgen.py writes. The two files need not be
the same, for Willi may store his tables smaller; the sums must be. A sum in a head proves only what the head says, so the
bytes of Karl's own arrays, which are those tables as they stand, are summed here and compared with it.
That the generator still gives these sums is the business of Willi's build. Our own code, MIT licence."""
import hashlib
import re
import sys

TABLES = (("kpk-a.bin", "kpk_attacker_to_move"), ("kpk-d.bin", "kpk_defender_to_move"))
SIZE = 24 * 64 * 64 // 8        # the pawn on 24 squares, two kings, one bit for each position


def named(text, table):
    """The sum that a file's head gives for one of the generator's tables."""
    found = re.findall(r"^ \*\s+%s \([^)]*\)\s+sha256 ([0-9a-f]{64})$" % re.escape(table), text, re.M)
    if len(found) != 1:
        sys.exit("kpk_data: %d sums for %s in a head, not one" % (len(found), table))
    return found[0]


def values(text, array):
    """The bytes of one array of Karl's file."""
    found = re.findall(r"^const unsigned char %s\[%d\] = \{([^}]*)\};" % (array, SIZE), text, re.M)
    if len(found) != 1:
        sys.exit("kpk_data: %s[%d] is not in Karl's file once" % (array, SIZE))
    data = bytes(int(v, 0) for v in found[0].replace(",", " ").split())
    if len(data) != SIZE:
        sys.exit("kpk_data: %s holds %d values, not %d" % (array, len(data), SIZE))
    return data


def main():
    karl, willi = (open(name, encoding="ascii").read() for name in sys.argv[1:3])
    for table, array in TABLES:
        want = named(willi, table)
        if named(karl, table) != want:
            sys.exit("kpk_data: the heads of Karl's and Willi's file name different sums for %s" % table)
        if hashlib.sha256(values(karl, array)).hexdigest() != want:
            sys.exit("kpk_data: the values of %s are not those of the generator's %s" % (array, table))
    print("kpk_data: both tables hold the generator's values")


main()
