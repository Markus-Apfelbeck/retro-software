#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
"""check_docs.py TABLES - do the documents say what the code says?

TABLES is the program built from tables.c.  Checked are
  - docs/REFERENCE.md against the public headers, both ways: every
    function with its exact declaration, every member of every structure, every
    enumerator and constant with its value, every setting with its range;
  - docs/CLOCKS.md: the list of ready-made time controls;
  - that the program text in CLOCKS.md, COACH.md and PGN.md compiles;
  - all documents: no name of the interface that does not exist, no link to a
    file that is not there.
Whether the sentences are true remains for people to judge.
"""
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
HEADERS = ["openphantom_engine.h", "simon.h", "simon_clock.h", "simon_coach.h", "simon_pgn.h"]
ELSEWHERE = {"core-isa.h"}             # files of the chip's toolchain
errors = []


def error(text):
    errors.append(text)


def squeeze(text):
    """One spelling for declarations that differ in line breaks and blanks."""
    return re.sub(r"\s*([*(),;])\s*", r"\1", re.sub(r"\s+", " ", text)).strip()


def compare(what, documented, real):
    for name in sorted(real.keys() - documented.keys()):
        error(f"REFERENCE.md: {what} {name} is missing")
    for name in sorted(documented.keys() - real.keys()):
        error(f"REFERENCE.md: {what} {name} does not exist")
    for name in sorted(real.keys() & documented.keys()):
        if real[name] != documented[name]:
            error(f"REFERENCE.md: {what} {name}: {documented[name]!r}, in the code {real[name]!r}")


# ---- The headers ----------------------------------------------------------------

functions, structs, enums, constants = {}, {}, {}, {}
for header in HEADERS:
    text = (ROOT / "include" / header).read_text()
    text = re.sub(r"/\*.*?\*/|//[^\n]*", " ", text, flags=re.S)
    for name, value in re.findall(r"^#define (SIMON_\w+)[ \t]+(\S+)", text, flags=re.M):
        constants[name] = int(value.rstrip("u"), 0)
    text = re.sub(r"^#.*$", "", text, flags=re.M).replace('extern "C" {', "")

    for body, name in re.findall(r"typedef struct \{(.*?)\}\s*(\w+);", text, flags=re.S):
        members = {}
        for declaration in body.split(";"):
            for part in declaration.split(","):
                found = re.search(r"(\w+)\s*(?:\[\w+\])?\s*$", part)
                if found:
                    members[found[1]] = None
        structs[name] = members
    for body, name in re.findall(r"enum \{(.*?)\}\s*(\w*);", text, flags=re.S):
        value, members = -1, {}
        for part in filter(None, (p.strip() for p in body.split(","))):
            enumerator, _, given = (p.strip() for p in part.partition("="))
            value = int(given, 0) if given else value + 1
            members[enumerator] = value
        enums[name or "Errors"] = members
    text = re.sub(r"(typedef )?(struct|enum) \{.*?\}\s*\w*;", "", text, flags=re.S)
    for declaration in re.findall(r"[^;{}]+;", text):
        name = re.search(r"\(\*(\w+)\)|(\w+)\s*\(", declaration)
        if name:
            functions[name[1] or name[2]] = squeeze(declaration)

# ---- The reference ----------------------------------------------------------------

reference = (ROOT / "docs/REFERENCE.md").read_text()
declared = {}
for block in re.findall(r"```c\n(.*?)```", reference, flags=re.S):
    for line in block.splitlines():
        name = re.search(r"\(\*(\w+)\)|(\w+)\s*\(", line)
        declared[name[1] or name[2]] = squeeze(line)
compare("function", declared, functions)


def rows(section):
    """The tables of one section: first cell without its quotes -> other cells."""
    found = {}
    for line in section.splitlines():
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if line.startswith("| `") and len(cells) > 1:
            found[cells[0].strip("`")] = cells[1:]
    return found


sections = {}
for part in re.split(r"^##+ ", reference, flags=re.M)[1:]:
    title, _, body = part.partition("\n")
    sections[title.strip("` ")] = rows(body)

for name, members in structs.items():
    compare(f"{name} member", dict.fromkeys(sections.get(name, {})), members)
for name, members in enums.items():
    compare(f"{name} value", {k: int(v[0]) for k, v in sections.get(name, {}).items()}, members)
compare("constant", {k: int(v[0]) for k, v in sections["Constants"].items()}, constants)

settings, presets = {}, []
for line in subprocess.run([sys.argv[1]], capture_output=True, text=True, check=True).stdout.splitlines():
    kind, _, rest = line.partition(" ")
    if kind == "setting":
        name, *numbers = rest.split()
        settings[name] = [int(n) for n in numbers]
    elif kind == "choice":
        name, _, text = rest.partition(" ")
        # The names of the levels are too many for a table cell: first and last do.
        if name == "level":
            text = text.partition(" = ")[2] if text.startswith(("0 ", "20 ")) else ""
        if text not in " ".join(sections["Settings"].get(name, [])):
            error(f"REFERENCE.md: setting {name}: choice {text!r} is missing")
    else:
        presets.append(rest)
compare("setting", {k: [int(n) for n in v[:3]] for k, v in sections["Settings"].items()}, settings)

# ---- Programs in the text ------------------------------------------------------------


def compile_text(name, before):
    text = (ROOT / "docs" / name).read_text()
    program = before + "\n".join(re.findall(r"```c\n(.*?)```", text, flags=re.S))
    result = subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-fsyntax-only",
                             f"-I{ROOT}/include", "-xc", "-"], input=program, text=True,
                            capture_output=True)
    if result.returncode:
        error(f"{name}: the program does not compile\n" + result.stderr)


compile_text("COACH.md", """#include "simon_coach.h"
void show(const char *); void light_up(const char *); void pause_briefly(void);
void show_move(const char *, const op_move_t *);
""")

# ---- The clocks ---------------------------------------------------------------------

clocks = (ROOT / "docs/CLOCKS.md").read_text()
listed = [line for line in clocks.partition("## Ready-made")[2].splitlines() if line.startswith("| `")]
if listed != presets:
    error("CLOCKS.md: the ready-made time controls should be\n" + "\n".join(presets))
compile_text("CLOCKS.md", """#include "simon_clock.h"
void begin_game(void); int person_has_moved(const op_move_t *); int engine_moves(uint8_t);
uint32_t now_us(void); void pause_briefly(void); void drive(const op_move_t *);
int person_moved(op_move_t *); int wait_for_person(uint8_t);
""")
compile_text("PGN.md", """#include <stdio.h>
#include "simon_pgn.h"
uint32_t now_us(void);
""")

# ---- All documents --------------------------------------------------------------------

known = set(functions) | set(structs) | set(enums) | set(constants)
known.update(e for members in enums.values() for e in members)
for source in ROOT.rglob("*"):
    if source.suffix in (".h", ".c", ".sh", ".py", ".txt") and "build" not in source.parts:
        known.update(re.findall(r"\b(?:op_engine|simon|SIMON)_\w+", source.read_text(errors="replace")))
        known.add(source.stem)
documents = sorted((ROOT / "docs").glob("*.md")) + sorted(ROOT.glob("*.md")) \
    + sorted((ROOT / "port").rglob("*.md")) + sorted((ROOT / "book").glob("*.md"))
files = {p.name for p in ROOT.rglob("*") if "build" not in p.parts[len(ROOT.parts):]}
for document in documents:
    text, name = document.read_text(), document.relative_to(ROOT)
    for word in sorted(set(re.findall(r"\b(?:op_engine|simon|SIMON)_\w+", text))):
        if word not in known and not word.endswith("_"):
            error(f"{name}: {word} does not exist")
    for link in re.findall(r"\]\(([^)#]+)", text):
        if "://" not in link and not (document.parent / link).exists():
            error(f"{name}: link to {link}, which is not there")
    for file in sorted(set(re.findall(r"`(?:[\w.-]+/)*([\w-]+\.(?:md|c|h|sh|py|txt|epd))`", text))):
        if file not in files and file not in ELSEWHERE:
            error(f"{name}: names the file {file}, which is not there")

if errors:
    print("\n".join(errors))
    sys.exit(1)
print(f"documents: ok; {len(functions)} functions, {len(structs)} structures, "
      f"{len(settings)} settings, {len(presets)} time controls, {len(documents)} documents")
