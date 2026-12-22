#!/usr/bin/env python3
"""faults.py BUILD-DIR: does the check build notice a wrong assembly routine?

Each fault below changes one place of p6/. The changed file is assembled, linked with the objects of the check build in
BUILD-DIR (build.sh) and tests/twins.c and run: the program must stop with that routine's name. A fault that is not found, or a text that
is no longer in the source, fails this test. CC32 names the 32-bit compiler. Our own code, MIT licence.
"""
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent.parent
# routine, file, text, its n-th occurrence (from 1), what stands there instead
FAULTS = [
    ("en_prise", "exchange.S", "PUT     -15, %edx, %ebx", 1, "PUT     -14, %edx, %ebx"),
    ("en_prise", "exchange.S", "PUT     17, %edx, %ecx", 1, "PUT     18, %edx, %ecx"),
    ("en_prise", "exchange.S", "andl    $1 << (PAWN + 8), %ecx", 1, "andl    $1 << PAWN, %ecx"),
    ("en_prise", "exchange.S", "PUT     -33, %edx, %ecx", 1, "PUT     -32, %edx, %ecx"),
    ("en_prise", "exchange.S", "andl    $BIT(KING), %ecx", 1, "andl    $1 << KING, %ecx"),
    ("en_prise", "exchange.S", "ROW (P_ | N_) << 8, 0xff,", 1, "ROW P_ << 8, 0xff,"),
    ("en_prise", "exchange.S", "ROW P_ | N_ | B_, 0, 0xff00, 0xff00", 1, "ROW P_ | N_ | B_, 0, 0xff, 0xff00"),
    ("en_prise", "exchange.S", "RAY     -17, %edx, %ecx, ep4", 1, "RAY     -16, %edx, %ecx, ep4"),
    ("en_prise", "exchange.S", "RAYFAR  -16, %edx, ep8", 1, "RAYFAR  -17, %edx, ep8"),
    ("en_prise", "exchange.S", "andl    $BIT(BISHOP) | BIT(QUEEN), %ecx", 1, "andl    $BIT(BISHOP), %ecx"),
    ("en_prise", "exchange.S", "setne   %al", 1, "sete    %al"),
    ("see_ge", "p6.h", "movl    -4*(\\step)(%eax), %eax", 1, "movl    -8*(\\step)(%eax), %eax"),
    ("see_ge", "exchange.S", ".long 0, 100, 320, 330", 1, ".long 0, 100, 330, 330"),
    ("see_ge", "exchange.S", ".long 0, 100, 320, 330", 2, ".long 0, 100, 320, 301"),
    ("see_ge", "exchange.S", "cmpl    %ecx, -60(%edi,%eax)", 1, "cmpl    %ecx, -56(%edi,%eax)"),
    ("see_ge", "exchange.S", "PUT     -33, %edi, %ecx", 1, "PUT     -32, %edi, %ecx"),
    ("see_ge", "exchange.S", "addl    B_COUNT+4*QUEEN(%eax,%edx,4), %ecx", 1, "testl   %ecx, %ecx"),
    ("see_ge", "exchange.S", "andl    $BIT(BISHOP) | BIT(QUEEN), %ecx", 2, "andl    $BIT(BISHOP), %ecx"),
    ("see_ge", "exchange.S", "andl    $BIT(ROOK) | BIT(QUEEN), %ecx", 2, "andl    $BIT(ROOK) | BIT(BISHOP), %ecx"),
    ("see_ge", "exchange.S", "leal    QUEEN(%edx), %ecx", 1, "leal    KING(%edx), %ecx"),
    ("see_ge", "exchange.S", "cmpl    $0, (%eax)\n        je      4f", 1, "cmpl    $0, (%eax)\n        jne     4f"),
    ("see_ge", "exchange.S", "movl    $BISHOP, %eax", 1, "movl    $PAWN, %eax"),
    ("see_ge", "exchange.S", "jge     .Lge_lift", 1, "jg      .Lge_lift"),
    ("see_ge", "exchange.S", "orl     %ecx, %ebp", 1, "movl    %ecx, %ebp"),
    ("see_ge", "exchange.S", "movl    $16, %edx", 1, "movl    $0, %edx"),
    ("see_ge", "exchange.S", "cmovel  %ebx, %eax", 1, "nop"),
    ("see_ge", "exchange.S", "cmpl    $1, %eax                        /* nobody", 1, "cmpl    $0, %eax /* nobody"),
    ("see_ge", "exchange.S", "xorl    $8, %edx\n        jmp     .Lge_go", 1, "jmp     .Lge_go"),
    ("see_ge", "exchange.S", "leal    -100(%ebx,%esi), %ebx", 1, "leal    (%ebx,%esi), %ebx"),
    ("see_ge", "exchange.S", "leal    -64(%edi,%ecx), %eax", 1, "leal    -60(%edi,%ecx), %eax"),
    ("see_ge", "exchange.S", "leal    S_LIST+16(%esp), %ecx", 1, "leal    S_LIST+8(%esp), %ecx"),
    ("see_ge (board changed)", "exchange.S", "movl    %ebx, (%eax)\n        cmpl    %edx, %ecx", 1,
     "cmpl    %edx, %ecx"),
]


def main():
    build, bad = pathlib.Path(sys.argv[1]).resolve(), 0
    skipped = ("main.o", "uci.o")
    compiler = [os.environ.get("CC32", "gcc"), "-m32", "-march=pentiumpro", "-no-pie", "-DKARL_ASM", "-DKARL_ASM_CHECK"]
    for number, (routine, name, old, nth, new) in enumerate(FAULTS, 1):
        with tempfile.TemporaryDirectory() as folder:
            sources = pathlib.Path(folder, "p6")
            shutil.copytree(HERE / "p6", sources)
            text = (sources / name).read_text(encoding="ascii")
            places = [m.start() for m in re.finditer(re.escape(old), text)]
            if len(places) < nth:
                print("fault %d: no longer in %s: %r" % (number, name, old))
                bad += 1
                continue
            at = places[nth - 1]
            (sources / name).write_text(text[:at] + new + text[at + len(old):], encoding="ascii")
            objects = []
            for source in sorted(sources.glob("*.S")):
                objects.append(pathlib.Path(folder, source.stem + ".o"))
                subprocess.run(compiler + ["-I", folder, "-I", str(sources), "-I", str(HERE / "c"), "-c", str(source),
                                           "-o", str(objects[-1])], check=True)
            replaced = {o.name for o in objects}
            rest = [o for o in sorted(build.glob("*.o")) if o.name not in replaced and o.name not in skipped
                    and not o.name.startswith("bare-")]
            program = pathlib.Path(folder, "twins")
            subprocess.run(compiler + ["-I", str(HERE), "-I", str(HERE / "c"), "-o", str(program), str(HERE / "tests/twins.c")]
                           + [str(o) for o in rest + objects], check=True)
            message = "ran to the end"
            try:
                run = subprocess.run([program, str(HERE / "tests/perftsuite.epd"), "300"], capture_output=True, text=True,
                                     timeout=60, check=False)
                if run.returncode:
                    message = (run.stderr + run.stdout).strip()[:110] or "exit code %d" % run.returncode
            except subprocess.TimeoutExpired:
                message = "did not end"
        found = message.startswith((routine + ":", routine + " ("))
        bad += not found
        print("%s fault %d in %s: %s" % ("ok " if found else "BAD", number, routine, message), flush=True)
    print("faults: %d planted, %d not found by their check" % (len(FAULTS), bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
