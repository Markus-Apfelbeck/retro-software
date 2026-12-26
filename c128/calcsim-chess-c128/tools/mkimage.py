"""mkimage.py CO.prg SH.prg IMAGE.prg IMAGE.a: the engine's file with the shell behind it, one image from $0801 on, for the packer; IMAGE.a says where the shell stands"""
import sys
co, sh = (open(f, "rb").read() for f in sys.argv[1:3])
assert co[:2] == b"\x01\x08" and sh[:2] == b"\x00\xe0"
at = 0x801 + len(co) - 2
sh = sh[2:].ljust(-(-(len(sh) - 2) // 256) * 256, b"\0")
assert at + len(sh) < 0xC000 and 0xE000 + len(sh) <= 0xFF00
open(sys.argv[3], "wb").write(co + sh)
open(sys.argv[4], "w").write(f"SHAT = ${at:04x}\nSHPAGES = {len(sh) // 256}\n")
