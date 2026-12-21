/*
 * position.c: the board, the moves made on it, the key, and the tests of attack.
 *
 * Make keeps the scores, the phase and the key by adding and taking away what a piece is worth on a square; unmake
 * puts the saved values back. On the HD6309 the saved values are the parent's page of the search (DESIGN.md, 4).
 */
#include "engine.h"
#include "pst.h"

Position pos;

const int step[8] = { 0x01, -0x01, 0x10, -0x10, 0x11, 0x0F, -0x11, -0x0F };
const int knight_step[8] = { 0x21, 0x1F, 0x12, 0x0E, -0x0E, -0x12, -0x1F, -0x21 };
const u8 exchange_value[8] = { 0, 1, 3, 40, 0, 3, 5, 9 };

static const int material_mg[8] = { 0, 100, 357, 0, 0, 384, 479, 919 };
static const int material_eg[8] = { 0, 100, 285, 0, 0, 294, 498, 941 };
static const u8 phase_weight[8] = { 0, 0, 1, 0, 0, 1, 2, 4 };

static int worth_mg[16][128];           /* by piece code and square, the owner's view */
static int worth_eg[16][128];           /* the end game's less the middle game's */
static u32 piece_key[16][128];
static u32 castling_key[16], ep_key[16], side_key;
static signed char line_step[256];      /* the step from b towards a, by (a - b) & 255 */
static u8 kept_rights[128];             /* castling rights left after a move from or to a square */

int value_mg(int kind)
{
    return material_mg[kind];
}

/* The key's bytes come from an 8-bit xorshift generator, as on LEO's 6502, so that both engines share their keys. */
static u8 random_byte(u8 z[4])
{
    int t = (z[0] << 3 ^ z[0]) & 0xFF;

    t ^= t >> 2;
    z[0] = z[1];
    z[1] = z[2];
    z[2] = z[3];
    z[3] = (u8)(z[3] >> 5 ^ z[3] ^ t);
    return (u8)(z[3] + z[1]);
}

/*
 * LEO keeps the four bytes of a key in four planes of 1 KB, filled one plane after the other. In a plane the piece's
 * two high bits choose a page and its two low bits go into the two bits of the index that a 0x88 square leaves free.
 */
static void init_keys(void)
{
    u8 z[4], index;
    u32 other[64];
    int plane, i, p;

    z[0] = 0x5A;
    z[1] = 0xC3;
    z[2] = 0x1D;
    z[3] = 0xE7;
    for (plane = 0; plane < 4; plane++)
        for (p = 0; p < 4; p++)
            for (i = 0; i < 256; i++) {
                int piece = p << 2 | (i >> 7 & 1) << 1 | (i >> 3 & 1), square = i & 0x77;

                if (plane == 0)
                    piece_key[piece][square] = 0;
                piece_key[piece][square] |= (u32)random_byte(z) << 8 * plane;
            }
    for (i = 0; i < 64; i++)
        other[i] = 0;
    for (plane = 0; plane < 4; plane++)
        for (index = 0; index < 64; index++)
            other[index] |= (u32)random_byte(z) << 8 * plane;
    for (i = 0; i < 16; i++) {
        castling_key[i] = other[i];
        ep_key[i] = other[16 + i];
    }
    side_key = other[32];
}

void init_tables(void)
{
    int kind, s, i, n;

    for (i = 0; i < 256; i++)
        line_step[i] = 0;
    for (i = 0; i < 8; i++)
        for (n = 1; n < 8; n++)
            line_step[n * step[i] & 0xFF] = (signed char)step[i];
    for (kind = PAWN; kind <= QUEEN; kind++) {
        for (s = 0; s < 128; s++) {
            int at = (s >> 4) * 8 + (s & 7), mg, eg;

            if (OFF(s) || kind == UNUSED_KIND)
                continue;
            mg = material_mg[kind] + pst_mg[kind][at];
            eg = material_eg[kind] + pst_eg[kind][at];
            worth_mg[kind][s] = mg;
            worth_eg[kind][s] = (signed char)(eg - mg);     /* the machine's table holds one byte */
            worth_mg[kind | BLACK][s ^ 0x70] = mg;
            worth_eg[kind | BLACK][s ^ 0x70] = (signed char)(eg - mg);
        }
    }
    for (s = 0; s < 128; s++)
        kept_rights[s] = 0xFF;
    kept_rights[0x00] = 0xFF & ~2;
    kept_rights[0x04] = 0xFF & ~3;
    kept_rights[0x07] = 0xFF & ~1;
    kept_rights[0x70] = 0xFF & ~8;
    kept_rights[0x74] = 0xFF & ~12;
    kept_rights[0x77] = 0xFF & ~4;
    init_keys();
}

/* ---- pieces on and off the scores and the key ---- */

static void add(int piece, int square)
{
    if (SIDE(piece) == WHITE) {
        pos.mg += worth_mg[piece][square];
        pos.eg += worth_eg[piece][square];
    } else {
        pos.mg -= worth_mg[piece][square];
        pos.eg -= worth_eg[piece][square];
    }
    pos.key ^= piece_key[piece][square];
}

static void take(int piece, int square)
{
    if (SIDE(piece) == WHITE) {
        pos.mg -= worth_mg[piece][square];
        pos.eg -= worth_eg[piece][square];
    } else {
        pos.mg += worth_mg[piece][square];
        pos.eg += worth_eg[piece][square];
    }
    pos.key ^= piece_key[piece][square];
}

static u32 key_of_ep(int ep)
{
    return ep_key[ep & 15];             /* GONE gives entry 12, "none" */
}

void compute_state(void)
{
    int i;

    for (i = 0; i < 16; i++)
        pos.count[i] = 0;
    pos.mg = pos.eg = pos.phase = 0;
    pos.key = castling_key[pos.castling] ^ key_of_ep(pos.ep) ^ (pos.side ? side_key : 0);
    for (i = 0; i < SLOTS; i++) {
        int s = pos.square[i], piece;

        if (s == GONE)
            continue;
        piece = pos.board[s];
        add(piece, s);
        pos.count[piece]++;
        pos.phase = (u8)(pos.phase + phase_weight[KIND(piece)]);
    }
}

void prepare_root(void)
{
    static int term[4][128];
    int side, i, s;

    for (side = WHITE; side <= BLACK; side += BLACK) {
        int wanted = options.root_tables && !pos.endgame;

        if (wanted)
            root_table_terms(side, term);
        for (i = 0; i < 4; i++) {
            int kind = root_table_kind(i);

            for (s = 0; s < 128; s++)
                if (!OFF(s)) {
                    int own = side == WHITE ? s : s ^ 0x70;

                    worth_mg[kind | side][s] = material_mg[kind] + pst_mg[kind][(own >> 4) * 8 + (own & 7)]
                                               + (wanted ? term[i][s] : 0);
                }
        }
    }
    compute_state();
}

/* ---- setting up ---- */

static int piece_of_letter(int c)
{
    static const char letters[] = "?PNK?BRQ";
    int side = WHITE, kind;

    if (c >= 'a' && c <= 'z') {
        c += 'A' - 'a';
        side = BLACK;
    }
    for (kind = PAWN; kind <= QUEEN; kind++)
        if (letters[kind] == c && kind != UNUSED_KIND)
            return kind | side;
    return EMPTY;
}

static const char *skip_spaces(const char *p)
{
    while (*p == ' ')
        p++;
    return p;
}

/* The pieces take their slots in the order of the FEN, the kings slots 0 and 16. */
int set_position(const char *fen)
{
    static const struct { u8 right, king, king_piece, rook, rook_piece; } castle[4] = {
        { 1, 0x04, KING, 0x07, ROOK }, { 2, 0x04, KING, 0x00, ROOK },
        { 4, 0x74, KING | BLACK, 0x77, ROOK | BLACK }, { 8, 0x74, KING | BLACK, 0x70, ROOK | BLACK }
    };
    int i, rank = 7, file = 0, next[2];
    const char *p;

    for (i = 0; i < 128; i++)
        pos.board[i] = pos.slot_on[i] = 0;
    for (i = 0; i < SLOTS; i++)
        pos.square[i] = GONE;
    next[0] = 1;
    next[1] = 17;
    for (p = skip_spaces(fen); *p && *p != ' '; p++) {
        int piece, slot, s;

        if (*p == '/') {
            rank--;
            file = 0;
            continue;
        }
        if (*p >= '1' && *p <= '8') {
            file += *p - '0';
            continue;
        }
        piece = piece_of_letter(*p);
        if (!piece || rank < 0 || file > 7)
            return -1;
        if (KIND(piece) == KING) {
            slot = FIRST_SLOT(SIDE(piece));
            if (pos.square[slot] != GONE)
                return -1;
        } else {
            slot = next[piece >> 3]++;
            if (slot == 16 || slot >= 32)
                return -1;
        }
        s = rank * 16 + file++;
        pos.board[s] = (u8)piece;
        pos.slot_on[s] = (u8)slot;
        pos.square[slot] = (u8)s;
    }
    if (pos.square[0] == GONE || pos.square[16] == GONE)
        return -1;
    p = skip_spaces(p);
    if (*p != 'w' && *p != 'b')
        return -1;
    pos.side = *p == 'w' ? WHITE : BLACK;
    p = skip_spaces(p + 1);
    pos.castling = 0;
    for (; *p && *p != ' '; p++) {
        if (*p == 'K')
            pos.castling |= 1;
        else if (*p == 'Q')
            pos.castling |= 2;
        else if (*p == 'k')
            pos.castling |= 4;
        else if (*p == 'q')
            pos.castling |= 8;
    }
    for (i = 0; i < 4; i++)
        if (pos.board[castle[i].king] != castle[i].king_piece || pos.board[castle[i].rook] != castle[i].rook_piece)
            pos.castling &= (u8)~castle[i].right;
    p = skip_spaces(p);
    pos.ep = GONE;
    if (*p >= 'a' && *p <= 'h' && p[1] >= '1' && p[1] <= '8') {
        pos.ep = (u8)((p[1] - '1') * 16 + *p - 'a');
        p++;
    }
    if (*p)
        p++;
    p = skip_spaces(p);
    pos.clock = 0;
    for (; *p >= '0' && *p <= '9'; p++)
        pos.clock = (u8)(pos.clock * 10 + *p - '0');
    pos.made = 0;
    pos.endgame = 0;
    pos.game_length = 0;
    compute_state();
    pos.game_key[0] = pos.key;
    return 0;
}

/* ---- make and unmake ---- */

static void move_rook(int from, int to)
{
    int piece = pos.board[from], slot = pos.slot_on[from];

    pos.board[from] = EMPTY;
    pos.board[to] = (u8)piece;
    pos.slot_on[to] = (u8)slot;
    pos.square[slot] = (u8)to;
}

static void rook_squares(int king_to, int *corner, int *beside)
{
    if ((king_to & 15) == 6) {
        *corner = king_to + 1;
        *beside = king_to - 1;
    } else {
        *corner = king_to - 2;
        *beside = king_to + 1;
    }
}

void make(const Move *m)
{
    Undo *u = &pos.undo[pos.made++];
    int from = m->from, to = m->to, victim_on = to, enemy_pawn, rights, corner, beside;

    if (m->flag & F_EP)
        victim_on = (from & 0xF0) | (to & 0x0F);
    u->move = *m;
    u->piece = pos.board[from];
    u->slot = pos.slot_on[from];
    u->captured = pos.board[victim_on];
    u->captured_slot = pos.slot_on[victim_on];
    u->captured_square = (u8)victim_on;
    u->castling = pos.castling;
    u->ep = pos.ep;
    u->clock = pos.clock;
    u->phase = pos.phase;
    u->mg = pos.mg;
    u->eg = pos.eg;
    u->key = pos.key;

    if (u->captured) {
        pos.square[u->captured_slot] = GONE;
        pos.count[u->captured]--;
        pos.phase = (u8)(pos.phase - phase_weight[KIND(u->captured)]);
        pos.board[victim_on] = EMPTY;
        take(u->captured, victim_on);
        pos.clock = 0;
    } else if (KIND(u->piece) == PAWN)
        pos.clock = 0;
    else
        pos.clock++;

    pos.board[from] = EMPTY;
    take(u->piece, from);
    if (m->flag & F_PROMOTION) {
        int queened = SIDE(u->piece) | (m->flag & F_PROMOTION);

        pos.count[u->piece]--;
        pos.count[queened]++;
        pos.phase = (u8)(pos.phase + phase_weight[KIND(queened)]);
        pos.board[to] = (u8)queened;
    } else
        pos.board[to] = u->piece;
    add(pos.board[to], to);
    pos.slot_on[to] = u->slot;
    pos.square[u->slot] = (u8)to;

    pos.key ^= key_of_ep(pos.ep);
    pos.ep = GONE;
    if (m->flag & F_CASTLE) {
        rook_squares(to, &corner, &beside);
        take(pos.board[corner], corner);
        move_rook(corner, beside);
        add(pos.board[beside], beside);
    } else if (m->flag & F_DOUBLE) {
        /* The square counts only when an enemy pawn stands beside the target: else a position that comes back after
         * a double step would not be recognised as the same. */
        enemy_pawn = u->piece ^ BLACK;
        if ((!OFF(to + 1) && pos.board[to + 1] == enemy_pawn) || (!OFF(to - 1) && pos.board[to - 1] == enemy_pawn))
            pos.ep = (u8)((from + to) >> 1);
    }
    pos.key ^= key_of_ep(pos.ep);

    rights = pos.castling & kept_rights[from] & kept_rights[to];
    pos.key ^= castling_key[pos.castling] ^ castling_key[rights];
    pos.castling = (u8)rights;

    pos.side ^= BLACK;
    pos.key ^= side_key;
}

void unmake(void)
{
    const Undo *u = &pos.undo[--pos.made];
    int from = u->move.from, to = u->move.to, corner, beside;

    if (u->move.flag & F_PROMOTION) {
        pos.count[pos.board[to]]--;
        pos.count[u->piece]++;
    }
    pos.board[to] = EMPTY;
    if (u->captured) {
        pos.board[u->captured_square] = u->captured;
        pos.slot_on[u->captured_square] = u->captured_slot;
        pos.square[u->captured_slot] = u->captured_square;
        pos.count[u->captured]++;
    }
    pos.board[from] = u->piece;
    pos.slot_on[from] = u->slot;
    pos.square[u->slot] = (u8)from;
    if (u->move.flag & F_CASTLE) {
        rook_squares(to, &corner, &beside);
        move_rook(beside, corner);
    }
    pos.castling = u->castling;
    pos.ep = u->ep;
    pos.clock = u->clock;
    pos.phase = u->phase;
    pos.mg = u->mg;
    pos.eg = u->eg;
    pos.key = u->key;
    pos.side ^= BLACK;
}

/* The null move leaves no record: the search keeps the clock and the e.p. square itself. */
void make_null(u8 *saved_ep)
{
    *saved_ep = pos.ep;
    pos.key ^= key_of_ep(pos.ep) ^ key_of_ep(GONE) ^ side_key;
    pos.ep = GONE;
    pos.side ^= BLACK;
}

void unmake_null(u8 saved_ep)
{
    pos.side ^= BLACK;
    pos.ep = saved_ep;
    pos.key ^= key_of_ep(pos.ep) ^ key_of_ep(GONE) ^ side_key;
}

/* ---- geometry and attack ---- */

int step_between(int from, int to)
{
    return line_step[(to - from) & 0xFF];
}

static int is_diagonal(int d)
{
    return d == 0x11 || d == 0x0F || d == -0x11 || d == -0x0F;
}

int reaches(int piece, int from, int to)
{
    int d = to - from, i, s;

    switch (KIND(piece)) {
    case PAWN:
        return SIDE(piece) == WHITE ? d == 0x0F || d == 0x11 : d == -0x0F || d == -0x11;
    case KNIGHT:
        for (i = 0; i < 8; i++)
            if (d == knight_step[i])
                return 1;
        return 0;
    case KING:
        return d != 0 && step_between(from, to) == d;
    default:
        s = step_between(from, to);
        return s != 0 && (KIND(piece) & (is_diagonal(s) ? 1 : 2)) != 0;
    }
}

int line_open(int from, int to)
{
    int d = step_between(from, to), s;

    for (s = from + d; s != to; s += d)
        if (pos.board[s])
            return 0;
    return 1;
}

int attacked(int square, int by)
{
    int i, s, forward = by == WHITE ? 0x10 : -0x10;

    for (i = -1; i <= 1; i += 2) {
        s = square - forward + i;
        if (!OFF(s) && pos.board[s] == (PAWN | by))
            return 1;
    }
    for (i = 0; i < 8; i++) {
        s = square + knight_step[i];
        if (!OFF(s) && pos.board[s] == (KNIGHT | by))
            return 1;
    }
    if (reaches(KING | by, pos.square[FIRST_SLOT(by)], square))
        return 1;
    for (i = 0; i < 8; i++) {
        int need = i < 4 ? 2 : 1;       /* straight lines: rook, queen; diagonals: bishop, queen */

        for (s = square + step[i]; !OFF(s) && !pos.board[s]; s += step[i])
            ;
        if (!OFF(s) && SIDE(pos.board[s]) == by && KIND(pos.board[s]) >= BISHOP && (pos.board[s] & need))
            return 1;
    }
    return 0;
}

int in_check(void)
{
    return attacked(pos.square[FIRST_SLOT(pos.side)], pos.side ^ BLACK);
}

int left_in_check(void)
{
    return attacked(pos.square[FIRST_SLOT(pos.side ^ BLACK)], pos.side);
}
