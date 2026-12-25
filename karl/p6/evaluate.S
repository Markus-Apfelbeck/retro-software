/*
 * evaluate.S -- Karl on the Pentium Pro: the common way through evaluate() of c/eval.c, which is the specification.
 *
 * Common is a position whose pawns and kings the pawn table knows, with pieces on the board, pawns on both sides and
 * the evaluation's switches at their defaults. What remains then are sums and products without a question that would
 * have to be guessed. Any other position goes to the C. Conventions and rules: p6.h. Our own code, MIT licence.
 */
#include "p6.h"
#include "config.h"

#if defined(KARL_ASM_EVAL)

        .text
/*
 * int evaluate_p6(const Board *b [EAX])
 *
 * EBX  the pawn table's entry, later the side to move       EBP  the phase
 * ECX  the middle game's sum, White minus Black             EDX  the end game's
 */
        .p2align 4
        .globl  SYM(evaluate_p6)
SYM(evaluate_p6):
        pushl   %ebx
        pushl   %esi
        movl    B_PKEY(%eax), %ecx
        pushl   %edi
        pushl   %ebp
        movl    %ecx, %ebx
        movl    B_PKEY+4(%eax), %edx
        andl    $KARL_PAWN_ENTRIES - 1, %ebx
        shll    $6, %ebx
        leal    SYM(pawn_table)(%ebx), %ebx
        cmpl    PE_KEY(%ebx), %ecx
        jne     .Lev_c
        cmpl    PE_KEY+4(%ebx), %edx
        jne     .Lev_c
        movl    B_KING+4(%eax), %edx            /* both kings where they stood; in an unused entry both are on a1 */
        shll    $8, %edx
        movzwl  PE_KINGS(%ebx), %ecx
        orl     B_KING(%eax), %edx
        cmpl    %ecx, %edx
        jne     .Lev_c
        movl    B_PHASE(%eax), %ebp             /* no pieces: the pawn endings' terms */
        testl   %ebp, %ebp
        je      .Lev_c
        movl    B_COUNT+4*PAWN(%eax), %ecx      /* a side without pawns: the mop-up term */
        testl   %ecx, %ecx
        je      .Lev_c
        movl    B_COUNT+4*(PAWN+8)(%eax), %ecx
        testl   %ecx, %ecx
        je      .Lev_c
        movl    SYM(eval_mobility), %ecx
        orl     SYM(eval_king_attack), %ecx
        orl     SYM(eval_piece_terms), %ecx
        jne     .Lev_c
        cmpl    $0, SYM(eval_bishop_pair)
        je      .Lev_c

        movl    B_ROOKF(%eax), %esi             /* rooks on files without own pawns, a nibble a file ... */
        movl    PE_NO_PAWN(%ebx), %ecx
        movl    B_ROOKF+4(%eax), %edi
        movl    PE_NO_PAWN+4(%ebx), %edx
        andl    %ecx, %esi
        andl    %edx, %edi
        andl    %esi, %edx                      /* ... and without any */
        andl    %edi, %ecx
        imull   $0x11111111, %esi, %esi         /* the top nibble of the product is the sum of all */
        imull   $0x11111111, %edi, %edi
        imull   $0x11111111, %edx, %edx
        imull   $0x11111111, %ecx, %ecx
        shrl    $28, %esi
        shrl    $28, %edi
        shrl    $28, %edx
        shrl    $28, %ecx
        subl    %edi, %esi
        subl    %ecx, %edx                      /* on open files, White minus Black */
        subl    %edx, %esi                      /* on half-open files */
        movl    %edx, %ecx
        movl    %esi, %edi
        imull   SYM(W)+W_ROOK_OPEN, %ecx
        imull   SYM(W)+W_ROOK_HALF, %edi
        imull   SYM(W)+W_ROOK_OPEN+4, %edx
        imull   SYM(W)+W_ROOK_HALF+4, %esi
        addl    %edi, %ecx
        addl    %esi, %edx

        cmpl    $2, B_COUNT+4*BISHOP(%eax)      /* -1: White has no pair of bishops */
        sbbl    %esi, %esi
        cmpl    $2, B_COUNT+4*(BISHOP+8)(%eax)
        sbbl    %edi, %edi
        subl    %edi, %esi                      /* 1: only White has one; -1: only Black */
        movl    %esi, %edi
        imull   SYM(W)+W_BISHOP_PAIR, %esi
        imull   SYM(W)+W_BISHOP_PAIR+4, %edi
        addl    %esi, %ecx
        addl    %edi, %edx

        addl    B_PSQ(%eax), %ecx
        addl    B_PSQ+4(%eax), %edx
        movswl  PE_MG(%ebx), %esi
        movswl  PE_EG(%ebx), %edi
        addl    %esi, %ecx
        addl    %edi, %edx
        movswl  PE_KING_MG(%ebx), %esi
        movswl  PE_KING_EG(%ebx), %edi
        addl    %esi, %ecx
        addl    %edi, %edx
        movl    %eax, SYM(eval_base_board)      /* for evaluate_with_mobility() */
        movl    %ecx, SYM(eval_base_mg)
        movl    %edx, SYM(eval_base_eg)

        movl    $24, %esi                       /* (mg x phase + eg x (24 - phase)) / 24, towards 0 */
        movl    B_SIDE(%eax), %ebx
        cmpl    %esi, %ebp
        cmovgl  %esi, %ebp
        subl    %ebp, %esi
        imull   %ebp, %ecx
        imull   %esi, %edx
        movl    $0x2aaaaaab, %eax               /* 2^34 / 24, rounded up: the high half / 4 is the quotient, */
        addl    %edx, %ecx
        imull   %ecx
        sarl    $2, %edx
        sarl    $31, %ecx
        negl    %ebx                            /* -1: Black is to move */
        subl    %ecx, %edx                      /* and one more for a negative sum */
        movl    SYM(W)+W_TEMPO, %eax
        xorl    %ebx, %edx
        popl    %ebp
        subl    %ebx, %edx
        popl    %edi
        popl    %esi
        addl    %edx, %eax
        popl    %ebx
        ret

.Lev_c:
        popl    %ebp
        popl    %edi
        popl    %esi
        popl    %ebx
        pushl   %eax
        call    SYM(evaluate_c)
        popl    %edx
        ret
#endif

#ifndef _WIN32
        .section .note.GNU-stack, "", @progbits
#endif
