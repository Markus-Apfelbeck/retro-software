#!/usr/bin/env python3
"""rompatch: applies a rompatch/1 patch, the format of patches/turbor-english.rompatch (12 Dec 2026).

The English turbo R is the project's own work laid over Panasonic's firmware. The patch therefore carries no byte of
any ROM, and it refuses to run on anything but the images it was written against: a patch applied to a "close enough"
ROM corrupts it silently, and an emulator cannot tell a corrupted BIOS from a buggy one. So every base is pinned by
size and SHA-256, every `set` names the bytes it expects to overwrite, every `copy` the SHA-256 of the region it
replaces, and each base's result is pinned again after applying.

The format is a table of offsets rather than a binary diff, because the patch is part of the translation's history:
it is read beside a disassembly, and its lines are quoted in TRANSLATION.md. IPS was considered and set aside. It
cannot say "copy from another file" (the international character set comes from the user's Toshiba HX-10 ROM, which
the patch may not contain), and it checks nothing. The format is described at the top of the patch file.

This is a line-for-line port of the reader and applier the CalcSim exhibit and its media library use
(rml/tools/rompatch.mjs in the CalcSim repository). The same patch gives the same bytes in both.

    rompatch.py apply PATCH OUT NAME=FILE ...   write the patched image (every input checked first)
    rompatch.py compile PATCH                   print the patch as JSON: the compiled form a program reads
    rompatch.py pin PATCH NAME=FILE ...         print the `result` line for a target base (after editing the patch)

Python 3.8 or newer, standard library only.
"""
import hashlib
import json
import re
import sys

HEX = re.compile(r"^[0-9a-fA-F]+$")
SHA = re.compile(r"^[0-9a-f]{64}$")


class PatchError(Exception):
    """A patch that cannot be read, or an input it refuses: the message names the line or the file."""


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def _hex(word, line, what):
    if not HEX.match(word):
        raise PatchError(f'rompatch line {line}: {what} "{word}" is not hexadecimal')
    return int(word, 16)


def _words(text):
    """Splits a line into words, keeping a "quoted string" whole; returns the words and the note after ';'."""
    out, note, i = [], "", 0
    while i < len(text):
        c = text[i]
        if c == ";":
            note = text[i + 1:].strip()
            break
        if c in " \t":
            i += 1
            continue
        if c == '"':
            end = text.find('"', i + 1)
            if end < 0:
                raise PatchError(f'an unclosed quote in "{text}"')
            out.append(text[i + 1:end])
            i = end + 1
            continue
        j = i
        while j < len(text) and text[j] not in " \t;":
            j += 1
        out.append(text[i:j])
        i = j
    return out, note


def parse(text):
    """Reads a rompatch/1 text. Raises PatchError, naming the line, on anything it does not understand."""
    lines = text.splitlines()
    if not lines or lines[0].strip() != "rompatch/1":
        raise PatchError("not a rompatch/1 file (its first line must be rompatch/1)")
    patch = {"title": "", "by": "", "bases": [], "target": "", "steps": [], "results": {}}
    for n, raw in enumerate(lines[1:], start=2):
        text = raw.strip()
        if not text or text.startswith("#"):
            continue
        w, note = _words(text)
        op = w[0]
        if op in ("title", "by"):
            patch[op] = w[1] if len(w) > 1 else ""
        elif op == "base":
            if len(w) < 4 or not SHA.match(w[3]):
                raise PatchError(f'rompatch line {n}: base <name> <size> <sha256> "<description>"')
            patch["bases"].append({"name": w[1], "size": _hex(w[2], n, "the size"), "sha256": w[3], "description": w[4] if len(w) > 4 else ""})
        elif op == "target":
            patch["target"] = w[1] if len(w) > 1 else ""
        elif op == "set":
            if "->" not in w or w.index("->") < 3 or w.index("->") == len(w) - 1:
                raise PatchError(f"rompatch line {n}: set <offset> <old bytes> -> <new bytes>")
            arrow = w.index("->")
            old = [_hex(b, n, "an old byte") for b in w[2:arrow]]
            new = [_hex(b, n, "a new byte") for b in w[arrow + 1:]]
            if len(old) != len(new):
                raise PatchError(f"rompatch line {n}: {len(old)} old bytes but {len(new)} new ones (a set never moves what follows)")
            if any(b > 0xFF for b in old + new):
                raise PatchError(f"rompatch line {n}: a byte above FF")
            patch["steps"].append({"op": "set", "offset": _hex(w[1], n, "the offset"), "old": old, "new": new, "note": note, "line": n})
        elif op == "copy":
            if len(w) < 4 or ":" not in w[2]:
                raise PatchError(f"rompatch line {n}: copy <offset> <base>:<offset> <length> [was <sha256>]")
            src, src_off = w[2].split(":", 1)
            step = {"op": "copy", "offset": _hex(w[1], n, "the offset"), "from": src, "fromOffset": _hex(src_off, n, "the source offset"), "length": _hex(w[3], n, "the length"), "note": note, "line": n}
            if len(w) > 4:
                if w[4] != "was" or len(w) < 6 or not SHA.match(w[5]):
                    raise PatchError(f'rompatch line {n}: after the length only "was <sha256>"')
                step["was"] = w[5]
            patch["steps"].append(step)
        elif op == "result":
            if len(w) < 3 or not SHA.match(w[1]) or not SHA.match(w[2]):
                raise PatchError(f"rompatch line {n}: result <base sha256> <result sha256>")
            patch["results"][w[1]] = w[2]
        else:
            raise PatchError(f'rompatch line {n}: unknown word "{op}"')
    if not any(b["name"] == patch["target"] for b in patch["bases"]):
        raise PatchError(f'rompatch: the target "{patch["target"]}" is no base')
    for s in patch["steps"]:
        if s["op"] == "copy" and not any(b["name"] == s["from"] for b in patch["bases"]):
            raise PatchError(f'rompatch line {s["line"]}: the source "{s["from"]}" is no base')
    return patch


def identify(patch, name, data):
    """Which declared base a file is: by its size and hash, never by its name."""
    candidates = [b for b in patch["bases"] if b["name"] == name]
    if not candidates:
        raise PatchError(f'the patch declares no base "{name}"')
    h = sha256(data)
    for b in candidates:
        if b["size"] == len(data) and b["sha256"] == h:
            return b
    expected = " or ".join(f'{b["description"]} (sha256 {b["sha256"]})' for b in candidates)
    raise PatchError(f'this file is not a base "{name}" of the patch ({len(data)} bytes, sha256 {h}); it expects {expected}')


def apply(patch, inputs, unpinned=False):
    """Applies the patch; `inputs` maps each base name to its bytes. The target is copied, never changed in place; a
    base without a `result` line is refused unless `unpinned` (the `pin` command, which writes those lines)."""
    for name in dict.fromkeys(b["name"] for b in patch["bases"]):
        if name not in inputs:
            wanted = " or ".join(b["description"] for b in patch["bases"] if b["name"] == name)
            raise PatchError(f'the patch needs its base "{name}": {wanted}')
        identify(patch, name, inputs[name])
    source = inputs[patch["target"]]
    out = bytearray(source)
    for s in patch["steps"]:
        at = s["offset"]
        if s["op"] == "set":
            found = list(out[at:at + len(s["old"])])
            if found != s["old"]:
                show = lambda bs: " ".join(f"{b:02x}" for b in bs)
                raise PatchError(f'rompatch line {s["line"]}: expected {show(s["old"])} at {at:x}h, found {show(found)}')
            out[at:at + len(s["new"])] = bytes(s["new"])
        else:
            src = inputs[s["from"]]
            if s["fromOffset"] + s["length"] > len(src) or at + s["length"] > len(out):
                raise PatchError(f'rompatch line {s["line"]}: the copy reaches beyond a file')
            if "was" in s and sha256(bytes(out[at:at + s["length"]])) != s["was"]:
                raise PatchError(f'rompatch line {s["line"]}: the {s["length"]:x}h bytes at {at:x}h are not the ones the patch replaces')
            out[at:at + s["length"]] = src[s["fromOffset"]:s["fromOffset"] + s["length"]]
    base = sha256(source)
    pinned = patch["results"].get(base)
    if not pinned and not unpinned:
        raise PatchError(f"the patch pins no result for the base {base}")
    if pinned and sha256(bytes(out)) != pinned:
        raise PatchError(f"the patched image is not the one the patch pins for this base (expected sha256 {pinned})")
    return bytes(out)


def compiled(patch):
    """The compiled form: the same patch as JSON, for a program that would rather not read the table."""
    return {
        "format": "rompatch/1",
        "title": patch["title"],
        "by": patch["by"],
        "bases": patch["bases"],
        "target": patch["target"],
        "steps": [{k: v for k, v in s.items() if k != "line"} for s in patch["steps"]],
        "results": [{"base": b, "result": r} for b, r in patch["results"].items()],
    }


def _inputs(pairs):
    out = {}
    for p in pairs:
        name, _, path = p.partition("=")
        with open(path, "rb") as f:
            out[name] = f.read()
    return out


def main(argv):
    if len(argv) < 2 or argv[0] not in ("apply", "compile", "pin"):
        print("usage: rompatch.py apply PATCH OUT NAME=FILE ... | compile PATCH | pin PATCH NAME=FILE ...", file=sys.stderr)
        return 2
    try:
        with open(argv[1], encoding="utf-8") as f:
            patch = parse(f.read())
        if argv[0] == "compile":
            print(json.dumps(compiled(patch), indent=1))
        elif argv[0] == "pin":
            inputs = _inputs(argv[2:])
            image = apply(patch, inputs, unpinned=True)
            print(f'result {sha256(inputs[patch["target"]])} {sha256(image)}')
        else:
            image = apply(patch, _inputs(argv[3:]))
            with open(argv[2], "wb") as f:
                f.write(image)
            print(f"{argv[2]}: {len(image)} bytes, sha256 {sha256(image)}")
    except PatchError as e:
        print(f"rompatch: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
