"""netfaults.py BUILD: plants one fault after another in net/net_p6.S and expects the check build BUILD to stop.
The faulty object replaces net_p6.o in a program of its own. CC32 names the 32-bit compiler. Our own code, MIT licence."""
import os, subprocess, sys, tempfile
FAULTS = [
    ("a step's added row", "addl    i(%ecx,%ebp), %edx\n        subl    i(%ecx,%ebx), %edx\n        movl", "addl    i(%ecx,%ebp), %edx\n        subl    4+i(%ecx,%ebx), %edx\n        movl"),
    ("a taken piece stays", "subl    i(%esi,%ebp), %edx", "nop"),
    ("Black's view not turned", "        xorl    $56*ROW, %ebx\n        xorl    $56*ROW, %ebp\n        GOES", "        xorl    $56*ROW, %ebx\n        GOES"),
    ("Black's rows are White's", "movl    SYM(net_rows)+64(,%eax,4), %ecx\n        xorl    $56*ROW, %ebx\n        xorl", "xorl    $56*ROW, %ebx\n        xorl"),
    ("castling goes the common way", "| (4 << 17))", ")"),
    ("promotion goes the common way", "((7 << 14) | ", "("),
    ("en passant goes the common way", "| (2 << 17)", ""),
    ("a pass forgets a word", ".rept   NET_H\n        movl    SYM(net_acc)-2", ".rept   NET_H-1\n        movl    SYM(net_acc)-2"),
    ("the views exchanged", "shll    $PLY-1, %edx", "shll    $PLY-1, %edx\n        xorl    $ROW, %edx"),
    ("the high sum unsigned", "sarl    $16, %eax", "shrl    $16, %eax\n        andl    $4095, %eax"),
    ("the clip one off", "SYM(net_clip)+4096(%ebx)", "SYM(net_clip)+4095(%ebx)"),
    ("no bias", "movl    $NET_OUT_BIAS, %ecx", "xorl    %ecx, %ecx"),
    ("the shift", "sarl    $NET_SHIFT, %eax", "sarl    $NET_SHIFT+1, %eax"),
]
build = sys.argv[1]
cc = os.environ.get("CC32", "gcc").split()
source = open("net/net_p6.S").read()
missed = 0
with tempfile.TemporaryDirectory() as d:
    for name, right, wrong in FAULTS:
        assert source.count(right) == 1, name
        with open(d + "/net_p6.S", "w") as f:
            f.write(source.replace(right, wrong))
        subprocess.run(cc + ["-m32", "-DKARL_ASM", "-DKARL_ASM_CHECK", "-DKARL_NET", "-Ic", "-I.", "-Inet", "-c", d + "/net_p6.S", "-o", d + "/net_p6.o"], check=True)
        objects = [build + "/" + o for o in sorted(os.listdir(build)) if o.endswith(".o") and o != "net_p6.o" and not o.startswith("bare-")]
        subprocess.run(cc + ["-m32", "-no-pie", "-o", d + "/karl"] + objects + [d + "/net_p6.o"], check=True)
        r = subprocess.run([d + "/karl", "bench", "6"], capture_output=True, text=True, timeout=300)
        found = r.returncode != 0 and "net_" in r.stderr
        missed += not found
        print("found " if found else "MISSED", name, "|", r.stderr.strip()[:70])
print(len(FAULTS) - missed, "of", len(FAULTS), "faults found")
sys.exit(missed != 0)
