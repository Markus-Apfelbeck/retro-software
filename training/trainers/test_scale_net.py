#!/usr/bin/env python3
"""test_scale_net.py: scale-net.py rounds once and refuses everything else. Trains two tiny networks (CC, or cc), some seconds.
SPDX-License-Identifier: MIT"""
import importlib.util
import os
import random
import struct
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("scale_net", os.path.join(HERE, "scale-net.py"))
scale_net = importlib.util.module_from_spec(spec)
spec.loader.exec_module(scale_net)


def rows(count):
    """Positions that no game has: kings and a few men, the teacher the material and some noise."""
    rnd, worth, data = random.Random(1), (100, 300, 320, 500, 950), bytearray()
    for i in range(count):
        squares = rnd.sample(range(64), 12)
        men = [5 * 64 + squares[0], 11 * 64 + squares[1]] + [rnd.choice((0, 1, 2, 3, 4, 6, 7, 8, 9, 10)) * 64 + s for s in squares[2:]]
        value = sum(worth[m // 64 % 6] * (1 if m < 384 else -1) for m in men[2:])
        teacher = max(-1500, min(1500, value + 8 * (squares[0] % 8 - squares[1] % 8) + rnd.randrange(-20, 21)))
        data += struct.pack("<36h", 12, *men, *[0] * 20, value, teacher, i % 2 + 256 * (8 if i % 10 == 9 else 1))
    return bytes(data)


def tables(data):
    views, sums = struct.unpack_from("<ii", data)
    return [struct.unpack_from("33b", data, 8 + 770 * sums + 33 * h) for h in range(views * sums)]


class ScaleNet(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.folder = tempfile.TemporaryDirectory()
        cls.at = staticmethod(lambda name: os.path.join(cls.folder.name, name))
        with open(cls.at("rows"), "wb") as f:
            f.write(rows(6000))
        cls.nets = {}
        for kind, flag in (("free", []), ("tied", ["-DTIED=100"])):
            subprocess.run([os.environ.get("CC", "cc"), "-O2", "-std=gnu99", *flag, "-o", cls.at(kind), os.path.join(HERE, "nettrain-small.c"), "-lm"], check=True)
            subprocess.run([cls.at(kind), cls.at("rows"), "2", "4", "1", "4", cls.at(kind + ".net")], check=True, stdout=subprocess.DEVNULL)
            with open(cls.at(kind + ".net"), "rb") as f, open(cls.at(kind + ".net.out")) as g:
                cls.nets[kind] = f.read(), [float(x) for x in g.read().split()]

    @classmethod
    def tearDownClass(cls):
        cls.folder.cleanup()

    def test_factor_one_changes_nothing(self):
        for data, outputs in self.nets.values():
            self.assertEqual(scale_net.scaled(data, outputs, 1), data)

    def test_rounded_once(self):
        for data, outputs in self.nets.values():
            for factor in (.68, .73, .8164, .9182):
                new = scale_net.scaled(data, outputs, factor)
                for top, table in zip(outputs, tables(new)):
                    for x, y in enumerate(table):
                        self.assertLessEqual(abs(y - top * factor * x / 64), .5 + 1e-9)

    def test_rounding_twice_would_differ(self):
        """The fault that this program is there for: the tied curve of +-100 centipawns times .8164."""
        data, outputs = self.nets["tied"]
        self.assertEqual({abs(x) for x in outputs[:-1]}, {100})
        twice = [scale_net.nearest(y * .8164) for y in tables(data)[0]]
        once = tables(scale_net.scaled(data, outputs, .8164))[0]
        self.assertGreater(max(abs(y - outputs[0] * .8164 * x / 64) for x, y in enumerate(twice)), .5)
        self.assertNotEqual(twice, list(once))

    def test_only_the_output_changes(self):
        for data, outputs in self.nets.values():
            sums = struct.unpack_from("<ii", data)[1]
            self.assertEqual(scale_net.scaled(data, outputs, .8)[:8 + 770 * sums], data[:8 + 770 * sums])

    def test_a_scaled_network_is_refused(self):
        for data, outputs in self.nets.values():
            with self.assertRaises(ValueError):
                scale_net.scaled(scale_net.scaled(data, outputs, .8), outputs, .8)

    def test_a_product_outside_its_byte_is_refused(self):
        data, outputs = self.nets["tied"]
        with self.assertRaises(ValueError):
            scale_net.scaled(data, outputs, 3)

    def test_without_the_outputs_it_stops(self):
        lone = self.at("lone.net")
        with open(lone, "wb") as f:
            f.write(self.nets["tied"][0])
        run = subprocess.run([sys.executable, os.path.join(HERE, "scale-net.py"), lone, self.at("x.net"), ".8"], capture_output=True)
        self.assertNotEqual(run.returncode, 0)
        self.assertFalse(os.path.exists(self.at("x.net")))


if __name__ == "__main__":
    unittest.main()
