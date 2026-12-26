/*
 * checks.S -- Karl on the Pentium Pro: who gives check, and which moves are legal. Twins of check_info(), gives_check()
 * and legal_filter() of c/movegen.c, which is the specification.
 *
 * Most answers are "no": a piece does not reach the king, a move is not the king's. Each question is therefore one test
 * whose common answer falls through, and the rare work lies behind the routine's end. Conventions and rules: p6.h.
 * Our own code, MIT licence.
 */
#include "p6.h"

#if defined(KARL_ASM_CHECKS)

#define EP_MOVE (2 << 17)
#define CASTLE_MOVE (4 << 17)
#define NO_SQ 127

        .text
/*
 * void check_info_p6(const Board *b [EAX], CheckInfo *ci [EDX])
 *
 * ESI  the enemy's piece list    EDI  our king's square
 * EBP  the CheckInfo             EAX  the board
 */
        .p2align 4
        .globl  SYM(check_info_p6)
SYM(check_info_p6):
        pushl   %ebx
        pushl   %esi
        pushl   %edi
        pushl   %ebp
        movl    %edx, %ebp
        movl    B_SIDE(%eax), %ecx
        xorl    %ebx, %ebx
        movl    B_KING(%eax,%ecx,4), %edi
        xorl    $1, %ecx
        movl    %ebx, CI_CHECKERS(%ebp)
        movl    B_PCOUNT(%eax,%ecx,4), %edx
        movl    %ebx, CI_NPINS(%ebp)
        shll    $6, %ecx
        leal    B_PLIST(%eax,%ecx), %esi
        leal    (%esi,%edx,4), %edx
        pushl   %edx                            /* the list's end */
.Lci_next:
        movl    (%esi), %ebx
        movl    %edi, %edx
        addl    $4, %esi
        subl    %ebx, %edx
        movl    B_SQ(%eax,%ebx,4), %ecx
        movzwl  SYM(reach)+238(%edx,%edx), %edx
        btl     %ecx, %edx
        jc      .Lci_reaches
.Lci_on:
        cmpl    (%esp), %esi
        jne     .Lci_next
        popl    %edx
        popl    %ebp
        popl    %edi
        popl    %esi
        popl    %ebx
        ret

/* The piece on EBX would attack the king if nothing stood between. */
        .p2align 4
.Lci_reaches:
        movl    %ebx, %edx
        subl    %edi, %edx
        movsbl  SYM(dir_between)+119(%edx), %edx        /* from the king towards it, or 0: a knight */
        testl   %edx, %edx
        je      .Lci_check
        movl    %edi, %ecx
1:      addl    %edx, %ecx
        cmpl    %ebx, %ecx
        je      .Lci_check
        cmpl    $0, B_SQ(%eax,%ecx,4)
        je      1b
        pushl   %esi                            /* a piece between: ours, and the only one? */
        pushl   %ecx
        movl    B_SQ(%eax,%ecx,4), %esi
        shrl    $3, %esi
        cmpl    B_SIDE(%eax), %esi
        jne     3f
2:      addl    %edx, %ecx
        cmpl    %ebx, %ecx
        je      4f
        cmpl    $0, B_SQ(%eax,%ecx,4)
        je      2b
3:      popl    %ecx
        popl    %esi
        jmp     .Lci_on
4:      popl    %ecx
        movl    CI_NPINS(%ebp), %esi
        movl    %ecx, CI_PIN_SQ(%ebp,%esi,4)
        movl    %edx, CI_PIN_DIR(%ebp,%esi,4)
        incl    %esi
        movl    %esi, CI_NPINS(%ebp)
        popl    %esi
        jmp     .Lci_on
.Lci_check:
        movl    CI_CHECKERS(%ebp), %edx
        movl    %ebx, CI_CHECKER(%ebp)
        incl    %edx
        movl    %edx, CI_CHECKERS(%ebp)
        jmp     .Lci_on

/*
 * int gives_check_p6(Board *b [EAX], u32 m [EDX])
 *
 * ESI  the board's squares       EBX  from
 * EDI  their king's square       EBP  king - to
 */
        .p2align 4
        .globl  SYM(gives_check_p6)
SYM(gives_check_p6):
        testl   $EP_MOVE | CASTLE_MOVE, %edx
        jne     .Lgc_c
        pushl   %ebx
        pushl   %esi
        movl    B_SIDE(%eax), %ecx
        pushl   %edi
        pushl   %ebp
        xorl    $1, %ecx
        movl    %edx, %ebx
        leal    B_SQ(%eax), %esi
        movl    B_KING(%eax,%ecx,4), %edi
        movl    %edx, %eax
        andl    $127, %ebx
        shrl    $7, %eax
        movl    %edi, %ebp
        andl    $127, %eax
        movl    (%esi,%ebx,4), %ecx
        subl    %eax, %ebp
        shrl    $14, %edx
        movzwl  SYM(reach)+238(%ebp,%ebp), %eax
        andl    $7, %edx
        jne     .Lgc_promotion
.Lgc_piece:
        movl    %edi, %edx
        btl     %ecx, %eax
        jc      .Lgc_direct
.Lgc_from:                                      /* EDX their king's square */
        subl    %ebx, %edx
        xorl    %eax, %eax
        movsbl  SYM(dir_between)+119(%edx), %edx
        testl   %edx, %edx
        jne     .Lgc_line
.Lgc_end:
        popl    %ebp
        popl    %edi
        popl    %esi
        popl    %ebx
        ret

/* 'from' is on a line to the king. EDX the step, EAX 0. */
        .p2align 4
.Lgc_line:
        movsbl  SYM(dir_between)+119(%ebp), %ecx
        cmpl    %edx, %ecx                      /* and 'to' on the same one: nothing uncovered */
        je      .Lgc_end
        leal    (%esi,%edi,4), %ebp
        leal    (%esi,%ebx,4), %ebx
        movl    %ebx, %ecx
1:      leal    (%ecx,%edx,4), %ecx
        cmpl    %ebp, %ecx
        je      2f
        cmpl    $0, (%ecx)
        je      1b
        jmp     .Lgc_end
2:      movl    %edx, %ecx
        negl    %ecx
3:      leal    (%ebx,%ecx,4), %ebx
        movl    (%ebx), %edi
        testl   %edi, %edi
        je      3b
        movzwl  SYM(reach)+238(,%edx,4), %edx   /* two steps along the line: a slider of its kind? */
        btl     %edi, %edx
        jnc     .Lgc_end
        shrl    $3, %edi                        /* and ours? */
        cmpl    B_SIDE-B_SQ(%esi), %edi
        sete    %al
        jmp     .Lgc_end

/* The piece would attack the king from 'to' on an empty board; EDX the king's square. */
        .p2align 4
.Lgc_direct:
        movsbl  SYM(dir_between)+119(%ebp), %ecx
        testl   %ecx, %ecx
        je      .Lgc_yes                        /* a knight */
        movl    %edx, %eax
        subl    %ebp, %eax                      /* 'to' */
1:      addl    %ecx, %eax
        cmpl    %edx, %eax
        je      .Lgc_yes
        cmpl    $0, (%esi,%eax,4)
        je      1b
        cmpl    %ebx, %eax                      /* the square it leaves is no obstacle */
        je      1b
        jmp     .Lgc_from
.Lgc_yes:
        movl    $1, %eax
        jmp     .Lgc_end
.Lgc_promotion:
        andl    $8, %ecx
        orl     %edx, %ecx
        jmp     .Lgc_piece
.Lgc_c:
        pushl   %edx
        pushl   %eax
        call    SYM(gives_check_c)
        addl    $8, %esp
        ret

/*
 * int legal_filter_p6(Board *b [EAX], const CheckInfo *ci [EDX], const u32 *pseudo [ECX], int n, u32 *moves)
 *
 * Out of check only the moves of the king and of a pinned piece and en passant need a test, by legal() itself. That is
 * done here for at most one pin; the C has the rest. ESI reads the moves, EDI writes, EBX ends the list, EBP is the
 * king's square, EAX the pinned piece's.
 */
        .p2align 4
        .globl  SYM(legal_filter_p6)
SYM(legal_filter_p6):
        pushl   %ebx
        movl    CI_NPINS(%edx), %ebx
        shrl    $1, %ebx                        /* none or one: 0 */
        orl     CI_CHECKERS(%edx), %ebx
        movl    8(%esp), %ebx                   /* n */
        jne     .Llf_c
        testl   %ebx, %ebx
        je      .Llf_none
        pushl   %esi
        pushl   %edi
        pushl   %ebp
        pushl   %edx
        pushl   %eax
        movl    %ecx, %esi
        movl    B_SIDE(%eax), %ebp
        leal    (%ecx,%ebx,4), %ebx
        movl    B_KING(%eax,%ebp,4), %ebp
        cmpl    $0, CI_NPINS(%edx)
        movl    $NO_SQ, %eax                    /* no move's from */
        cmovnel CI_PIN_SQ(%edx), %eax
        movl    32(%esp), %edi                  /* moves */
        pushl   %eax
.Llf_next:
        movl    (%esi), %edx
        movl    $127 | EP_MOVE, %ecx
        addl    $4, %esi
        andl    %edx, %ecx
        cmpl    %ebp, %ecx
        je      .Llf_test
        cmpl    %eax, %ecx
        je      .Llf_test
        cmpl    $EP_MOVE, %ecx
        jae     .Llf_test
.Llf_keep:
        movl    %edx, (%edi)
        addl    $4, %edi
.Llf_skip:
        cmpl    %ebx, %esi
        jne     .Llf_next
        movl    %edi, %eax
        subl    36(%esp), %eax
        addl    $12, %esp
        sarl    $2, %eax
        popl    %ebp
        popl    %edi
        popl    %esi
        popl    %ebx
        ret
.Llf_test:
        movl    4(%esp), %eax
        movl    8(%esp), %ecx
        pushl   %edx
        pushl   %ecx
        pushl   %eax
        call    SYM(legal)
        addl    $12, %esp
        movl    -4(%esi), %edx
        testl   %eax, %eax
        movl    (%esp), %eax
        jne     .Llf_keep
        jmp     .Llf_skip
.Llf_none:
        xorl    %eax, %eax
        popl    %ebx
        ret
.Llf_c:
        movl    12(%esp), %ebx                  /* moves */
        pushl   %ebx
        movl    12(%esp), %ebx                  /* n */
        pushl   %ebx
        pushl   %ecx
        pushl   %edx
        pushl   %eax
        call    SYM(legal_filter_c)
        addl    $20, %esp
        popl    %ebx
        ret
#endif

#ifndef _WIN32
        .section .note.GNU-stack, "", @progbits
#endif
