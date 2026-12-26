/*
 * pgn.c -- a game as text (pgn.h).
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <string.h>
#include "movegen.h"
#include "game.h"
#include "pgn.h"

const char *pgn_result(void)
{
    int side = game_board()->side;
    switch (game_state()) {
    case GAME_ON:
    case GAME_LONG:
        return "*";
    case GAME_TIME:
        if (!game_can_mate(!side))
            return "1/2-1/2";
        /* fall through */
    case GAME_MATE:
        return side == WHITE ? "0-1" : "1-0";
    }
    return "1/2-1/2";
}

/* A tag's value: a quotation mark and a backslash are written with a backslash before them (8.1.1). */
static char *tag(char *o, const char *name, const char *value, const char *newline)
{
    o += sprintf(o, "[%s \"", name);
    for (; *value; value++) {
        if (*value == '"' || *value == '\\')
            *o++ = '\\';
        *o++ = *value;
    }
    return o + sprintf(o, "\"]%s", newline);
}

/* One word of the moves; lines have fewer than 80 characters (8.2.1). */
static char *word(char *o, int *column, const char *w, const char *newline)
{
    int n = (int)strlen(w);
    if (*column && *column + 1 + n > 79) {
        o += sprintf(o, "%s", newline);
        *column = 0;
    }
    if (*column) {
        *o++ = ' ';
        ++*column;
    }
    *column += n;
    return o + sprintf(o, "%s", w);
}

int pgn_write(char *out, const PgnNames *names, const char *newline)
{
    char *o = out, w[16];
    int i, column = 0, side = game_first_side(), n = game_first();

    o = tag(o, "Event", "Casual game", newline);
    o = tag(o, "Site", "?", newline);
    o = tag(o, "Date", names->date, newline);
    o = tag(o, "Round", "-", newline);
    o = tag(o, "White", names->white, newline);
    o = tag(o, "Black", names->black, newline);
    o = tag(o, "Result", pgn_result(), newline);
    if (game_start()) {
        o = tag(o, "SetUp", "1", newline);
        o = tag(o, "FEN", game_start(), newline);
    }
    if (game_state() == GAME_TIME)
        o = tag(o, "Termination", "time forfeit", newline);
    o += sprintf(o, "%s", newline);
    for (i = 0; i < game_count(); i++) {
        if (side == WHITE || i == 0) {
            sprintf(w, side == WHITE ? "%d." : "%d...", n);
            o = word(o, &column, w, newline);
        }
        o = word(o, &column, game_text(i), newline);
        n += side == BLACK;
        side = !side;
    }
    o = word(o, &column, pgn_result(), newline);
    o += sprintf(o, "%s", newline);
    return (int)(o - out);
}

static int blank(int c)
{
    return c == ' ' || c == '\t' || c == '\r' || c == '\n';
}

/* The value of the tag at p, which stands on its '[', if its name is `name`. */
static int value(const char *p, const char *name, char *out, int size)
{
    int n = (int)strlen(name), k = 0;
    for (p++; blank(*p); p++)
        ;
    if (strncmp(p, name, (size_t)n) || !blank(p[n]))
        return 0;
    for (p += n; blank(*p); p++)
        ;
    if (*p++ != '"')
        return 0;
    for (; *p && *p != '"' && *p != '\n'; p++) {
        if (*p == '\\' && p[1])
            p++;
        if (k < size - 1)
            out[k++] = *p;
    }
    out[k] = 0;
    return 1;
}

int pgn_read(const char *text, PgnNames *names)
{
    char fen[100], w[16];
    const char *p = text;
    int n, deep = 0, made = 0, tags = 0;
    PgnNames got;

    strcpy(got.white, "?");
    strcpy(got.black, "?");
    strcpy(got.date, "????.??.??");
    *fen = 0;
    if (!strncmp(p, "\357\273\277", 3))         /* a mark some editors put before a text */
        p += 3;
    for (;;) {                                  /* the tags */
        while (blank(*p))
            p++;
        if (*p != '[')
            break;
        value(p, "White", got.white, sizeof got.white);
        value(p, "Black", got.black, sizeof got.black);
        value(p, "Date", got.date, sizeof got.date);
        value(p, "FEN", fen, sizeof fen);
        for (tags++; *p && *p != '\n' && *p != ']'; p++)
            if (*p == '"')                      /* a bracket in a value ends nothing */
                for (p++; p[0] && p[0] != '"' && p[0] != '\n' && p[1]; p++)
                    p += *p == '\\';
        if (*p)
            p++;
    }
    if (!tags) {                                /* without tags it must at least begin like a game */
        const char *q = p;
        while (*q >= '0' && *q <= '9')
            q++;
        if (q == p || *q != '.')
            return -1;
    }
    if (*fen) {
        if (!game_set(fen))
            return -1;
    } else {
        game_new();
    }
    *names = got;
    while (*p) {
        if (*p == '{') {                        /* a remark */
            while (*p && *p != '}')
                p++;
            p += *p != 0;
        } else if (*p == ';' || (*p == '%' && (p == text || p[-1] == '\n'))) {
            while (*p && *p != '\n')
                p++;
        } else if (*p == '(' || *p == ')') {    /* another line of play */
            deep += *p++ == '(' ? 1 : -1;
        } else if (blank(*p) || *p == '.') {
            p++;
        } else if (*p == '$') {
            for (p++; *p >= '0' && *p <= '9'; p++)
                ;
        } else if (*p == '*' || *p == '[') {
            break;                              /* the end, or the next game */
        } else {
            for (n = 0; *p && !blank(*p) && !strchr("{}();.$*[", *p); p++)
                if (n < 15)
                    w[n++] = *p;
            w[n] = 0;
            if (n == 0) {
                p++;                            /* a sign that belongs nowhere */
                continue;
            }
            if (deep > 0 || strspn(w, "0123456789") == (size_t)n || strspn(w, "!?") == (size_t)n)
                continue;
            if (!strcmp(w, "1-0") || !strcmp(w, "0-1") || !strncmp(w, "1/2", 3))
                break;
            if (!game_play(game_read(w)))
                return made + 1;
            made++;
        }
    }
    return 0;
}
