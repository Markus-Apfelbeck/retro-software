"""rompatch's tests, on made-up stand-in images only (no ROM is needed or used): every refusal provoked once, and the
real patch read and checked for its shape. Run: python3 -m unittest discover -s msx/turbor-english-translation"""
import hashlib
import os
import unittest

import rompatch

HERE = os.path.dirname(os.path.abspath(__file__))
TARGET = bytes(range(16))
SOURCE = bytes(0xA0 + i for i in range(8))
h = lambda b: hashlib.sha256(b).hexdigest()


def patch_of(steps, pinned=True):
    head = f'rompatch/1\ntitle "test"\nbase t 10 {h(TARGET)} "the target"\nbase s 8 {h(SOURCE)} "the source"\ntarget t\n{steps}\n'
    if not pinned:
        return rompatch.parse(head)
    image = rompatch.apply(rompatch.parse(head), {"t": TARGET, "s": SOURCE}, unpinned=True)
    return rompatch.parse(f"{head}result {h(TARGET)} {h(image)}\n")


class RomPatch(unittest.TestCase):
    def test_set_and_copy(self):
        p = patch_of(f"set 2 02 03 -> 52 53 ; two bytes\ncopy 8 s:4 4 was {h(TARGET[8:12])}")
        out = rompatch.apply(p, {"t": TARGET, "s": SOURCE})
        self.assertEqual(list(out), [0, 1, 0x52, 0x53, 4, 5, 6, 7, 0xA4, 0xA5, 0xA6, 0xA7, 12, 13, 14, 15])
        self.assertEqual(TARGET[2], 2)

    def test_refuses_a_foreign_base(self):
        p = patch_of("set 0 00 -> 01")
        with self.assertRaisesRegex(rompatch.PatchError, 'is not a base "t"'):
            rompatch.apply(p, {"t": TARGET[:-1] + b"\xff", "s": SOURCE})
        with self.assertRaisesRegex(rompatch.PatchError, 'needs its base "s"'):
            rompatch.apply(p, {"t": TARGET})

    def test_refuses_unexpected_bytes(self):
        with self.assertRaisesRegex(rompatch.PatchError, "expected 07 at 1h, found 01"):
            rompatch.apply(patch_of("set 1 07 -> 08", False), {"t": TARGET, "s": SOURCE}, unpinned=True)
        with self.assertRaisesRegex(rompatch.PatchError, "not the ones the patch replaces"):
            rompatch.apply(patch_of("copy 0 s:0 2 was " + "0" * 64, False), {"t": TARGET, "s": SOURCE}, unpinned=True)

    def test_refuses_an_unpinned_result(self):
        p = patch_of("set 0 00 -> 01", False)
        with self.assertRaisesRegex(rompatch.PatchError, "pins no result"):
            rompatch.apply(p, {"t": TARGET, "s": SOURCE})

    def test_reads_nothing_it_does_not_understand(self):
        with self.assertRaisesRegex(rompatch.PatchError, "first line"):
            rompatch.parse("rompatch/2\n")
        with self.assertRaisesRegex(rompatch.PatchError, 'line 2: unknown word "move"'):
            rompatch.parse("rompatch/1\nmove 0 1\n")

    def test_the_english_patch(self):
        with open(os.path.join(HERE, "patches", "turbor-english.rompatch"), encoding="utf-8") as f:
            p = rompatch.parse(f.read())
        self.assertEqual([s["op"] for s in p["steps"]], ["set", "copy"])
        self.assertEqual((p["steps"][0]["offset"], p["steps"][0]["old"], p["steps"][0]["new"]), (0x05002B, [0], [0x11]))
        self.assertEqual((p["steps"][1]["offset"], p["steps"][1]["from"], p["steps"][1]["fromOffset"], p["steps"][1]["length"]), (0x051BBF, "intl", 0x1BBF, 0x800))
        for b in p["bases"]:
            if b["name"] == "firmware":
                self.assertIn(b["sha256"], p["results"], b["description"])

    def test_the_compiled_form_is_the_table(self):
        import json
        with open(os.path.join(HERE, "patches", "turbor-english.rompatch"), encoding="utf-8") as f:
            table = rompatch.compiled(rompatch.parse(f.read()))
        with open(os.path.join(HERE, "patches", "turbor-english.json"), encoding="utf-8") as f:
            self.assertEqual(json.load(f), table, "patches/turbor-english.json is stale: rompatch.py compile writes it")


if __name__ == "__main__":
    unittest.main()
