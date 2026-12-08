#!/usr/bin/env python3
"""Poly-88 tape images (.CAS, POLYFORMAT records as the monitor and ASM G03 read them).
  mktape.py text NAME SOURCE.ASM OUT.cas     an assembler source file as on the CHESS51 tape: a comment record
                                             (the first line), 256-byte text records (CR line ends) at offsets 0,
                                             100H, ..., an auto-execute record at 2000H and an end record
  mktape.py bin NAME PROG.bin LOAD ENTRY OUT.cas   machine code: absolute records at LOAD.., then auto-execute ENTRY
  mktape.py cat OUT.cas IN1.cas IN2.cas ...  several files on one tape"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from p88cas import records_to_cas  # noqa: E402

a = sys.argv[1:]
if a[0] == "text":
    name, txt = a[1], open(a[2], "rb").read().replace(b"\r\n", b"\n").replace(b"\n", b"\r")
    assert all(b < 128 for b in txt), "plain ASCII only"
    first = txt.split(b"\r")[0][:255] + b"\r"
    recs = [dict(name=name, record=0, addr=0, type=1, data=first)]
    for i in range(0, len(txt), 256):
        recs.append(dict(name=name, record=len(recs), addr=i, type=4, data=txt[i:i + 256]))
    recs.append(dict(name=name, record=len(recs), addr=0x2000, type=3, data=b"\0"))
    recs.append(dict(name=name, record=len(recs), addr=0x2000, type=2, data=b"\0"))
    open(a[3], "wb").write(records_to_cas(recs))
elif a[0] == "bin":
    name, prog, load, entry = a[1], open(a[2], "rb").read(), int(a[3], 16), int(a[4], 16)
    recs = [dict(name=name, record=i // 256, addr=load + i, type=0, data=prog[i:i + 256]) for i in range(0, len(prog), 256)]
    recs.append(dict(name=name, record=len(recs), addr=entry, type=3, data=b"\0"))
    open(a[5], "wb").write(records_to_cas(recs))
elif a[0] == "cat":
    open(a[1], "wb").write(b"".join(open(f, "rb").read() for f in a[2:]))
