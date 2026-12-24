/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * person.c - a made-up person at a made-up board, so that first_game.c can be
 * tried without one, on a desktop and on the chip.  Plays any legal move, often
 * the one a hint would have named, and uses everything once.
 */
#include <stdio.h>
#include "first_game.h"

unsigned person_moves, person_hints, person_backs, person_errors;
static uint32_t dice = 7, looks;

static uint32_t roll(uint32_t n)
{
    dice = dice * 1664525u + 1013904223u;
    return (dice >> 8) % n;
}

person_t board_look(op_move_t *move)
{
    static const op_move_t WRONG = { "a1", "h7", 0 };
    static op_move_t list[218];                /* too large for a small stack */
    int n;

    if (++looks % 40) return PERSON_THINKS;
    if (person_moves == 3 && !person_hints) { person_hints++; return PERSON_WANTS_HINT; }
    if (person_moves == 5 && !person_backs) { person_backs++; return PERSON_TAKES_BACK; }
    if (person_moves == 6 && !person_errors) { person_errors++; *move = WRONG; return PERSON_MOVES; }
    n = simon_legal_moves(NULL, list, 218);
    if (n <= 0) return PERSON_THINKS;
    *move = list[roll((uint32_t)n)];
    printf("person %s%s\n", move->from, move->to);
    person_moves++;
    return PERSON_MOVES;
}

void board_drive(const op_move_t *m)
{
    simon_info_t info;

    printf("engine %s%s", m->from, m->to);
    if (m->promo) putchar(m->promo);
    if (simon_info(&info) == SIMON_OK && info.from_book) printf("  (book)");
    putchar('\n');
}

void board_restore(const char *fen) { printf("  pieces back to %s\n", fen); }
void board_times(uint32_t white_ms, uint32_t black_ms) { (void)white_ms; (void)black_ms; }
void board_say(const char *what, const char *more) { printf("  [%s%s%s]\n", what, *more ? " " : "", more); }
void board_record(void *unused, const char *text) { (void)unused; fputs(text, stdout); }
