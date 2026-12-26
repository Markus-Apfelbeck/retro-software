/*
 * asm.h -- Karl: which routines come from the Pentium Pro assembly of p6/.
 *
 * The C is the specification. Each routine has a switch of its own, so that a step can be measured, or taken back, by
 * itself. KARL_ASM switches all of them on. KARL_ASM_CHECK runs each routine that is on beside its C on every call and
 * stops the program at the first difference.
 *
 * tests/faults.py plants faults in the assembly and expects that check to find them.
 *
 * Our own code, MIT licence.
 */
#ifndef KARL_ASM_H
#define KARL_ASM_H

#ifdef KARL_ASM
#define KARL_ASM_ENPRISE        /* en_prise(): p6/exchange.S */
#define KARL_ASM_SEEGE          /* see_ge(): p6/exchange.S */
#define KARL_ASM_ATTACKED       /* attacked(): p6/exchange.S, with see_ge() */
#define KARL_ASM_CHECKS         /* check_info(), gives_check(), legal_filter(): p6/checks.S */
#define KARL_ASM_EVAL           /* evaluate(), the common way: p6/evaluate.S */
#define KARL_ASM_LEGAL          /* legal_not_in_check(): p6/qsearch.S, with attacked() */
#define KARL_ASM_MAKE           /* make_move(), unmake_move(): p6/make.S */
#define KARL_ASM_MOVES          /* gen_captures(), generate(): p6/moves.S */
#define KARL_ASM_PICKER         /* the order of a node's quiet moves: p6/picker.S */
#ifndef KARL_ASM_CHECK
/* qsearch(): p6/qsearch.S, with all of the above. A node changes the counts and the table and calls itself, so it cannot
 * run beside its C: the check build searches with the C, and tests/qtrace.py compares the two node by node. */
#define KARL_ASM_QSEARCH
#endif
#ifdef KARL_NET
#define KARL_ASM_NET            /* the network's steps and output: net/net_p6.S */
#endif
#endif

/* Arguments in EAX, EDX and ECX (p6/p6.h); other processors, which run the C alone, do not know this convention. */
#ifdef __i386__
#define KARL_P6CALL __attribute__((regparm(3)))
#else
#define KARL_P6CALL
#endif

#endif
