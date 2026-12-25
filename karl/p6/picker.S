/*
 * picker.S -- Karl on the Pentium Pro: the quiet moves of a node in their order. Twin of what c/search.c does with
 * pick_quiets(), quiet_history() and the stable picks and sort after them, which is the specification.
 *
 * A node that asks for its quiet moves nearly always tries them all (93 of 100 lists, 28 moves each), so the list is
 * sorted at once. A move's score and its place in the list share one word, the score above; no two words are equal then,
 * and equal scores stay in list order without a rule for them. Each word is inserted as soon as it is made. The low ten
 * bits of a word are 1023 less four times the move's index.
 *
 * The captures stay in C: the same routine for them, tried on 23 Dec 2026, saved 6 clocks a node of 1,387 on p6sim and 8
 * of 1,481 on the pipeline model.
 * Conventions and rules: p6.h. Our own code, MIT licence.
 */
#include "p6.h"

#if defined(KARL_ASM_PICKER)

/* Picker; c/search.c checks these. */
#define PK_NUNDER 16
#define PK_TRIED 32                     /* the table's move, both killers, the countermove */
#define PK_MOVES 48
#define PK_SCORES (PK_MOVES + 1024)
#define PK_ASIDE (PK_SCORES + 1024)

#define CAPTURE_MOVE (1 << 17)
#define PROMOTION (7 << 14)

#define O_TRIED 0
#define O_TOP 16                        /* what makes a word positive and turns the address into the place from behind */
#define O_END 20
#define O_ROW2 24
#define O_PK 28
#define O_SIZE 32
#define O_ARGS (O_SIZE + 20)

        .section .rodata
        .p2align 5
/* The continuation history's index in bytes: a piece's part and a square's. */
.Lpiece: .long 0, 0, 128, 256, 384, 512, 640, 0, 0, 768, 896, 1024, 1152, 1280, 1408, 0
.Lsquare:
        .set    s, 0
        .rept   128
        .long   (s + (s & 7)) & 0xfe
        .set    s, s + 1
        .endr

        .text
/*
 * int order_quiets_p6(const Board *b [EAX], Picker *pk [EDX], int n [ECX], const short *row1, const short *row2 [stack])
 *
 * Of the n moves in pk->moves the quiet ones not yet tried go into pk->scores as words, the best first. Under-promotions
 * are set aside. Returns the number of words.
 *
 * ESI  the move's address        EDI  where the next word is added
 * EBP  the board's squares       EBX  row1
 */
        .p2align 4
        .globl  SYM(order_quiets_p6)
SYM(order_quiets_p6):
        pushl   %ebp
        pushl   %edi
        pushl   %esi
        pushl   %ebx
        subl    $O_SIZE, %esp
        leal    B_SQ(%eax), %ebp
        leal    PK_MOVES(%edx), %esi
        leal    PK_SCORES(%edx), %edi
        movl    %edx, O_PK(%esp)
        leal    (%esi,%ecx,4), %eax
        movl    $-1, -4(%edi)                   /* stops every insertion: the last word of moves[], which no list reaches */
        movl    %eax, O_END(%esp)
        leal    (1 << 27) + 1023(%esi), %eax
        movl    PK_TRIED(%edx), %ebx
        movl    %eax, O_TOP(%esp)
        movl    PK_TRIED+4(%edx), %eax
        movl    %ebx, O_TRIED(%esp)
        movl    %eax, O_TRIED+4(%esp)
        movl    PK_TRIED+8(%edx), %ebx
        movl    PK_TRIED+12(%edx), %eax
        movl    %ebx, O_TRIED+8(%esp)
        movl    %eax, O_TRIED+12(%esp)
        movl    O_ARGS+4(%esp), %eax
        movl    O_ARGS(%esp), %ebx
        movl    %eax, O_ROW2(%esp)
        testl   %ecx, %ecx
        je      .Loq_end
        .p2align 4
.Loq_move:
        movl    (%esi), %ecx
        testl   $PROMOTION | CAPTURE_MOVE, %ecx
        jne     .Loq_other
        cmpl    O_TRIED(%esp), %ecx
        je      .Loq_next
        cmpl    O_TRIED+4(%esp), %ecx
        je      .Loq_next
        cmpl    O_TRIED+8(%esp), %ecx
        je      .Loq_next
        cmpl    O_TRIED+12(%esp), %ecx
        je      .Loq_next
        movl    %ecx, %eax
        shrl    $7, %ecx
        andl    $127, %eax
        andl    $127, %ecx
        movl    (%ebp,%eax,4), %eax             /* the piece */
        movl    .Lsquare(,%ecx,4), %edx
        addl    .Lpiece(,%eax,4), %edx
        shll    $7, %eax
        addl    %ecx, %eax
        movswl  (%ebx,%edx), %ecx
        addl    O_ROW2(%esp), %edx
        movl    SYM(history)(,%eax,4), %eax
        movswl  (%edx), %edx
        addl    %ecx, %eax
        addl    %edx, %eax
        movl    O_TOP(%esp), %ecx
        shll    $10, %eax
        subl    %esi, %ecx
        movl    %edi, %edx
        addl    %ecx, %eax
        movl    -4(%edi), %ecx
        addl    $4, %edi
        cmpl    %eax, %ecx
        ja      2f
1:      movl    %ecx, (%edx)
        movl    -8(%edx), %ecx
        subl    $4, %edx
        cmpl    %eax, %ecx
        jbe     1b
2:      movl    %eax, (%edx)
.Loq_next:
        addl    $4, %esi
        cmpl    O_END(%esp), %esi
        jne     .Loq_move
.Loq_end:
        movl    O_PK(%esp), %edx
        movl    %edi, %eax
        subl    %edx, %eax
        addl    $O_SIZE, %esp
        subl    $PK_SCORES, %eax
        popl    %ebx
        sarl    $2, %eax
        popl    %esi
        popl    %edi
        popl    %ebp
        ret

        .p2align 4
.Loq_other:                                     /* captures and queens were there before; other promotions wait */
        movl    %ecx, %eax
        andl    $PROMOTION, %eax
        je      .Loq_next
        cmpl    $QUEEN << 14, %eax
        je      .Loq_next
        cmpl    O_TRIED(%esp), %ecx
        je      .Loq_next
        movl    O_PK(%esp), %edx
        movl    PK_NUNDER(%edx), %eax
        incl    PK_NUNDER(%edx)
        negl    %eax
        movl    %ecx, PK_ASIDE+1020(%edx,%eax,4)
        jmp     .Loq_next
#endif
