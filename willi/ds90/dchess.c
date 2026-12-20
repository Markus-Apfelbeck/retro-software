/*
 * dchess.c -- chess on a DIAB DS90-10 under D-NIX 5.3, played on a DEC VT340 in ReGIS.
 *
 *   dchess [-l /dev/tty02] [-b 19200] [-t 30] [-d depth] [-c black|white|none] [-i 300] [-k] [-n]
 *
 * The engine is Willi's light profile (../c and the 68000 routines of ../m68k/68000); this file
 * owns the serial line. The program opens the terminal's line itself and holds it open for the
 * whole game: D-NIX resets a line to its defaults when the last process closes it, so the speed
 * and the flow control must be set by the process that uses them.
 *
 * The line: 19200 baud by default, the VT340's highest Comm 1 speed (EK-VT3XX-TP-002, pp. 271-
 * 272); 7 data bits, even parity, as the VT340 is set; XON/XOFF honoured on output (IXON), since
 * the terminal's ReGIS interpreter cannot keep up with a full board at 19200 (it sent 19
 * XOFFs); raw input, no echo (the program draws what is typed), and a read that returns after
 * half a second without a key (VMIN 0, VTIME 5: game.h's TICKS), which is the clock of the idle
 * reset and of the graphics input's re-arming below: -i seconds
 * without a key reset a game in progress (default 300, 0 never), a finished game stays OVER_WAIT
 * (60) seconds. -k is the public exhibit's kiosk mode: 'quit' starts a new game instead.
 *
 * Keys and clicks: while it waits for the player, dchess keeps the VT340's one-shot
 * graphics input armed (ReGIS R(P(I)), GP ch. 15). A key then ends the input and comes back as
 * itself with the cursor's position ("e[286,360]" CR; on our firmware model the key sometimes
 * after the CR), and is taken as typed; a mouse button comes back as ESC [ 2 4 n ~ before the
 * position: the left one (or Space) picks a piece and then its square, the right one drops the
 * pick. The input is armed again after each report, where the cursor was. -n leaves graphics
 * input off (a terminal or a socket without ReGIS input: typed moves only). -b 9600 matches a
 * VT340 left at its default; the project's DS90 exhibit has run the line at 9600 whatever is set.
 *
 * Nothing here runs a shell command (no system(), popen() or exec); the one line a player types
 * to start the program is far below the 256 characters of the D-NIX console line.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <signal.h>
#include <fcntl.h>
#ifdef DNIX
#include <termio.h>
#ifdef __GNUC__
#include <unistd.h>             /* the host's check build of the D-NIX branch */
#else
extern int read(), write();     /* D-NIX 5.3 has no <unistd.h> */
#endif
#else
#include <termios.h>
#include <unistd.h>
#endif
#include "board.h"
#include "movegen.h"
#include "eval.h"
#include "search.h"
#include "regis.h"
#include "game.h"

static int fd = -1;
#ifdef DNIX
static struct termio saved;
#else
static struct termios saved;
#endif
static int have_saved;

static void restore(void)
{
    if (fd >= 0 && have_saved) {
#ifdef DNIX
        ioctl(fd, TCSETAW, &saved);
#else
        tcsetattr(fd, TCSADRAIN, &saved);
#endif
    }
}

static void on_signal(int sig)
{
    restore();
    exit(128 + sig);
}

/* The line: speed, 7E1, XON/XOFF on output, raw input. Returns 0, or -1 with a message. */
static int set_line(int speed)
{
#ifdef DNIX
    struct termio t;
    if (ioctl(fd, TCGETA, &saved) < 0)
        return -1;
    have_saved = 1;
    t = saved;
    t.c_iflag = IXON | ISTRIP;
    t.c_oflag = 0;
    t.c_cflag = (speed == 9600 ? B9600 : B19200) | CS7 | PARENB | CREAD | CLOCAL;
    t.c_lflag = 0;
    t.c_cc[VMIN] = 0;
    t.c_cc[VTIME] = 10 / TICKS;
    return ioctl(fd, TCSETAW, &t) < 0 ? -1 : 0;
#else
    struct termios t;
    if (tcgetattr(fd, &saved) < 0)
        return -1;
    have_saved = 1;
    t = saved;
    t.c_iflag = IXON | ISTRIP;
    t.c_oflag = 0;
    t.c_cflag = CS7 | PARENB | CREAD | CLOCAL;
    t.c_lflag = 0;
    t.c_cc[VMIN] = 0;
    t.c_cc[VTIME] = 10 / TICKS;
    cfsetispeed(&t, speed == 9600 ? B9600 : B19200);
    cfsetospeed(&t, speed == 9600 ? B9600 : B19200);
    return tcsetattr(fd, TCSADRAIN, &t);
#endif
}

static void line_write(const char *p, int n)
{
    while (n > 0) {
        int k = write(fd, p, (unsigned)n);
        if (k <= 0)
            return;
        p += k;
        n -= k;
    }
}

/* A byte, -2 after a second without one, -1 when the line fails. */
static int line_read(void)
{
    char c;
    int n = read(fd, &c, 1);
    return n == 1 ? (c & 0x7f) : n == 0 ? -2 : -1;
}

static void usage(void)
{
    fprintf(stderr, "usage: dchess [-l line] [-b 19200|9600] [-t secs] [-d depth] [-c black|white|none] [-i secs] [-k] [-n]\n");
    exit(2);
}

int main(int argc, char **argv)
{
    static Game g;
    static Out out;
    const char *line = "/dev/tty02";
    int speed = 19200, depth = 0, engine = BLACK, kiosk = 0, hybrid = 1, i;
    long secs = 30, idle = 300;

    for (i = 1; i < argc; i++) {
        if (argv[i][0] == '-' && (argv[i][1] == 'k' || argv[i][1] == 'n') && !argv[i][2]) {
            if (argv[i][1] == 'k')
                kiosk = 1;
            else
                hybrid = 0;
            continue;
        }
        if (i + 1 >= argc || argv[i][0] != '-' || argv[i][2])
            usage();
        switch (argv[i][1]) {
        case 'l': line = argv[++i]; break;
        case 'b': speed = atoi(argv[++i]); break;
        case 't': secs = atoi(argv[++i]); break;
        case 'd': depth = atoi(argv[++i]); break;
        case 'i': idle = atoi(argv[++i]); break;
        case 'c':
            i++;
            engine = strcmp(argv[i], "white") == 0 ? WHITE : strcmp(argv[i], "none") == 0 ? -1 : BLACK;
            break;
        default: usage();
        }
    }
    if ((speed != 9600 && speed != 19200) || secs < 1 || secs > 3600 || depth < 0 || idle < 0)
        usage();

    if (!asm68k_layout_ok() || !eval_asm_layout_ok()) {
        fprintf(stderr, "dchess: the assembly routines' Board offsets do not match this build\n");
        return 3;
    }
    init_tables();
    eval_init();
    search_init();

    if ((fd = open(line, O_RDWR)) < 0) {
        perror(line);
        return 1;
    }
    signal(SIGINT, on_signal);
    signal(SIGQUIT, on_signal);
    signal(SIGHUP, on_signal);
    signal(SIGTERM, on_signal);
    if (set_line(speed) < 0) {
        perror(line);
        return 1;
    }
    /* two lines, each within the 80 columns of a console terminal */
    printf("dchess: playing on %s at %d baud, %s.\n", line, speed,
           depth ? "fixed depth" : "fixed time a move");
    printf("dchess: %s\n", kiosk ? "kiosk: 'quit' starts a new game." : "'quit' on the terminal ends it.");

    out.flush = line_write;
    game_init(&g, &out, line_read, engine, secs * 1000L, depth);
    g.kiosk = kiosk;
    g.hybrid = hybrid;
    g.idle_limit = idle;
    game_start(&g);
    game_run(&g);
    rg_status(&out, "dchess has ended.");
    rg_screen_end(&out);
    out_flush(&out);
    restore();
    return 0;
}
