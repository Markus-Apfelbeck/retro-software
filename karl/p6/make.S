/*
 * make.S -- Karl on the Pentium Pro: make_move() and unmake_move() of c/board.c. The C is the specification.
 *
 * The moves nearly every node makes, a piece going to an empty square or taking what stands there, are done here;
 * promotions, castling, en passant and a pawn's double step (one in twenty or so) go on to the C. The state that the
 * undo record keeps is read once, stored there, changed in registers and stored back; the C's compiler reads and
 * writes most of it several times. Conventions and rules: p6.h. Our own code, MIT licence.
 */
#include "p6.h"

#if defined(KARL_ASM_MAKE)

#define CAPTURE (1 << 17)
#define SPECIAL ((7 << 14) | (2 << 17) | (4 << 17) | (8 << 17))     /* promotion, en passant, castling, double step */
#define NO_SQ 127
#define PS(x) SYM(piece_sq)+(x)         /* PieceSquare: two halves of the key, the middle game's and the end game's value */

        .text
/*
 * void make_move_p6(Board *b [EAX], u32 m [EDX])
 *
 * ESI  the board       EBX  from, then the offset of its record in piece_sq[]
 * EDI  the undo record EBP  to, likewise
 */
        .p2align 4
        .globl  SYM(make_move_p6)
SYM(make_move_p6):
        testl   $SPECIAL, %edx
        jne     .Lmake_c
        pushl   %ebx
        pushl   %esi
        movl    B_PLY(%eax), %ecx
        pushl   %edi
        pushl   %ebp
        movl    %eax, %esi
        movl    %edx, %ebx
        movl    %ecx, %edi
        movl    %edx, %ebp
        shll    $4, %edi
        shrl    $7, %ebp
        subl    %ecx, %edi                      /* 15 times ply, and 4 from the address: 60 bytes a record */
        andl    $127, %ebx
        leal    B_HIST(%esi,%edi,4), %edi
        andl    $127, %ebp
        incl    %ecx
        movl    %edx, U_MOVE(%edi)
        movl    %ecx, B_PLY(%esi)
        testl   $CAPTURE, %edx
        movl    $0, U_CAPTURED(%edi)
        jne     .Lmake_take
.Lmake_go:
        movl    B_SQ(%esi,%ebx,4), %eax         /* the lists and the squares */
        movl    B_PIDX(%esi,%ebx,4), %ecx
        movl    %eax, %edx
        pushl   %eax
        andl    $8, %edx
        movl    %eax, B_SQ(%esi,%ebp,4)
        leal    (%ecx,%edx,2), %edx
        movl    %ecx, B_PIDX(%esi,%ebp,4)
        xorl    %ecx, %ecx
        movl    %ebp, B_PLIST(%esi,%edx,4)
        movl    %ecx, B_SQ(%esi,%ebx,4)

        shll    $7, %eax                        /* the records of the piece on both squares */
        movl    B_KEY(%esi), %ecx
        addl    %eax, %ebx
        addl    %eax, %ebp
        shll    $4, %ebx
        movl    B_KEY+4(%esi), %edx
        shll    $4, %ebp
        movl    %ecx, U_KEY(%edi)
        movl    %edx, U_KEY+4(%edi)
        xorl    PS(0)(%ebx), %ecx
        xorl    PS(4)(%ebx), %edx
        xorl    PS(0)(%ebp), %ecx
        xorl    PS(4)(%ebp), %edx
        xorl    SYM(z_side_lo), %ecx
        xorl    SYM(z_side_hi), %edx
        movl    %ecx, B_KEY(%esi)
        movl    %edx, B_KEY+4(%esi)

#ifndef KARL_NET
        movl    B_PSQ(%esi), %ecx
        movl    B_PSQ+4(%esi), %edx
        movl    %ecx, U_PSQ(%edi)
        movl    %edx, U_PSQ+4(%edi)
        addl    PS(8)(%ebp), %ecx
        addl    PS(12)(%ebp), %edx
        subl    PS(8)(%ebx), %ecx
        subl    PS(12)(%ebx), %edx
        movl    %ecx, B_PSQ(%esi)
        movl    %edx, B_PSQ+4(%esi)
#endif

#ifndef KARL_NET
        movl    B_PHASE(%esi), %ecx
        movl    B_PKEY(%esi), %edx
        movl    %ecx, U_PHASE(%edi)
        movl    %edx, U_PKEY(%edi)
        movl    B_PKEY+4(%esi), %ecx
        movl    B_ROOKF(%esi), %edx
        movl    %ecx, U_PKEY+4(%edi)
        movl    %edx, U_ROOKF(%edi)
        movl    B_ROOKF+4(%esi), %ecx
#else
        movl    B_PHASE(%esi), %ecx
#endif
        movl    B_FIFTY(%esi), %edx
#ifndef KARL_NET
        movl    %ecx, U_ROOKF+4(%edi)
#else
        movl    %ecx, U_PHASE(%edi)
#endif
        movl    %edx, U_FIFTY(%edi)
        incl    %edx
        movl    B_EP(%esi), %ecx
        movl    %edx, B_FIFTY(%esi)
        movl    B_CASTLE(%esi), %edx
        movl    %ecx, U_EP(%edi)
        movl    %edx, U_CASTLE(%edi)
        cmpl    $NO_SQ, %ecx
        jne     .Lmake_ep
.Lmake_no_ep:
        testl   %edx, %edx
        jne     .Lmake_castle
.Lmake_no_castle:
        movl    B_SIDE(%esi), %ecx
        popl    %eax                            /* the piece */
        movl    B_FULLMOVE(%esi), %edx
        addl    %ecx, %edx
        xorl    $1, %ecx
        movl    %edx, B_FULLMOVE(%esi)
        andl    $7, %eax
        movl    %ecx, B_SIDE(%esi)
        cmpl    $PAWN, %eax
        je      .Lmake_pawn
#ifndef KARL_NET
        cmpl    $ROOK, %eax
        je      .Lmake_rook
#endif
        cmpl    $KING, %eax
        je      .Lmake_king
.Lmake_kind:
        movl    U_CAPTURED(%edi), %eax
        testl   %eax, %eax
        jne     .Lmake_taken
.Lmake_done:
        popl    %ebp
        popl    %edi
        popl    %esi
        popl    %ebx
        ret

.Lmake_pawn:
#ifndef KARL_NET
        movl    B_PKEY(%esi), %ecx
        movl    B_PKEY+4(%esi), %edx
        xorl    PS(0)(%ebx), %ecx
        xorl    PS(4)(%ebx), %edx
        xorl    PS(0)(%ebp), %ecx
        xorl    PS(4)(%ebp), %edx
        movl    %ecx, B_PKEY(%esi)
        movl    %edx, B_PKEY+4(%esi)
#endif
        xorl    %ecx, %ecx
        movl    %ecx, B_FIFTY(%esi)
        jmp     .Lmake_kind
#ifndef KARL_NET
.Lmake_rook:                                    /* four bits a file; the side to move has changed already */
        movl    B_SIDE(%esi), %edx
        movl    %ebx, %ecx
        shrl    $2, %ecx                        /* 16 bytes a square: four times the file */
        movl    $1, %eax
        xorl    $1, %edx
        andl    $28, %ecx
        shll    %cl, %eax
        movl    B_ROOKF(%esi,%edx,4), %ebx
        movl    %ebp, %ecx
        subl    %eax, %ebx
        shrl    $2, %ecx
        movl    $1, %eax
        andl    $28, %ecx
        shll    %cl, %eax
        addl    %eax, %ebx
        movl    %ebx, B_ROOKF(%esi,%edx,4)
        jmp     .Lmake_kind
#endif
.Lmake_king:
        movl    U_MOVE(%edi), %ecx
        movl    B_SIDE(%esi), %edx
        shrl    $7, %ecx
        xorl    $1, %edx
        andl    $127, %ecx
        movl    %ecx, B_KING(%esi,%edx,4)
        jmp     .Lmake_kind

/* The piece taken leaves its list: the list's last entry takes its place. */
        .p2align 4
.Lmake_take:
        movl    B_SQ(%esi,%ebp,4), %eax
        movl    B_PIDX(%esi,%ebp,4), %ecx
        movl    %eax, U_CAPTURED(%edi)
        movl    %ecx, U_CAPSLOT(%edi)
        pushl   %ebx
        pushl   %edi
        movl    B_SLOTS(%esi,%eax,4), %ebx      /* its slot leaves its kind */
        xorl    %edi, %edi
        btcl    %ecx, %ebx
        movl    %ebx, B_SLOTS(%esi,%eax,4)
        shrl    $3, %eax                        /* its side */
        btsl    %ecx, %edi
        movl    B_PCOUNT(%esi,%eax,4), %edx
        decl    %edx
        movl    %edx, B_PCOUNT(%esi,%eax,4)
        btcl    %edx, %edi                      /* the slot and the last one, or nothing if they are the same */
        shll    $4, %eax
        addl    %eax, %edx
        addl    %ecx, %eax
        movl    B_PLIST(%esi,%edx,4), %ebx
        movl    B_SQ(%esi,%ebx,4), %edx         /* the last entry's piece changes its slot */
        movl    %ebx, B_PLIST(%esi,%eax,4)
        movl    %ecx, B_PIDX(%esi,%ebx,4)
        xorl    B_SLOTS(%esi,%edx,4), %edi
        movl    %edi, B_SLOTS(%esi,%edx,4)
        popl    %edi
        popl    %ebx
        jmp     .Lmake_go
/* And its share of the sums, the keys and the counts. */
        .p2align 4
.Lmake_taken:
        movl    U_MOVE(%edi), %ecx
        movl    %eax, %edx
        shrl    $3, %ecx                        /* 16 times the square */
        shll    $11, %edx
        andl    $127 << 4, %ecx
        movl    SYM(phase_weight_of)(,%eax,4), %ebp
        leal    (%ecx,%edx), %ebx
        movl    B_KEY(%esi), %ecx
        movl    B_KEY+4(%esi), %edx
        xorl    PS(0)(%ebx), %ecx
        xorl    PS(4)(%ebx), %edx
        movl    %ecx, B_KEY(%esi)
        movl    %edx, B_KEY+4(%esi)
#ifndef KARL_NET
        movl    B_PSQ(%esi), %ecx
        movl    B_PSQ+4(%esi), %edx
        subl    PS(8)(%ebx), %ecx
        subl    PS(12)(%ebx), %edx
        movl    %ecx, B_PSQ(%esi)
        movl    %edx, B_PSQ+4(%esi)
#endif
        movl    B_PHASE(%esi), %ecx
        movl    B_COUNT(%esi,%eax,4), %edx
        subl    %ebp, %ecx
        decl    %edx
        movl    %ecx, B_PHASE(%esi)
        movl    %edx, B_COUNT(%esi,%eax,4)
        xorl    %ecx, %ecx
        movl    %eax, %edx
        movl    %ecx, B_FIFTY(%esi)
#ifndef KARL_NET
        andl    $7, %eax
        cmpl    $PAWN, %eax
        je      1f
        cmpl    $ROOK, %eax
        jne     .Lmake_done
        shrl    $3, %edx                        /* a rook: its file's count */
        movl    %ebx, %ecx
        shrl    $2, %ecx
        movl    $1, %eax
        andl    $28, %ecx
        shll    %cl, %eax
        movl    B_ROOKF(%esi,%edx,4), %ecx
        subl    %eax, %ecx
        movl    %ecx, B_ROOKF(%esi,%edx,4)
        jmp     .Lmake_done
1:      movl    B_PKEY(%esi), %ecx
        movl    B_PKEY+4(%esi), %edx
        xorl    PS(0)(%ebx), %ecx
        xorl    PS(4)(%ebx), %edx
        movl    %ecx, B_PKEY(%esi)
        movl    %edx, B_PKEY+4(%esi)
        jmp     .Lmake_done
#else
        jmp     .Lmake_done
#endif

/* The last move was a double step: its square leaves the key. */
.Lmake_ep:
        andl    $7, %ecx
        movl    B_KEY(%esi), %eax
        xorl    SYM(z_ep_lo)(,%ecx,4), %eax
        movl    %eax, B_KEY(%esi)
        movl    B_KEY+4(%esi), %eax
        xorl    SYM(z_ep_hi)(,%ecx,4), %eax
        movl    $NO_SQ, %ecx
        movl    %eax, B_KEY+4(%esi)
        movl    %ecx, B_EP(%esi)
        jmp     .Lmake_no_ep

/* Somebody may still castle (EDX): not after a move from or to a king's or a rook's first square. */
        .p2align 4
.Lmake_castle:
        movl    U_MOVE(%edi), %ecx
        movl    %edx, %eax
        pushl   %ebx
        movl    %ecx, %ebx
        shrl    $7, %ecx
        andl    $127, %ebx
        andl    $127, %ecx
        andl    SYM(castle_mask)(,%ebx,4), %eax
        popl    %ebx
        andl    SYM(castle_mask)(,%ecx,4), %eax
        cmpl    %edx, %eax
        je      .Lmake_no_castle
        movl    SYM(z_castle_lo)(,%edx,4), %ecx
        xorl    SYM(z_castle_lo)(,%eax,4), %ecx
        xorl    %ecx, B_KEY(%esi)
        movl    SYM(z_castle_hi)(,%edx,4), %ecx
        xorl    SYM(z_castle_hi)(,%eax,4), %ecx
        xorl    %ecx, B_KEY+4(%esi)
        movl    %eax, B_CASTLE(%esi)
        jmp     .Lmake_no_castle

.Lmake_c:
        pushl   %edx
        pushl   %eax
        call    SYM(make_move_c)
        addl    $8, %esp
        ret

/*
 * void unmake_move_p6(Board *b [EAX])
 *
 * ESI  the board       EBX  from
 * EDI  the undo record EBP  to
 */
        .p2align 4
        .globl  SYM(unmake_move_p6)
SYM(unmake_move_p6):
        movl    B_PLY(%eax), %ecx
        decl    %ecx
        movl    %ecx, %edx
        shll    $4, %edx
        subl    %ecx, %edx
        leal    B_HIST(%eax,%edx,4), %edx
        testl   $SPECIAL, U_MOVE(%edx)
        jne     .Lunmake_c
        pushl   %ebx
        pushl   %esi
        movl    U_MOVE(%edx), %ebx
        pushl   %edi
        pushl   %ebp
        movl    %eax, %esi
        movl    %ebx, %ebp
        movl    %ecx, B_PLY(%esi)
        shrl    $7, %ebp
        movl    B_SIDE(%esi), %ecx
        andl    $127, %ebx
        xorl    $1, %ecx
        andl    $127, %ebp
        movl    B_FULLMOVE(%esi), %eax
        movl    %edx, %edi
        subl    %ecx, %eax
        movl    %ecx, B_SIDE(%esi)
        movl    %eax, B_FULLMOVE(%esi)

        movl    B_SQ(%esi,%ebp,4), %eax         /* the piece goes back */
        movl    B_PIDX(%esi,%ebp,4), %edx
        shll    $4, %ecx
        movl    %eax, B_SQ(%esi,%ebx,4)
        movl    %edx, B_PIDX(%esi,%ebx,4)
        addl    %ecx, %edx
        movl    %ebx, B_PLIST(%esi,%edx,4)
        andl    $7, %eax
        movl    U_CAPTURED(%edi), %edx
        cmpl    $KING, %eax
        movl    %edx, B_SQ(%esi,%ebp,4)         /* the piece taken, or EMPTY */
        je      .Lunmake_king
.Lunmake_moved:
        testl   %edx, %edx
        jne     .Lunmake_take
.Lunmake_state:
#ifndef KARL_NET
        .irp    word, 0, 8, 16, 24, 32, 40
        movl    U_CASTLE+\word(%edi), %eax
        movl    U_CASTLE+4+\word(%edi), %ecx
        movl    %eax, B_CASTLE+\word(%esi)
        movl    %ecx, B_CASTLE+4+\word(%esi)
        .endr
#else                                           /* castle, ep, fifty and the key; the phase */
        .irp    word, 0, 8
        movl    U_CASTLE+\word(%edi), %eax
        movl    U_CASTLE+4+\word(%edi), %ecx
        movl    %eax, B_CASTLE+\word(%esi)
        movl    %ecx, B_CASTLE+4+\word(%esi)
        .endr
        movl    U_KEY+4(%edi), %eax
        movl    U_PHASE(%edi), %ecx
        movl    %eax, B_KEY+4(%esi)
        movl    %ecx, B_PHASE(%esi)
#endif
        popl    %ebp
        popl    %edi
        popl    %esi
        popl    %ebx
        ret
.Lunmake_king:
        shrl    $2, %ecx                        /* four times the side */
        movl    %ebx, B_KING(%esi,%ecx)
        jmp     .Lunmake_moved
        .p2align 4
.Lunmake_take:                                  /* back into its slot; what stood there goes back to the end */
        movl    B_COUNT(%esi,%edx,4), %eax
        incl    %eax
        movl    %eax, B_COUNT(%esi,%edx,4)
        movl    U_CAPSLOT(%edi), %ecx
        movl    B_SLOTS(%esi,%edx,4), %ebx
        pushl   %edi
        btcl    %ecx, %ebx
        xorl    %edi, %edi
        movl    %ebx, B_SLOTS(%esi,%edx,4)
        shrl    $3, %edx
        btsl    %ecx, %edi
        movl    B_PCOUNT(%esi,%edx,4), %eax
        btcl    %eax, %edi
        leal    1(%eax), %ebx
        movl    %ebx, B_PCOUNT(%esi,%edx,4)
        shll    $6, %edx
        leal    B_PLIST(%esi,%edx), %edx
        movl    (%edx,%ecx,4), %ebx             /* the slot is the end: writes that change nothing, */
        movl    %ebx, (%edx,%eax,4)
        movl    %eax, B_PIDX(%esi,%ebx,4)       /* but for the square's own slot, which comes last */
        movl    %ebp, (%edx,%ecx,4)
        movl    B_SQ(%esi,%ebx,4), %edx         /* the piece that goes back to the end */
        movl    %ecx, B_PIDX(%esi,%ebp,4)
        xorl    B_SLOTS(%esi,%edx,4), %edi
        movl    %edi, B_SLOTS(%esi,%edx,4)
        popl    %edi
        jmp     .Lunmake_state
.Lunmake_c:
        pushl   %eax
        call    SYM(unmake_move_c)
        popl    %eax
        ret
#endif

#ifndef _WIN32
        .section .note.GNU-stack, "", @progbits
#endif
