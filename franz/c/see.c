/*
 * see.c: what a sequence of captures on one square is worth, and the two questions the search asks with it.
 */
#include "engine.h"

/* The least valuable piece of a side that can capture on a square, the first in the piece list among equals; its
 * square, or GONE. A piece taken off the board earlier in the exchange opens the line behind it and is not found. */
static int least_attacker(int side, int target)
{
    int slot, first = FIRST_SLOT(side), best = 255, found = GONE;

    for (slot = first; slot < first + 16; slot++) {
        int s = pos.square[slot], piece, value;

        if (s == GONE || !(piece = pos.board[s]) || !reaches(piece, s, target))
            continue;
        value = exchange_value[KIND(piece)];
        if (value >= best || (KIND(piece) >= BISHOP && !line_open(s, target)))
            continue;
        best = value;
        found = s;
        if (best == 1)
            break;
    }
    return found;
}

/*
 * The swap algorithm. gain[d] is what the side that made capture d has won if the exchange ends there; the way back
 * lets each side stop when going on would lose. The piece on the target is not moved: only who comes next matters.
 */
int exchange(const Move *m)
{
    int gain[34], off_square[34];
    u8 off_piece[34];
    int depth = 0, off = 0, side = pos.side ^ BLACK, on_target, s, i;

    gain[0] = exchange_value[KIND(pos.board[m->to])];
    on_target = exchange_value[KIND(pos.board[m->from])];
    s = m->from;
    for (;;) {
        off_square[off] = s;
        off_piece[off++] = pos.board[s];
        pos.board[s] = EMPTY;
        s = least_attacker(side, m->to);
        if (s == GONE)
            break;
        gain[depth + 1] = on_target - gain[depth];
        depth++;
        if (gain[depth] < 0 && gain[depth - 1] > 0)
            break;                      /* the capture before was already too good to answer */
        on_target = exchange_value[KIND(pos.board[s])];
        side ^= BLACK;
    }
    for (i = off - 1; i >= 0; i--)
        pos.board[off_square[i]] = off_piece[i];
    for (; depth > 0; depth--) {
        int stop = -gain[depth - 1];

        gain[depth - 1] = -(stop > gain[depth] ? stop : gain[depth]);
    }
    return gain[0];
}

/*
 * The last move gives check. It earns the search a ply more, unless the checking piece can simply be taken: a check
 * that loses material and is given by that piece alone is no reason to look deeper.
 */
int check_is_sound(void)
{
    const Undo *last = &pos.undo[pos.made - 1];
    int target = last->move.to, taker = least_attacker(pos.side, target), won, piece, discovered;
    Move take;

    if (taker == GONE)
        return 1;
    take.from = (u8)taker;
    take.to = (u8)target;
    take.flag = take.score = 0;
    won = exchange(&take);
    if (won <= 0 || exchange_value[KIND(last->captured)] >= won)
        return 1;
    piece = pos.board[target];
    pos.board[target] = EMPTY;
    discovered = in_check();
    pos.board[target] = (u8)piece;
    return discovered;
}

/* The piece that has just moved attacks one worth more than itself, or one that nothing defends (pawns apart). */
int threatens(void)
{
    int from = pos.undo[pos.made - 1].move.to, piece = pos.board[from], slot, first = FIRST_SLOT(pos.side);
    int own = exchange_value[KIND(piece)];

    for (slot = first + 1; slot < first + 16; slot++) {
        int s = pos.square[slot], value;

        if (s == GONE || !reaches(piece, from, s))
            continue;
        value = exchange_value[KIND(pos.board[s])];
        if (value < 2 || (KIND(piece) >= BISHOP && !line_open(from, s)))
            continue;
        if (value > own || !attacked(s, pos.side))
            return 1;
    }
    return 0;
}
