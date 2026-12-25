/*
 * qsearch.S -- Karl on the Pentium Pro: a node of the quiescence search, with its probe of the hash table and its store,
 * and the legality of a move out of check. Twins of qsearch_c(), qsearch_move() and tt_store_q() (c/search.c, c/tt.c)
 * and of legal_not_in_check_c() (c/movegen.c), which are the specification.
 *
 * A node of the quiescence is a chain of small questions, and most of its time went into three things:
 *   - the wait for the table's entry. tt_touch() (c/tt.h) asks for it before the network's step;
 *   - the caller's registers: half the nodes end at the standing pat. The node saves registers only after it;
 *   - the order of the captures. One loop without a branch writes the keys and finds the first capture on the way. The
 *     key then says all that is asked of a capture later: whether it is a promotion or the table's move, its victim for
 *     the delta pruning, and whether the capturing piece is worth more than the victim.
 *
 * Only for the options that Karl plays with (search.c asks before it calls); other options run the C.
 * Conventions and rules: p6.h. Our own code, MIT licence.
 */
#include "p6.h"
#include "config.h"

#if defined(KARL_ASM_LEGAL)
#define EP_MOVE (2 << 17)

/*
 * int legal_not_in_check_p6(Board *b [EAX], u32 m [EDX])
 *
 * The common answers first: the piece does not stand on a line with its king, or it stays on that line.
 */
        .text
        .p2align 4
        .globl  SYM(legal_not_in_check_p6)
SYM(legal_not_in_check_p6):
        pushl   %ebx
        pushl   %esi
        movl    B_SIDE(%eax), %ecx
        movl    %edx, %ebx
        movl    B_KING(%eax,%ecx,4), %esi
        andl    $127, %ebx                      /* from */
        movl    %ebx, %ecx
        subl    %esi, %ecx
        je      .Lln_king
        testl   $EP_MOVE, %edx
        jne     .Lln_make
        movsbl  SYM(dir_between)+119(%ecx), %ecx
        testl   %ecx, %ecx
        jne     .Lln_line
.Lln_yes:
        popl    %esi
        movl    $1, %eax
        popl    %ebx
        ret

        .p2align 4
.Lln_line:                                      /* ECX the step from the king ESI to the piece on EBX */
        shrl    $7, %edx
        andl    $127, %edx
        subl    %esi, %edx
        movsbl  SYM(dir_between)+119(%edx), %edx
        cmpl    %ecx, %edx
        je      .Lln_yes
1:      addl    %ecx, %esi                      /* anything between them? */
        cmpl    %ebx, %esi
        je      2f
        cmpl    $0, B_SQ(%eax,%esi,4)
        je      1b
        jmp     .Lln_yes
2:      addl    %ecx, %ebx                      /* the first piece behind; the margin ends the way */
        movl    B_SQ(%eax,%ebx,4), %edx
        testl   %edx, %edx
        je      2b
        movl    B_SIDE(%eax), %eax
        movl    %edx, %ebx
        xorl    $1, %eax
        shrl    $3, %ebx
        cmpl    %eax, %ebx
        jne     .Lln_yes
        andl    $7, %edx                        /* the enemy's: does it attack along this line? */
        movl    $BISHOP, %eax
        movl    $ROOK, %ebx
        testl   $1, %ecx                        /* 15 and 17 are odd, and so is 1 */
        cmovel  %ebx, %eax
        cmpl    $1, %ecx
        cmovel  %ebx, %eax
        cmpl    $-1, %ecx
        cmovel  %ebx, %eax
        cmpl    $QUEEN, %edx
        je      .Lln_no
        cmpl    %eax, %edx
        jne     .Lln_yes
.Lln_no:
        popl    %esi
        xorl    %eax, %eax
        popl    %ebx
        ret

.Lln_king:                                      /* the C lifts the king first; that matters only to a king in check */
        movl    B_SIDE(%eax), %ecx
        shrl    $7, %edx
        popl    %esi
        xorl    $1, %ecx
        andl    $127, %edx
        popl    %ebx
        call    SYM(attacked_p6)
        xorl    $1, %eax
        ret

.Lln_make:                                      /* en passant: two pawns leave the rank */
        pushl   %edx
        pushl   %eax
        call    SYM(legal_by_make)
        addl    $8, %esp
        popl    %esi
        popl    %ebx
        ret
#endif

#if defined(KARL_ASM_QSEARCH)
#ifdef KARL_NET
#define EVALUATE SYM(net_out_p6)
#else
#define EVALUATE SYM(evaluate_p6)
#endif
/* With KARL_QTRACE (tests/qtrace.sh) every node goes through a C function that writes it down. */
#ifdef KARL_QTRACE
#define CHILD SYM(qsearch_traced)
#else
#define CHILD SYM(qsearch_p6)
#endif

#define CAPTURE_MOVE (1 << 17)
#define PROMOTION (7 << 14)

/* c/tt.h; search.c checks these and the constants below. */
#define TT_ENTRY_LOG 5                  /* two entries of 16 bytes */
#define E_CHECK 0
#define E_MOVE 4
#define E_SCORE 8                       /* two halves: the score and the evaluation */
#define E_EVAL 10
#define E_DEPTH 12                      /* four bytes: depth, bound, age and the 0 of tt_touch() */
#define E_BOUND 13
#define E_AGE 14
#define E_PAD 15
#define UPPER 1
#define LOWER 2
#define EXACT 3
#define MATE_FROM 29000
#define LAST_PLY 126                    /* MAX_PLY - 2 */

/*
 * The frame. No position has more captures than 16 pieces in 8 directions. An entry of the order is a key above the
 * move's number from 1 on: 16 times the victim's place (the queen 1st, the pawn 5th) and the capturing piece's kind;
 * a promotion is below 16 and the table's move 0.
 */
#define Q_OUT 0                         /* arguments of what is called */
#define Q_ALPHA 12
#define Q_BETA 16
#define Q_PLY 20
#define Q_BEST 24
#define Q_EVAL 28
#define Q_ALPHA0 32
#define Q_TTMOVE 36
#define Q_BESTMOVE 40
#define Q_LEFT 44
#define Q_COUNT 48
#define Q_EBX 52
#define Q_ESI 56
#define Q_EDI 60
#define Q_EBP 64
#define Q_STAND 68
#define Q_MOVES 72                      /* the move with number 1 */
#define Q_ORDER (Q_MOVES + 512)
#define Q_FRAME (Q_ORDER + 512)
#define Q_CHECK (Q_FRAME + 4)           /* the fourth argument */
#define KEY(place, kind) ((((place) << 4) + (kind)) << 8)
#define USED 0x7fffffff

        .section .rodata
        .p2align 5
/* By piece code: what a victim and what a capturing piece adds to the key. An empty victim's square is en passant. */
.Lvictim: .long KEY(5,0), KEY(5,0), KEY(4,0), KEY(3,0), KEY(2,0), KEY(1,0), 0, 0
        .long KEY(5,0), KEY(5,0), KEY(4,0), KEY(3,0), KEY(2,0), KEY(1,0), 0, 0
.Lattacker: .long 0, KEY(0,1), KEY(0,2), KEY(0,3), KEY(0,4), KEY(0,5), KEY(0,6), 0
        .long 0, KEY(0,1), KEY(0,2), KEY(0,3), KEY(0,4), KEY(0,5), KEY(0,6), 0
/* By the victim's place: its value and the margin of the delta pruning. */
.Ldelta: .long 0, 900 + 200, 500 + 200, 330 + 200, 320 + 200, 100 + 200, 0, 0

        .text
/*
 * int qsearch_p6(int alpha [EAX], int beta [EDX], int ply [ECX], int check [stack])
 *
 * After the standing pat:
 * EBP  the board                 EBX  the move
 * ESI  alpha                     EDI  the capture's entry of the order
 */
        .p2align 4
        .globl  SYM(qsearch_p6)
SYM(qsearch_p6):
        subl    $Q_FRAME, %esp
        movl    %eax, Q_ALPHA(%esp)
        movl    SYM(nodes), %eax
        movl    %edx, Q_BETA(%esp)
        incl    %eax
        movl    %ecx, Q_PLY(%esp)
        movl    %eax, SYM(nodes)
        testl   $KARL_POLL-1, %eax
        je      .Lq_poll
.Lq_polled:
        movl    SYM(B), %edx
        cmpl    $0, SYM(stop)
        jne     .Lq_zero
        cmpl    SYM(seldepth), %ecx
        jg      .Lq_deeper
.Lq_depth:
        movl    B_PCOUNT(%edx), %eax
        addl    B_PCOUNT+4(%edx), %eax
        cmpl    $4, %eax
        jle     .Lq_few
.Lq_enough:
        cmpl    $LAST_PLY, %ecx
        jge     .Lq_last
        cmpl    $0, Q_CHECK(%esp)
        jne     .Lq_check
.Lq_quiet:
        movl    B_KEY(%edx), %eax
        andl    SYM(tt_mask), %eax
        movl    B_KEY+4(%edx), %ecx
        shll    $TT_ENTRY_LOG, %eax
        addl    SYM(tt_table), %eax
        cmpl    E_CHECK(%eax), %ecx
        je      .Lq_first
.Lq_second:
        cmpl    E_CHECK+16(%eax), %ecx
        je      .Lq_hit2
.Lq_miss:
        movl    %edx, %eax
        call    EVALUATE
        xorl    %ecx, %ecx
        movl    %eax, Q_EVAL(%esp)
        movl    %ecx, Q_TTMOVE(%esp)
.Lq_stand:                                      /* EAX the standing pat */
        cmpl    Q_BETA(%esp), %eax
        jge     .Lq_return
        movl    %esi, Q_ESI(%esp)
        movl    Q_ALPHA(%esp), %esi
        movl    %ebp, Q_EBP(%esp)
        movl    SYM(B), %ebp
        movl    %esi, Q_ALPHA0(%esp)
        cmpl    %esi, %eax
        movl    %eax, Q_STAND(%esp)
        cmovgl  %eax, %esi
        movl    %eax, Q_BEST(%esp)
        movl    %ebx, Q_EBX(%esp)
        movl    %ebp, %eax
        movl    %edi, Q_EDI(%esp)
        leal    Q_MOVES(%esp), %edx
        movl    $0, Q_BESTMOVE(%esp)
        call    SYM(gen_captures_p6)
        testl   %eax, %eax
        je      .Lq_store
        movl    %eax, Q_LEFT(%esp)
        movl    %eax, Q_COUNT(%esp)
        movl    %eax, %ebx
        movl    %esi, Q_ALPHA(%esp)
        movl    $USED, %edi
        xorl    %esi, %esi
        .p2align 4
.Lq_key:                                        /* ESI gathers the moves' bits, EDI is the least entry */
        movl    Q_MOVES-4(%esp,%ebx,4), %ecx
        movl    %ecx, %edx
        orl     %ecx, %esi
        shrl    $7, %ecx
        andl    $127, %edx
        andl    $127, %ecx
        movl    B_SQ(%ebp,%edx,4), %edx
        movl    B_SQ(%ebp,%ecx,4), %ecx
        movl    .Lattacker(,%edx,4), %eax
        addl    .Lvictim(,%ecx,4), %eax
        addl    %ebx, %eax
        cmpl    %edi, %eax
        movl    %eax, Q_ORDER-4(%esp,%ebx,4)
        cmovbl  %eax, %edi
        decl    %ebx
        jne     .Lq_key
        andl    $PROMOTION, %esi
        orl     Q_TTMOVE(%esp), %esi
        movl    Q_ALPHA(%esp), %esi
        jne     .Lq_special
.Lq_take:                                       /* the capture with the entry EDI */
        movl    %edi, %eax
        andl    $255, %eax
        cmpl    $KEY(1,0), %edi
        movl    Q_MOVES-4(%esp,%eax,4), %ebx
        movl    $USED, Q_ORDER-4(%esp,%eax,4)
        jb      .Lq_tried                       /* a promotion or the table's move */
        movl    %edi, %eax
        shrl    $12, %eax
        shrl    $8, %edi
        movl    .Ldelta(,%eax,4), %ecx
        addl    Q_STAND(%esp), %ecx
        andl    $15, %edi
        cmpl    %esi, %ecx
        jle     .Lq_store                       /* neither this victim nor a later one lifts the score to alpha */
        addl    %eax, %edi
        cmpl    $6, %edi                        /* the victim's kind is 6 less its place */
        jg      .Lq_exchange
.Lq_tried:
        movl    B_SIDE(%ebp), %ecx
        movl    %ebx, %edx
        andl    $127, %edx
        testl   $EP_MOVE, %ebx
        movl    B_KING(%ebp,%ecx,4), %ecx
        jne     .Lq_ask
        subl    %ecx, %edx
        je      .Lq_ask
        cmpb    $0, SYM(dir_between)+119(%edx)
        jne     .Lq_ask
.Lq_legal:
        movl    %ebp, %eax
        movl    %ebx, %edx
        call    SYM(gives_check_p6)
        movl    %ebx, %edx
        movl    %eax, Q_OUT(%esp)
        movl    %ebp, %eax
        call    SYM(make_move_p6)
        movl    B_KEY(%ebp), %eax               /* tt_touch() */
        andl    SYM(tt_mask), %eax
        movl    SYM(tt_table), %ecx
        shll    $TT_ENTRY_LOG, %eax
        movb    $0, E_PAD(%ecx,%eax)
#ifdef KARL_NET
        movl    %ebp, %eax
        call    SYM(net_step_p6)
#endif
        movl    Q_BETA(%esp), %eax
        movl    %esi, %edx
        negl    %eax
        movl    Q_PLY(%esp), %ecx
        negl    %edx
        incl    %ecx
        call    CHILD
        movl    %eax, %edi
        movl    %ebp, %eax
        negl    %edi
        call    SYM(unmake_move_p6)
        cmpl    $0, SYM(stop)
        jne     .Lq_stopped
        cmpl    Q_BEST(%esp), %edi
        jle     .Lq_next
        movl    %edi, Q_BEST(%esp)
        cmpl    %esi, %edi
        jle     .Lq_next
        movl    %ebx, Q_BESTMOVE(%esp)
        movl    %edi, %esi
        cmpl    Q_BETA(%esp), %edi
        jge     .Lq_store
.Lq_next:
        movl    Q_LEFT(%esp), %eax
        movl    Q_COUNT(%esp), %ebx
        decl    %eax
        movl    $USED, %edi
        movl    %eax, Q_LEFT(%esp)
        je      .Lq_store
.Lq_least:
        movl    Q_ORDER-4(%esp,%ebx,4), %eax
        cmpl    %edi, %eax
        cmovbl  %eax, %edi
        decl    %ebx
        jne     .Lq_least
        jmp     .Lq_take

/*
 * The store, tt_store_q(): the entry of this position, unless a deeper result of this search is there; else the first
 * place, if it is empty or from an earlier search; else the second.
 */
        .p2align 4
.Lq_store:
        movl    B_KEY(%ebp), %edx
        movl    B_KEY+4(%ebp), %ecx
        andl    SYM(tt_mask), %edx
        movl    Q_BESTMOVE(%esp), %ebx
        shll    $TT_ENTRY_LOG, %edx
        movl    SYM(tt_age), %edi
        addl    SYM(tt_table), %edx
        movl    E_DEPTH(%edx), %eax
        cmpl    E_CHECK(%edx), %ecx
        je      .Lq_same1
.Lq_other1:
        cmpl    E_CHECK+16(%edx), %ecx
        je      .Lq_same2
.Lq_other2:
        testl   $0xff00, %eax
        je      .Lq_put
        shrl    $16, %eax
        cmpl    %edi, %eax                      /* the byte above the age is 0 */
        jne     .Lq_put
        addl    $16, %edx
.Lq_put:                                        /* into the entry at EDX: the move EBX, of the age EDI */
        movl    Q_BEST(%esp), %eax
        shll    $16, %edi
        movl    %ecx, E_CHECK(%edx)
        movl    %ebx, E_MOVE(%edx)
        leal    MATE_FROM-1(%eax), %ecx
        cmpl    $2*MATE_FROM-2, %ecx
        ja      .Lq_mate
        movl    %eax, %ecx
.Lq_score:                                      /* ECX the score as the table keeps it */
        movl    Q_EVAL(%esp), %ebx
        andl    $0xffff, %ecx
        shll    $16, %ebx
        orl     %ebx, %ecx
        movl    $LOWER << 8, %ebx
        movl    %ecx, E_SCORE(%edx)
        cmpl    Q_BETA(%esp), %eax
        jge     1f
        movl    $EXACT << 8, %ebx
        movl    $UPPER << 8, %ecx
        cmpl    Q_ALPHA0(%esp), %eax
        cmovlel %ecx, %ebx
1:      orl     %ebx, %edi
        movl    %edi, E_DEPTH(%edx)
.Lq_leave:
        movl    Q_EBX(%esp), %ebx
        movl    Q_ESI(%esp), %esi
        movl    Q_EDI(%esp), %edi
        movl    Q_EBP(%esp), %ebp
.Lq_return:
        addl    $Q_FRAME, %esp
        ret

/* ---- the rarer ways ---- */

        .p2align 4
.Lq_same2:                                      /* the second entry has this position's key */
        testl   $0xff00, E_DEPTH+16(%edx)
        je      .Lq_other2
        addl    $16, %edx
        movl    E_DEPTH(%edx), %eax
        jmp     1f
.Lq_same1:
        testl   $0xff00, %eax
        je      .Lq_other1
1:      testl   $0xff, %eax                     /* a deeper result ... */
        je      2f
        shrl    $16, %eax
        cmpl    %edi, %eax                      /* ... of this search stays */
        je      .Lq_kept
2:      testl   %ebx, %ebx                      /* a result without a move keeps the known one */
        cmovel  E_MOVE(%edx), %ebx
        jmp     .Lq_put
.Lq_kept:
        movl    Q_BEST(%esp), %eax
        jmp     .Lq_leave

.Lq_mate:                                       /* the table counts a mate from its own node */
        movl    %eax, %ecx
        testl   %eax, %eax
        js      1f
        addl    Q_PLY(%esp), %ecx
        jmp     .Lq_score
1:      subl    Q_PLY(%esp), %ecx
        jmp     .Lq_score

        .p2align 4
.Lq_exchange:                                   /* by a more valuable piece: not if it loses material */
        movl    %ebp, %eax
        movl    %ebx, %edx
        xorl    %ecx, %ecx
        call    SYM(see_ge_p6)
        testl   %eax, %eax
        jne     .Lq_tried
        jmp     .Lq_next

        .p2align 4
.Lq_ask:                                        /* the king, en passant, or a piece on a line with its king */
        movl    %ebp, %eax
        movl    %ebx, %edx
        call    SYM(legal_not_in_check_p6)
        testl   %eax, %eax
        jne     .Lq_legal
        jmp     .Lq_next

/* The table knows the position. ECX is its key's high half, EDX the board. */
        .p2align 4
.Lq_first:
        cmpb    $0, E_BOUND(%eax)
        jne     .Lq_hit
        jmp     .Lq_second
.Lq_hit2:
        cmpb    $0, E_BOUND+16(%eax)
        je      .Lq_miss
        addl    $16, %eax
.Lq_hit:
        movswl  E_SCORE(%eax), %ecx
        leal    MATE_FROM-1(%ecx), %edx
        cmpl    $2*MATE_FROM-2, %edx
        ja      .Lq_hit_mate
.Lq_hit_score:                                  /* ECX the score */
        movzbl  E_BOUND(%eax), %edx
        cmpl    $LOWER, %edx
        je      .Lq_hit_lower
        ja      .Lq_hit_known
        cmpl    Q_ALPHA(%esp), %ecx             /* an upper bound */
        jle     .Lq_hit_known
        movl    E_MOVE(%eax), %edx
        movswl  E_EVAL(%eax), %eax
        movl    %edx, Q_TTMOVE(%esp)
        cmpl    %eax, %ecx
        movl    %eax, Q_EVAL(%esp)
        cmovll  %ecx, %eax
        jmp     .Lq_stand
.Lq_hit_lower:
        cmpl    Q_BETA(%esp), %ecx
        jge     .Lq_hit_known
        movl    E_MOVE(%eax), %edx
        movswl  E_EVAL(%eax), %eax
        movl    %edx, Q_TTMOVE(%esp)
        cmpl    %eax, %ecx
        movl    %eax, Q_EVAL(%esp)
        cmovgl  %ecx, %eax
        jmp     .Lq_stand
.Lq_hit_known:
        movl    %ecx, %eax
        addl    $Q_FRAME, %esp
        ret
.Lq_hit_mate:
        testl   %ecx, %ecx
        js      1f
        subl    Q_PLY(%esp), %ecx
        jmp     .Lq_hit_score
1:      addl    Q_PLY(%esp), %ecx
        jmp     .Lq_hit_score

/* Promotions among the moves, or a move from the table: these come first. */
.Lq_special:
        movl    Q_COUNT(%esp), %ebx
        movl    $USED, %edi
1:      movl    Q_MOVES-4(%esp,%ebx,4), %ecx
        movl    Q_ORDER-4(%esp,%ebx,4), %eax
        testl   $PROMOTION, %ecx
        je      3f
        movl    $8, %eax
        testl   $CAPTURE_MOVE, %ecx
        je      2f
        movl    %ecx, %edx
        shrl    $7, %edx
        andl    $127, %edx
        movl    B_SQ(%ebp,%edx,4), %edx
        andl    $7, %edx
        subl    %edx, %eax
2:      shll    $8, %eax
        addl    %ebx, %eax
3:      cmpl    Q_TTMOVE(%esp), %ecx
        cmovel  %ebx, %eax
        movl    %eax, Q_ORDER-4(%esp,%ebx,4)
        cmpl    %edi, %eax
        cmovbl  %eax, %edi
        decl    %ebx
        jne     1b
        jmp     .Lq_take

.Lq_poll:
        cmpl    $1, %eax                        /* the count's low half has gone round */
        adcl    $0, SYM(nodes)+4
        call    SYM(search_poll)
        movl    Q_PLY(%esp), %ecx
        jmp     .Lq_polled
.Lq_deeper:
        movl    %ecx, SYM(seldepth)
        jmp     .Lq_depth
.Lq_few:
        movl    %edx, Q_OUT(%esp)
        call    SYM(insufficient_material)
        movl    SYM(B), %edx
        movl    Q_PLY(%esp), %ecx
        testl   %eax, %eax
        je      .Lq_enough
.Lq_zero:
        xorl    %eax, %eax
        addl    $Q_FRAME, %esp
        ret
.Lq_last:
        movl    %edx, %eax
        addl    $Q_FRAME, %esp
        jmp     EVALUATE
.Lq_check:
        jg      .Lq_evade
        movl    %edx, Q_OUT(%esp)               /* the caller does not know */
        call    SYM(in_check)
        movl    SYM(B), %edx
        movl    Q_PLY(%esp), %ecx
        testl   %eax, %eax
        je      .Lq_quiet
.Lq_evade:
        movl    Q_ALPHA(%esp), %eax
        movl    Q_BETA(%esp), %edx
        addl    $Q_FRAME, %esp
        jmp     SYM(qsearch_evade)
.Lq_stopped:
        xorl    %eax, %eax
        jmp     .Lq_leave
#endif
