#!/usr/bin/env python3
"""faults.py BUILD-DIR: does the check build notice a wrong assembly routine?

Each fault below changes one place of p6/. The changed file is assembled, linked with the objects of the check build in
BUILD-DIR (build.sh) and tests/twins.c, or tests/picks.c for p6/picker.S, and run: the program must stop with that
routine's name. A fault that is not found, or a text that is no longer in the source, fails this test. CC32 names the
32-bit compiler. Our own code, MIT licence.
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
    ("see_ge", "exchange.S", "cmpl    $0, (%ecx)\n        je      4f", 1, "cmpl    $0, (%ecx)\n        jne     4f"),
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
    ("attacked", "exchange.S", "leal    (,%ecx,8), %edx", 1, "leal    8(,%ecx,8), %edx\n        andl    $8, %edx"),
    ("attacked", "exchange.S", "cmpb    $1, SYM(king_dist)", 1, "cmpb    $2, SYM(king_dist)"),
    ("gen_captures", "moves.S", ".Lenemy: .long 0x7e00, 0x007e", 1, ".Lenemy: .long 0x7e00, 0x005e"),
    ("gen_captures", "moves.S", "cmpl    $CAPTURE+FROM(0x60), %ecx", 1, "cmpl    $CAPTURE+FROM(0x70), %ecx"),
    ("gen_captures", "moves.S", "cmpl    $CAPTURE+FROM(0x20), %ecx", 1, "cmpl    $CAPTURE+FROM(0x10), %ecx"),
    ("gen_captures", "moves.S", "TAKE    -31\n", 1, "TAKE    -33\n"),
    ("gen_captures", "moves.S", "CAPRAY  -15, 14\n        CAPRAY  17, 15", 1,
     "CAPRAY  17, 15\n        CAPRAY  -15, 14"),
    ("gen_captures", "moves.S", "leal    TO(-(\\step))(%ecx,%ebx), %ebx", 1, "leal    (%ecx,%ebx), %ebx"),
    ("gen_captures", "moves.S", "cmpl    $1, 4*(\\step)(%edx) ", 1, "cmpl    $0, 4*(\\step)(%edx) "),
    ("gen_captures", "moves.S", "testl   $~64, %eax", 1, "testl   $~0, %eax"),
    ("gen_captures", "moves.S", "leal    EP(%ecx,%ebx), %ebx", 1, "leal    (%ecx,%ebx), %ebx"),
    ("gen_captures", "moves.S", "testl   $2, %ebp", 1, "testl   $1, %ebp"),
    ("gen_captures", "moves.S", "movl    B_KING(%eax,%ecx,4), %edx", 1, "movl    B_KING(%eax), %edx"),
    ("gen_captures", "moves.S", "bsfl    %esi, %ecx", 1, "bsrl    %esi, %ecx"),
    ("gen_captures", "moves.S", "KIND_   ROOK, .Lcap_queens", 1, "KIND_   ROOK, .Lcap_king"),
    ("generate", "moves.S", "STEP    -18", 1, "STEP    -17"),
    ("generate", "moves.S", "leal    TO(32)+DOUBLE(%ecx), %ebx", 1, "leal    TO(32)(%ecx), %ebx"),
    ("generate", "moves.S", "orl     -128(%edx), %eax", 1, "movl    -128(%edx), %eax"),
    ("generate", "moves.S", "2:      addl    $CAPTURE, %ebx", 1, "2:      addl    $0, %ebx"),
    ("generate", "moves.S", "subl    $PROMOTE(1), %ebx\n        movl    %ebx, 8(%edi)", 1, "movl    %ebx, 8(%edi)"),
    ("generate", "moves.S", "LASTRANK -16, -17, -15", 1, "LASTRANK -16, -15, -17"),
    ("generate", "moves.S", "leal    CAPTURE+EP(%ecx,%ebx), %ebx", 1, "leal    EP(%ecx,%ebx), %ebx"),
    ("make_move", "make.S", "xorl    SYM(z_side_hi), %edx", 1, "xorl    SYM(z_side_lo), %edx"),
    ("make_move", "make.S", "subl    PS(12)(%ebx), %edx", 1, "addl    PS(12)(%ebx), %edx"),
    ("make_move", "make.S", "movl    %ecx, U_ROOKF+4(%edi)", 1, "movl    %edx, U_ROOKF+4(%edi)"),
    ("make_move", "make.S", "movl    %ecx, B_FIFTY(%esi)\n        jmp     .Lmake_kind", 1, "jmp     .Lmake_kind"),
    ("make_move", "make.S", "addl    %eax, %ebx\n        movl    %ebx, B_ROOKF", 1, "movl    %ebx, B_ROOKF"),
    ("make_move", "make.S", "movl    %ecx, B_KING(%esi,%edx,4)", 1, "movl    %ecx, B_KING(%esi)"),
    ("make_move", "make.S", "movl    %ecx, B_PIDX(%esi,%ebx,4)\n        xorl", 1, "xorl"),
    ("make_move", "make.S", "btcl    %ecx, %ebx", 1, "nop"),
    ("make_move", "make.S", "btcl    %edx, %edi", 1, "nop"),
    ("unmake_move", "make.S", "btcl    %ecx, %ebx", 2, "nop"),
    ("unmake_move", "make.S", "btcl    %eax, %edi", 1, "nop"),
    ("make_move", "make.S", "subl    %ebp, %ecx", 1, "addl    %ebp, %ecx"),
    ("make_move", "make.S", "xorl    SYM(z_ep_hi)(,%ecx,4), %eax", 1, "xorl    SYM(z_ep_lo)(,%ecx,4), %eax"),
    ("make_move", "make.S", "andl    SYM(castle_mask)(,%ecx,4), %eax", 1, "testl   %eax, %eax"),
    ("unmake_move", "make.S", "0, 8, 16, 24, 32, 40", 1, "0, 8, 16, 24, 32"),
    ("unmake_move", "make.S", "movl    %ebx, B_KING(%esi,%ecx)", 1, "movl    %ebp, B_KING(%esi,%ecx)"),
    ("unmake_move", "make.S", "movl    %eax, B_PIDX(%esi,%ebx,4)       /*", 1, "/*"),
    ("unmake_move", "make.S", "subl    %ecx, %eax\n        movl    %ecx, B_SIDE", 1, "movl    %ecx, B_SIDE"),
    ("check_info", "checks.S", "subl    %ebx, %edx\n        movl    B_SQ", 1,
     "subl    %ebx, %edx\n        negl    %edx\n        movl    B_SQ"),
    ("check_info", "checks.S", "cmpl    B_SIDE(%eax), %esi\n        jne     3f", 1, "cmpl    B_SIDE(%eax), %esi"),
    ("check_info", "checks.S", "movl    %edx, CI_PIN_DIR(%ebp,%esi,4)", 1, "movl    %ecx, CI_PIN_DIR(%ebp,%esi,4)"),
    ("check_info", "checks.S", "movl    %ebx, CI_CHECKER(%ebp)", 1, "movl    %edi, CI_CHECKER(%ebp)"),
    ("check_info", "checks.S", "testl   %edx, %edx\n        je      .Lci_check", 1,
     "testl   %edx, %edx\n        je      .Lci_on"),
    ("gives_check", "checks.S", "cmpl    %edx, %ecx                      /* and", 1, "cmpl    %edx, %edx /* and"),
    ("gives_check", "checks.S", "cmpl    B_SIDE-B_SQ(%esi), %edi\n        sete", 1,
     "cmpl    B_SIDE-B_SQ(%esi), %edi\n        setne"),
    ("gives_check", "checks.S", "cmpl    %ebx, %eax                      /* the square", 1,
     "cmpl    %ebp, %eax /* the square"),
    ("gives_check", "checks.S", "andl    $8, %ecx\n        orl     %edx, %ecx", 1,
     "andl    $8, %edx\n        orl     %edx, %ecx"),
    ("gives_check", "checks.S", "SYM(reach)+238(,%edx,4)", 1, "SYM(reach)+238(,%edx,2)"),
    ("gives_check", "checks.S", "je      .Lgc_yes                        /* a knight", 1,
     "je      .Lgc_from /* a knight"),
    ("legal_filter", "checks.S", "cmpl    %ebp, %ecx\n        je      .Llf_test", 1,
     "cmpl    %ebp, %ebx\n        je      .Llf_test"),
    ("legal_filter", "checks.S", "cmovnel CI_PIN_SQ(%edx), %eax", 1, "cmovel  CI_PIN_SQ(%edx), %eax"),
    ("legal_filter", "checks.S", "jae     .Llf_test", 1, "nop"),
    ("legal_filter", "checks.S", "shrl    $1, %ebx                        /* none", 1, "shrl    $2, %ebx /* none"),
    ("legal_filter", "checks.S", "movl    -4(%esi), %edx", 1, "movl    (%esi), %edx"),
    ("legal_not_in_check", "qsearch.S", "je      .Lln_king", 1, "nop"),
    ("legal_not_in_check", "qsearch.S", "jne     .Lln_make", 1, "nop"),
    ("legal_not_in_check", "qsearch.S", "je      .Lln_yes\n1:", 1, "nop\n1:"),
    ("legal_not_in_check", "qsearch.S", "je      1b\n        jmp     .Lln_yes", 1, "je      1b"),
    ("legal_not_in_check", "qsearch.S", "cmpl    %eax, %ebx\n        jne     .Lln_yes", 1, "nop"),
    ("legal_not_in_check", "qsearch.S", "testl   $1, %ecx", 1, "testl   $2, %ecx"),
    ("legal_not_in_check", "qsearch.S", "cmpl    $1, %ecx\n        cmovel  %ebx, %eax", 1, "nop"),
    ("legal_not_in_check", "qsearch.S", "cmpl    $-1, %ecx\n        cmovel  %ebx, %eax", 1, "nop"),
    ("legal_not_in_check", "qsearch.S", "cmpl    $QUEEN, %edx\n        je      .Lln_no", 1, "nop"),
    ("legal_not_in_check", "qsearch.S", "xorl    $1, %ecx\n        andl    $127, %edx\n        popl", 1, "andl    $127, %edx\n        popl"),
    ("evaluate", "evaluate.S", "cmpl    PE_KEY+4(%ebx), %edx\n        jne     .Lev_c", 1, "nop"),
    ("evaluate", "evaluate.S", "cmpl    PE_KEY(%ebx), %ecx\n        jne     .Lev_c", 1, "nop"),
    ("evaluate", "evaluate.S", "cmpl    %ecx, %edx\n        jne     .Lev_c", 1, "nop"),
    ("evaluate", "evaluate.S", "testl   %ebp, %ebp\n        je      .Lev_c", 1, "nop"),
    ("evaluate", "evaluate.S", "movl    B_COUNT+4*PAWN(%eax), %ecx", 1, "movl    B_PHASE(%eax), %ecx"),
    ("evaluate", "evaluate.S", "andl    %esi, %edx", 1, "andl    %edi, %edx"),
    ("evaluate", "evaluate.S", "subl    %edx, %esi", 1, "nop"),
    ("evaluate", "evaluate.S", "SYM(W)+W_ROOK_HALF+4", 1, "SYM(W)+W_ROOK_HALF"),
    ("evaluate", "evaluate.S", "subl    %edi, %esi                      /* 1:", 1, "addl    %edi, %esi /* 1:"),
    ("evaluate", "evaluate.S", "movswl  PE_KING_EG(%ebx), %edi", 1, "movswl  PE_KING_MG(%ebx), %edi"),
    ("evaluate", "evaluate.S", "movl    %edx, SYM(eval_base_eg)", 1, "movl    %ecx, SYM(eval_base_eg)"),
    ("evaluate", "evaluate.S", "cmovgl  %esi, %ebp", 1, "nop"),
    ("evaluate", "evaluate.S", "sarl    $31, %ecx", 1, "shrl    $31, %ecx"),
    ("evaluate", "evaluate.S", "xorl    %ebx, %edx", 1, "nop"),
    ("order_quiets", "picker.S", "testl   $PROMOTION | CAPTURE_MOVE, %ecx", 1, "testl   $PROMOTION, %ecx"),
    ("order_quiets", "picker.S", "cmpl    O_TRIED(%esp), %ecx", 1, "cmpl    O_TRIED+4(%esp), %ecx"),
    ("order_quiets", "picker.S", "cmpl    O_TRIED+12(%esp), %ecx", 1, "cmpl    O_TRIED+8(%esp), %ecx"),
    ("order_quiets", "picker.S", "cmpl    O_TRIED(%esp), %ecx", 2, "cmpl    O_TRIED+4(%esp), %ecx"),
    ("order_quiets", "picker.S", "cmpl    $QUEEN << 14, %eax", 1, "cmpl    $ROOK << 14, %eax"),
    ("order_quiets", "picker.S", "negl    %eax", 1, "nop"),
    ("order_quiets", "picker.S", ".long 0, 0, 128, 256, 384, 512, 640", 1, ".long 0, 0, 128, 256, 384, 512, 512"),
    ("order_quiets", "picker.S", ".long   (s + (s & 7)) & 0xfe", 1, ".long   s & 0xfe"),
    ("order_quiets", "picker.S", "movswl  (%ebx,%edx), %ecx", 1, "movzwl  (%ebx,%edx), %ecx"),
    ("order_quiets", "picker.S", "addl    O_ROW2(%esp), %edx", 1, "addl    %ebx, %edx"),
    ("order_quiets", "picker.S", "leal    (1 << 27) + 1023(%esi), %eax", 1, "leal    (1 << 25) + 1023(%esi), %eax"),
    ("order_quiets", "picker.S", "subl    %esi, %ecx", 1, "subl    O_END(%esp), %ecx"),
    ("order_quiets", "picker.S", "ja      2f", 1, "jg      2f"),
    ("order_quiets", "picker.S", "jbe     1b", 1, "jmp     2f"),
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
            # tests/picks.c asks for the picker's lists; it includes search.c
            test, own = ("picks", ("search.o",)) if name == "picker.S" else ("twins", ())
            rest = [o for o in sorted(build.glob("*.o")) if o.name not in replaced and o.name not in skipped + own
                    and not o.name.startswith("bare-")]
            program = pathlib.Path(folder, test)
            subprocess.run(compiler + ["-I", str(HERE), "-I", str(HERE / "c"), "-o", str(program),
                                       str(HERE / "tests" / (test + ".c"))] + [str(o) for o in rest + objects], check=True)
            message = "ran to the end"
            try:
                run = subprocess.run([program, str(HERE / "tests/perftsuite.epd"), "300"], capture_output=True, text=True,
                                     timeout=60, check=False)
                if run.returncode:
                    message = (run.stderr + run.stdout).strip()[:110] or "exit code %d" % run.returncode
            except subprocess.TimeoutExpired:
                message = "did not end"
        # attacked() uses see_ge()'s search for the attacker: of a fault there, whichever runs first tells
        names = ("see_ge", "attacked") if routine in ("see_ge", "attacked") else (routine,)
        found = message.startswith(tuple(n + end for n in names for end in (":", " (")))
        bad += not found
        print("%s fault %d in %s: %s" % ("ok " if found else "BAD", number, routine, message), flush=True)
    print("faults: %d planted, %d not found by their check" % (len(FAULTS), bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
