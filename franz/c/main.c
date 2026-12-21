/*
 * main.c: the command line of the reference engine.
 *
 *   franz perft D FEN         leaf count to depth D, by root move
 *   franz suite FILE          every line "FEN ;D1 n ;D2 n ..." of a perft suite
 *   franz verify D FEN        what make and unmake keep, against the same computed afresh, on every line
 *   franz gate FILE           a search of every position of a gate file against its expected result
 *   franz bench D FILE        the file's positions to depth D as one signature
 *   franz record D FILE       writes such a file with the options given, for the tests of the machine code
 *   franz go D FEN            one search
 *
 * Options before the command (engine.h): losers-last two-banks root-tables banks=N quiet-table exact-blend
 * own-order ply-keys evasions.
 * The only file of the engine that uses the C library.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "engine.h"

static u32 perft(int depth)
{
    int i, start = move_top, end;
    u32 n = 0;

    if (options.evasions && in_check())
        generate_evasions();
    else
        generate(GEN_ALL);
    end = move_top;
    for (i = start; i < end; i++) {
        make(&moves[i]);
        if (!left_in_check())
            n += depth > 1 ? perft(depth - 1) : 1;
        unmake();
    }
    move_top = start;
    return n;
}

static void print_square(int s)
{
    printf("%c%c", 'a' + (s & 7), '1' + (s >> 4));
}

static int setup(const char *fen)
{
    if (set_position(fen)) {
        fprintf(stderr, "franz: not a position: %s\n", fen);
        return -1;
    }
    move_top = 0;
    return 0;
}

static int command_perft(int depth, const char *fen)
{
    int i, end;
    u32 total = 0;

    if (setup(fen))
        return 2;
    generate(GEN_ALL);
    end = move_top;
    for (i = 0; i < end; i++) {
        u32 n;

        make(&moves[i]);
        if (!left_in_check()) {
            n = depth > 1 ? perft(depth - 1) : 1;
            total += n;
            print_square(moves[i].from);
            print_square(moves[i].to);
            if (moves[i].flag & F_PROMOTION)
                putchar("??nk?brq"[moves[i].flag & F_PROMOTION]);
            printf(" %u\n", n);
        }
        unmake();
    }
    printf("perft %d %u\n", depth, total);
    return 0;
}

static int command_suite(const char *path, u32 limit)
{
    char line[512], *p;
    FILE *f = fopen(path, "r");
    int positions = 0, wrong = 0;
    double leaves = 0;

    if (!f) {
        perror(path);
        return 2;
    }
    while (fgets(line, sizeof line, f)) {
        p = strchr(line, ';');
        if (!p || line[0] == '#')
            continue;
        *p++ = 0;
        if (setup(line))
            return 2;
        positions++;
        while (p) {
            int depth;
            u32 want, got;

            if (sscanf(p, "D%d %u", &depth, &want) == 2 && want <= limit) {
                got = perft(depth);
                leaves += got;
                if (got != want) {
                    printf("WRONG %s depth %d: %u, expected %u\n", line, depth, got, want);
                    wrong++;
                }
            }
            p = strchr(p, ';');
            if (p)
                p++;
        }
    }
    fclose(f);
    printf("suite: %d positions, %.0f leaves, %d wrong\n", positions, leaves, wrong);
    return wrong != 0;
}

/*
 * A gate file: "depth|FEN|move|score|nodes" a line. Every position is searched from a clean start and compared; score "-"
 * is not compared.
 */
static int command_gate(const char *path)
{
    char line[512], *field[5], got[16];
    FILE *f = fopen(path, "r");
    Limits limits;
    Result r;
    double total = 0;
    int positions = 0, wrong = 0, i;

    if (!f) {
        perror(path);
        return 2;
    }
    limits.max_nodes = 0;
    while (fgets(line, sizeof line, f)) {
        line[strcspn(line, "\r\n")] = 0;
        if (line[0] == '#')
            continue;
        field[0] = line;
        for (i = 1; i < 5 && field[i - 1]; i++) {
            field[i] = strchr(field[i - 1], '|');
            if (field[i])
                *field[i]++ = 0;
        }
        if (i < 5 || !field[4] || setup(field[1])) {
            fprintf(stderr, "franz: %s: cannot read line %s\n", path, line);
            return 2;
        }
        search_reset();
        limits.max_depth = atoi(field[0]);
        think(&limits, &r);
        sprintf(got, "%02x%02x%02x", r.best.from, r.best.to, r.best.flag);
        if (strcmp(got, field[2]) || r.nodes != (u32)strtoul(field[4], 0, 10)
            || (strcmp(field[3], "-") && r.score != atoi(field[3]))) {
            if (wrong++ < 10)
                printf("DIFFERENT %s: %s score %d nodes %u, expected %s %s %s\n", field[1], got, r.score, r.nodes,
                       field[2], field[3], field[4]);
        }
        total += r.nodes;
        positions++;
    }
    fclose(f);
    printf("gate: %d positions, %.0f nodes, %d different\n", positions, total, wrong);
    return wrong != 0;
}

/*
 * The bench: the positions of a gate file searched to one depth, folded into one number (move, score and nodes of
 * each). It names a search: two programs with the same signature visit the same trees.
 */
static int command_bench(int depth, const char *path)
{
    char line[512], *fen, *end;
    FILE *f = fopen(path, "r");
    Limits limits;
    Result r;
    u32 signature = 0x811C9DC5u, total = 0;
    int i;

    if (!f) {
        perror(path);
        return 2;
    }
    limits.max_depth = depth;
    limits.max_nodes = 0;
    while (fgets(line, sizeof line, f)) {
        u32 part[3];

        fen = strchr(line, '|');
        if (line[0] == '#' || !fen)
            continue;
        end = strchr(++fen, '|');
        if (end)
            *end = 0;
        if (setup(fen))
            return 2;
        search_reset();
        think(&limits, &r);
        part[0] = (u32)r.best.from << 16 | (u32)r.best.to << 8 | r.best.flag;
        part[1] = (u32)r.score;
        part[2] = r.nodes;
        for (i = 0; i < 3; i++)
            signature = ((signature ^ part[i]) * 0x01000193u) & 0xFFFFFFFFu;
        total += r.nodes;
    }
    fclose(f);
    printf("bench depth %d nodes %u signature %08x\n", depth, total, signature);
    return 0;
}

/* Walks every line to a depth and compares what make and unmake keep with the same computed afresh. */
static int walk(int depth)
{
    static Position before;     /* only compared at the leaves, so one copy serves */
    int i, start = move_top, end;

    before = pos;
    compute_state();
    if (before.mg != pos.mg || before.eg != pos.eg || before.key != pos.key || before.phase != pos.phase
        || memcmp(before.count, pos.count, sizeof pos.count))
        return 1;
    if (depth == 0)
        return 0;
    generate(GEN_ALL);
    end = move_top;
    for (i = start; i < end; i++) {
        make(&moves[i]);
        if (!left_in_check() && walk(depth - 1))
            return 1;
        unmake();
    }
    move_top = start;
    return 0;
}

static int command_verify(int depth, const char *fen)
{
    if (setup(fen))
        return 2;
    if (walk(depth)) {
        printf("verify: the kept state is wrong below %s\n", fen);
        return 1;
    }
    printf("verify depth %d: ok\n", depth);
    return 0;
}

/* Writes a gate file: the positions of a gate file searched to a depth (0: the file's own) with the options given. */
static int command_record(int depth, const char *path)
{
    char line[512], *fen, *end;
    FILE *f = fopen(path, "r");
    Limits limits;
    Result r;

    if (!f) {
        perror(path);
        return 2;
    }
    limits.max_nodes = 0;
    while (fgets(line, sizeof line, f)) {
        fen = strchr(line, '|');
        if (line[0] == '#' || !fen)
            continue;
        end = strchr(++fen, '|');
        if (end)
            *end = 0;
        if (setup(fen))
            return 2;
        search_reset();
        limits.max_depth = depth ? depth : atoi(line);
        think(&limits, &r);
        printf("%d|%s|%02x%02x%02x|%d|%u\n", limits.max_depth, fen, r.best.from, r.best.to, r.best.flag, r.score,
               r.nodes);
    }
    fclose(f);
    return 0;
}

static int command_go(int depth, const char *fen)
{
    Limits limits;
    Result r;

    search_reset();
    if (setup(fen))
        return 2;
    limits.max_depth = depth;
    limits.max_nodes = 0;
    think(&limits, &r);
    printf("best ");
    print_square(r.best.from);
    print_square(r.best.to);
    printf(" score %d depth %d nodes %u\n", r.score, r.depth, r.nodes);
    return 0;
}

int main(int argc, char **argv)
{
    init_tables();
    for (; argc > 1; argv++, argc--) {
        if (!strcmp(argv[1], "losers-last"))
            options.losers_last = 1;
        else if (!strcmp(argv[1], "two-banks"))
            options.two_banks = 1;
        else if (!strcmp(argv[1], "root-tables"))
            options.root_tables = 1;
        else if (!strncmp(argv[1], "banks=", 6))
            options.banks = atoi(argv[1] + 6);
        else if (!strcmp(argv[1], "quiet-table"))
            options.quiet_table = 1;
        else if (!strcmp(argv[1], "exact-blend"))
            options.exact_blend = 1;
        else if (!strcmp(argv[1], "own-order"))
            options.own_order = 1;
        else if (!strcmp(argv[1], "ply-keys"))
            options.ply_keys = 1;
        else if (!strcmp(argv[1], "evasions"))
            options.evasions = 1;
        else
            break;
    }
    if (argc == 4 && !strcmp(argv[1], "perft"))
        return command_perft(atoi(argv[2]), argv[3]);
    if ((argc == 3 || argc == 4) && !strcmp(argv[1], "suite"))
        return command_suite(argv[2], argc == 4 ? (u32)strtoul(argv[3], 0, 10) : 0xFFFFFFFFu);
    if (argc == 4 && !strcmp(argv[1], "verify"))
        return command_verify(atoi(argv[2]), argv[3]);
    if (argc == 3 && !strcmp(argv[1], "gate"))
        return command_gate(argv[2]);
    if (argc == 4 && !strcmp(argv[1], "bench"))
        return command_bench(atoi(argv[2]), argv[3]);
    if (argc == 4 && !strcmp(argv[1], "record"))
        return command_record(atoi(argv[2]), argv[3]);
    if (argc == 4 && !strcmp(argv[1], "go"))
        return command_go(atoi(argv[2]), argv[3]);
    fputs("usage: franz [OPTION ...] perft D FEN | suite FILE [MAX] | verify D FEN | gate FILE | bench D FILE\n"
          "       | record D FILE | go D FEN\n", stderr);
    return 2;
}
