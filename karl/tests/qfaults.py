#!/usr/bin/env python3
"""qfaults.py C-BUILD ASM-BUILD: does tests/qtrace.py notice a wrong node?

Each fault changes one place of qsearch_p6 in p6/qsearch.S. The faulty object replaces qsearch.o of the traced ASM-BUILD,
and one of the works of qtrace.py must differ. A fault that is not found, or a text that is no longer in the source once,
fails this test. Two tests of the source have no fault here, since no position of a game shows them: the one for en
passant (it matters only if the pawn just moved two squares had hidden the king from a slider), and the C's "v > best",
which "v >= best" equals where alpha is never below best. CC32 names the 32-bit compiler; NET= as for make. Our own code, MIT licence.
"""
import os
import pathlib
import subprocess
import sys
import tempfile
import qtrace

FAULTS = [
    ("a poll left out", "je      .Lq_poll", "nop"),
    ("stop not seen on entry", "cmpl    $0, SYM(stop)\n        jne     .Lq_zero", "nop"),
    ("stop not seen after a child", "cmpl    $0, SYM(stop)\n        jne     .Lq_stopped", "nop"),
    ("the depth reached", "jg      .Lq_deeper", "nop"),
    ("few pieces: one more", "cmpl    $4, %eax\n        jle     .Lq_few", "cmpl    $3, %eax\n        jle     .Lq_few"),
    ("a check not seen", "jne     .Lq_check", "nop"),
    ("the first entry not read", "je      .Lq_first", "nop"),
    ("the second entry not read", "je      .Lq_hit2", "nop"),
    ("the second entry's place", "je      .Lq_miss\n        addl    $16, %eax", "je      .Lq_miss"),
    ("an old move of the table", "movl    %ecx, Q_TTMOVE(%esp)", "nop"),
    ("standing pat at beta", "jge     .Lq_return", "jg      .Lq_return"),
    ("standing pat does not lift alpha", "cmovgl  %eax, %esi", "nop"),
    ("alpha kept too late", "movl    %esi, Q_ALPHA0(%esp)\n        cmpl    %esi, %eax", "movl    %eax, Q_ALPHA0(%esp)\n        cmpl    %esi, %eax"),
    ("an old best move", "movl    $0, Q_BESTMOVE(%esp)", "nop"),
    ("ties the wrong way", "addl    %ebx, %eax\n        cmpl    %edi, %eax", "addl    %ebx, %eax\n        xorl    $255, %eax\n        cmpl    %edi, %eax"),
    ("the least not kept", "cmovbl  %eax, %edi\n        decl    %ebx\n        jne     .Lq_key", "cmoval  %eax, %edi\n        decl    %ebx\n        jne     .Lq_key"),
    ("promotions not first", "andl    $PROMOTION, %esi", "xorl    %esi, %esi"),
    ("the table's move not first", "orl     Q_TTMOVE(%esp), %esi", "testl   %esi, %esi"),
    ("a capture tried twice", "movl    $USED, Q_ORDER-4(%esp,%eax,4)", "nop"),
    ("a promotion pruned", "jb      .Lq_tried", "nop"),
    ("the delta margin", "500 + 200", "500 + 199"),
    ("the delta bound", "cmpl    %esi, %ecx\n        jle     .Lq_store", "cmpl    %esi, %ecx\n        jl      .Lq_store"),
    ("bishop takes knight not asked", "cmpl    $6, %edi", "cmpl    $7, %edi"),
    ("the king not asked", "subl    %ecx, %edx\n        je      .Lq_ask", "subl    %ecx, %edx"),
    ("a pin not asked", "cmpb    $0, SYM(dir_between)+119(%edx)\n        jne     .Lq_ask", "nop"),
    ("check of the child", "movl    %eax, Q_OUT(%esp)\n        movl    %ebp, %eax\n        call    SYM(make_move_p6)", "movl    $0, Q_OUT(%esp)\n        movl    %ebp, %eax\n        call    SYM(make_move_p6)"),
    ("the touch's place", "movb    $0, E_PAD(%ecx,%eax)", "movb    $1, E_PAD(%ecx,%eax)"),
    ("the child's ply", "incl    %ecx\n        call    CHILD", "call    CHILD"),
    ("the child's window", "negl    %edx\n        incl", "notl    %edx\n        incl"),
    ("a move that only equals alpha", "cmpl    %esi, %edi\n        jle     .Lq_next", "cmpl    %esi, %edi\n        jl      .Lq_next"),
    ("no cut-off", "cmpl    Q_BETA(%esp), %edi\n        jge     .Lq_store", "nop"),
    ("one capture too few", "decl    %eax\n        movl    $USED", "subl    $2, %eax\n        movl    $USED"),
    ("an entry of an earlier search kept", "cmpl    %edi, %eax                      /* the byte above the age is 0 */\n        jne     .Lq_put", "nop"),
    ("an empty first place", "testl   $0xff00, %eax\n        je      .Lq_put", "nop"),
    ("the second place", "jne     .Lq_put\n        addl    $16, %edx", "jne     .Lq_put"),
    ("a mate from the root", "ja      .Lq_mate\n", "nop\n"),
    ("a mate against", "subl    Q_PLY(%esp), %ecx\n        jmp     .Lq_score", "addl    Q_PLY(%esp), %ecx\n        jmp     .Lq_score"),
    ("a mate for", "addl    Q_PLY(%esp), %ecx\n        jmp     .Lq_score", "subl    Q_PLY(%esp), %ecx\n        jmp     .Lq_score"),
    ("the evaluation kept", "movl    Q_EVAL(%esp), %ebx", "movl    Q_STAND(%esp), %ebx"),
    ("a bound at beta", "cmpl    Q_BETA(%esp), %eax\n        jge     1f", "cmpl    Q_BETA(%esp), %eax\n        jg      1f"),
    ("a bound at alpha", "cmovlel %ecx, %ebx", "cmovll  %ecx, %ebx"),
    ("a deeper result lost", "je      .Lq_kept", "nop"),
    ("the known move lost", "cmovel  E_MOVE(%edx), %ebx", "nop"),
    ("a losing exchange tried", "call    SYM(see_ge_p6)\n        testl   %eax, %eax\n        jne     .Lq_tried", "call    SYM(see_ge_p6)\n        testl   %eax, %eax\n        jmp     .Lq_tried"),
    ("an exchange that must win", "xorl    %ecx, %ecx\n        call    SYM(see_ge_p6)", "movl    $1, %ecx\n        call    SYM(see_ge_p6)"),
    ("an illegal move made", "call    SYM(legal_not_in_check_p6)\n        testl   %eax, %eax\n        jne     .Lq_legal", "call    SYM(legal_not_in_check_p6)\n        testl   %eax, %eax\n        jmp     .Lq_legal"),
    ("an upper bound at alpha", "jle     .Lq_hit_known", "jl      .Lq_hit_known"),
    ("a lower bound at beta", "jge     .Lq_hit_known", "jg      .Lq_hit_known"),
    ("an upper bound not used", "cmovll  %ecx, %eax", "nop"),
    ("a lower bound not used", "cmovgl  %ecx, %eax", "nop"),
    ("an exact value not used", "ja      .Lq_hit_known", "nop"),
    ("a found mate for", "subl    Q_PLY(%esp), %ecx\n        jmp     .Lq_hit_score", "jmp     .Lq_hit_score"),
    ("a found mate against", "addl    Q_PLY(%esp), %ecx\n        jmp     .Lq_hit_score", "jmp     .Lq_hit_score"),
    ("a taking promotion like another", "testl   $CAPTURE_MOVE, %ecx\n        je      2f", "jmp     2f"),
    ("the promotion's victim", "subl    %edx, %eax\n2:", "addl    %edx, %eax\n2:"),
    ("the count's carry", "adcl    $0, SYM(nodes)+4", "adcl    $1, SYM(nodes)+4"),
    ("a draw by material", "call    SYM(insufficient_material)", "xorl    %eax, %eax"),
    ("a stopped node's value", ".Lq_stopped:\n        xorl    %eax, %eax", ".Lq_stopped:"),
]


def main():
    here = pathlib.Path(__file__).resolve().parent.parent
    c_build, asm_build = (pathlib.Path(a).resolve() for a in sys.argv[1:3])
    source = (here / "p6/qsearch.S").read_text(encoding="ascii")
    cc = os.environ.get("CC32", "gcc").split() + ["-m32", "-march=pentiumpro", "-no-pie"]
    defines = ["-DKARL_ASM", "-DKARL_QTRACE"] + os.environ.get("NET", "-DKARL_NET").split()
    bad = 0
    with tempfile.TemporaryDirectory() as folder:
        for name, right, wrong in FAULTS:
            if source.count(right) != 1:
                print("BAD %s: %d times in the source" % (name, source.count(right)))
                bad += 1
                continue
            wrong = wrong.replace("nop", "nop")
            faulty = pathlib.Path(folder, "qsearch.S")
            faulty.write_text(source.replace(right, wrong), encoding="ascii")
            subprocess.run(cc + defines + ["-I", str(here / "p6"), "-I", str(here / "c"), "-I", str(here), "-c", str(faulty),
                                           "-o", folder + "/qsearch.o"], check=True)
            objects = [str(o) for o in sorted(asm_build.glob("*.o")) if o.name != "qsearch.o" and not o.name.startswith("bare-")]
            subprocess.run(cc + ["-o", folder + "/karl"] + objects + [folder + "/qsearch.o"], check=True)
            objects = [o for o in objects if os.path.basename(o) not in ("main.o", "uci.o", "search.o")]
            subprocess.run(cc + defines + ["-I", str(here / "c"), "-I", str(here), "-o", folder + "/qnodes",
                                           str(here / "tests/qnodes.c")] + objects + [folder + "/qsearch.o"], check=True)
            found = None
            for args, lines in qtrace.WORK[:1] + qtrace.WORK[3:]:       # not the two long benches
                try:
                    found = qtrace.compare(str(c_build), folder, folder, args, lines)[1]
                except subprocess.TimeoutExpired:
                    found = "did not end"
                if found:
                    break
            bad += not found
            print("%s %s: %s" % ("ok " if found else "BAD", name, (found or "no difference")[:120]), flush=True)
    print("qfaults: %d planted, %d not found" % (len(FAULTS), bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
