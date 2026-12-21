"""pty_test.py -- dchess end to end on the host: the program on a pseudo-terminal, as it will sit
on /dev/tty02 (host only; never on the DS90 or the exhibit).

The host build of dchess.c (tests/run.sh: dchess-host, built with -DDNIX, so the termio branch
that D-NIX runs) opens the pty's slave by name with -l, sets its line and plays. This script is
the VT340: it reads the ReGIS, types e2e4, waits for the engine's reply, checks the line
settings the program made, types quit and checks that the settings were put back.

usage: python3 -I pty_test.py DCHESS_BINARY
"""
import os
import select
import subprocess
import sys
import termios
import time


def read_until(fd, needle, timeout=30.0):
    buf = b""
    end = time.time() + timeout
    while needle not in buf and time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.2)
        if r:
            try:
                buf += os.read(fd, 65536)
            except OSError:
                break
    return buf


def main():
    binary = sys.argv[1]
    master, slave = os.openpty()
    name = os.ttyname(slave)
    before = termios.tcgetattr(slave)
    proc = subprocess.Popen([binary, "-l", name, "-d", "2", "-c", "black"],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    fails = 0

    def check(ok, what):
        nonlocal fails
        print(("ok   " if ok else "FAIL ") + what)
        fails += 0 if ok else 1

    start = read_until(master, b"to move. Your move")
    check(b'L(A1"CHESS")' in start and b"S(E)" in start, "pty: the alphabet and the full board arrive")
    check(len(start) < 8000, "pty: the start is %d bytes (alphabet, board, prompt)" % len(start))
    mode = termios.tcgetattr(slave)
    iflag, oflag, cflag, lflag = mode[0], mode[1], mode[2], mode[3]
    check(iflag & termios.IXON and not lflag & termios.ICANON and not lflag & termios.ECHO,
          "pty: XON/XOFF on, raw input, no echo")
    # A Linux pty does not keep CS7/PARENB (tcsetattr with them fails with EINVAL; the termio
    # ioctl is accepted, the bits dropped), so 7E1 is checked on the DS90 in D3's gate, not here.
    print("note pty: c_cflag after set-up %o (7E1 not observable on a Linux pty)" % cflag)
    check(mode[5] == termios.B19200, "pty: 19200 baud")
    os.write(master, b"e2e4\r")
    # each key redraws the prompt with what is typed; the prompt with an empty line comes
    # only after the engine has answered
    reply = read_until(master, b"White to move. Your move (or 'help'): \"")
    check(b'T"  1. e4' in reply, "pty: the move list shows 1. e4 and the reply")
    check(b"S(E)" not in reply, "pty: the move did not redraw the whole board")
    check(len(reply) < 3000, "pty: e2e4 and the reply took %d bytes" % len(reply))
    os.write(master, b"quit\r")
    try:
        proc.wait(timeout=20)
    except subprocess.TimeoutExpired:
        proc.kill()
        check(False, "pty: quit ends the program")
    check(proc.returncode == 0, "pty: dchess exited with 0")
    after = termios.tcgetattr(slave)
    check(after == before, "pty: the line's settings are restored at the end")
    os.close(master)
    os.close(slave)
    print("%d pty failure%s" % (fails, "" if fails == 1 else "s"))
    return fails


if __name__ == "__main__":
    sys.exit(main())
