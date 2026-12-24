/*
 * call68k.h -- Willi: the 68000 routines called from C by their register entries (docs/ABI.md).
 *
 * The C convention costs a call of these routines some 100 to 170 clocks on the 68000: the arguments go to the stack
 * and come back from it, and the routine saves five registers that its caller may not need. With GCC the C can load the
 * convention's registers itself: a4 the board, a3 its squares, d0, d1 and a0 the arguments; d0-d3 and a0-a2 change. Only in a
 * program for the 68000 whose routines run without their C beside them; everywhere else the names mean what they did.
 *
 * Our own code, MIT licence.
 */
#ifndef WILLI_CALL68K_H
#define WILLI_CALL68K_H

#if defined(ASM68K) && !defined(ASM68K_CHECK) && defined(WILLI_FIXED_OPTIONS) && defined(__GNUC__) \
    && (defined(__mc68000__) || defined(mc68000)) && defined(ASM68K_SET68000)

#define WILLI_CALL68K
#define CALL68K(routine, b, x0, x1) __extension__ ({ \
    const Board *t_b = (b); \
    int t_0 = (int)(x0), t_1 = (int)(x1); \
    register const void *r_a4 __asm__("a4") = t_b; \
    register const void *r_a3 __asm__("a3") = SQUARES(t_b); \
    register int r_d0 __asm__("d0") = t_0; \
    register int r_d1 __asm__("d1") = t_1; \
    __asm__ __volatile__("jbsr " routine : "+d" (r_d0), "+d" (r_d1) : "a" (r_a4), "a" (r_a3) \
                         : "d2", "d3", "a0", "a1", "a2", "memory", "cc"); \
    r_d0; })

static __inline__ int attacked_reg(const Board *b, int s, int by)
{
    register const void *a1 __asm__("a1") = b;
    register int d0 __asm__("d0") = s;
    register int d1 __asm__("d1") = by;
    __asm__ __volatile__("jbsr _attacked_68k_r" : "+d" (d0), "+d" (d1), "+a" (a1) : : "a0", "memory", "cc");
    return d0;
}

#undef gives_check
#undef make_move
#undef unmake_move
#undef legal_not_in_check
#undef see_ge
#undef attacked
#define gives_check(b, m) CALL68K("_gives_check_68k_r", b, m, 0)
#define make_move(b, m) ((void)CALL68K("_make_move_68k_r", b, m, 0))
#define unmake_move(b) ((void)CALL68K("_unmake_move_68k_r", b, 0, 0))
#define legal_not_in_check(b, m) CALL68K("_legal_not_in_check_68k_r", b, m, 0)
#define see_ge(b, m, t) CALL68K("_see_ge_68k_r", b, m, t)
#define attacked(b, s, by) attacked_reg(b, s, by)
#endif

#endif
