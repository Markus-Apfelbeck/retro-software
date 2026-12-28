/* notation_test.c -- host test of notation.c: SAN of known positions (disambiguation,
 * castling, e.p., promotion, check and mate), SAN parse = inverse of SAN for every legal move
 * of the perft suite's positions, and a PGN write/read round trip of a played game. */
#include <stdio.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "eval.h"
#include "notation.h"

static int fails;

static void expect_san(const char *fen, const char *uci, const char *want)
{
    static Board b;
    char san[12];
    u32 m;
    if (set_fen(&b, fen) != 0) { printf("FAIL bad test FEN %s\n", fen); fails++; return; }
    m = parse_uci_move(&b, uci);
    if (!m) { printf("FAIL %s: %s not legal\n", fen, uci); fails++; return; }
    san_of(&b, m, san);
    if (strcmp(san, want)) { printf("FAIL %s %s: %s, want %s\n", fen, uci, san, want); fails++; }
    if (san_parse(&b, want) != m) { printf("FAIL parse %s\n", want); fails++; }
}

/* A position of Positions/: read as openPGN reads it (no moves, a FEN), and each of `ucis` legal in it. */
static void expect_position(const char *path, const char *ucis)
{
    static PgnGame g;
    static Board b;
    static char text[4096];
    char uci[8];
    size_t n;
    FILE *f = fopen(path, "r");
    if (!f) { printf("FAIL %s: not there\n", path); fails++; return; }
    n = fread(text, 1, sizeof text - 1, f);
    fclose(f);
    text[n] = 0;
    if (pgn_read(text, &g) != 0 || g.nmoves != 0 || !g.fen[0] || set_fen(&b, g.fen) != 0) {
        printf("FAIL %s: not read as a position\n", path); fails++; return;
    }
    while (sscanf(ucis, "%7s", uci) == 1) {
        if (!parse_uci_move(&b, uci)) { printf("FAIL %s: %s not legal\n", path, uci); fails++; }
        ucis += strlen(uci);
        while (*ucis == ' ') ucis++;
    }
}

int main(int argc, char **argv)
{
    static Board b;
    static PgnGame g, h;
    static char text[65536];
    char line[512];
    u32 moves[MAX_MOVES];
    int i, n, positions = 0, checked = 0;
    FILE *f;

    init_tables();
    eval_init();
    /* disambiguation by file, by rank, by both; captures; castling; e.p.; promotion; mate */
    expect_san("1k6/8/8/8/8/8/8/R3K2R w KQ - 0 1", "a1d1", "Rd1");          /* h1 is blocked by the king */
    expect_san("1k6/8/8/8/8/8/8/R4RK1 w - - 0 1", "a1d1", "Rad1");
    expect_san("1k6/8/8/8/8/8/8/R3K2R w KQ - 0 1", "e1g1", "O-O");
    expect_san("1k6/8/8/8/8/8/8/R3K2R w KQ - 0 1", "e1c1", "O-O-O");
    expect_san("7k/8/8/R7/8/8/8/R3K3 w - - 0 1", "a1a3", "R1a3");
    expect_san("k7/8/8/1N6/8/1N3N2/8/4K3 w - - 0 1", "b3d4", "Nb3d4");     /* file and rank shared */
    expect_san("k7/8/8/1N6/8/1N3N2/8/4K3 w - - 0 1", "f3d4", "Nfd4");
    expect_san("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2", "e5d6", "exd6");
    expect_san("4k3/1P6/8/8/8/8/8/4K3 w - - 0 1", "b7b8q", "b8=Q+");
    expect_san("4k3/1P6/8/8/8/8/8/4K3 w - - 0 1", "b7b8n", "b8=N");
    expect_san("6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1", "a1a8", "Ra8#");
    /* SAN round trip over every legal move of the suite's positions */
    f = fopen(argc > 1 ? argv[1] : "../willi/tests/perftsuite.epd", "r");
    while (f && fgets(line, sizeof line, f)) {
        char *semi = strchr(line, ';');
        if (semi) *semi = 0;
        if (set_fen(&b, line) != 0) continue;
        positions++;
        n = gen_legal(&b, moves);
        for (i = 0; i < n; i++) {
            u32 replies[MAX_MOVES];
            char san[12];
            int j, r;
            san_of(&b, moves[i], san);
            if (san_parse(&b, san) != moves[i]) { printf("FAIL round trip %s %s\n", line, san); fails++; }
            checked++;
            make_move(&b, moves[i]);            /* and every reply: depth 2 below each position */
            r = gen_legal(&b, replies);
            for (j = 0; j < r; j++) {
                san_of(&b, replies[j], san);
                if (san_parse(&b, san) != replies[j]) { printf("FAIL round trip %s .. %s\n", line, san); fails++; }
                checked++;
            }
            unmake_move(&b);
        }
    }
    if (f) fclose(f);
    printf("san round trip: %d moves in %d positions\n", checked, positions);
    /* PGN: a game of first legal moves with a twist (move index by ply), written and read */
    set_fen(&b, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");
    memset(&g, 0, sizeof g);
    for (i = 0; i < 120 && !game_end(&b); i++) {
        n = gen_legal(&b, moves);
        g.moves[g.nmoves++] = moves[(i * 7 + 3) % n];
        make_move(&b, moves[(i * 7 + 3) % n]);
    }
    strcpy(g.result, "*");
    pgn_set_tag(&g, "Event", "notation test");
    pgn_set_tag(&g, "White", "CHESS040");
    pgn_set_tag(&g, "Black", "CHESS040");
    pgn_set_tag(&g, "TimeControl", "300+2");
    if (pgn_write(text, sizeof text, &g) < 0) { printf("FAIL write\n"); fails++; }
    n = pgn_read(text, &h);
    if (n != 0 || h.nmoves != g.nmoves || memcmp(h.moves, g.moves, g.nmoves * sizeof(u32))
        || strcmp(pgn_tag(&h, "TimeControl"), "300+2")) {
        printf("FAIL pgn round trip (%d, %d of %d moves)\n", n, h.nmoves, g.nmoves); fails++;
    }
    printf("pgn round trip: %d plies, end %d\n%.400s...\n", g.nmoves, game_end(&b), text);
    /* a PGN with comments, variations, NAGs and glued move numbers */
    n = pgn_read("[Event \"x\"]\n1.e4 {best} e5 (1...c5 2.Nf3) 2.Nf3!? $1 Nc6 3.Bb5 a6 1/2-1/2", &h);
    if (n != 0 || h.nmoves != 6 || strcmp(h.result, "1/2-1/2")) { printf("FAIL pgn parse %d %d\n", n, h.nmoves); fails++; }
    /* the app's positions (Positions/): each read as the app reads it, its special move legal */
    expect_position("Positions/castling-white.pgn", "e1g1 e1c1");
    expect_position("Positions/castling-black.pgn", "e8g8 e8c8");
    expect_position("Positions/en-passant-white.pgn", "e5d6");
    expect_position("Positions/en-passant-black.pgn", "e4d3");
    expect_position("Positions/promotion-white-a.pgn", "a7a8q a7a8r a7a8b a7a8n");
    expect_position("Positions/promotion-white-c.pgn", "c7c8q c7c8r c7c8b c7c8n");
    expect_position("Positions/promotion-black-d.pgn", "d2d1q d2d1r d2d1b d2d1n");
    expect_position("Positions/promotion-black-f.pgn", "f2f1q f2f1r f2f1b f2f1n");
    expect_position("Positions/mate-next.pgn", "e2f2");
    expect_position("Positions/pieces.pgn", "");
    printf("%s (%d failures)\n", fails ? "FAILED" : "all passed", fails);
    return fails != 0;
}
