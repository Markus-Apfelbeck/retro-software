/*
 * asm68k.h -- Willi: which routines come from the hand-scheduled 68k assembly of m68k/.
 *
 * The routines are written by m68k/gen/gen_asm68k.py in two forms: m68k/68020-040/ for the
 * 68020, 68030, 68040 and 68060, and m68k/68000/ for the 68000 and 68010. One switch per
 * routine, so that a port can take them one at a time (the DIAB DS90's 68010 took them one
 * by one on 15 Dec 2026):
 *   ASM68K_GENCAP      gen_captures        gencap.s
 *   ASM68K_ENPRISE     pieces_en_prise, best_en_prise   enprise.s
 *   ASM68K_SEEATT      see_attacker        seeatt.s
 *   ASM68K_MAKEMOVE    make_move, unmake   makemove.s
 *   ASM68K_GENFULL     the full generator  genfull.s
 *   ASM68K_EVALUATE    evaluate            evaluate.s
 *   ASM68K_ATTACKED    attacked            attacked.s
 *   ASM68K_GIVESCHECK  gives_check         givescheck.s
 *   ASM68K_SEEGE       see_ge_scan         seege.s (needs ASM68K_SEEATT)
 *   ASM68K_PAWNFILL    pawn_fill           pawnfill.s (68000 instructions in both sets)
 *   ASM68K_QSEARCH     the quiescence      qsearch.s (68000 instructions in both sets), and with
 *                                          the transposition table qsearchtt.s
 *   ASM68K_CHECKINFO   check_info          checkinfo.s (68000 instructions in both sets)
 *   ASM68K_LEGALNIC    legal_not_in_check  legalnic.s (68000 instructions in both sets; needs
 *                                          ASM68K_ATTACKED)
 *   ASM68K_LEGALFILT   legal_filter        legalfilt.s (68000 instructions in both sets)
 *   ASM68K_PSEUDOLEG   pseudo_legal        pseudoleg.s (68000 instructions in all sets)
 *   ASM68K_SORT        the picker's sort   sortstable.s (68000 instructions in both sets), and in the 68000
 *                                          set its single pick
 *   ASM68K_PICKCAP     the capture stage   pickcap.s (68000 instructions in both sets)
 *   ASM68K_PICKQUIET   the quiet stage     pickquiet.s (68000 instructions in both sets)
 *   ASM68K_PRUNEQUIET  prune_quiets        givescheck.s of the 68000 set only (needs ASM68K_GIVESCHECK)
 *   ASM68K_MOBSCAN     the mobility scan   mobscan.s (68000 instructions in both sets)
 *   ASM68K_NET         the network's last step and output, net.s for the 68020 to 68040; the 68000's net.s is called by
 *                                          evaluate.s and needs no switch
 * ASM68K switches all of them on (the NeXT build). ASM68K_CHECK runs each routine that is on
 * beside its C on every call and aborts on a difference. ASM68K_ANY is defined when any one
 * is on: the layout checks at start-up then apply.
 *
 * Our own code, MIT licence.
 */
#ifndef WILLI_ASM68K_H
#define WILLI_ASM68K_H

/* The 68000 set is the one of a compiler for the 68000 or 68010 (NeXT cc names no processor it could be told by). */
#if !defined(__mc68020__) && !defined(__mc68030__) && !defined(__mc68040__) && !defined(__mc68060__) \
    && !defined(NeXT) && !defined(__NeXT__)
#define ASM68K_SET68000
#endif

#ifdef ASM68K
#define ASM68K_GENCAP
#define ASM68K_ENPRISE
#define ASM68K_SEEATT
#define ASM68K_MAKEMOVE
#define ASM68K_GENFULL
#define ASM68K_EVALUATE
#define ASM68K_ATTACKED
#define ASM68K_GIVESCHECK
#define ASM68K_SEEGE
#define ASM68K_PAWNFILL
#define ASM68K_QSEARCH
#define ASM68K_CHECKINFO
#define ASM68K_LEGALNIC
#define ASM68K_LEGALFILT
#define ASM68K_PSEUDOLEG
#define ASM68K_SORT
#define ASM68K_PICKCAP
#define ASM68K_PICKQUIET
#define ASM68K_MOBSCAN
#ifdef ASM68K_SET68000
#define ASM68K_PRUNEQUIET
#else
#define ASM68K_NET
#endif
#endif

#if defined(ASM68K_GENCAP) || defined(ASM68K_ENPRISE) || defined(ASM68K_SEEATT) \
    || defined(ASM68K_MAKEMOVE) || defined(ASM68K_GENFULL) || defined(ASM68K_EVALUATE) \
    || defined(ASM68K_ATTACKED) || defined(ASM68K_GIVESCHECK) || defined(ASM68K_SEEGE) \
    || defined(ASM68K_PAWNFILL) || defined(ASM68K_QSEARCH) || defined(ASM68K_CHECKINFO) \
    || defined(ASM68K_LEGALNIC) || defined(ASM68K_LEGALFILT) || defined(ASM68K_SORT) \
    || defined(ASM68K_PICKCAP) || defined(ASM68K_PICKQUIET) || defined(ASM68K_MOBSCAN) || defined(ASM68K_NET) \
    || defined(ASM68K_PSEUDOLEG)
#define ASM68K_ANY
#endif

#endif
