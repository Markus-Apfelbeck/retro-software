/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * first_game.c - a complete game with everything a board needs: levels, book,
 * chess clocks, takeback, hint, thinking on the person's time, the game record.
 * docs/FIRST-GAME.md goes through it step by step.
 */
#include "first_game.h"

#define PERSON   0                             /* White */
#define ENGINE   1
#define SLICE_US 2000

static simon_clock_t clock_;
static const char *opening;
static uint16_t seconds[200];                  /* for the record: the last 100 moves */
static simon_pgn_times_t times = { seconds, 200 };

/* The engine's own limits: level from the settings, time from the clock. */
static simon_limits_t own_limits(void)
{
    simon_limits_t limits = { { 0, 0, SIMON_SKILL_FROM_SETTINGS }, 0, 0, 0, 0 };

    simon_clock_limits(&clock_, board_now_us(), &limits);
    return limits;
}

/* Finishes the search simon_begin has started.  1 = move, <0 = error. */
static int think(op_move_t *move)
{
    int result;

    while ((result = op_engine_step(SLICE_US, move)) == 0) board_pause();
    return result;
}

static void show_times(void)
{
    uint32_t now = board_now_us();

    board_times(simon_clock_left(&clock_, 0, now), simon_clock_left(&clock_, 1, now));
}

/* After simon_make_move: the clock changes sides, the record gets the time. */
static void move_is_made(void)
{
    uint32_t now = board_now_us();
    int side = !simon_side_to_move();          /* the one that has moved */

    simon_clock_move(&clock_, now);
    simon_pgn_time(&times, simon_clock_left(&clock_, side, now));
}

/* The pieces go back to the position of the game; nobody's clock runs meanwhile. */
static void restore(void)
{
    char fen[90];

    simon_clock_pause(&clock_, board_now_us());
    if (simon_get_fen(fen, sizeof fen) == SIMON_OK) board_restore(fen);
    simon_clock_resume(&clock_, board_now_us());
}

/* The engine's last move and the person's own.  The clock goes first: it
 * remembers fewer moves than the game does. */
static void take_back(void)
{
    for (int i = 0; i < 2; i++)
        if (simon_clock_takeback(&clock_) == SIMON_OK) simon_undo_move();
    restore();
}

/* A search at full strength for the side to move; its move is only shown. */
static int hint(void)
{
    simon_limits_t limits = { { 1000, 0, 20 }, 0, 0, 0, 0 };
    op_move_t move;
    int result;

    simon_clock_pause(&clock_, board_now_us());
    if ((result = simon_begin(&limits)) == 1 && (result = think(&move)) == 1) {
        board_say("Hint, from", move.from);
        board_say("to", move.to);
    }
    simon_clock_resume(&clock_, board_now_us());
    return result;
}

static int persons_turn(void)
{
    int pondering = simon_ponder(NULL, NULL);  /* NULL: with the level of the settings */
    op_move_t move, unused;

    for (;;) {
        if (simon_clock_flag(&clock_, board_now_us())) return 0;
        switch (board_look(&move)) {
        case PERSON_MOVES:
            if (simon_make_move(&move) != SIMON_OK) {
                board_say("Not a legal move", "");
                restore();
                break;
            }
            move_is_made();
            return 0;
        case PERSON_TAKES_BACK:
            take_back();
            return 0;
        case PERSON_WANTS_HINT:                /* ends the pondering */
            if ((pondering = hint()) < 0) return pondering;
            pondering = simon_ponder(NULL, NULL);
            break;
        default:
            break;
        }
        if (pondering == 1) op_engine_step(SLICE_US, &unused);
        board_pause();
        show_times();
    }
}

/* Returns 1 if the engine gives up. */
static int engines_turn(void)
{
    simon_limits_t limits = own_limits();
    simon_info_t info;
    op_move_t move;
    int result;

    if ((result = simon_begin(&limits)) < 0 || (result = think(&move)) < 0) return result;
    simon_clock_pause(&clock_, board_now_us());     /* the arm costs nobody time */
    if (simon_clock_flag(&clock_, board_now_us())) return 0;
    if (simon_info(&info) == SIMON_OK && info.resign) return 1;
    board_drive(&move);                             /* simon_info still tells of it  */
    if ((result = simon_make_move(&move)) < 0) return result;
    move_is_made();
    simon_clock_resume(&clock_, board_now_us());
    if (simon_opening() && simon_opening() != opening) {
        opening = simon_opening();                  /* once for each name */
        board_say("Opening:", opening);
    }
    if (simon_in_check() == 1) board_say("Check", "");
    return 0;
}

/* The end, told and written down.  What the board cannot show, such as a fallen
 * flag, has to be said with `result`. */
static int over(const simon_time_control_t *control, simon_result_t result,
                const char *what, const char *more)
{
    simon_pgn_tags_t tags = { 0 };

    simon_clock_pause(&clock_, board_now_us());
    board_say(what, more);
    tags.white = "Person";
    tags.black = op_engine_name();
    tags.control = control;
    tags.times = &times;
    tags.result = (uint8_t)result;
    return simon_pgn_write(&tags, board_record, NULL);
}

int first_game(void *arena, size_t arena_bytes, const void *book, size_t book_bytes,
               int level, const simon_time_control_t *control)
{
    static const char *const ENDS[] = {
        "", "Checkmate", "Stalemate", "Draw by repetition", "Draw by the fifty-move rule",
        "Draw: too little material" };
    int state, result, flag;

    simon_set_clock(board_now_us);
    if ((result = op_engine_init(arena, arena_bytes)) < 0) return result;
    if ((result = simon_set_book(book, book_bytes)) < 0) return result;
    if ((result = simon_set("level", level)) < 0) return result;
    if ((result = simon_clock_setup(&clock_, control, control)) < 0) return result;
    op_engine_new_game();
    opening = NULL;
    simon_pgn_times_clear(&times);
    simon_clock_start(&clock_, simon_side_to_move(), board_now_us());

    while ((state = simon_state()) == SIMON_ONGOING) {
        if ((flag = simon_clock_flag(&clock_, board_now_us())) != SIMON_FLAG_NONE) {
            int other = flag == SIMON_FLAG_WHITE ? 1 : 0;
            if (!simon_can_mate(other))
                return over(control, SIMON_RESULT_DRAW, "Time is up:", "draw");
            return over(control, other ? SIMON_RESULT_BLACK : SIMON_RESULT_WHITE,
                        "Time is up:", "lost");
        }
        result = simon_side_to_move() == PERSON ? persons_turn() : engines_turn();
        if (result < 0) return result;
        if (result == 1)
            return over(control, SIMON_RESULT_WHITE, "The engine resigns", "");
    }
    if (state < 0) return state;
    return over(control, SIMON_RESULT_BOARD, ENDS[state], "");
}
