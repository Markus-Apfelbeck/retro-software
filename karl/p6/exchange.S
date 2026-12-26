/*
 * exchange.S -- Karl on the Pentium Pro: en_prise() and see_ge() of c/see.c. The C is the specification.
 * Conventions and rules: p6.h. Our own code, MIT licence.
 */
#include "p6.h"

#if defined(KARL_ASM_ENPRISE)
/*
 * int en_prise_p6(Board *b [EAX], int s [EDX])
 *
 * All attackers and defenders are gathered as bits of EBX, White's pieces in the low byte and Black's in the next;
 * a row of four masks for the piece on s then answers with tests, in the order of c/see.c: a cheaper attacker, or a
 * defender when no cheaper kind is left to look for.
 */
        .section .rodata
        .p2align 5
/* For each piece: the enemy's cheaper kinds; the own side, if that settles it before the diagonals; before the lines; the own side. */
.macro ROW cheap, stop1, stop2, own
        .long \cheap, \stop1, \stop2, \own
.endm
#define P_ 0x02
#define N_ 0x04
#define B_ 0x08
#define R_ 0x10
        .p2align 5
.Lrows: ROW 0, 0xff, 0xff, 0xff                         /* empty: not asked */
        ROW 0, 0xff, 0xff, 0xff                         /* white pawn */
        ROW P_ << 8, 0xff, 0xff, 0xff
        ROW (P_ | N_) << 8, 0xff, 0xff, 0xff
        ROW (P_ | N_ | B_) << 8, 0, 0xff, 0xff
        ROW (P_ | N_ | B_ | R_) << 8, 0, 0, 0xff
        ROW (P_ | N_ | B_ | R_) << 8, 0, 0, 0xff
        ROW 0, 0xff, 0xff, 0xff
        ROW 0, 0xff00, 0xff00, 0xff00
        ROW 0, 0xff00, 0xff00, 0xff00                   /* black pawn */
        ROW P_, 0xff00, 0xff00, 0xff00
        ROW P_ | N_, 0xff00, 0xff00, 0xff00
        ROW P_ | N_ | B_, 0, 0xff00, 0xff00
        ROW P_ | N_ | B_ | R_, 0, 0, 0xff00
        ROW P_ | N_ | B_ | R_, 0, 0, 0xff00
        ROW 0, 0xff00, 0xff00, 0xff00

        .text
        .p2align 4
        .globl  SYM(en_prise_p6)
SYM(en_prise_p6):
        pushl   %ebx
        leal    B_SQ(%eax,%edx,4), %edx         /* the square */
        pushl   %esi
        xorl    %ebx, %ebx
        xorl    %ecx, %ecx
        movl    (%edx), %esi
        PUT     -15, %edx, %ebx                 /* White's pawns attack from below, Black's from above */
        PUT     -17, %edx, %ebx
        PUT     15, %edx, %ecx
        PUT     17, %edx, %ecx
        shll    $4, %esi
        andl    $1 << PAWN, %ebx
        andl    $1 << (PAWN + 8), %ecx
        orl     %ecx, %ebx
        xorl    %ecx, %ecx
        PUT     33, %edx, %ecx
        PUT     31, %edx, %ecx
        PUT     18, %edx, %ecx
        PUT     14, %edx, %ecx
        PUT     -14, %edx, %ecx
        PUT     -18, %edx, %ecx
        PUT     -31, %edx, %ecx
        PUT     -33, %edx, %ecx
        andl    $BIT(KNIGHT), %ecx
        orl     %ecx, %ebx
        xorl    %ecx, %ecx
        PUT     1, %edx, %ecx
        PUT     -1, %edx, %ecx
        PUT     16, %edx, %ecx
        PUT     -16, %edx, %ecx
        PUT     15, %edx, %ecx
        PUT     -15, %edx, %ecx
        PUT     17, %edx, %ecx
        PUT     -17, %edx, %ecx
        andl    $BIT(KING), %ecx
        orl     %ecx, %ebx
        testl   %ebx, .Lrows(%esi)
        jne     .Lep1
        testl   %ebx, .Lrows+4(%esi)
        jne     .Lep0
        xorl    %ecx, %ecx
        RAY     15, %edx, %ecx, ep1
        RAY     17, %edx, %ecx, ep2
        RAY     -15, %edx, %ecx, ep3
        RAY     -17, %edx, %ecx, ep4
        andl    $BIT(BISHOP) | BIT(QUEEN), %ecx
        orl     %ecx, %ebx
        testl   %ebx, .Lrows(%esi)
        jne     .Lep1
        testl   %ebx, .Lrows+8(%esi)
        jne     .Lep0
        xorl    %ecx, %ecx
        RAY     1, %edx, %ecx, ep5
        RAY     -1, %edx, %ecx, ep6
        RAY     16, %edx, %ecx, ep7
        RAY     -16, %edx, %ecx, ep8
        andl    $BIT(ROOK) | BIT(QUEEN), %ecx
        orl     %ecx, %ebx
        testl   %ebx, .Lrows(%esi)
        jne     .Lep1
        testl   %ebx, .Lrows+12(%esi)
        jne     .Lep0
        xorl    %eax, %eax                      /* no defender: is there an attacker? */
        popl    %esi
        testl   %ebx, %ebx
        popl    %ebx
        setne   %al
        ret
.Lep0:  popl    %esi
        xorl    %eax, %eax
        popl    %ebx
        ret
.Lep1:  popl    %esi
        movl    $1, %eax
        popl    %ebx
        ret
        RAYFAR  15, %edx, ep1
        RAYFAR  17, %edx, ep2
        RAYFAR  -15, %edx, ep3
        RAYFAR  -17, %edx, ep4
        RAYFAR  1, %edx, ep5
        RAYFAR  -1, %edx, ep6
        RAYFAR  16, %edx, ep7
        RAYFAR  -16, %edx, ep8
#endif

#if defined(KARL_ASM_SEEGE)
/*
 * int see_ge_p6(Board *b [EAX], u32 m [EDX], int t [ECX])
 *
 * The exchange of see_ge_scan_c() with the same bounds. "u" is 1 while the condition is max(0, U) <= bound and 0 while
 * it is max(0, U) >= bound; both tests of the C are then "on_square - bound < u", and that difference is the next
 * bound. Unlike the C, the routine lifts a capturing piece only when the exchange goes on: mostly its kind is enough.
 *
 * EDI  the square of the exchange
 * ESI  the next bound, on_square - bound      EDX  the side to capture: 0 White, 8 Black
 * EBP  in the search for an attacker: the sliders seen from the square, as bits, bishops and queens on diagonals, rooks
 *      and queens on lines. They are gathered anew each time: a search that needed them ends the exchange or has one
 *      of them lifted, so nothing gathered would still hold at the next.
 */
#define S_B 0
#define S_U 4
#define S_SIDE 8
#define S_END 12                        /* where the list of the lifted pieces ends */
#define S_LIST 16                       /* square, piece */
#define S_SIZE (S_LIST + 34 * 8)

        .section .rodata
        .p2align 5
.Lvalue: .long 0, 100, 320, 330, 500, 900, 20000, 0     /* piece_value, for both colours */
        .long 0, 100, 320, 330, 500, 900, 20000, 0
.Lsteps: .long 4, -4, 64, -64, 60, -60, 68, -68, 0      /* the lines and the diagonals in the C's order, in bytes */
.Lknight: .long 132, 124, 72, 56, -56, -72, -124, -132

        .text
        .p2align 4
        .globl  SYM(see_ge_p6)
SYM(see_ge_p6):
        pushl   %ebp
        pushl   %edi
        pushl   %esi
        pushl   %ebx
        subl    $S_SIZE, %esp
        movl    %edx, %edi
        movl    %edx, %ebp
        shrl    $7, %edi
        andl    $127, %ebp                      /* from */
        andl    $127, %edi                      /* to */
        movl    %eax, S_B(%esp)
        testl   $(7 << 14) | (2 << 17), %edx
        leal    B_SQ(%eax,%ebp,4), %ebp
        leal    B_SQ(%eax,%edi,4), %edi
        movl    (%edi), %ebx
        movl    (%ebp), %esi
        movl    .Lvalue(,%ebx,4), %ebx          /* the first victim */
        movl    %esi, S_LIST+4(%esp)
        movl    .Lvalue(,%esi,4), %esi          /* the piece on the square */
        jne     .Lge_special
.Lge_ordinary:
        subl    %ecx, %ebx                      /* bound */
        movl    B_SIDE(%eax), %edx
        js      .Lge_no
        subl    %ebx, %esi
        jle     .Lge_yes                        /* the difference cannot overflow */
        leal    S_LIST+8(%esp), %ecx
.Lge_first:
        movl    %ebp, S_LIST(%esp)
        movl    $0, (%ebp)
        movl    %ecx, S_END(%esp)
        leal    -8(,%edx,8), %edx
        movl    $1, S_U(%esp)
        negl    %edx                            /* the other side */
.Lge_go:
        movl    %edx, S_SIDE(%esp)
        call    .Lge_find
        testl   %eax, %eax
        je      .Lge_end
        cmpl    $KING, %eax
        je      .Lge_king
.Lge_took:
        movl    S_U(%esp), %ecx
        movl    %esi, %ebx                      /* bound = on_square - bound */
        movl    .Lvalue(,%eax,4), %esi
        xorl    $1, %ecx
        subl    %ebx, %esi
        movl    %ecx, S_U(%esp)
        cmpl    %ecx, %esi
        jge     .Lge_lift                       /* not settled: lift the piece and go on */
.Lge_end:
        movl    S_END(%esp), %ecx
        leal    S_LIST(%esp), %edx
1:      movl    -8(%ecx), %eax
        movl    -4(%ecx), %ebx
        subl    $8, %ecx
        movl    %ebx, (%eax)
        cmpl    %edx, %ecx
        jne     1b
        movl    S_U(%esp), %eax
.Lge_out:
        addl    $S_SIZE, %esp
        popl    %ebx
        popl    %esi
        popl    %edi
        popl    %ebp
        ret
.Lge_no:
        xorl    %eax, %eax
        jmp     .Lge_out
.Lge_yes:
        movl    $1, %eax
        jmp     .Lge_out

        /*
         * The kind of the least valuable attacker of side EDX, or 0 (EAX). Changes ECX and EDX.
         * A pawn or a knight answers before any ray is walked.
         */
        .p2align 4
.Lge_find:
        movl    %edx, %eax
        xorl    %ebp, %ebp
        leal    PAWN(%edx), %ecx
        shll    $4, %eax
        cmpl    %ecx, -68(%edi,%eax)
        je      .Lfind_pawn
        cmpl    %ecx, -60(%edi,%eax)
        je      .Lfind_pawn
        movl    4+S_B(%esp), %eax
        movl    B_COUNT+4*KNIGHT(%eax,%edx,4), %ecx
        testl   %ecx, %ecx
        je      1f
        xorl    %ecx, %ecx
        PUT     33, %edi, %ecx
        PUT     31, %edi, %ecx
        PUT     18, %edi, %ecx
        PUT     14, %edi, %ecx
        PUT     -14, %edi, %ecx
        PUT     -18, %edi, %ecx
        PUT     -31, %edi, %ecx
        PUT     -33, %edi, %ecx
        leal    KNIGHT(%edx), %eax
        btl     %eax, %ecx
        jc      .Lfind_knight
        movl    4+S_B(%esp), %eax
1:      movl    B_COUNT+4*BISHOP(%eax,%edx,4), %ecx
        addl    B_COUNT+4*QUEEN(%eax,%edx,4), %ecx
        je      2f
        xorl    %ecx, %ecx
        RAY     15, %edi, %ecx, ge1
        RAY     -15, %edi, %ecx, ge2
        RAY     17, %edi, %ecx, ge3
        RAY     -17, %edi, %ecx, ge4
        movl    4+S_B(%esp), %eax
        andl    $BIT(BISHOP) | BIT(QUEEN), %ecx
        movl    %ecx, %ebp
2:      leal    BISHOP(%edx), %ecx
        btl     %ecx, %ebp
        jc      .Lfind_bishop
        movl    B_COUNT+4*ROOK(%eax,%edx,4), %ecx
        addl    B_COUNT+4*QUEEN(%eax,%edx,4), %ecx
        je      3f
        xorl    %ecx, %ecx
        RAY     1, %edi, %ecx, ge5
        RAY     -1, %edi, %ecx, ge6
        RAY     16, %edi, %ecx, ge7
        RAY     -16, %edi, %ecx, ge8
        movl    4+S_B(%esp), %eax
        andl    $BIT(ROOK) | BIT(QUEEN), %ecx
        orl     %ecx, %ebp                      /* a queen may be there already, from a diagonal */
3:      leal    ROOK(%edx), %ecx
        btl     %ecx, %ebp
        jc      .Lfind_rook
        leal    QUEEN(%edx), %ecx
        btl     %ecx, %ebp
        jc      .Lfind_queen
        shrl    $1, %edx
        movl    B_KING(%eax,%edx), %ecx         /* the king: a step away, and not lifted? */
        leal    B_SQ(%eax,%ecx,4), %edx
        xorl    %eax, %eax
        movl    %edx, %ecx
        subl    %edi, %edx
        sarl    $2, %edx
        cmpb    $1, SYM(king_dist)+119(%edx)
        jne     4f
        cmpl    $0, (%ecx)
        je      4f
        movl    $KING, %eax
4:      ret
.Lfind_pawn:
        movl    $PAWN, %eax
        ret
.Lfind_knight:
        movl    $KNIGHT, %eax
        ret
.Lfind_bishop:
        movl    $BISHOP, %eax
        ret
.Lfind_rook:
        movl    $ROOK, %eax
        ret
.Lfind_queen:
        movl    $QUEEN, %eax
        ret
        RAYFAR  15, %edi, ge1
        RAYFAR  -15, %edi, ge2
        RAYFAR  17, %edi, ge3
        RAYFAR  -17, %edi, ge4
        RAYFAR  1, %edi, ge5
        RAYFAR  -1, %edi, ge6
        RAYFAR  16, %edi, ge7
        RAYFAR  -16, %edi, ge8

        /*
         * The exchange goes on: find the capturing piece's square, the C's first one of that kind, and lift it.
         */
.Lge_lift:
        movl    S_SIDE(%esp), %edx
        leal    (%edx,%eax), %ecx               /* the piece */
        cmpl    $KNIGHT, %eax
        jb      .Llift_pawn
        je      .Llift_knight
        xorl    %edx, %edx
        cmpl    $BISHOP, %eax                   /* a bishop on a line does not attack: diagonals only */
        jne     1f
        movl    $16, %edx
1:      movl    .Lsteps(%edx), %ebx
        addl    $4, %edx
        movl    %edi, %eax
2:      addl    %ebx, %eax
        cmpl    $0, (%eax)
        je      2b
        cmpl    %ecx, (%eax)
        jne     1b
.Llift:
        movl    S_END(%esp), %edx
        movl    %eax, (%edx)
        movl    %ecx, 4(%edx)
        addl    $8, %edx
        movl    $0, (%eax)
        movl    %edx, S_END(%esp)
        movl    S_SIDE(%esp), %edx
        xorl    $8, %edx
        jmp     .Lge_go
.Llift_pawn:
        movl    %edx, %ebx                      /* White: 15 below, then 17 below; Black: 15 above, then 17 above */
        shll    $4, %ebx
        subl    %edx, %ebx
        leal    -60(%edi,%ebx), %ebx
        leal    -8(%ebx,%edx,2), %eax
        cmpl    %ecx, (%ebx)
        cmovel  %ebx, %eax
        jmp     .Llift
.Llift_knight:
        xorl    %edx, %edx
4:      movl    .Lknight(%edx), %eax
        addl    $4, %edx
        cmpl    %ecx, (%edi,%eax)
        jne     4b
        addl    %edi, %eax
        jmp     .Llift

        /* A king may capture only what nobody defends; then nobody can take the king either, and the sequence ends. */
.Lge_king:
        movl    S_SIDE(%esp), %edx
        movl    S_B(%esp), %eax
        movl    %edx, %ecx
        shrl    $1, %ecx
        movl    B_KING(%eax,%ecx), %ecx
        leal    B_SQ(%eax,%ecx,4), %ecx
        movl    S_END(%esp), %ebx
        leal    KING(%edx), %eax
        movl    %ecx, (%ebx)
        movl    %eax, 4(%ebx)
        movl    $0, (%ecx)
        addl    $8, %ebx
        movl    %ebx, S_END(%esp)
        xorl    $8, %edx
        call    .Lge_find
        cmpl    $1, %eax                        /* nobody: the king takes and u changes */
        sbbl    %eax, %eax
        andl    $1, %eax
        xorl    %eax, S_U(%esp)
        jmp     .Lge_end

        /* Promotions, and the pawn taken en passant, which does not stand on the square. */
.Lge_special:
        testl   $2 << 17, %edx
        jne     .Lge_ep
        shrl    $14, %edx
        andl    $7, %edx
        movl    .Lvalue(,%edx,4), %esi
        leal    -100(%ebx,%esi), %ebx
        jmp     .Lge_ordinary
.Lge_ep:
        movl    $100, %ebx
        subl    %ecx, %ebx
        js      .Lge_no
        subl    %ebx, %esi
        jle     .Lge_yes
        movl    B_SIDE(%eax), %ecx
        shll    $7, %ecx
        leal    -64(%edi,%ecx), %eax
        movl    (%eax), %ecx
        movl    $0, (%eax)
        movl    %eax, S_LIST+8(%esp)
        movl    %ecx, S_LIST+12(%esp)
        movl    S_B(%esp), %ecx
        movl    B_SIDE(%ecx), %edx
        leal    S_LIST+16(%esp), %ecx
        jmp     .Lge_first
#endif

#if defined(KARL_ASM_ATTACKED)
/*
 * int attacked_p6(const Board *b [EAX], int s [EDX], int by [ECX]): is there a least valuable attacker? The search for it
 * is see_ge's, whose code is mostly in the cache already.
 */
        .text
        .p2align 4
        .globl  SYM(attacked_p6)
SYM(attacked_p6):
        pushl   %edi
        pushl   %ebp
        pushl   %eax                            /* S_B, as the search expects it */
        leal    B_SQ(%eax,%edx,4), %edi
        leal    (,%ecx,8), %edx
        call    .Lge_find
        popl    %ecx
        cmpl    $1, %eax
        popl    %ebp
        sbbl    %eax, %eax
        popl    %edi
        incl    %eax
        ret
#endif

#ifndef _WIN32
        .section .note.GNU-stack, "", @progbits
#endif
