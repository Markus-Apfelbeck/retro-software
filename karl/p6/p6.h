/*
 * p6.h -- names, argument registers and the ray walk for the assembly of p6/.
 *
 * Routines are called with GCC's regparm(3): the first three arguments in EAX, EDX and ECX; EBX, ESI, EDI and EBP
 * belong to the caller. Compared with arguments on the stack that saves the stores, the loads and the adding to ESP.
 *
 * The rules behind the code are those of the Intel Architecture Optimization Manual, 242816-003 (1997):
 *   - a wrong guess costs 10 to 15 clocks (p. 2-9), so what cannot be guessed is computed: pieces met on a set of
 *     squares are gathered as bits of one register (BTS, one micro-op) and tested once;
 *   - instructions of one micro-op decode three to a clock, others only at the start of a group (p. 3-26): a value is
 *     loaded first and tested in a register;
 *   - registers are written whole, never in part (p. 3-7);
 *   - the common way through a routine falls through, the rare one jumps forward to the end (p. 3-3).
 *
 * Our own code, MIT licence.
 */
#ifndef KARL_P6_H
#define KARL_P6_H

#include "asm.h"
#include "layout.h"

/* C names carry an underscore in Windows object files. */
#ifdef _WIN32
#define SYM(x) _##x
#else
#define SYM(x) x
#endif

/* The bit of a piece in a gathered set. */
#define BIT(kind) ((1 << (kind)) | (1 << ((kind) + 8)))     /* of both colours */
#define PAWN 1
#define KNIGHT 2
#define BISHOP 3
#define ROOK 4
#define QUEEN 5
#define KING 6

/* Four bytes to a square: steps in bytes. */
#define SQ4(step) (4 * (step))

        /* PUT step, base, set: the piece one step from base joins the set. Uses EAX. */
        .macro  PUT step, base, set
        movl    4*(\step)(\base), %eax
        btsl    %eax, \set
        .endm

        /*
         * RAY step, base, set, tag: the first piece of a ray joins the set (the margin's OFF ends every ray). The first
         * two squares are read without a branch, for which of them holds the piece cannot be guessed; the walk beyond is
         * out of line (RAYFAR with the same step, base and tag). Uses EAX.
         */
        .macro  RAY step, base, set, tag
        movl    4*(\step)(\base), %eax
        testl   %eax, %eax
        cmovel  8*(\step)(\base), %eax
        testl   %eax, %eax
        je      .Lfar\tag
.Lgot\tag:
        btsl    %eax, \set
        .endm

        .macro  RAYFAR step, base, tag
.Lfar\tag:
        leal    12*(\step)(\base), %eax
1:      cmpl    $0, (%eax)
        leal    4*(\step)(%eax), %eax
        je      1b
        movl    -4*(\step)(%eax), %eax
        jmp     .Lgot\tag
        .endm

#endif
