#!/usr/bin/env python3
"""POLYFORMAT records as a .CAS (sync characters, SOH, header with its sum, data with its sum), from the
Poly-88 System Volume II, Appendix D. Library use: records_to_cas(records, sync=64); parse_cas(bytes).
A record: dict(name, record, addr, type, data: bytes); end/auto-execute records carry one data byte."""


def record_bytes(r, sync=64):
    name = r["name"].encode("latin-1")[:8].ljust(8, b" ")
    data = bytes(r["data"])
    if not data:
        # an end or auto-execute record read without its (undefined) data byte: written with one 00 byte, as the
        # other records of these types are on the tapes ("record types without data have undefined LN fields")
        data = b"\0"
    ln = len(data)
    assert 1 <= ln <= 256, (r["name"], r["record"], ln)
    head = list(name) + [r["record"] & 0xFF, r["record"] >> 8, ln & 0xFF, r["addr"] & 0xFF, r["addr"] >> 8, r["type"]]
    head.append((-sum(head)) & 0xFF)
    out = bytes([0xE6] * sync + [0x01] + head) + data + bytes([(-sum(data)) & 0xFF])
    return out


def records_to_cas(records, sync=64):
    return b"".join(record_bytes(r, sync) for r in records)


def parse_cas(d):
    """Every record of a .CAS (as the project's tools write it: data part present on every record)."""
    i, out = 0, []
    while i < len(d):
        j = i
        while j < len(d) and d[j] == 0xE6:
            j += 1
        assert d[j] == 1, f"no SOH at {j}"
        h = d[j + 1:j + 16]
        ln = h[10] or 256
        k = j + 16
        data = d[k:k + ln]
        out.append(dict(name=h[:8].decode("latin-1").rstrip(), record=h[8] | h[9] << 8, addr=h[11] | h[12] << 8, type=h[13], data=data, sync=j - i,
                        hsum=sum(h) & 0xFF, dsum=sum(d[k:k + ln + 1]) & 0xFF))
        i = k + ln + 1
    return out


def group_files(entries):
    """The files of a side: the entries of one name, in tape order; a second copy of a file starts where a record
    number comes again (each record goes to the first copy that lacks its number). Files in order of first appearance."""
    files, order = {}, []
    for e in entries:
        copies = files.setdefault(e["name"], [])
        if not copies:
            order.append(e["name"])
        for c in copies:
            if e["record"] not in {x["record"] for x in c}:
                c.append(e)
                break
        else:
            copies.append([e])
    return [c for n in order for c in files[n]]
