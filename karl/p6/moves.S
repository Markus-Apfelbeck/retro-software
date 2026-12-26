/*
 * moves.S -- Karl on the Pentium Pro: the pseudo-legal moves, gen_captures() and generate() of c/movegen.c (without
 * its tactical mode and without castling, which stay in C). The C is the specification: the same moves in the same
 * order. Both write the word behind their last move, too. Conventions and rules: p6.h. Our own code, MIT licence.
 *
 * What is slow in a generator on this processor is guessing: which kind the next piece is, whether a square holds an
 * enemy, how far a ray goes. So:
 *   - gen_captures goes kind by kind, by Board.slots: a loop for each kind and no jump that depends on the kind. It
 *     may, because the search picks captures by the kinds taken and taking, and the order of the list only decides
 *     between equals, which are of one kind;
 *   - generate has to keep the order of the piece list, for quiet moves of different kinds are often equal. There each
 *     kind's code ends with its own jump to the next piece's code. The branch buffer remembers one target for each
 *     jump, and what follows a pawn is mostly a pawn. Three other ways were tried on tools/p6sim.c, each over four
 *     orders of linking: a call for each slot of the piece list (guessed much better, but more code and micro-ops),
 *     and comparisons in two forms; none was faster;
 *   - the colours have pawn code of their own;
 *   - knights, kings and pawns look at all their squares at once and only then ask whether there is anything to take;
 *   - a move is stored before it is known to be one, and the list grows by the answer (KEEP).
 *
 * EDX  the piece's square, as an address      EDI  where the next move goes
 * ECX  the piece's moves without the step: from + (from << 7), with F_CAPTURE in gen_captures
 * ESI  the next entry of the piece list (generate) or the kind's slots still to come
 * EBP  the enemy's pieces as bits
 * EAX, EBX  for the moment
 */
#include "p6.h"

#if defined(KARL_ASM_MOVES)

#define CAPTURE (1 << 17)
#define EP (2 << 17)
#define DOUBLE (8 << 17)
#define PROMOTE(kind) ((kind) << 14)
#define TO(step) ((step) * 128)         /* a step in the move's "to" field */
#define FROM(s) ((s) * 129)             /* from and to, before the step */
#define NO_SQ 127

#define G_END 0                         /* the end of the piece list */
#define G_SQ 4                          /* SQUARES(b) */
#define G_EP 8
#define G_MOVES 12
#define G_AT 16                         /* EDX, while a ray is walked with it */
#define G_SIZE 20

        /* The piece in EAX is an enemy: the move just stored stays. EAX = 0 or 4. */
        .macro  KEEP
        btl     %eax, %ebp
        sbbl    %eax, %eax
        andl    $4, %eax
        addl    %eax, %edi
        .endm

        /* A capture by one step, if there is one to make. */
        .macro  TAKE step, flags=0
        leal    TO(\step)+\flags(%ecx), %ebx
        movl    4*(\step)(%edx), %eax
        movl    %ebx, (%edi)
        KEEP
        .endm

        .macro  ENTER
        pushl   %ebp
        pushl   %edi
        pushl   %esi
        pushl   %ebx
        subl    $G_SIZE, %esp
        movl    B_SIDE(%eax), %ecx
        movl    B_EP(%eax), %ebx
        movl    %edx, %edi
        movl    %edx, G_MOVES(%esp)
        movl    B_PCOUNT(%eax,%ecx,4), %edx
        movl    .Lenemy(,%ecx,4), %ebp
        shll    $6, %ecx
        movl    %ebx, G_EP(%esp)
        leal    B_PLIST(%eax,%ecx), %esi
        addl    $B_SQ, %eax
        leal    (%esi,%edx,4), %edx
        movl    %eax, G_SQ(%esp)
        movl    %edx, G_END(%esp)
        .endm

        .macro  LEAVE_
        movl    %edi, %eax
        subl    G_MOVES(%esp), %eax
        addl    $G_SIZE, %esp
        popl    %ebx
        sarl    $2, %eax
        popl    %esi
        popl    %edi
        popl    %ebp
        ret
        .endm

        /* On to the next piece. The entry behind the list is read, but not used. */
        .macro  NEXT table, done, flags
        movl    G_SQ(%esp), %ebx
        movl    (%esi), %ecx
        cmpl    G_END(%esp), %esi
        leal    (%ebx,%ecx,4), %edx
        je      \done
        movl    (%ebx,%ecx,4), %eax
        movl    %ecx, %ebx
        shll    $7, %ecx
        addl    $4, %esi
        leal    \flags(%ecx,%ebx), %ecx
        jmp     *\table(,%eax,4)
        .endm

        .section .rodata
        .p2align 4
.Lenemy: .long 0x7e00, 0x007e

/*
 * int gen_captures_p6(const Board *b [EAX], u32 *moves [EDX]): captures, en passant and queen promotions, kind after
 * kind. ESI holds the slots of the kind's pieces that are still to come.
 */
#define C_LIST 0                        /* the side's piece list */
#define C_SQ 4                          /* SQUARES(b) */
#define C_EP 8
#define C_MOVES 12
#define C_SLOTS 16                      /* the side's half of Board.slots */
#define C_KING 20
#define C_SIZE 24

        /* The pieces of a kind, if there are any. */
        .macro  KIND_ kind, none
        movl    C_SLOTS(%esp), %eax
        movl    4*(\kind)(%eax), %esi
        testl   %esi, %esi
        je      \none
        .endm

        /* The piece on square ECX. */
        .macro  ONSQUARE
        movl    C_SQ(%esp), %ebx
        leal    (%ebx,%ecx,4), %edx
        movl    %ecx, %ebx
        shll    $7, %ecx
        leal    CAPTURE(%ecx,%ebx), %ecx
        .endm

        /* The piece in the lowest slot of ESI, which leaves the set. */
        .macro  PIECE
        bsfl    %esi, %ecx
        movl    C_LIST(%esp), %eax
        leal    -1(%esi), %ebx
        movl    (%eax,%ecx,4), %ecx
        andl    %ebx, %esi
        ONSQUARE
        .endm

        .macro  MORE loop
        testl   %esi, %esi
        jne     \loop
        .endm

        /* The capture at a ray's end, if any; out of line, as is the walk beyond two squares (CAPFAR). */
        .macro  CAPRAY step, tag
        movl    4*(\step)(%edx), %eax
        testl   %eax, %eax
        cmovel  8*(\step)(%edx), %eax
        testl   %eax, %eax
        je      .Lcfar\tag
        btl     %eax, %ebp
        jc      .Lctake\tag
.Lcray\tag:
        .endm

        .macro  CAPFAR step, tag
.Lctake\tag:
        cmpl    $1, 4*(\step)(%edx)             /* the second square, if the first is empty */
        sbbl    %eax, %eax
        andl    $TO(\step), %eax
        leal    TO(\step)(%ecx,%eax), %eax
        movl    %eax, (%edi)
        addl    $4, %edi
        jmp     .Lcray\tag
.Lcfar\tag:
        leal    12*(\step)(%edx), %ebx
1:      movl    (%ebx), %eax
        addl    $4*(\step), %ebx
        testl   %eax, %eax
        je      1b
        subl    %edx, %ebx
        shll    $5, %ebx                        /* four bytes a square, 128 in the move */
        leal    TO(-(\step))(%ecx,%ebx), %ebx
        movl    %ebx, (%edi)
        KEEP
        jmp     .Lcray\tag
        .endm

        .text
        .p2align 4
        .globl  SYM(gen_captures_p6)
SYM(gen_captures_p6):
        pushl   %ebp
        pushl   %edi
        pushl   %esi
        pushl   %ebx
        subl    $C_SIZE, %esp
        movl    B_SIDE(%eax), %ecx
        movl    B_EP(%eax), %ebx
        movl    %edx, %edi
        movl    %edx, C_MOVES(%esp)
        movl    .Lenemy(,%ecx,4), %ebp
        movl    B_KING(%eax,%ecx,4), %edx
        movl    %ebx, C_EP(%esp)
        shll    $5, %ecx
        movl    %edx, C_KING(%esp)
        leal    B_SLOTS(%eax,%ecx), %ebx
        leal    B_PLIST(%eax,%ecx,2), %edx
        movl    %ebx, C_SLOTS(%esp)
        addl    $B_SQ, %eax
        movl    %edx, C_LIST(%esp)
        movl    %eax, C_SQ(%esp)
        movl    4*PAWN(%ebx), %esi
        testl   %esi, %esi
        je      .Lcap_knights
        testl   $2, %ebp                        /* a white pawn is an enemy */
        jne     .Lcap_bp
        .p2align 4
.Lcap_wp:
        PIECE
        xorl    %ebx, %ebx
        cmpl    $CAPTURE+FROM(0x60), %ecx
        jae     .Lcap_wp_last
        PUT     15, %edx, %ebx
        PUT     17, %edx, %ebx
        testl   %ebp, %ebx
        jne     .Lcap_wp_take
.Lcap_wp_ep:
        cmpl    $NO_SQ, C_EP(%esp)
        jne     .Lcap_wp_ep2
.Lcap_wp_more:
        MORE    .Lcap_wp
.Lcap_knights:
        KIND_   KNIGHT, .Lcap_bishops
        .p2align 4
.Lcap_n:
        PIECE
        xorl    %ebx, %ebx
        PUT     33, %edx, %ebx
        PUT     31, %edx, %ebx
        PUT     18, %edx, %ebx
        PUT     14, %edx, %ebx
        PUT     -14, %edx, %ebx
        PUT     -18, %edx, %ebx
        PUT     -31, %edx, %ebx
        PUT     -33, %edx, %ebx
        testl   %ebp, %ebx
        jne     .Lcap_n_take
.Lcap_n_more:
        MORE    .Lcap_n
.Lcap_bishops:
        KIND_   BISHOP, .Lcap_rooks
        .p2align 4
.Lcap_b:
        PIECE
        CAPRAY  15, 1
        CAPRAY  17, 2
        CAPRAY  -15, 3
        CAPRAY  -17, 4
        MORE    .Lcap_b
.Lcap_rooks:
        KIND_   ROOK, .Lcap_queens
        .p2align 4
.Lcap_r:
        PIECE
        CAPRAY  1, 5
        CAPRAY  -1, 6
        CAPRAY  16, 7
        CAPRAY  -16, 8
        MORE    .Lcap_r
.Lcap_queens:
        KIND_   QUEEN, .Lcap_king
        .p2align 4
.Lcap_q:                                        /* the lines, then the diagonals in another order than a bishop's */
        PIECE
        CAPRAY  1, 9
        CAPRAY  -1, 10
        CAPRAY  16, 11
        CAPRAY  -16, 12
        CAPRAY  15, 13
        CAPRAY  -15, 14
        CAPRAY  17, 15
        CAPRAY  -17, 16
        MORE    .Lcap_q
.Lcap_king:
        movl    C_KING(%esp), %ecx
        ONSQUARE
        xorl    %ebx, %ebx
        PUT     1, %edx, %ebx
        PUT     -1, %edx, %ebx
        PUT     16, %edx, %ebx
        PUT     -16, %edx, %ebx
        PUT     15, %edx, %ebx
        PUT     -15, %edx, %ebx
        PUT     17, %edx, %ebx
        PUT     -17, %edx, %ebx
        testl   %ebp, %ebx
        jne     .Lcap_k_take
.Lcap_done:
        movl    %edi, %eax
        subl    C_MOVES(%esp), %eax
        addl    $C_SIZE, %esp
        popl    %ebx
        sarl    $2, %eax
        popl    %esi
        popl    %edi
        popl    %ebp
        ret
        .p2align 4
.Lcap_bp:
        PIECE
        xorl    %ebx, %ebx
        cmpl    $CAPTURE+FROM(0x20), %ecx
        jb      .Lcap_bp_last
        PUT     -17, %edx, %ebx
        PUT     -15, %edx, %ebx
        testl   %ebp, %ebx
        jne     .Lcap_bp_take
.Lcap_bp_ep:
        cmpl    $NO_SQ, C_EP(%esp)
        jne     .Lcap_bp_ep2
.Lcap_bp_more:
        MORE    .Lcap_bp
        jmp     .Lcap_knights

.Lcap_wp_take:
        TAKE    15
        TAKE    17
        jmp     .Lcap_wp_ep
.Lcap_bp_take:
        TAKE    -17
        TAKE    -15
        jmp     .Lcap_bp_ep
.Lcap_n_take:
        TAKE    33
        TAKE    31
        TAKE    18
        TAKE    14
        TAKE    -14
        TAKE    -18
        TAKE    -31
        TAKE    -33
        jmp     .Lcap_n_more
.Lcap_k_take:
        TAKE    1
        TAKE    -1
        TAKE    16
        TAKE    -16
        TAKE    15
        TAKE    -15
        TAKE    17
        TAKE    -17
        jmp     .Lcap_done
        /* En passant: 15 or 17 away, 225 or 289 when squared. */
        .macro  CAPEP more
        movl    %ecx, %eax
        movl    C_EP(%esp), %ebx
        andl    $127, %eax
        subl    %eax, %ebx
        movl    %ebx, %eax
        imull   %ebx, %eax
        subl    $225, %eax
        shll    $7, %ebx
        testl   $~64, %eax
        jne     \more
        leal    EP(%ecx,%ebx), %ebx
        movl    %ebx, (%edi)
        addl    $4, %edi
        jmp     \more
        .endm
.Lcap_wp_ep2:
        CAPEP   .Lcap_wp_more
.Lcap_bp_ep2:
        CAPEP   .Lcap_bp_more
.Lcap_wp_last:
        cmpl    $1, 64(%edx)                    /* the square ahead is empty */
        sbbl    %eax, %eax
        leal    TO(16)+PROMOTE(QUEEN)-CAPTURE(%ecx), %ebx
        andl    $4, %eax
        movl    %ebx, (%edi)
        addl    %eax, %edi
        TAKE    15, PROMOTE(QUEEN)
        TAKE    17, PROMOTE(QUEEN)
        jmp     .Lcap_wp_more
.Lcap_bp_last:
        cmpl    $1, -64(%edx)
        sbbl    %eax, %eax
        leal    TO(-16)+PROMOTE(QUEEN)-CAPTURE(%ecx), %ebx
        andl    $4, %eax
        movl    %ebx, (%edi)
        addl    %eax, %edi
        TAKE    -17, PROMOTE(QUEEN)
        TAKE    -15, PROMOTE(QUEEN)
        jmp     .Lcap_bp_more
        CAPFAR  15, 1
        CAPFAR  17, 2
        CAPFAR  -15, 3
        CAPFAR  -17, 4
        CAPFAR  1, 5
        CAPFAR  -1, 6
        CAPFAR  16, 7
        CAPFAR  -16, 8
        CAPFAR  1, 9
        CAPFAR  -1, 10
        CAPFAR  16, 11
        CAPFAR  -16, 12
        CAPFAR  15, 13
        CAPFAR  -15, 14
        CAPFAR  17, 15
        CAPFAR  -17, 16

/* int generate_p6(const Board *b [EAX], u32 *moves [EDX]): every move but castling. */
        .section .rodata
        .p2align 5
.Lgen:  .long 0, .Lgen_wp, .Lgen_n, .Lgen_b, .Lgen_r, .Lgen_q, .Lgen_k, 0
        .long 0, .Lgen_bp, .Lgen_n, .Lgen_b, .Lgen_r, .Lgen_q, .Lgen_k, 0
.Lflag: .long 0                                 /* F_CAPTURE, if the piece there is one; OFF is no move at all */
        .rept 23
        .long CAPTURE
        .endr

        .macro  GENNEXT
        NEXT    .Lgen, .Lgen_done, 0
        .endm

        /* One step of a knight or a king: onto an empty square (its bit is in EBP here, too) or an enemy. */
        .macro  STEP step
        movl    4*(\step)(%edx), %eax
        leal    TO(\step)(%ecx), %ebx
        addl    .Lflag(,%eax,4), %ebx
        movl    %ebx, (%edi)
        KEEP
        .endm

        /* A ray: a move for every empty square, and the capture at its end. */
        .macro  WALK step
        movl    4*(\step)(%edx), %eax
        leal    TO(\step)(%ecx), %ebx
        testl   %eax, %eax
        jne     2f
1:      addl    $4*(\step), %edx
        movl    %ebx, (%edi)
        movl    4*(\step)(%edx), %eax
        addl    $4, %edi
        addl    $TO(\step), %ebx
        testl   %eax, %eax
        je      1b
        movl    G_AT(%esp), %edx
2:      addl    $CAPTURE, %ebx
        movl    %ebx, (%edi)
        KEEP
        .endm

        .text
        .p2align 4
        .globl  SYM(generate_p6)
SYM(generate_p6):
        ENTER
        GENNEXT
        .p2align 4
.Lgen_wp:
        cmpl    $FROM(0x60), %ecx
        jae     .Lgen_wp_last
        movl    64(%edx), %eax                  /* one step, and from the second rank two */
        leal    TO(16)(%ecx), %ebx
        cmpl    $1, %eax
        movl    %ebx, (%edi)
        sbbl    %ebx, %ebx
        andl    $4, %ebx
        addl    %ebx, %edi
        cmpl    $FROM(0x20), %ecx
        jae     1f
        orl     128(%edx), %eax
        leal    TO(32)+DOUBLE(%ecx), %ebx
        cmpl    $1, %eax
        movl    %ebx, (%edi)
        sbbl    %ebx, %ebx
        andl    $4, %ebx
        addl    %ebx, %edi
1:      xorl    %ebx, %ebx
        PUT     15, %edx, %ebx
        PUT     17, %edx, %ebx
        testl   %ebp, %ebx
        jne     .Lgen_wp_take
.Lgen_wp_ep:
        cmpl    $NO_SQ, G_EP(%esp)
        jne     .Lgen_ep
        GENNEXT
        .p2align 4
.Lgen_bp:
        cmpl    $FROM(0x20), %ecx
        jb      .Lgen_bp_last
        movl    -64(%edx), %eax
        leal    TO(-16)(%ecx), %ebx
        cmpl    $1, %eax
        movl    %ebx, (%edi)
        sbbl    %ebx, %ebx
        andl    $4, %ebx
        addl    %ebx, %edi
        cmpl    $FROM(0x60), %ecx
        jb      1f
        orl     -128(%edx), %eax
        leal    TO(-32)+DOUBLE(%ecx), %ebx
        cmpl    $1, %eax
        movl    %ebx, (%edi)
        sbbl    %ebx, %ebx
        andl    $4, %ebx
        addl    %ebx, %edi
1:      xorl    %ebx, %ebx
        PUT     -17, %edx, %ebx
        PUT     -15, %edx, %ebx
        testl   %ebp, %ebx
        jne     .Lgen_bp_take
.Lgen_bp_ep:
        cmpl    $NO_SQ, G_EP(%esp)
        jne     .Lgen_ep
.Lgen_next:
        GENNEXT
        .p2align 4
.Lgen_n:
        orl     $1, %ebp
        STEP    33
        STEP    31
        STEP    18
        STEP    14
        STEP    -14
        STEP    -18
        STEP    -31
        STEP    -33
        andl    $~1, %ebp
        GENNEXT
        .p2align 4
.Lgen_k:
        orl     $1, %ebp
        STEP    1
        STEP    -1
        STEP    16
        STEP    -16
        STEP    15
        STEP    -15
        STEP    17
        STEP    -17
        andl    $~1, %ebp
        GENNEXT
        .p2align 4
.Lgen_b:
        movl    %edx, G_AT(%esp)
        WALK    15
        WALK    17
        WALK    -15
        WALK    -17
        GENNEXT
        .p2align 4
.Lgen_r:
        movl    %edx, G_AT(%esp)
        WALK    1
        WALK    -1
        WALK    16
        WALK    -16
        GENNEXT
        .p2align 4
.Lgen_q:
        movl    %edx, G_AT(%esp)
        WALK    1
        WALK    -1
        WALK    16
        WALK    -16
        WALK    15
        WALK    -15
        WALK    17
        WALK    -17
        GENNEXT
.Lgen_done:
        LEAVE_

        /* A pawn's step onto the last rank: four moves, the queen first. */
        .macro  LAST4 step, flags
        leal    TO(\step)+\flags+PROMOTE(QUEEN)(%ecx), %ebx
        movl    %ebx, (%edi)
        subl    $PROMOTE(1), %ebx
        movl    %ebx, 4(%edi)
        subl    $PROMOTE(1), %ebx
        movl    %ebx, 8(%edi)
        subl    $PROMOTE(1), %ebx
        movl    %ebx, 12(%edi)
        addl    $16, %edi
        .endm

        .macro  LASTRANK ahead, first, second
        cmpl    $0, 4*(\ahead)(%edx)
        jne     1f
        LAST4   \ahead, 0
1:      movl    4*(\first)(%edx), %eax
        btl     %eax, %ebp
        jnc     2f
        LAST4   \first, CAPTURE
2:      movl    4*(\second)(%edx), %eax
        btl     %eax, %ebp
        jnc     3f
        LAST4   \second, CAPTURE
3:      jmp     .Lgen_next
        .endm

.Lgen_wp_last:
        LASTRANK 16, 15, 17
.Lgen_bp_last:
        LASTRANK -16, -17, -15
.Lgen_wp_take:
        TAKE    15, CAPTURE
        TAKE    17, CAPTURE
        jmp     .Lgen_wp_ep
.Lgen_bp_take:
        TAKE    -17, CAPTURE
        TAKE    -15, CAPTURE
        jmp     .Lgen_bp_ep
.Lgen_ep:                                       /* en passant: 15 or 17 away, 225 or 289 when squared */
        movl    %ecx, %eax
        movl    G_EP(%esp), %ebx
        andl    $127, %eax
        subl    %eax, %ebx
        movl    %ebx, %eax
        imull   %ebx, %eax
        subl    $225, %eax
        shll    $7, %ebx
        testl   $~64, %eax
        jne     .Lgen_next
        leal    CAPTURE+EP(%ecx,%ebx), %ebx
        movl    %ebx, (%edi)
        addl    $4, %edi
        jmp     .Lgen_next
#endif

#ifndef _WIN32
        .section .note.GNU-stack, "", @progbits
#endif
