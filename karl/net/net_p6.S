/*
 * net_p6.S -- Karl on the Pentium Pro: the network's step and output (KARL_NET). net/net.c is the specification.
 *
 * A step is, for each word of both views, a load, one or two additions and one or two subtractions and a store,
 * in one line without a branch; castling, en passant and promotion go to the C. The output has no branch either: the clip is
 * a table and the weights are written into the multiplications, which take 4 clocks and overlap (Intel 242816, table
 * 2-1). Conventions and rules: p6/p6.h. Our own code, MIT licence.
 */
#include "p6/p6.h"
#include "weights.h"

#if defined(KARL_ASM_NET)

#define SPECIAL ((7 << 14) | (2 << 17) | (4 << 17))     /* promotion, en passant, castling */
#if NET_H > 16
#define PLY 7                           /* log2 of the two views' bytes */
#else
#define PLY 6
#endif
#define ROW (1 << (PLY - 1))            /* bytes of a row, and of a view */

/* The view's words from those of the ply before (both at EDI): the row at ECX+EBP comes, the one at ECX+EBX goes. */
        .macro  GOES first
        .set    i, 0
        .rept   NET_H / 2
        movl    i+\first-2*ROW(%edi), %edx
        addl    i(%ecx,%ebp), %edx
        subl    i(%ecx,%ebx), %edx
        movl    %edx, i+\first(%edi)
        .set    i, i + 4
        .endr
        .endm
/* ... and the row at ESI+EBP, a taken piece's, goes too. */
        .macro  TAKES first
        .set    i, 0
        .rept   NET_H / 2
        movl    i+\first-2*ROW(%edi), %edx
        addl    i(%ecx,%ebp), %edx
        subl    i(%ecx,%ebx), %edx
        subl    i(%esi,%ebp), %edx
        movl    %edx, i+\first(%edi)
        .set    i, i + 4
        .endr
        .endm

/* from White's rows to Black's: the board turned, and the mirror if one view alone has it */
#ifdef NET_MIRROR
#define BLACK (%esp)
#else
#define BLACK $56*ROW
#endif

        .text
/* void net_step_p6(const Board *b [EAX]) */
        .p2align 4
        .globl  SYM(net_step_p6)
SYM(net_step_p6):
        movl    B_PLY(%eax), %ecx
        movl    %ecx, %edx
        shll    $4, %edx
        subl    %ecx, %edx                      /* 60 bytes an undo record */
        leal    B_HIST-60(%eax,%edx,4), %edx
        cmpl    $0, U_MOVE(%edx)
        je      .Lstep_pass
        testl   $SPECIAL, U_MOVE(%edx)
        jne     .Lstep_c
        pushl   %ebx
        pushl   %esi
        pushl   %edi
        pushl   %ebp
        shll    $PLY, %ecx
        movl    U_MOVE(%edx), %ebx
        movl    U_CAPTURED(%edx), %esi
        leal    SYM(net_acc)(%ecx), %edi
        movl    %ebx, %ebp
        shrl    $7, %ebp
        andl    $127, %ebx
        andl    $127, %ebp
#ifdef NET_MIRROR
        movl    B_SQ(%eax,%ebp,4), %edx
        andl    $7, %edx
        cmpl    $KING, %edx
        je      .Lstep_king
.Lstep_same:                                    /* the views' turns, all bits or none; for Black that against White's */
        movl    B_KING(%eax), %edx
        movl    B_KING+4(%eax), %ecx
        shll    $29, %edx
        shll    $29, %ecx
        sarl    $31, %edx
        sarl    $31, %ecx
        andl    $7*ROW, %edx
        andl    $7*ROW, %ecx
        pushl   %edx
        xorl    %edx, %ecx
        xorl    $56*ROW, %ecx
        pushl   %ecx
#endif
        movl    B_SQ(%eax,%ebp,4), %eax         /* the piece */
        movl    %ebx, %edx                      /* EBX, EBP: the squares' rows, (s + (s & 7)) / 2 * ROW */
        andl    $7, %edx
        addl    %edx, %ebx
        movl    %ebp, %edx
        andl    $7, %edx
        shll    $PLY-2, %ebx
        addl    %edx, %ebp
        movl    SYM(net_rows)(,%eax,4), %ecx
        shll    $PLY-2, %ebp
#ifdef NET_MIRROR
        xorl    4(%esp), %ebx
        xorl    4(%esp), %ebp
#endif
        testl   %esi, %esi
        jne     .Lstep_take
        GOES    0
        movl    SYM(net_rows)+64(,%eax,4), %ecx
        xorl    BLACK, %ebx
        xorl    BLACK, %ebp
        GOES    ROW
.Lstep_done:
#ifdef NET_MIRROR
        addl    $8, %esp
#endif
        popl    %ebp
        popl    %edi
        popl    %esi
        popl    %ebx
        ret

        .p2align 4
.Lstep_take:
        pushl   %esi
        movl    SYM(net_rows)(,%esi,4), %esi
        TAKES   0
        popl    %esi
        movl    SYM(net_rows)+64(,%eax,4), %ecx
        xorl    BLACK, %ebx
        movl    SYM(net_rows)+64(,%esi,4), %esi
        xorl    BLACK, %ebp
        TAKES   ROW
        jmp     .Lstep_done

.Lstep_pass:
        shll    $PLY, %ecx
        .set    i, 0
        .rept   ROW / 2
        movl    SYM(net_acc)-2*ROW+i(%ecx), %eax
        movl    %eax, SYM(net_acc)+i(%ecx)
        .set    i, i + 4
        .endr
        ret
#ifdef NET_MIRROR
        .p2align 4
.Lstep_king:                                    /* from one half of the board to the other: a view is counted anew */
        movl    %ebx, %edx
        xorl    %ebp, %edx
        testl   $4, %edx
        je      .Lstep_same
        popl    %ebp
        popl    %edi
        popl    %esi
        popl    %ebx
#endif
.Lstep_c:
        jmp     SYM(net_step_c)

/* int net_out_p6(const Board *b [EAX]), all of evaluate_net(). ESI and EDI the views, the side to move's first; ECX the sum */
        .macro  OUT view, at, lo, hi
        movl    \at(\view), %eax
        movswl  %ax, %ebx
        sarl    $16, %eax
        movzbl  SYM(net_clip)+4096(%ebx), %ebx
        movzbl  SYM(net_clip)+4096(%eax), %eax
        imull   $\lo, %ebx, %ebx
        imull   $\hi, %eax, %eax
        addl    %ebx, %ecx
        addl    %eax, %ecx
        .endm
#define OUT_OWN(at, lo, hi) OUT %esi, at, lo, hi ;
#define OUT_THEIR(at, lo, hi) OUT %edi, at, lo, hi ;

        .p2align 4
        .globl  SYM(net_out_p6)
SYM(net_out_p6):
        movl    B_PHASE(%eax), %ecx
        testl   %ecx, %ecx                      /* the positions that keep Karl's evaluation */
        je      .Lown
        cmpl    $1, B_PCOUNT(%eax)
        je      .Lown
        cmpl    $1, B_PCOUNT+4(%eax)
        je      .Lown
        pushl   %ebx
        pushl   %esi
        pushl   %edi
        movl    B_PLY(%eax), %ecx
        movl    B_SIDE(%eax), %edx
        shll    $PLY, %ecx
        shll    $PLY-1, %edx
        leal    SYM(net_acc)(%ecx,%edx), %esi
        xorl    $ROW, %edx
        leal    SYM(net_acc)(%ecx,%edx), %edi
        movl    $NET_OUT_BIAS, %ecx
        NET_OUT0(OUT_OWN)
        NET_OUT1(OUT_THEIR)
        movl    %ecx, %eax
        popl    %edi
        sarl    $NET_SHIFT, %eax
        popl    %esi
        popl    %ebx
        ret
.Lown:
        jmp     SYM(own_evaluation)

#endif
