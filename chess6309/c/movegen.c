/*
 * movegen.c: the pseudo-legal moves of the side to move, with the order score of each.
 *
 * The order in which moves are written matters: of two moves with the same score the one written first is tried first.
 * It is the order of the piece list, and within a piece the order of its steps below.
 *
 * Order scores: a capture $40 + 8 * victim - attacker (their kinds); the two killers $38 and $37; a quiet move its
 * history, at most $36; a queening $60 more than it would have, any other promotion 1.
 */
#include "engine.h"

Move moves[MOVE_STACK];
int move_top;
Move killer[2];
u8 history[16][128];

static int wanted, queening;
static int from, piece;

/*
 * The piece whose history orders the quiet moves. LEO patches the address of a piece's history into its generator
 * when it generates all moves of the piece, but not when it generates captures alone. A queening without capture is
 * in both lists; among the captures it is ordered by the history of the piece that the last full generation ended
 * with. No move is lost, only the order is a little worse. Options.own_order corrects it. The killers have the same
 * fault: when the table's move has been searched, they are those of a deeper node (search.c).
 */
Options options;
static int history_piece;

/* A quiet move that gives check from its target, for the quiet moves of a futile node. */
static int checks_from(int to)
{
    int king = pos.square[FIRST_SLOT(pos.side ^ BLACK)], kind = KIND(piece);

    if (kind == KING || !reaches(piece, to, king))
        return 0;
    return kind < BISHOP || line_open(to, king);
}

static int quiet_score(int to)
{
    if (killer[0].to == to && killer[0].from == from)
        return 0x38;
    if (killer[1].to == to && killer[1].from == from)
        return 0x37;
    return history[history_piece][to];
}

static void put(int to, int flag)
{
    int victim = flag & F_EP ? PAWN : KIND(pos.board[to]), promoted = flag & F_PROMOTION, score;
    Move *m = &moves[move_top];

    if (wanted == GEN_QUIETS || wanted == GEN_CHECKS) {
        /* The captures' stage has had the captures and the queenings; the other promotions, by capture too, come now. */
        if (promoted == QUEEN || (flag & F_EP) || (!promoted && victim))
            return;
        if (wanted == GEN_CHECKS && (promoted || (flag & F_CASTLE) || !checks_from(to)))
            return;
    } else if (wanted == GEN_CAPTURES && promoted == QUEEN)
        queening = 1;
    score = victim ? 0x40 + 8 * victim - KIND(piece) : quiet_score(to);
    if (promoted)
        score = promoted == QUEEN ? score + 0x60 : 1;
    m->from = (u8)from;
    m->to = (u8)to;
    m->flag = (u8)flag;
    m->score = (u8)score;
    move_top++;
}

static void promote(int to)
{
    put(to, QUEEN);
    if (wanted != GEN_CAPTURES) {
        put(to, ROOK);
        put(to, BISHOP);
        put(to, KNIGHT);
    }
}

static void pawn(void)
{
    int up = pos.side == WHITE ? 0x10 : -0x10;
    int last = pos.side == WHITE ? 0x70 : 0x00, first = pos.side == WHITE ? 0x10 : 0x60;
    int side, to;

    /* The capture towards the a-file comes first, for both sides. */
    for (side = -1; side <= 1; side += 2) {
        to = from + up + side;
        if (OFF(to))
            continue;
        if (!pos.board[to]) {
            if (to == pos.ep)
                put(to, F_EP);
        } else if (SIDE(pos.board[to]) != pos.side) {
            if ((to & 0xF0) == last)
                promote(to);
            else
                put(to, 0);
        }
    }
    to = from + up;
    if (pos.board[to])
        return;
    if ((to & 0xF0) == last) {
        promote(to);
        return;
    }
    if (wanted == GEN_CAPTURES)
        return;
    put(to, 0);
    if ((from & 0xF0) == first && !pos.board[to + up])
        put(to + up, F_DOUBLE);
}

static void leaper(const int *steps)
{
    int i, to;

    for (i = 0; i < 8; i++) {
        to = from + steps[i];
        if (OFF(to))
            continue;
        if (pos.board[to] ? SIDE(pos.board[to]) != pos.side : wanted != GEN_CAPTURES)
            put(to, 0);
    }
}

static void slider(int first, int last)
{
    int i, to;

    for (i = first; i < last; i++) {
        for (to = from + step[i]; !OFF(to) && !pos.board[to]; to += step[i])
            if (wanted != GEN_CAPTURES)
                put(to, 0);
        if (!OFF(to) && SIDE(pos.board[to]) != pos.side)
            put(to, 0);
    }
}

static void castle(void)
{
    int base = pos.side == WHITE ? 0x00 : 0x70, rights = pos.side == WHITE ? pos.castling & 3 : pos.castling >> 2;
    int enemy = pos.side ^ BLACK, rook = ROOK | pos.side;

    if (!rights || attacked(base + 4, enemy))
        return;
    if ((rights & 1) && !pos.board[base + 5] && !pos.board[base + 6] && pos.board[base + 7] == rook
        && !attacked(base + 5, enemy))
        put(base + 6, F_CASTLE);
    if ((rights & 2) && !pos.board[base + 1] && !pos.board[base + 2] && !pos.board[base + 3] && pos.board[base] == rook
        && !attacked(base + 3, enemy))
        put(base + 2, F_CASTLE);
}

static void one_piece(int slot)
{
    from = pos.square[slot];
    if (from == GONE)
        return;
    piece = pos.board[from];
    if (wanted != GEN_CAPTURES || options.own_order)
        history_piece = piece;
    switch (KIND(piece)) {
    case PAWN:
        pawn();
        break;
    case KNIGHT:
        leaper(knight_step);
        break;
    case KING:
        leaper(step);
        if (wanted != GEN_CAPTURES)
            castle();
        break;
    case BISHOP:
        slider(4, 8);
        break;
    case ROOK:
        slider(0, 4);
        break;
    case QUEEN:
        slider(0, 8);
        break;
    }
}

int generate(int what)
{
    int slot, first = FIRST_SLOT(pos.side);

    wanted = what;
    queening = 0;
    for (slot = first; slot < first + 16; slot++)
        one_piece(slot);
    return queening;
}

void generate_piece(int slot)
{
    wanted = GEN_ALL;
    one_piece(slot);
}

int generate_legal(void)
{
    int i, n = 0;

    move_top = 0;
    generate(GEN_ALL);
    for (i = 0; i < move_top; i++) {
        make(&moves[i]);
        if (!left_in_check())
            moves[n++] = moves[i];
        unmake();
    }
    move_top = n;
    return n;
}
