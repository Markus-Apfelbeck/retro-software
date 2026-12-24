/*
 * test_game.c -- the window's game against known games: notation, ends of a game, repetition, taking back, games as text. Runs on
 * any host.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <string.h>
#include "movegen.h"
#include "game.h"
#include "pgn.h"

static int faults;

static void check(const char *what, int good)
{
    if (!good)
        faults++;
    printf("%s %s\n", good ? "PASS" : "FAIL", what);
}

/* Plays moves in the UCI form from the start; the last one's text must be `text`, and the game's state `state`. */
static void play(const char *what, const char *moves, const char *text, int state)
{
    char m[8];
    int n, good = 1;
    Board before;

    game_new();
    memcpy(&before, game_board(), sizeof before);
    while (sscanf(moves, "%7s%n", m, &n) == 1) {
        good &= game_play(parse_uci_move(game_board(), m));
        moves += n;
    }
    good &= strcmp(game_text(game_count() - 1), text) == 0 && game_state() == state;
    if (!good)
        printf("  %s, state %d\n", game_text(game_count() - 1), game_state());
    while (game_back())
        ;
    good &= before.key_lo == game_board()->key_lo && before.key_hi == game_board()->key_hi && game_count() == 0;
    check(what, good);
}

/* Reads a text; its last move, the count of moves and the answer of pgn_read() must be these; written and read again, the same. */
static void text(const char *what, const char *t, int answer, int moves, const char *last)
{
    static char one[PGN_SIZE], two[PGN_SIZE];
    PgnNames names;
    int got, good;

    game_new();
    got = pgn_read(t, &names);
    good = got == answer && game_count() == moves && (!moves || !strcmp(game_text(moves - 1), last));
    if (!good)
        printf("  %d, %d moves, %s\n", got, game_count(), game_count() ? game_text(game_count() - 1) : "");
    if (got >= 0) {
        pgn_write(one, &names, "\n");
        good &= pgn_read(one, &names) == 0 && game_count() == moves;
        pgn_write(two, &names, "\n");
        good &= strcmp(one, two) == 0;
    }
    check(what, good);
}

int main(void)
{
    u32 moves[64];

    play("mate", "f2f3 e7e5 g2g4 d8h4", "Qh4#", GAME_MATE);
    play("check and capture", "e2e4 e7e5 d1h5 b8c6 h5f7", "Qxf7+", GAME_ON);
    play("castling", "e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 e1g1", "O-O", GAME_ON);
    play("castling to the queen's side", "d2d4 d7d5 b1c3 b8c6 c1f4 c8f5 d1d2 d8d7 e1c1", "O-O-O", GAME_ON);
    play("en passant", "e2e4 a7a6 e4e5 d7d5 e5d6", "exd6", GAME_ON);
    play("promotion", "a2a4 b7b5 a4b5 a7a6 b5a6 c8b7 a6b7 d7d6 b7a8n", "bxa8=N", GAME_ON);
    play("two knights by file", "g1f3 a7a6 d2d3 a6a5 b1d2", "Nbd2", GAME_ON);
    play("two rooks by rank", "a2a4 h7h6 a1a3 h6h5 h2h4 a7a6 a3h3 a6a5 h3g3 b7b6 h1h3 b6b5 h3h1 b5b4 g3h3 b4b3 h1h2",
         "R1h2", GAME_ON);
    play("a third time", "g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8", "Ng8", GAME_REPETITION);
    play("not yet a third time: the first had an en-passant right", "a2a3 a7a6 a3a4 a6a5 e2e4 b7b6 e4e5 d7d5 g1f3 g8f6 f3g1 f6g8 "
         "g1f3 b8c6 f3g1 c6b8", "Nb8", GAME_ON);
    play("stalemate", "e2e3 a7a5 d1h5 a8a6 h5a5 h7h5 h2h4 a6h6 a5c7 f7f6 c7d7 e8f7 d7b7 d8d3 b7b8 d3h7 b8c8 f7g6 c8e6", "Qe6",
         GAME_STALEMATE);

    game_new();
    check("a knight's targets", game_targets(SQ(6, 0), moves) == 2);
    check("no move from an empty square", game_targets(SQ(4, 3), moves) == 0);
    check("an illegal move is refused", !game_play(MOVE(SQ(4, 1), SQ(4, 4), 0, 0)) && game_count() == 0);
    check("nothing to take back", !game_back());
    set_fen(game_board(), "8/8/4k3/8/8/3BK3/8/8 w - - 0 1");
    check("king and bishop against king", game_state() == GAME_MATERIAL);
    set_fen(game_board(), "8/8/4k3/8/8/3NK3/7n/8 w - - 0 1");
    check("a knight each can still mate", game_state() == GAME_ON);
    check("an impossible position is refused", !game_set("8/8/4k3/8/8/4K3/8/P7 w - - 0 1") && !game_set("4k3/4R3/8/8/8/4K3/8/8 w - - 0 1")
          && !game_set("nonsense") && !game_set("4k3/8/8/8/8/8/8/8 w - - 0 1") && game_state() == GAME_ON);
    check("rights that the pieces do not bear out", game_set("4k3/8/8/8/8/8/8/4K2R w KQkq e6 -5 0")
          && !strcmp(game_start(), "4k3/8/8/8/8/8/8/4K2R w K - 0 1"));
    text("a game with remarks, variations and marks", "[Event \"a \\\"b\\\" [c]\"]\n[White \"W. Hite\"]\n\n1. e4! {the } e5 (1... c5 2. Nf3 (2. c3) d6) "
         "2.Nf3 $1 Nc6 ; a remark\n3. Bb5 a6 4. Bxc6 dxc6 5. 0-0 1/2-1/2\n\n[Event \"next\"]\n1. d4", 0, 9, "O-O");
    text("without tags", "1. d4 d5 2. c4 *", 0, 3, "c4");
    text("from a position", "[SetUp \"1\"]\n[FEN \"4k3/P7/8/8/8/8/8/4K3 b - - 0 30\"]\n\n30... Kd7 31. a8=Q Kc7 *", 0, 3, "Kc7");
    text("a move that cannot be", "1. e4 e5 2. Ke3", 3, 2, "e5");
    text("two pieces could go there", "1. Nf3 a6 2. d3 a5 3. Nd2", 5, 4, "a5");
    text("too much said is still a move", "1. e2-e4 e7e5 2. Ng1f3 *", 0, 3, "Nf3");
    text("no game", "Dear reader", -1, 0, "");
    text("nothing", "", -1, 0, "");
    text("an impossible position", "[FEN \"8/8/8/8/8/8/8/8 w - - 0 1\"]\n\n*", -1, 0, "");
    text("an open quotation mark", "[White \"x", 0, 0, "");
    {
        char line[80];
        game_new();
        game_line("e2e4 e7e5 d1h5 b8c6 f1c4 g8f6 h5f7", line, sizeof line);
        check("an engine's line", !strcmp(line, "1.e4 e5 2.Qh5 Nc6 3.Bc4 Nf6 4.Qxf7#") && game_count() == 0 && game_board()->ply == 0);
        game_line("f2f3 e7e5 g2g4 d8h4", line, sizeof line);
        check("an engine's line that ends in mate", !strcmp(line, "1.f3 e5 2.g4 Qh4#"));
        game_line("e2e4 e7e5 d1h5", line, 12);
        check("an engine's line, cut", !strcmp(line, "1.e4 e5"));
    }
    {
        int i;                          /* the longest game, with the longest moves there are: does it fit? */
        static char all[PGN_SIZE];
        static PgnNames n = { "W", "B", "2026.12.24" };
        for (game_new(), i = 0; i < 90; i++)
            game_play(game_read(i & 1 ? (i & 2 ? "Ng8" : "Nf6") : (i & 2 ? "Ng1" : "Nf3")));
        check("a draw is written as one", game_state() == GAME_REPETITION && pgn_write(all, &n, "\r\n") > 0 && strstr(all, "1/2-1/2") != 0
              && GAME_MOVES * 13 + 1200 < PGN_SIZE);
    }
    printf("%s\n", faults ? "test_game: FAILED" : "test_game: all checks pass");
    return faults != 0;
}
