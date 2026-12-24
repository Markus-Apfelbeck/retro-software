/*
 * menu.c -- the menu of the drawn board: one list of everything the program can do, by mouse or by the cursor keys and
 * Return; the lesson "What is a gambit?" and the list of gambits, each played on the board step by step; the keys. What the
 * player chooses comes back as a command line, the same that can be typed, so that there is one way through the program.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <string.h>
#include "view.h"
#include "menu.h"
#include "../front/front.h"

#define START "RNBQKBNRPPPPPPPP                                pppppppprnbqkbnr"

/* ---- a list ---- */

/* The row that the player chooses, or -1 (Esc, Tab, the right button, the button below). LEFT and RIGHT choose as Return does. */
static int choose(Panel *p)
{
    for (;;) {
        ViewEvent e;
        int step = 0;
        view_panel(p);
        view_wait(&e);
        if (e.kind == EV_END || e.kind == EV_MENU || e.kind == EV_BUTTON)
            return -1;
        if (e.kind == EV_ROW && p->label[e.value]) {
            p->chosen = e.value;
            return e.value;
        }
        if (e.kind != EV_KEY)
            continue;
        if (e.value == 27 || e.value == 9)
            return -1;
        if (e.value == 13 || e.value == ' ' || e.value == KEY_RIGHT || e.value == KEY_LEFT)
            return p->chosen;
        step = e.value == KEY_DOWN ? 1 : e.value == KEY_UP ? p->rows - 1 : 0;
        if (step)
            do
                p->chosen = (p->chosen + step) % p->rows;
            while (!p->label[p->chosen]);
    }
}

/* ---- pages: a text beside a board on which moves are shown ---- */

static View page;

static void page_begin(const char *name)
{
    memset(&page, 0, sizeof page);
    memcpy(page.piece, START, 64);
    page.mark[0] = page.mark[1] = page.chosen = page.check = page.slide_from = -1;
    page.name[0] = page.name[1] = "";
    page.to_move = 2;
    page.balance = -1;
    page.page = 1;
    page.opening = name;
}

static void page_ply(unsigned int ply, int glide)
{
    front_apply(page.piece, ply);
    page.mark[0] = FROM16(ply);
    page.mark[1] = TO16(ply);
    page.slide_from = glide ? FROM16(ply) : -1;
    page.slide_to = TO16(ply);
}

/* 1 forward, -1 back, 0: enough */
static int page_turn(int first, int last)
{
    page.button = text(last ? TXT_DONE : TXT_NEXT_STEP);
    view_show(&page);
    page.slide_from = -1;
    for (;;) {
        ViewEvent e;
        view_wait(&e);
        if (e.kind == EV_END || e.kind == EV_MENU || (e.kind == EV_KEY && (e.value == 27 || e.value == 9)))
            return 0;
        if (e.kind == EV_KEY && (e.value == 8 || e.value == KEY_LEFT || e.value == KEY_UP)) {
            if (!first)
                return -1;
        } else if (e.kind != EV_TICK && !(e.kind == EV_KEY && (e.value == KEY_HELP)))
            return last ? 0 : 1;
    }
}

static void lesson(void)
{
    int step = 0, turn = 1, i, j;
    page_begin(text(TXT_LESSON));
    while (turn) {
        const LessonStep *s = &front_lesson[step];
        page.side_text = text(s->text);
        sprintf(page.line, "%d / %d", step + 1, front_lesson_steps);
        if (turn < 0) {                 /* back: the position is made again from the start */
            memcpy(page.piece, START, 64);
            page.mark[0] = page.mark[1] = -1;
            for (i = 0; i <= step; i++)
                for (j = 0; j < front_lesson[i].plies; j++)
                    page_ply(front_lesson[i].ply[j], 0);
        } else
            for (j = 0; j < s->plies; j++) {
                if (j) {
                    view_show(&page);
                    for (i = 0; i < 15; i++)
                        screen_field();
                }
                page_ply(s->ply[j], 1);
            }
        turn = page_turn(step == 0, step == front_lesson_steps - 1);
        step += turn;
    }
}

/* "1 d4 d5 2 c4" from "d4 d5 c4" */
static void numbered(char *out, const char *line)
{
    int ply = 0, begins = 1;
    for (; *line; line++) {
        if (begins && !(ply++ & 1))
            out += sprintf(out, "%d ", (ply + 1) / 2);
        begins = *line == ' ';
        *out++ = *line;
    }
    *out = 0;
}

static void gambit_page(int g)
{
    static char words[2][220];          /* two in turn, for the view knows a new text by its address */
    static int turn_of;
    const Gambit *t = &front_gambits[g];
    int step = 0, turn = 1, i;
    char *w = words[turn_of ^= 1];
    page_begin(t->name);
    sprintf(w, "%s. %s%s. %s%s. %s", t->name, text(TXT_GIVES), t->gives, text(TXT_GETS), t->gets, t->idea);
    page.side_text = w;
    page.flip = t->black;
    numbered(page.line, t->line);
    while (turn) {
        if (turn < 0) {
            memcpy(page.piece, START, 64);
            page.mark[0] = page.mark[1] = -1;
            for (i = 0; i < step; i++)
                page_ply(front_plies[t->first + i], 0);
        } else if (step)
            page_ply(front_plies[t->first + step - 1], 1);
        turn = page_turn(step == 0, step == t->moves);
        step += turn;
    }
}

static void gambits(void)
{
    int from = 0, each = PANEL_ROWS - 3;
    for (;;) {
        Panel p;
        int i, k;
        memset(&p, 0, sizeof p);
        p.title = text(TXT_GAMBIT_LIST);
        for (i = 0; i < each; i++)
            if (from + i < front_gambit_count) {
                p.label[i] = front_gambits[from + i].name;
                p.value[i] = text(front_gambits[from + i].black ? TXT_BLACK_SIDE : TXT_WHITE_SIDE);
            }
        p.label[each] = text(TXT_PAGE_NEXT);
        p.label[each + 1] = text(TXT_BACK_TO_GAME);
        p.rows = each + 2;
        k = choose(&p);
        if (k < 0 || k == each + 1)
            return;
        if (k == each)
            from = from + each < front_gambit_count ? from + each : 0;
        else
            gambit_page(from + k);
    }
}

static void keys(void)
{
    Panel p;
    int i;
    memset(&p, 0, sizeof p);
    p.title = text(TXT_KEYS);
    for (i = 0; i < 11; i++)
        p.label[i + (i > 2)] = text(TXT_HELP_1 + i);
    p.label[13] = text(TXT_BACK_TO_GAME);
    p.rows = 14;
    p.chosen = 13;
    choose(&p);
}

/* ---- the menu ---- */

enum { NEW_WHITE, NEW_BLACK, NEW_TWO, BACK, SIDES, LEVEL, PONDER, GAMBITS, LESSON, LIST, SOUND, MUSIC, COLOURS, TURN, KEYS, QUIT, LEAVE, ROWS };

int menu_choose(const MenuState *m, int *row, char line[40])
{
    static const short labels[ROWS] = {
        TXT_NEW_WHITE, TXT_NEW_BLACK, TXT_NEW_TWO, TXT_TAKE_BACK, TXT_CHANGE_SIDES, TXT_LEVEL, TXT_PONDER, TXT_GAMBITS_PLAYED, TXT_LESSON, TXT_GAMBIT_LIST,
        TXT_SOUND, TXT_MUSIC, TXT_COLOURS, TXT_TURN_BOARD, TXT_KEYS, TXT_QUIT, TXT_BACK_TO_GAME
    };
    static const char *const commands[ROWS] = { "new white", "new black", "new two", "back", "go", 0, 0, 0, 0, 0, 0, 0, 0, "flip", 0, "quit", 0 };
    static const unsigned char levels[] = { 5, 10, 15, 30, 60, 180 };
    static const char *const often[] = { "off", "sometimes", "often" };
    static char seconds[8];
    Panel p;
    int i, k;
    *line = 0;
    for (;;) {
        memset(&p, 0, sizeof p);
        p.title = text(TXT_MENU);
        p.rows = ROWS;
        p.chosen = *row;
        for (i = 0; i < ROWS; i++)
            p.label[i] = text(labels[i]);
        sprintf(seconds, "%ld", m->seconds);
        p.value[LEVEL] = m->seconds ? seconds : "-";
        p.value[PONDER] = text(m->ponder ? TXT_ON : TXT_OFF);
        p.value[GAMBITS] = text(m->gambits == 0 ? TXT_OFF : m->gambits == 1 ? TXT_SOMETIMES : TXT_OFTEN);
        p.value[SOUND] = text(m->sound ? TXT_ON : TXT_OFF);
        p.value[MUSIC] = text(m->music ? TXT_ON : TXT_OFF);
        p.value[COLOURS] = text(m->walnut ? TXT_WALNUT : TXT_MIDNIGHT);
        k = choose(&p);
        *row = k < 0 ? 0 : k;
        switch (k) {
        case LEVEL:
            for (i = 0; i < (int)sizeof levels && levels[i] <= m->seconds; i++)
                ;
            sprintf(line, "time %d", levels[i % sizeof levels]);
            return 1;
        case PONDER:
            strcpy(line, m->ponder ? "ponder off" : "ponder on");
            return 1;
        case GAMBITS:
            sprintf(line, "gambits %s", often[(m->gambits + 1) % 3]);
            return 1;
        case SOUND:
            strcpy(line, m->sound ? "sound off" : "sound on");
            return 1;
        case MUSIC:
            strcpy(line, m->music ? "music off" : "music on");
            return 1;
        case COLOURS:
            strcpy(line, m->walnut ? "colours midnight" : "colours walnut");
            return 1;
        case LESSON:
            lesson();
            break;
        case LIST:
            gambits();
            break;
        case KEYS:
            keys();
            break;
        case -1:
        case LEAVE:
            return 0;
        default:
            strcpy(line, commands[k]);
            return 0;
        }
    }
}
