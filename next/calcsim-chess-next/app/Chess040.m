/*
 * Chess040.m -- CalcSim Chess NeXT, the chess program for the NeXT (OPENSTEP 4.2, 68040): the app.
 * (Chess040 was its first name, and is still the name of these sources and of the engine beside the app.)
 *
 * Two views of one game, switched in the View menu:
 *   3D   the diorama: the board as a prerendered picture (tools/render_sprites.py), the pieces
 *        composited back to front as sprites, one per rank; picking by the squares' screen
 *        quads (art/geometry.h)
 *   2D   the tournament board: a flat diagram board with coordinates, pieces from
 *        tools/render_flat.py, click-click or drag and drop
 * and, beside either, the tournament furniture: two clocks with time-control presets, the
 * captured material, the moves in SAN, the engine's output (which can be switched off), and
 * a status line. Games are saved and loaded as PGN.
 *
 * The search is a separate process, the bundle's chess040, spoken to in UCI over two pipes;
 * its output is read in the background (NSFileHandle), so the window stays live while it
 * thinks. "Move now" is SIGUSR1 (the engine does not read its input while it searches).
 * The engine core's board and move generator are linked in for legality, notation and the
 * end of the game (notation.c).
 *
 * Pictures. Every picture holds a colour and an 8-bit grey representation, and NSImage draws
 * the one that matches the screen (prefersColorMatch): on the cube with a NeXTdimension, the
 * MegaPixel gets grey and the NeXTdimension colour, without the app asking. The colour
 * representation is chosen once at launch: on a 12-bit screen (NeXTstation Color, 4 bits per
 * channel) the art's "-s12" variant, pre-quantised to that grid with error diffusion, because
 * the display's own rounding of the 8-bit art tints ivory and wood green and pink.
 *
 * For tests that work the program from outside it writes /tmp/Chess040.log: the screen
 * position of every square (and of the promotion panel's buttons) whenever it changes, one
 * line per move with the FEN after it, and the result.
 *
 * Defaults (also as arguments, "-Mode 2d -Seconds 2 -TimeControl 180+2"):
 *   Mode 3d|2d, Seconds (per move), TimeControl ("base+inc" in seconds; overrides Seconds),
 *   EngineOutput YES|NO.
 *
 * Our own code, MIT licence. OpenStep API of 1997, C89 style.
 */
#import <AppKit/AppKit.h>
#import <AppKit/psops.h>
#import <stdio.h>
#import <stdlib.h>
#import <string.h>
#import <signal.h>

extern int kill(int pid, int sig);  /* not declared by OPENSTEP 4.2's <signal.h> */
#import "board.h"
#import "movegen.h"
#import "eval.h"
#import "notation.h"
#import "geometry.h"

#define START_FEN "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
#define APP_NAME "CalcSim Chess NeXT"
#define ENGINE_NAME APP_NAME " 0.2"

/* window layout (AppKit coordinates, origin bottom left) */
#define BOARD_W DIORAMA_W           /* the board area: 560 x 460 */
#define BOARD_H DIORAMA_H
#define STATUS_H 34
#define PANEL_X (BOARD_W + 8)
#define PANEL_W 244
#define WIN_W (PANEL_X + PANEL_W + 8)
#define WIN_H (BOARD_H + STATUS_H)
#define SQ2 52                      /* the 2D board's square */
#define B2X ((BOARD_W - 8 * SQ2) / 2 + 6)
#define B2Y 26

static FILE *logf;
static int station12;               /* the deepest screen has 4 bits per channel */

static void logline(const char *s)
{
    if (!logf)
        logf = fopen("/tmp/Chess040.log", "w");
    if (logf) {
        fputs(s, logf);
        fputc('\n', logf);
        fflush(logf);
    }
}

/* Colours of the 2D board, on the 12-bit grid (k/15) so that the station shows them as
 * they are, without dithering or a tint. */
static NSColor *grid(int r, int g, int b) { return [NSColor colorWithCalibratedRed:r / 15.0 green:g / 15.0 blue:b / 15.0 alpha:1.0]; }

/* Is the window on a 2-bit screen (the MegaPixel)? There the 2D board is drawn in the four
 * levels the screen has, exactly, instead of colours the window server would dither into a
 * pattern; the 2D pieces' grey set is drawn in those levels too (tools/render_flat.py). */
static int onMono(NSView *v)
{
    return NSBitsPerPixelFromDepth([[[v window] screen] depth]) <= 2;
}

/* A label drawn at its baseline. NSString's drawAtPoint: puts the baseline of this system's 12 point Helvetica about
 * 12 pixels above the point, which cut the captured pieces' upper line off at the panel's edge. */
static void labelAt(const char *text, float x, float baseline, NSColor *colour)
{
    NSFont *font = [NSFont fontWithName:@"Helvetica-Bold" size:12], *screen = [font screenFont];
    [screen ? screen : font set];
    [colour set];
    PSmoveto(x, baseline);
    PSshow((char *)text);
}

static NSColor *level(int k) { return [NSColor colorWithCalibratedWhite:k / 3.0 alpha:1.0]; }

/* The messages the views and the engine send to the controller (an informal protocol, so
 * that the compiler knows their types). */
@interface NSObject (Chess040Controller)
- (void)engineLine:(const char *)line;
- (void)squareClicked:(int)s;
- (void)moveFrom:(int)from to:(int)to;
- (Board *)board;
- (int)humanSide;
- (int)canMove;
- (void)newGame:sender;
@end

static NSImageRep *repFrom(NSString *dir, NSString *name, NSString *suffix)
{
    NSString *path = [dir stringByAppendingPathComponent:
        [NSString stringWithFormat:@"%@%@.tiff", name, suffix]];
    return [[NSFileManager defaultManager] fileExistsAtPath:path] ? [NSImageRep imageRepWithContentsOfFile:path] : nil;
}

/* An image with a colour representation (NAME.tiff, or NAME-s12.tiff on a 12-bit screen)
 * and a grey one (NAME-grey.tiff). */
static NSImage *dualImage(NSString *dir, NSString *name)
{
    NSImageRep *c = station12 ? repFrom(dir, name, @"-s12") : nil, *g = repFrom(dir, name, @"-grey");
    NSImage *img;
    if (!c)
        c = repFrom(dir, name, @"");
    if (!c)
        return nil;
    img = [[NSImage alloc] initWithSize:NSMakeSize([c pixelsWide], [c pixelsHigh])];
    [img addRepresentation:c];
    if (g)
        [img addRepresentation:g];
    [img setPrefersColorMatch:YES];
    return img;
}

static int sq64(int s) { return RANK_OF(s) * 8 + FILE_OF(s); }
static double now(void) { return [NSDate timeIntervalSinceReferenceDate]; }

/* ---- the engine process ---------------------------------------------------------------- */

@interface Engine : NSObject
{
    NSTask *task;
    NSFileHandle *toEngine, *fromEngine;
    NSMutableData *pending;
    id delegate;
    int pid;                    /* from the engine's "info string pid" (NSTask has none here) */
}
- initWithPath:(NSString *)path delegate:d;
- (void)send:(const char *)line;
- (void)interrupt;
- (void)quit;
@end

@implementation Engine
- initWithPath:(NSString *)path delegate:d
{
    NSPipe *in = [NSPipe pipe], *out = [NSPipe pipe];
    [super init];
    delegate = d;
    pending = [[NSMutableData alloc] init];
    task = [[NSTask alloc] init];
    [task setLaunchPath:path];
    [task setArguments:[NSArray arrayWithObject:@"uci"]];
    [task setStandardInput:in];
    [task setStandardOutput:out];
    toEngine = [[in fileHandleForWriting] retain];
    fromEngine = [[out fileHandleForReading] retain];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(readDone:)
        name:NSFileHandleReadCompletionNotification object:fromEngine];
    [task launch];
    [fromEngine readInBackgroundAndNotify];
    [self send:"uci"];
    return self;
}

- (void)send:(const char *)line
{
    [toEngine writeData:[NSData dataWithBytes:line length:strlen(line)]];
    [toEngine writeData:[NSData dataWithBytes:"\n" length:1]];
}

/* Whole lines go to the delegate; a partial line waits for the rest. */
- (void)readDone:(NSNotification *)n
{
    NSData *d = [[n userInfo] objectForKey:NSFileHandleNotificationDataItem];
    NSData *copy;
    const char *p;
    unsigned len, i, start = 0;
    if ([d length] == 0) {
        [delegate engineLine:"(engine exited)"];
        return;
    }
    [pending appendData:d];
    copy = [NSData dataWithData:pending];
    p = [copy bytes];
    len = [copy length];
    for (i = 0; i < len; i++)
        if (p[i] == '\n') {
            char line[2048];
            unsigned n2 = i - start < sizeof line - 1 ? i - start : sizeof line - 1;
            memcpy(line, p + start, n2);
            line[n2] = 0;
            if (n2 && line[n2 - 1] == '\r')
                line[n2 - 1] = 0;
            if (strncmp(line, "info string pid ", 16) == 0)
                pid = atoi(line + 16);
            else
                [delegate engineLine:line];
            start = i + 1;
        }
    [pending setData:[NSData dataWithBytes:p + start length:len - start]];
    [fromEngine readInBackgroundAndNotify];
}

- (void)interrupt { if (pid > 0) kill(pid, SIGUSR1); }
- (void)quit { [self send:"quit"]; }
@end

/* ---- the board views -------------------------------------------------------------------- */

@interface BoardView : NSView
{
    id controller;
    int flipped;                /* Black at the bottom */
    int selected;               /* square or -1 */
    int last_from, last_to;
}
- (void)setController:c;
- (void)setFlipped:(int)f;
- (int)flipped;
- (void)setSelected:(int)s;
- (void)setLastFrom:(int)f to:(int)t;
- (int)squareAtPoint:(NSPoint)p;
- (NSPoint)centreOf:(int)s;     /* view coordinates */
@end

@implementation BoardView
- (void)setController:c { controller = c; selected = last_from = last_to = -1; }
- (void)setFlipped:(int)f { flipped = f; [self setNeedsDisplay:YES]; }
- (int)flipped { return flipped; }
- (void)setSelected:(int)s { selected = s; [self setNeedsDisplay:YES]; }
- (void)setLastFrom:(int)f to:(int)t { last_from = f; last_to = t; [self setNeedsDisplay:YES]; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (int)squareAtPoint:(NSPoint)p { return -1; }
- (NSPoint)centreOf:(int)s { return NSMakePoint(0, 0); }
- (void)mouseDown:(NSEvent *)e
{
    int s = [self squareAtPoint:[self convertPoint:[e locationInWindow] fromView:nil]];
    if (s >= 0)
        [controller squareClicked:s];
}
@end

@interface DioramaView : BoardView
{
    NSImage *boardImage[2];
    NSImage *sprite[2][6][8];
}
- initWithFrame:(NSRect)r resources:(NSString *)res;
@end

@implementation DioramaView
- initWithFrame:(NSRect)r resources:(NSString *)res
{
    static const char kinds[] = "PNBRQK";
    int c, k, rank;
    [super initWithFrame:r];
    boardImage[0] = dualImage(res, @"board-white");
    boardImage[1] = dualImage(res, @"board-black");
    for (c = 0; c < 2; c++)
        for (k = 0; k < 6; k++)
            for (rank = 0; rank < 8; rank++)
                sprite[c][k][rank] = dualImage(res, [NSString stringWithFormat:@"piece-%c%c-r%d",
                                                     c ? 'b' : 'w', kinds[k], rank]);
    return self;
}

- (const float *)corners:(int)s
{
    return flipped ? diorama_black_corners[sq64(s)] : diorama_white_corners[sq64(s)];
}

- (NSPoint)centreOf:(int)s
{
    const float *c = flipped ? diorama_black_centres[sq64(s)] : diorama_white_centres[sq64(s)];
    return NSMakePoint(c[0], DIORAMA_H - c[1]);
}

- (void)outline:(int)s gray:(float)g width:(float)w
{
    const float *q = [self corners:s];
    float h = DIORAMA_H;
    PSsetgray(g);
    PSsetlinewidth(w);
    PSmoveto(q[0], h - q[1]);
    PSlineto(q[2], h - q[3]);
    PSlineto(q[4], h - q[5]);
    PSlineto(q[6], h - q[7]);
    PSclosepath();
    PSstroke();
}

- (void)drawRect:(NSRect)r
{
    Board *b = [controller board];
    int vrank, file;
    [boardImage[flipped] compositeToPoint:NSMakePoint(0, 0) operation:NSCompositeCopy];
    if (last_from >= 0) {
        [self outline:last_from gray:0.25 width:1.5];
        [self outline:last_to gray:0.25 width:1.5];
    }
    if (selected >= 0)
        [self outline:selected gray:1.0 width:2.5];
    /* back to front: the far rank first, so nearer pieces cover farther ones */
    for (vrank = 7; vrank >= 0; vrank--)
        for (file = 0; file < 8; file++) {
            int rank = flipped ? 7 - vrank : vrank;
            int s = SQ(file, rank), p = SQUARES(b)[s];
            const float *centre, *anchor;
            NSImage *img;
            if (p == EMPTY)
                continue;
            img = sprite[COLOUR(p)][KIND(p) - 1][vrank];
            centre = flipped ? diorama_black_centres[sq64(s)] : diorama_white_centres[sq64(s)];
            anchor = diorama_anchor[COLOUR(p)][KIND(p) - 1][vrank];
            [img compositeToPoint:NSMakePoint(centre[0] - anchor[0],
                                              DIORAMA_H - (centre[1] - anchor[1]) - [img size].height)
                        operation:NSCompositeSourceOver];
        }
}

/* The square whose screen quad holds p, or -1: the quads are convex, so p is inside when it
 * lies on the same side of all four edges. */
- (int)squareAtPoint:(NSPoint)p
{
    int i, e;
    float x = p.x, y = DIORAMA_H - p.y;
    for (i = 0; i < 64; i++) {
        const float *q = flipped ? diorama_black_corners[i] : diorama_white_corners[i];
        int pos = 0, neg = 0;
        for (e = 0; e < 4; e++) {
            float ax = q[2 * e], ay = q[2 * e + 1], bx = q[(2 * e + 2) % 8], by = q[(2 * e + 3) % 8];
            float cr = (bx - ax) * (y - ay) - (by - ay) * (x - ax);
            if (cr > 0) pos++; else if (cr < 0) neg++;
        }
        if (!pos || !neg)
            return SQ(i % 8, i / 8);
    }
    return -1;
}
@end

@interface Board2DView : BoardView
{
    NSImage *piece[2][6];
    int drag_from;              /* square whose piece follows the pointer, or -1 */
    NSPoint drag_at;
}
- initWithFrame:(NSRect)r resources:(NSString *)res;
@end

@implementation Board2DView
- initWithFrame:(NSRect)r resources:(NSString *)res
{
    static const char kinds[] = "PNBRQK";
    int c, k;
    [super initWithFrame:r];
    drag_from = -1;
    for (c = 0; c < 2; c++)
        for (k = 0; k < 6; k++)
            piece[c][k] = dualImage(res, [NSString stringWithFormat:@"piece-2d-%c%c-52",
                                              c ? 'b' : 'w', kinds[k]]);
    return self;
}

- (NSRect)rectOf:(int)s
{
    int f = FILE_OF(s), r = RANK_OF(s);
    if (flipped) { f = 7 - f; r = 7 - r; }
    return NSMakeRect(B2X + f * SQ2, B2Y + r * SQ2, SQ2, SQ2);
}

- (NSPoint)centreOf:(int)s
{
    NSRect q = [self rectOf:s];
    return NSMakePoint(NSMidX(q), NSMidY(q));
}

- (int)squareAtPoint:(NSPoint)p
{
    int f = (int)((p.x - B2X) / SQ2), r = (int)((p.y - B2Y) / SQ2);
    if (p.x < B2X || p.y < B2Y || f > 7 || r > 7)
        return -1;
    if (flipped) { f = 7 - f; r = 7 - r; }
    return SQ(f, r);
}

- (void)frame:(int)s gray:(float)g width:(float)w
{
    NSRect q = NSInsetRect([self rectOf:s], w / 2, w / 2);
    PSsetgray(g);
    PSsetlinewidth(w);
    PSrectstroke(q.origin.x, q.origin.y, q.size.width, q.size.height);
}

- (void)drawRect:(NSRect)r
{
    Board *b = [controller board];
    int s, i, mono = onMono(self);
    NSColor *ink = mono ? level(3) : grid(13, 13, 13);
    [mono ? level(1) : grid(3, 3, 3) set];
    NSRectFill([self bounds]);
    for (s = 0; s < 128; s++) {
        if (OFFBOARD(s))
            continue;
        if ((FILE_OF(s) + RANK_OF(s)) & 1)      /* light (h1 is light) */
            [mono ? level(3) : grid(14, 13, 11) set];
        else
            [mono ? level(2) : grid(11, 8, 6) set];
        NSRectFill([self rectOf:s]);
    }
    /* coordinates: files under the board, ranks to its left, in the viewer's orientation */
    for (i = 0; i < 8; i++) {
        char t[2];
        t[1] = 0;
        t[0] = (char)('a' + (flipped ? 7 - i : i));
        labelAt(t, B2X + i * SQ2 + SQ2 / 2 - 4, B2Y - 14, ink);
        t[0] = (char)('1' + (flipped ? 7 - i : i));
        labelAt(t, B2X - 16, B2Y + i * SQ2 + SQ2 / 2 - 4, ink);
    }
    if (last_from >= 0) {
        [self frame:last_from gray:0.15 width:3];
        [self frame:last_to gray:0.15 width:3];
    }
    if (selected >= 0)
        [self frame:selected gray:1.0 width:3];
    for (s = 0; s < 128; s++) {
        int p;
        if (OFFBOARD(s) || (p = SQUARES(b)[s]) == EMPTY || s == drag_from)
            continue;
        [piece[COLOUR(p)][KIND(p) - 1] compositeToPoint:[self rectOf:s].origin operation:NSCompositeSourceOver];
    }
    if (drag_from >= 0) {
        int p = SQUARES(b)[drag_from];
        [piece[COLOUR(p)][KIND(p) - 1] compositeToPoint:NSMakePoint(drag_at.x - SQ2 / 2, drag_at.y - SQ2 / 2)
                                              operation:NSCompositeSourceOver];
    }
}

/* Click-click, or drag and drop: the piece follows the pointer once it has moved a few
 * pixels; released on another square it is a move, released where it started a click. */
- (void)mouseDown:(NSEvent *)e
{
    NSPoint start = [self convertPoint:[e locationInWindow] fromView:nil], at = start;
    int s = [self squareAtPoint:start], p, dragging = 0;
    Board *b = [controller board];
    if (s < 0)
        return;
    p = SQUARES(b)[s];
    if (p == EMPTY || COLOUR(p) != [controller humanSide] || ![controller canMove]) {
        [controller squareClicked:s];
        return;
    }
    for (;;) {
        NSEvent *ev = [[self window] nextEventMatchingMask:NSLeftMouseDraggedMask | NSLeftMouseUpMask];
        at = [self convertPoint:[ev locationInWindow] fromView:nil];
        if (!dragging && (at.x - start.x) * (at.x - start.x) + (at.y - start.y) * (at.y - start.y) > 16) {
            dragging = 1;
            drag_from = s;
        }
        if (dragging) {
            drag_at = at;
            [self display];
        }
        if ([ev type] == NSLeftMouseUp)
            break;
    }
    drag_from = -1;
    if (dragging) {
        int t = [self squareAtPoint:at];
        [self setNeedsDisplay:YES];
        if (t != s) {
            if (t >= 0)
                [controller moveFrom:s to:t];
            return;
        }
        /* back on its own square: a click whose pointer slipped (a trackpad, a finger) */
    }
    [controller squareClicked:s];
}
@end

/* The captured material: for each side, the opponent's pieces it has taken, and the balance. */
@interface CapturedView : NSView
{
    id controller;
    NSImage *small[2][6];
    int start_count[16];
}
- initWithFrame:(NSRect)r resources:(NSString *)res controller:c;
- (void)setStartFrom:(Board *)b;
@end

@implementation CapturedView
- initWithFrame:(NSRect)r resources:(NSString *)res controller:c
{
    static const char kinds[] = "PNBRQK";
    int i, k;
    [super initWithFrame:r];
    controller = c;
    for (i = 0; i < 2; i++)
        for (k = 0; k < 6; k++)
            small[i][k] = dualImage(res, [NSString stringWithFormat:@"piece-2d-%c%c-20",
                                              i ? 'b' : 'w', kinds[k]]);
    return self;
}

- (void)setStartFrom:(Board *)b
{
    memcpy(start_count, b->count, sizeof start_count);
    [self setNeedsDisplay:YES];
}

- (void)drawRect:(NSRect)r
{
    static const int value[7] = { 0, 1, 3, 3, 5, 9, 0 };
    Board *b = [controller board];
    float label_x = [self bounds].size.width - 74;   /* the balance's own column, right */
    int side, material[2] = { 0, 0 };
    [onMono(self) ? level(2) : grid(12, 12, 12) set];
    NSRectFill([self bounds]);
    for (side = 0; side < 2; side++) {
        /* each side's row shows what it has taken; White's row below, Black's above */
        int k, x = 4, y = side == WHITE ? 2 : 24, victim = !side, promoted = 0, taken = 0, step;
        for (k = QUEEN; k >= PAWN; k--)
            taken += start_count[MAKE_PIECE(victim, k)] - b->count[MAKE_PIECE(victim, k)];
        step = taken > 12 ? 10 : 13;            /* closer together, so that all fifteen fit */
        for (k = QUEEN; k >= PAWN; k--) {
            int n = start_count[MAKE_PIECE(victim, k)] - b->count[MAKE_PIECE(victim, k)], i;
            material[side] += n * value[k];     /* a promoted piece counts for its owner: n is then negative */
            if (n < 0)
                promoted -= n;
            if (k == PAWN)
                n -= promoted;                  /* a pawn that promoted was not captured */
            for (i = 0; i < n; i++) {
                if (x + 20 <= label_x)
                    [small[victim][k - 1] compositeToPoint:NSMakePoint(x, y) operation:NSCompositeSourceOver];
                x += step;
            }
        }
    }
    for (side = 0; side < 2; side++) {
        int d = material[side] - material[!side];
        if (d > 0) {
            char t[24];
            sprintf(t, "%s +%d", side == WHITE ? "White" : "Black", d);
            labelAt(t, label_x + 4, side == WHITE ? 8 : 30, [NSColor blackColor]);
        }
    }
}
@end

/* ---- the game -------------------------------------------------------------------------- */

@interface Controller : NSObject
{
    Board board;
    char start_fen[100];
    char san[MAX_HIST][12];
    char result[8];
    NSWindow *window;
    DioramaView *view3d;
    Board2DView *view2d;
    BoardView *view;            /* the one shown */
    CapturedView *captured;
    NSTextField *status, *clockField[2], *enginePane;
    NSScrollView *moveScroll;
    NSTextView *moveText;
    NSPanel *promoPanel;
    NSButton *promoButton[4];
    NSImage *promoImage[2][4];  /* in the colour of the side that promotes */
    Engine *engine;
    int human;                  /* WHITE or BLACK */
    int seconds;                /* fixed time per move (when base_ms is 0) */
    long base_ms, inc_ms;       /* the clock's time control */
    double remaining[2];        /* clock, seconds */
    double turn_start;          /* when the side to move started thinking */
    int thinking, over, selected, stale, show_engine;
    int flag_fallen[2];
    char info[256];
}
@end

@implementation Controller
- init
{
    [super init];
    init_tables();
    eval_init();
    strcpy(start_fen, START_FEN);
    set_fen(&board, start_fen);
    strcpy(result, "*");
    human = WHITE;
    seconds = 5;
    selected = -1;
    show_engine = 1;
    return self;
}

- (Board *)board { return &board; }
- (int)humanSide { return human; }
- (int)canMove { return !thinking && !over && board.side == human; }
- (void)say:(NSString *)s { [status setStringValue:s]; }

/* ---- the log for the GUI test: every square's centre on the screen, from the top left ---- */

- (NSPoint)screenPoint:(NSPoint)p inView:(NSView *)v
{
    NSPoint w = [[v window] convertBaseToScreen:[v convertPoint:p toView:nil]];
    return NSMakePoint(w.x, [[[v window] screen] frame].size.height - w.y);
}

- (void)logSquares
{
    char line[2600], *p = line;
    int f, r;
    p += sprintf(p, "squares mode %s flipped %d bps %d station12 %d", view == view2d ? "2d" : "3d",
                 [view flipped], NSBitsPerSampleFromDepth([[window screen] depth]), station12);
    for (r = 0; r < 8; r++)
        for (f = 0; f < 8; f++) {
            NSPoint c = [self screenPoint:[view centreOf:SQ(f, r)] inView:view];
            p += sprintf(p, " %c%c %.0f %.0f", 'a' + f, '1' + r, c.x, c.y);
        }
    logline(line);
}

/* ---- the panel ---- */

- (NSTextField *)label:(NSRect)r size:(float)size
{
    NSTextField *t = [[NSTextField alloc] initWithFrame:r];
    [t setEditable:NO];
    [t setSelectable:NO];
    [t setBezeled:NO];
    [t setBordered:NO];
    [t setDrawsBackground:YES];
    [t setBackgroundColor:[NSColor lightGrayColor]];
    [t setFont:[NSFont fontWithName:@"Helvetica" size:size]];
    return t;
}

- (void)layoutPanel
{
    float listBottom = show_engine ? 112 : STATUS_H + 4;
    [moveScroll setFrame:NSMakeRect(PANEL_X, listBottom, PANEL_W, 356 - listBottom)];
    if (show_engine && ![enginePane superview])
        [[window contentView] addSubview:enginePane];
    if (!show_engine && [enginePane superview])
        [enginePane removeFromSuperview];
    /* the clock of the side at the board's far end is at the top */
    [clockField[[view flipped] ? WHITE : BLACK] setFrame:NSMakeRect(PANEL_X, WIN_H - 44, PANEL_W, 38)];
    [clockField[[view flipped] ? BLACK : WHITE] setFrame:NSMakeRect(PANEL_X, WIN_H - 88, PANEL_W, 38)];
    [[window contentView] setNeedsDisplay:YES];
}

- (void)showClocks
{
    int side;
    for (side = 0; side < 2; side++) {
        double t = remaining[side];
        char buf[48];
        const char *name = side == WHITE ? "White" : "Black";
        int low, active = !over && board.side == side, inverted;
        if (active && turn_start > 0)
            t -= now() - turn_start;
        if (base_ms == 0)                       /* fixed time per move: the time used, counting up */
            t = -t;
        if (t < 0)
            t = 0;
        if (flag_fallen[side])
            sprintf(buf, "%s  0:00  FLAG", name);
        else if (base_ms && t < 9.95)           /* above it, a tenth would round to 0:10.0 */
            sprintf(buf, "%s  0:%04.1f", name, t);
        else if (t >= 3600)
            sprintf(buf, "%s  %d:%02d:%02d", name, (int)t / 3600, (int)t / 60 % 60, (int)t % 60);
        else
            sprintf(buf, "%s  %d:%02d", name, (int)t / 60, (int)t % 60);
        /* the side to move inverted (white on black, plain on every display); under 10 s it
         * blinks, a second on, a second off; a fallen flag stays inverted, with FLAG */
        low = base_ms && t < 10 && active;
        inverted = flag_fallen[side] || (active && !(low && ((long)now() & 1)));
        [clockField[side] setStringValue:[NSString stringWithCString:buf]];
        [clockField[side] setBackgroundColor:inverted ? [NSColor blackColor] : [NSColor whiteColor]];
        [clockField[side] setTextColor:inverted ? [NSColor whiteColor] : [NSColor blackColor]];
    }
}

- (void)showMoves
{
    NSMutableString *s = [NSMutableString string];
    static Board tmp;
    int i, side, num;
    set_fen(&tmp, start_fen);
    side = tmp.side;
    num = tmp.fullmove;
    for (i = 0; i < board.ply; i++) {
        if (side == WHITE)
            [s appendFormat:@"%3d. %-8s", num, san[i]];
        else if (i == 0)
            [s appendFormat:@"%3d. ...     %-8s\n", num, san[i]];
        else
            [s appendFormat:@"%-8s\n", san[i]];
        if (side == BLACK)
            num++;
        side = !side;
    }
    if (over)                       /* on a line of its own, below an empty one; the last move may be White's */
        [s appendFormat:@"%s%s\n", board.ply == 0 ? "" : side == BLACK ? "\n\n" : "\n", result];
    [moveText setString:s];
    [moveText scrollRangeToVisible:NSMakeRange([s length], 0)];
}

- (void)refresh
{
    [view setNeedsDisplay:YES];
    [captured setNeedsDisplay:YES];
    [self showMoves];
    [self showClocks];
}

/* ---- the menus ---- */

- (void)buildMenu
{
    NSMenu *m = [[NSMenu alloc] initWithTitle:[NSString stringWithCString:APP_NAME]];
    NSMenu *game = [[NSMenu alloc] initWithTitle:@"Game"];
    NSMenu *level = [[NSMenu alloc] initWithTitle:@"Level"];
    NSMenu *viewm = [[NSMenu alloc] initWithTitle:@"View"];
    static const int fixed[] = { 2, 5, 10, 30, 60 };
    static const struct { const char *name; int base, inc; } tc[] = {
        { "Blitz 3+2", 180, 2 }, { "Blitz 5+0", 300, 0 }, { "Rapid 15+10", 900, 10 },
        { "Classical 90+30", 5400, 30 } };
    id item;
    int i;
    [game addItemWithTitle:@"New Game" action:@selector(newGame:) keyEquivalent:@"n"];
    [game addItemWithTitle:@"Open PGN..." action:@selector(openPGN:) keyEquivalent:@"o"];
    [game addItemWithTitle:@"Save PGN..." action:@selector(savePGN:) keyEquivalent:@"s"];
    [game addItemWithTitle:@"Take Back" action:@selector(takeBack:) keyEquivalent:@"z"];
    [game addItemWithTitle:@"Move Now" action:@selector(moveNow:) keyEquivalent:@"m"];
    [game addItemWithTitle:@"Play White" action:@selector(playWhite:) keyEquivalent:@""];
    [game addItemWithTitle:@"Play Black" action:@selector(playBlack:) keyEquivalent:@""];
    for (i = 0; i < 5; i++) {
        item = [level addItemWithTitle:[NSString stringWithFormat:@"%d s a move", fixed[i]]
                                action:@selector(chooseLevel:) keyEquivalent:@""];
        [item setTag:fixed[i]];
    }
    for (i = 0; i < 4; i++) {
        item = [level addItemWithTitle:[NSString stringWithCString:tc[i].name]
                                action:@selector(chooseLevel:) keyEquivalent:@""];
        [item setTag:-(tc[i].base * 100 + tc[i].inc)];      /* negative: a clock */
    }
    [viewm addItemWithTitle:@"3D Diorama" action:@selector(show3D:) keyEquivalent:@"3"];
    [viewm addItemWithTitle:@"2D Board" action:@selector(show2D:) keyEquivalent:@"2"];
    [viewm addItemWithTitle:@"Flip Board" action:@selector(flip:) keyEquivalent:@"f"];
    [viewm addItemWithTitle:@"Engine Output" action:@selector(toggleEngine:) keyEquivalent:@"e"];
    item = [m addItemWithTitle:@"Game" action:NULL keyEquivalent:@""];
    [m setSubmenu:game forItem:item];
    item = [m addItemWithTitle:@"Level" action:NULL keyEquivalent:@""];
    [m setSubmenu:level forItem:item];
    item = [m addItemWithTitle:@"View" action:NULL keyEquivalent:@""];
    [m setSubmenu:viewm forItem:item];
    [m addItemWithTitle:@"Hide" action:@selector(hide:) keyEquivalent:@"h"];
    [m addItemWithTitle:@"Quit" action:@selector(terminate:) keyEquivalent:@"q"];
    [NSApp setMainMenu:m];
}

/* The promotion panel: four buttons, run modally; the button's tag is the piece kind. */
- (void)buildPromotionPanel:(NSString *)res
{
    static const int kinds[4] = { QUEEN, ROOK, BISHOP, KNIGHT };
    static const char letters[] = "QRBN";
    int i;
    promoPanel = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, 4 * 60 + 10, 70)
        styleMask:NSTitledWindowMask backing:NSBackingStoreBuffered defer:NO];
    [promoPanel setTitle:@"Promote to"];
    for (i = 0; i < 4; i++) {
        NSButton *b = [[NSButton alloc] initWithFrame:NSMakeRect(5 + i * 60, 5, 58, 60)];
        promoImage[WHITE][i] = dualImage(res, [NSString stringWithFormat:@"piece-2d-w%c-52", letters[i]]);
        promoImage[BLACK][i] = dualImage(res, [NSString stringWithFormat:@"piece-2d-b%c-52", letters[i]]);
        [b setImagePosition:NSImageOnly];
        [b setTag:kinds[i]];
        [b setTarget:self];
        [b setAction:@selector(promotionChosen:)];
        [[promoPanel contentView] addSubview:b];
        promoButton[i] = b;
    }
}

- (void)promotionChosen:sender { [NSApp stopModalWithCode:[sender tag]]; }

- (int)askPromotion
{
    NSRect f = [window frame];
    int i, kind;
    char line[160], *p = line;
    for (i = 0; i < 4; i++)
        [promoButton[i] setImage:promoImage[board.side][i]];
    [promoPanel setFrameOrigin:NSMakePoint(f.origin.x + 160, f.origin.y + 200)];
    [promoPanel orderFront:nil];
    p += sprintf(p, "promotion");
    for (i = 0; i < 4; i++) {
        NSPoint c = [self screenPoint:NSMakePoint(5 + i * 60 + 29, 35) inView:[promoPanel contentView]];
        p += sprintf(p, " %c %.0f %.0f", "QRBN"[i], c.x, c.y);
    }
    logline(line);
    kind = [NSApp runModalForWindow:promoPanel];
    [promoPanel orderOut:nil];
    return kind;
}

- (void)applicationDidFinishLaunching:(NSNotification *)n
{
    NSUserDefaults *def = [NSUserDefaults standardUserDefaults];
    NSString *bundle = [[NSBundle mainBundle] bundlePath];
    NSString *res = [bundle stringByAppendingPathComponent:@"Resources"];
    NSRect content = NSMakeRect(40, 60, WIN_W, WIN_H);
    NSView *cv;
    int i;

    station12 = NSBitsPerSampleFromDepth([[NSScreen deepestScreen] depth]) == 4;
    window = [[NSWindow alloc] initWithContentRect:content
        styleMask:NSTitledWindowMask | NSMiniaturizableWindowMask | NSClosableWindowMask
        backing:NSBackingStoreBuffered defer:NO];
    [window setTitle:[NSString stringWithCString:APP_NAME]];
    [window setMiniwindowImage:[NSImage imageNamed:@"NSApplicationIcon"]];
    [window setDelegate:self];
    cv = [window contentView];
    view3d = [[DioramaView alloc] initWithFrame:NSMakeRect(0, STATUS_H, BOARD_W, BOARD_H) resources:res];
    view2d = [[Board2DView alloc] initWithFrame:NSMakeRect(0, STATUS_H, BOARD_W, BOARD_H) resources:res];
    [view3d setController:self];
    [view2d setController:self];
    view = [[def stringForKey:@"Mode"] isEqualToString:@"2d"] ? (BoardView *)view2d : (BoardView *)view3d;
    [cv addSubview:view];
    status = [self label:NSMakeRect(8, 6, WIN_W - 16, STATUS_H - 12) size:12];
    [cv addSubview:status];
    for (i = 0; i < 2; i++) {
        clockField[i] = [self label:NSMakeRect(PANEL_X, 0, PANEL_W, 38) size:22];
        [clockField[i] setFont:[NSFont fontWithName:@"Helvetica-Bold" size:22]];
        [clockField[i] setAlignment:NSCenterTextAlignment];
        [cv addSubview:clockField[i]];
    }
    captured = [[CapturedView alloc] initWithFrame:NSMakeRect(PANEL_X, 360, PANEL_W, 44) resources:res controller:self];
    [cv addSubview:captured];
    moveScroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(PANEL_X, 112, PANEL_W, 244)];
    [moveScroll setHasVerticalScroller:YES];
    [moveScroll setBorderType:NSBezelBorder];
    moveText = [[NSTextView alloc] initWithFrame:[[moveScroll contentView] frame]];
    [moveText setEditable:NO];
    [moveText setFont:[NSFont userFixedPitchFontOfSize:11]];
    [moveScroll setDocumentView:moveText];
    [cv addSubview:moveScroll];
    enginePane = [self label:NSMakeRect(PANEL_X, STATUS_H + 4, PANEL_W, 70) size:11];
    [enginePane setFont:[NSFont userFixedPitchFontOfSize:10]];
    [enginePane setBackgroundColor:[NSColor whiteColor]];
    [enginePane retain];
    if ([def objectForKey:@"EngineOutput"] && ![def boolForKey:@"EngineOutput"])
        show_engine = 0;
    if ([def integerForKey:@"Seconds"] > 0)
        seconds = [def integerForKey:@"Seconds"];
    if ([def stringForKey:@"TimeControl"]) {
        int b = 0, inc = 0;
        sscanf([[def stringForKey:@"TimeControl"] cString], "%d+%d", &b, &inc);
        base_ms = b * 1000L;
        inc_ms = inc * 1000L;
    }
    [self buildPromotionPanel:res];
    [self layoutPanel];
    [window makeKeyAndOrderFront:nil];
    [NSTimer scheduledTimerWithTimeInterval:0.2 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    engine = [[Engine alloc] initWithPath:[bundle stringByAppendingPathComponent:@"chess040"] delegate:self];
    [self newGame:nil];
}

/* ---- the game's course ---- */

- (void)endGame:(const char *)res text:(NSString *)text
{
    char line[200];
    over = 1;
    strcpy(result, res);
    [self say:text];
    sprintf(line, "result %s %s", res, [text cString]);
    logline(line);
    if (thinking) {                 /* a flag fall while the engine thinks: its move is void */
        [engine interrupt];
        stale++;
        thinking = 0;
    }
    [self refresh];
}

- (int)checkEnd
{
    int e = game_end(&board), loser = board.side;
    switch (e) {
    case END_MATE:
        [self endGame:loser == WHITE ? "0-1" : "1-0"
                 text:loser == WHITE ? @"Checkmate: Black wins." : @"Checkmate: White wins."];
        return 1;
    case END_STALEMATE:
        [self endGame:"1/2-1/2" text:@"Stalemate: a draw."];
        return 1;
    case END_FIFTY:
        [self endGame:"1/2-1/2" text:@"Fifty moves without a capture or a pawn move: a draw."];
        return 1;
    case END_REPETITION:
        [self endGame:"1/2-1/2" text:@"The same position for the third time: a draw."];
        return 1;
    case END_MATERIAL:
        [self endGame:"1/2-1/2" text:@"Neither side can mate: a draw."];
        return 1;
    }
    return 0;
}

- (void)tick:(NSTimer *)t
{
    int side = board.side;
    if (!over && base_ms && turn_start > 0 && remaining[side] - (now() - turn_start) <= 0) {
        remaining[side] = 0;
        turn_start = 0;
        flag_fallen[side] = 1;
        if (material_can_mate(&board, !side))
            [self endGame:side == WHITE ? "0-1" : "1-0"
                     text:side == WHITE ? @"White's flag has fallen: Black wins on time."
                                        : @"Black's flag has fallen: White wins on time."];
        else
            [self endGame:"1/2-1/2"
                     text:side == WHITE ? @"White's flag has fallen, but Black cannot mate: a draw."
                                        : @"Black's flag has fallen, but White cannot mate: a draw."];
        return;
    }
    [self showClocks];
}

- (void)startTurn { turn_start = now(); }

- (void)think
{
    char cmd[64 + MAX_HIST * 6], *p;
    int i;
    if (strcmp(start_fen, START_FEN) == 0)
        strcpy(cmd, "position startpos");
    else
        sprintf(cmd, "position fen %s", start_fen);
    p = cmd + strlen(cmd);
    if (board.ply) {
        strcpy(p, " moves");
        p += 6;
        for (i = 0; i < board.ply; i++) {
            *p++ = ' ';
            move_to_uci(board.hist[i].move, p);
            p += strlen(p);
        }
    }
    [engine send:cmd];
    if (base_ms) {
        double w = remaining[WHITE], b = remaining[BLACK];
        sprintf(cmd, "go wtime %ld btime %ld winc %ld binc %ld",
                (long)(w * 1000), (long)(b * 1000), inc_ms, inc_ms);
    } else
        sprintf(cmd, "go movetime %d", seconds * 1000);
    [engine send:cmd];
    thinking = 1;
    info[0] = 0;
    [self say:@"Thinking..."];
}

- (void)play:(u32)m
{
    char line[200], uci[6];
    int mover = board.side;
    if (turn_start > 0) {
        remaining[mover] -= now() - turn_start;
        if (base_ms)
            remaining[mover] += inc_ms / 1000.0;
    }
    move_to_uci(m, uci);
    san_of(&board, m, san[board.ply]);
    make_move(&board, m);
    [view3d setLastFrom:M_FROM(m) to:M_TO(m)];
    [view2d setLastFrom:M_FROM(m) to:M_TO(m)];
    get_fen(&board, line + sprintf(line, "move %d %s %s fen ", board.ply, uci, san[board.ply - 1]));
    logline(line);
    [self startTurn];
    if ([self checkEnd])
        return;
    [self refresh];
    if (board.side != human)
        [self think];
    else {
        sprintf(line, "%s %s.  Your move.%s", mover == WHITE ? "White played" : "Black played",
                san[board.ply - 1], in_check(&board) ? "  Check!" : "");
        [self say:[NSString stringWithCString:line]];
    }
}

/* The human's move from one square to another: legal, with the promotion asked for. */
- (void)moveFrom:(int)from to:(int)to
{
    u32 moves[MAX_MOVES], found = 0;
    int n, i, promo = 0;
    if (![self canMove])
        return;
    n = gen_legal(&board, moves);
    for (i = 0; i < n; i++)
        if (M_FROM(moves[i]) == from && M_TO(moves[i]) == to) {
            found = moves[i];
            if (M_PROMO(moves[i]))
                promo = 1;
        }
    selected = -1;
    [view setSelected:-1];
    if (!found)
        return;
    if (promo) {
        int kind = [self askPromotion];
        for (i = 0; i < n; i++)
            if (M_FROM(moves[i]) == from && M_TO(moves[i]) == to && M_PROMO(moves[i]) == kind)
                found = moves[i];
    }
    [self play:found];
}

- (void)squareClicked:(int)s
{
    int p = SQUARES(&board)[s];
    if (![self canMove])
        return;
    if (selected >= 0 && selected != s && !(p != EMPTY && COLOUR(p) == human)) {
        [self moveFrom:selected to:s];
        return;
    }
    if (p != EMPTY && COLOUR(p) == human && s != selected) {
        selected = s;
        [view setSelected:s];
    } else {
        selected = -1;
        [view setSelected:-1];
    }
}

- (void)engineLine:(const char *)line
{
    if (strncmp(line, "info ", 5) == 0) {
        const char *d = strstr(line, " depth "), *cp = strstr(line, " score cp "),
                   *mate = strstr(line, " score mate "), *pv = strstr(line, " pv ");
        char score[40], pvsan[200];
        int sign = board.side == WHITE ? 1 : -1;      /* shown from White's side */
        if (!d || stale || !thinking)
            return;
        if (cp)
            sprintf(score, "%+.2f", sign * atoi(cp + 10) / 100.0);
        else if (mate)
            sprintf(score, "%s mates in %d", sign * atoi(mate + 12) > 0 ? "White" : "Black",
                    abs(atoi(mate + 12)));
        else
            strcpy(score, "?");
        pvsan[0] = 0;
        if (pv)
            pv_to_san(&board, pv + 4, pvsan, sizeof pvsan);
        sprintf(info, "depth %d  %s\n%s", atoi(d + 7), score, pvsan);
        [enginePane setStringValue:[NSString stringWithCString:info]];
        return;
    }
    if (strncmp(line, "bestmove ", 9) == 0) {
        u32 m;
        if (stale) {                /* the answer to a search that was called off */
            stale--;
            return;
        }
        if (!thinking)
            return;
        thinking = 0;
        m = parse_uci_move(&board, line + 9);
        if (m)
            [self play:m];
        else
            [self say:@"The engine sent an illegal move."];
        return;
    }
    if (strcmp(line, "(engine exited)") == 0) {
        thinking = 0;
        [self say:@"The engine has stopped."];
        logline("engine exited");
    }
}

/* ---- menu actions ---- */

- (void)callOffSearch
{
    if (thinking) {
        [engine interrupt];
        stale++;
        thinking = 0;
    }
}

- (void)resetClocks
{
    flag_fallen[WHITE] = flag_fallen[BLACK] = 0;
    remaining[WHITE] = remaining[BLACK] = base_ms / 1000.0;
    turn_start = 0;
}

- (void)setUpFrom:(const char *)fen moves:(const u32 *)moves count:(int)n
{
    int i;
    strcpy(start_fen, fen);
    set_fen(&board, start_fen);
    [captured setStartFrom:&board];
    for (i = 0; i < n; i++) {
        san_of(&board, moves[i], san[i]);
        make_move(&board, moves[i]);
    }
    over = 0;
    strcpy(result, "*");
    selected = -1;
    [view setSelected:-1];
    [view3d setLastFrom:-1 to:-1];
    [view2d setLastFrom:-1 to:-1];
    if (n) {
        [view3d setLastFrom:M_FROM(moves[n - 1]) to:M_TO(moves[n - 1])];
        [view2d setLastFrom:M_FROM(moves[n - 1]) to:M_TO(moves[n - 1])];
    }
    [enginePane setStringValue:@""];
    [self resetClocks];
}

- (void)newGame:sender
{
    [self callOffSearch];
    [self setUpFrom:START_FEN moves:NULL count:0];
    [engine send:"ucinewgame"];
    logline("newgame");
    [self logSquares];
    [self refresh];
    [self startTurn];
    if (human == BLACK)
        [self think];
    else {
        /* The human's first move starts the clocks: a new game waiting for White costs no time. On an
         * emulated machine that was saved here and goes on days later, with its system clock set to the
         * new time, White's flag would otherwise have fallen. play: charges a turn only when
         * turn_start > 0. */
        turn_start = 0;
        [self say:@"A new game. You play White: click a piece, then its square (or drag it)."];
    }
}

- (void)takeBack:sender
{
    if (board.ply == 0)
        return;
    [self callOffSearch];
    unmake_move(&board);
    if (board.side != human && board.ply > 0)
        unmake_move(&board);
    if (flag_fallen[WHITE] || flag_fallen[BLACK])
        [self resetClocks];         /* a clock at 0:00 would fall again at once */
    over = 0;
    strcpy(result, "*");
    selected = -1;
    [view setSelected:-1];
    [view3d setLastFrom:-1 to:-1];
    [view2d setLastFrom:-1 to:-1];
    logline("takeback");
    [self startTurn];
    [self refresh];
    if (board.side != human)
        [self think];
    else
        [self say:@"Taken back. Your move."];
}

- (void)setSide:(int)side
{
    [self callOffSearch];
    human = side;
    [view3d setFlipped:side == BLACK];
    [view2d setFlipped:side == BLACK];
    [self layoutPanel];
    [self logSquares];
    [self refresh];
    if (!over && board.side != human)
        [self think];
    else if (!over)
        [self say:@"Your move."];
}

- (void)playWhite:sender { [self setSide:WHITE]; }
- (void)playBlack:sender { [self setSide:BLACK]; }

- (void)flip:sender
{
    [view3d setFlipped:![view flipped]];
    [view2d setFlipped:[view3d flipped]];
    [self layoutPanel];
    [self logSquares];
}

- (void)showView:(BoardView *)v
{
    if (v == view)
        return;
    [view removeFromSuperview];
    view = v;
    [[window contentView] addSubview:view];
    [view setSelected:selected];
    [self layoutPanel];
    [self logSquares];
}

- (void)show3D:sender { [self showView:view3d]; }
- (void)show2D:sender { [self showView:view2d]; }
- (void)toggleEngine:sender { show_engine = !show_engine; [self layoutPanel]; }
- (void)moveNow:sender { if (thinking) [engine interrupt]; }

/* Not setLevel: - NSWindow has a method of that name (its window level). The menu's action goes up the responder
 * chain, so the window took it, and no level was ever chosen. */
- (void)chooseLevel:sender
{
    int tag = [sender tag], running;
    if (tag > 0) {
        seconds = tag;
        base_ms = inc_ms = 0;
    } else {
        base_ms = (-tag / 100) * 1000L;
        inc_ms = (-tag % 100) * 1000L;
    }
    /* a new time control starts the clocks afresh; the game itself goes on. A new game's clocks still wait for
     * the first move */
    running = turn_start > 0;
    [self resetClocks];
    if (running)
        [self startTurn];
    [self showClocks];
}

/* ---- PGN ---- */

- (void)savePGN:sender
{
    static PgnGame g;
    static char text[MAX_HIST * 16 + 4096];
    NSSavePanel *panel = [NSSavePanel savePanel];
    NSCalendarDate *today = [NSCalendarDate calendarDate];
    const char *me = [NSUserName() cString];
    char tc[32];
    FILE *f;
    int i;
    [panel setRequiredFileType:@"pgn"];
    if ([panel runModal] != NSOKButton)
        return;
    memset(&g, 0, sizeof g);
    strcpy(g.fen, start_fen);
    for (i = 0; i < board.ply; i++)
        g.moves[i] = board.hist[i].move;
    g.nmoves = board.ply;
    strcpy(g.result, result);
    pgn_set_tag(&g, "Event", APP_NAME " game");
    pgn_set_tag(&g, "Site", "NeXT");
    pgn_set_tag(&g, "Date", [[today descriptionWithCalendarFormat:@"%Y.%m.%d"] cString]);
    pgn_set_tag(&g, "Round", "-");
    pgn_set_tag(&g, "White", human == WHITE ? me : ENGINE_NAME);
    pgn_set_tag(&g, "Black", human == BLACK ? me : ENGINE_NAME);
    pgn_set_tag(&g, "Result", result);
    /* PGN's TimeControl has no field for a fixed time per move: "-" there, the level aside */
    if (base_ms)
        sprintf(tc, "%ld+%ld", base_ms / 1000, inc_ms / 1000);
    else
        strcpy(tc, "-");
    pgn_set_tag(&g, "TimeControl", tc);
    if (!base_ms) {
        sprintf(tc, "%d s a move", seconds);
        pgn_set_tag(&g, "CalcSimLevel", tc);
    }
    if (pgn_write(text, sizeof text, &g) < 0 || !(f = fopen([[panel filename] cString], "w"))) {
        [self say:@"The game could not be saved."];
        return;
    }
    fputs(text, f);
    fclose(f);
    logline([[NSString stringWithFormat:@"saved %@", [panel filename]] cString]);
    [self say:[NSString stringWithFormat:@"Saved %@.", [[panel filename] lastPathComponent]]];
}

- (void)openPGN:sender
{
    static PgnGame g;
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    NSString *text;
    int err;
    if ([panel runModalForTypes:[NSArray arrayWithObjects:@"pgn", @"PGN", nil]] != NSOKButton)
        return;
    text = [NSString stringWithContentsOfFile:[panel filename]];
    err = text ? pgn_read([text cString], &g) : -1;
    if (err < 0) {
        [self say:@"That is not a PGN file this program can read."];
        return;
    }
    [self callOffSearch];
    [self setUpFrom:g.fen[0] ? g.fen : START_FEN moves:g.moves count:(err > 0 ? err - 1 : g.nmoves)];
    [engine send:"ucinewgame"];
    human = board.side;
    [view3d setFlipped:human == BLACK];
    [view2d setFlipped:human == BLACK];
    [self layoutPanel];
    [self logSquares];
    logline([[NSString stringWithFormat:@"loaded %@ plies %d", [panel filename], board.ply] cString]);
    if ([self checkEnd])
        return;
    if (!err && strcmp(g.result, "*") != 0) {
        [self endGame:g.result text:[NSString stringWithFormat:@"A finished game: %s.", g.result]];
        return;
    }
    [self startTurn];
    [self refresh];
    if (err > 0)
        [self say:[NSString stringWithFormat:@"Loaded up to move %d (the next one is not legal). Your move.", err]];
    else
        [self say:@"Loaded. Your move."];
}

/* The one window's close button quits. The program used to stay without a window it could show again, and the next
 * New Game sent its messages to the freed window. */
- (BOOL)windowShouldClose:sender
{
    [NSApp terminate:self];
    return YES;
}

- (void)applicationWillTerminate:(NSNotification *)n
{
    [engine quit];
}
@end

int main(int argc, const char *argv[])
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    Controller *c;
    [NSApplication sharedApplication];
    c = [[Controller alloc] init];
    [NSApp setDelegate:c];
    [c buildMenu];
    [NSApp run];
    [pool release];
    return 0;
}
