/* Messiah.m - Messiah on the NeXT: Handel's Messiah, the C64 suite's selection, on the
 * NeXTcube with the NeXTdimension. Sound: messiah.lod on the DSP56001 (eight FM voices, the stage mix,
 * a reverb, a timed message FIFO); this app sends each movement's messages (movements.h) half a second
 * ahead and lights the stage's fields (stage.h) from the same messages.
 * Keys: right arrow = the next movement, left arrow = the previous one (or this one from its start
 * after its first 5 s); Command-F = full screen on/off (menu "Full Screen"), Esc = leave full screen;
 * Command-Q quits. Starts in full screen. With -hold it waits at the first title (the DSP booted, its
 * stream running silent) until the right arrow, space or Return: the saved state's starting point. */
#import <AppKit/AppKit.h>
#import <sound/sound.h>
#import <sound/sounddriver.h>
#import <stdio.h>
#import <libc.h>
#import <sys/time.h>
#import <math.h>
#import "stage.h"
#import "movements.h"
#import "rings.h"

#define LEVELS 8
#define SW 1120
#define SH 832
#define LEAD_MS 400            /* the DSP plays its first message 0.4 s after it arrives */
#define TITLE_MS 2600          /* the title while the DSP's stream starts (Phase 0: gaps in its first 2 s) */
#define BREATH_MS 1500         /* between movements that follow on without a restart: the reverb's tail */
/* the finale's rings (gen_rings.py: 4, 5, 6, 8, 9 segments from the inside out) */
#define CX 560.0
#define CY 416.0
#define R0 46.0                /* the yellow centre */
#define GAP 9.0                /* the white gaps */
#define THICK 52.0             /* a ring's width */
#define NRINGS 5

static double nowMs(void)
{
    struct timeval tv;
    gettimeofday(&tv, NULL);
    return tv.tv_sec * 1000.0 + tv.tv_usec / 1000.0;
}

/* ---------------------------------------------------------------- the DSP */
static port_t dev, owner, cmd, reply;
static SNDSoundStruct *core;
static int dspUp;

static void dspStop(void)
{
    if (!dspUp) return;
    snddriver_dsp_reset(cmd, SNDDRIVER_HIGH_PRIORITY);
    SNDRelease(SND_ACCESS_OUT | SND_ACCESS_DSP, dev, owner);
    dev = owner = cmd = reply = PORT_NULL;
    dspUp = 0;
}

static int dspStart(void)
{
    int protocol = SNDDRIVER_DSP_PROTO_RAW;
    dev = owner = cmd = reply = PORT_NULL;
    if (SNDAcquire(SND_ACCESS_OUT | SND_ACCESS_DSP, 0, 0, 0, NULL_NEGOTIATION_FUN, 0, &dev, &owner)) return 0;
    snddriver_set_ramp(dev, 0);
    if (snddriver_get_dsp_cmd_port(dev, owner, &cmd)) return 0;
    if (snddriver_stream_setup(dev, owner, SNDDRIVER_STREAM_DSP_TO_SNDOUT_44, 512, 2,
                               48 * 1024, 64 * 1024, &protocol, &reply)) return 0;
    if (snddriver_dsp_protocol(dev, owner, protocol)) return 0;
    if (SNDBootDSP(dev, owner, core)) return 0;
    dspUp = 1;
    return 1;
}

/* ---------------------------------------------------------------- the stage's fields */
static NSColor *rgbc(const int c[3], float k)
{
    return [NSColor colorWithCalibratedRed:c[0] * k / 255.0 green:c[1] * k / 255.0 blue:c[2] * k / 255.0 alpha:1.0];
}

static NSRect fieldRect(const Section *s)
{
    return NSMakeRect(s->x - s->w / 2, SH - s->y - s->h / 2, s->w, s->h);
}

/* a field's brightness at a light level: dark when silent, full at the section's loudest (the stage
 * lights must be clearly visible: 26 Nov, the review of v1) */
static float levelK(int lv)
{
    return 0.22 + 0.78 * lv / LEVELS;
}

static void drawField(const Section *s, float k, float ox, float oy)
{
    int j;
    [rgbc(s->rgb, k) set];
    NSRectFill(NSMakeRect(ox, oy, s->w, s->h));
    for (j = 0; j < s->h; j += 3) {
        float kk = k + ((j * 7919) % 11 - 5) / 180.0;
        [rgbc(s->rgb, kk > 1.0 ? 1.0 : kk) set];
        NSRectFill(NSMakeRect(ox, oy + j, s->w, 1));
    }
}

static NSImage *groundImage(void)
{
    NSImage *img = [[NSImage alloc] initWithSize:NSMakeSize(SW, SH)];
    int i;
    [img lockFocus];
    [rgbc(ground, 1.0) set];
    NSRectFill(NSMakeRect(0, 0, SW, SH));
    for (i = 0; i < NSECTIONS; i++) {
        const Section *s = &stage[i];
        NSRect r = fieldRect(s);
        drawField(s, levelK(0), r.origin.x, r.origin.y);
        [rgbc(s->band, 1.0) set];
        NSRectFill(NSMakeRect(r.origin.x - 8, r.origin.y - 3, 8, r.size.height + 6));
        NSRectFill(NSMakeRect(r.origin.x - 8, r.origin.y + r.size.height, r.size.width + 8, 6));
    }
    [img unlockFocus];
    return img;
}

static NSImage *litImage(const Section *s, int lv)
{
    NSRect r = fieldRect(s);
    NSImage *img = [[NSImage alloc] initWithSize:r.size];
    [img lockFocus];
    drawField(s, levelK(lv), 0, 0);
    if (lv > LEVELS / 2) {          /* the loudest levels glow towards white */
        [[NSColor colorWithCalibratedWhite:1.0 alpha:0.36 * (lv - LEVELS / 2) / (LEVELS / 2)] set];
        PScompositerect(0, 0, r.size.width, r.size.height, NSCompositeSourceOver);
    }
    [img unlockFocus];
    return img;
}

/* ---------------------------------------------------------------- the view and the player */
/* a borderless window that takes the keys (by default it would not become the key window, and the
 * arrow keys never arrived: measured 26 Nov) */
@interface FullWindow : NSWindow
@end
@implementation FullWindow
- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return YES; }
@end

@interface Stage : NSView
{
@public
    NSImage *groundImg, *lit[NSECTIONS][LEVELS + 1];
    int level[NSECTIONS], shown[NSECTIONS];
    NSString *title;                    /* drawn while not nil */
    BOOL hint;                          /* "press the right arrow" under the title (-hold) */
    int kind;                           /* the movement's picture: 0 the fields, 1 the rings, 2 they fall apart, 3 they re-light */
    float act[NSECTIONS], centre, turn[NRINGS], rfall[NRINGS], rlit[NRINGS];
    int nrings;                         /* rings shown, from the centre outward */
    const Cue *cues;                    /* the credits shown so far */
    int ncues;
}
@end

@implementation Stage
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)isOpaque { return YES; }
- (void)drawRings
{
    int i, k;
    float fallAll = 0, rout = R0 + nrings * (THICK + GAP) + GAP, w;
    for (k = 0; k < NRINGS; k++) fallAll += rfall[k] / NRINGS;
    [rgbc(ground, 1.0) set];
    NSRectFill([self bounds]);
    w = 1.0 - fallAll;                  /* the white under the rings fades into the night as they fall */
    PSsetrgbcolor((ground[0] + (245 - ground[0]) * w) / 255.0, (ground[1] + (245 - ground[1]) * w) / 255.0,
                  (ground[2] + (240 - ground[2]) * w) / 255.0);
    PSnewpath(); PSarc(CX, CY, rout, 0, 360); PSfill();
    for (i = 0; i < NSEGS; i++) {
        const Segment *sg = &segs[i];
        const Section *sec = &stage[sg->section];
        float rin, ro, a0, a1, ga, lv, f, wh, c[3];
        int j;
        k = sg->ring;
        if (k >= nrings) continue;
        f = rfall[k];
        rin = R0 + GAP + k * (THICK + GAP) + f * (14 + 12 * k) * (1 + 0.3 * (i % 3));   /* drifting outward */
        ro = rin + THICK * (1 - 0.25 * f);
        ga = GAP * (1 + 5 * f) / ((rin + ro) / 2) * 180 / M_PI;                        /* the gaps widen */
        a0 = sg->angle * 180 / M_PI + turn[k] + ga / 2;
        a1 = a0 + 360.0 / sg->nseg - ga;
        lv = (0.30 + 0.70 * act[sg->section]) * rlit[k];       /* dark when silent, full at its loudest */
        if (lv < 0.06) lv = 0.06;
        wh = act[sg->section] > 0.75 ? 0.15 * (act[sg->section] - 0.75) / 0.25 * rlit[k] : 0;  /* the loudest glow a little towards white (the colours stay true) */
        for (j = 0; j < 3; j++) { c[j] = sec->rgb[j] * lv / 255.0; c[j] += (1 - c[j]) * wh; }
        PSsetrgbcolor(c[0], c[1], c[2]);
        PSnewpath(); PSarc(CX, CY, ro, a0, a1); PSarcn(CX, CY, rin, a1, a0); PSclosepath(); PSfill();
    }
    PSsetrgbcolor((0.45 + 0.55 * centre) * 0.97, (0.45 + 0.55 * centre) * (0.80 + 0.12 * centre), 0.25 * centre);
    PSnewpath(); PSarc(CX, CY, R0 * (0.80 + 0.30 * centre), 0, 360); PSfill();
}

- (void)drawCues
{
    int i;
    for (i = 0; i < ncues; i++) {
        const char *t = cues[i].text;
        NSString *s = [NSString stringWithCString:t];
        NSFont *f = [NSFont fontWithName:@"Times-Italic" size:(i == 1 ? 44.0 : 30.0)];
        NSColor *c;
        NSDictionary *a;
        NSSize sz;
        float x, y;
        if (!f) f = [NSFont boldSystemFontOfSize:30.0];
        if (i == 1) c = [NSColor colorWithCalibratedRed:0.93 green:0.79 blue:0.0 alpha:1.0];
        else if (i == 2) c = [NSColor colorWithCalibratedRed:0.95 green:0.55 blue:0.75 alpha:1.0];
        else if (i == 7) c = [NSColor colorWithCalibratedRed:0.70 green:0.78 blue:0.95 alpha:1.0];
        else c = [NSColor colorWithCalibratedRed:0.98 green:0.95 blue:0.88 alpha:1.0];
        a = [NSDictionary dictionaryWithObjectsAndKeys:f, NSFontAttributeName, c, NSForegroundColorAttributeName, nil];
        sz = [s sizeWithAttributes:a];
        if (i < 3) { x = 40; y = SH - 70 - (i == 0 ? 0 : i == 1 ? 58 : 106); }     /* the name, top left */
        else if (i < 7) { x = SW - 36 - sz.width; y = 160 - 40 * (i - 3); }      /* the chorale's words, bottom right, clear of the rings */
        else { x = 40; y = 40; }                                                  /* J. S. Bach, bottom left */
        [s drawAtPoint:NSMakePoint(x, y) withAttributes:a];
    }
}

- (void)drawRect:(NSRect)r
{
    int i;
    if (kind) {
        [self drawRings];
        [self drawCues];
        if (title) [self drawTitle];
        return;
    } else if ([self frame].size.width < SW) {         /* the window, scaled: drawn directly (compositing does not scale) */
        [rgbc(ground, 1.0) set];
        NSRectFill(r);
        for (i = 0; i < NSECTIONS; i++) {
            NSRect f = fieldRect(&stage[i]);
            drawField(&stage[i], levelK(level[i]), f.origin.x, f.origin.y);
            [rgbc(stage[i].band, 1.0) set];
            NSRectFill(NSMakeRect(f.origin.x - 8, f.origin.y - 3, 8, f.size.height + 6));
            NSRectFill(NSMakeRect(f.origin.x - 8, f.origin.y + f.size.height, f.size.width + 8, 6));
            shown[i] = level[i];
        }
    } else {
    [groundImg compositeToPoint:r.origin fromRect:r operation:NSCompositeCopy];
    for (i = 0; i < NSECTIONS; i++)
        if (NSIntersectsRect(r, fieldRect(&stage[i]))) {
            [lit[i][level[i]] compositeToPoint:fieldRect(&stage[i]).origin operation:NSCompositeCopy];
            shown[i] = level[i];
        }
    }
    if (title) [self drawTitle];
}

- (void)drawTitle
{
    {
        NSDictionary *a = [NSDictionary dictionaryWithObjectsAndKeys:
            [NSFont boldSystemFontOfSize:28.0], NSFontAttributeName,
            [NSColor colorWithCalibratedRed:0.93 green:0.79 blue:0.0 alpha:1.0], NSForegroundColorAttributeName, nil];
        NSSize sz = [title sizeWithAttributes:a];
        [title drawAtPoint:NSMakePoint((SW - sz.width) / 2, kind ? SH - 50 : SH - 120) withAttributes:a];   /* above the rings */
        if (hint) {
            NSString *h = @"right arrow: begin   left/right: movements   Command-F: window";
            NSDictionary *b = [NSDictionary dictionaryWithObjectsAndKeys:
                [NSFont systemFontOfSize:14.0], NSFontAttributeName,
                [NSColor colorWithCalibratedRed:0.70 green:0.74 blue:0.86 alpha:1.0], NSForegroundColorAttributeName, nil];
            sz = [h sizeWithAttributes:b];
            [h drawAtPoint:NSMakePoint((SW - sz.width) / 2, SH - 150) withAttributes:b];
        }
    }
}
- (void)keyDown:(NSEvent *)e
{
    unichar c = [[e characters] length] ? [[e characters] characterAtIndex:0] : 0;
    if (c == NSRightArrowFunctionKey) [[NSApp delegate] next:self];
    else if (c == NSLeftArrowFunctionKey) [[NSApp delegate] previous:self];
    else if (c == 0x1b) [[NSApp delegate] leaveFullScreen:self];
    else if (c == ' ' || c == '\r' || c == 3) [[NSApp delegate] begin:self];
    else [super keyDown:e];
}
@end

@interface Player : NSObject
{
    Stage *view;
    NSWindow *windowed, *full;
    BOOL isFull, held;
    int mi, sent, seen, state;          /* state 0: the title (the stream starting), 1: playing */
    double t0, titleUntil, baseT0, lastTick, lastGrow, lastDraw;
    int dspOff, fresh;                  /* DSP samples between the stream's first message and this movement */
@public
    float amp[NVOICES], peak[NVOICES];
}
- (void)next:(id)sender;
- (void)begin:(id)sender;
- (void)previous:(id)sender;
- (void)toggleFullScreen:(id)sender;
- (void)start:(int)m keep:(BOOL)keep;
- (void)rings:(double)now play:(double)play;
- (void)leaveFullScreen:(id)sender;
@end

@implementation Player
- (void)place
{
    NSWindow *w = isFull ? full : windowed;
    static BOOL hidden;
    if (isFull && !hidden) { [NSCursor hide]; hidden = YES; }       /* no pointer over the full-screen stage */
    else if (!isFull && hidden) { [NSCursor unhide]; hidden = NO; }
    [(isFull ? windowed : full) orderOut:nil];
    [w setContentView:view];
    [view setBoundsSize:NSMakeSize(SW, SH)];     /* the window shows the whole stage, scaled */
    [w makeKeyAndOrderFront:nil];
    [w makeFirstResponder:view];
    [view display];
}

- (void)start:(int)m keep:(BOOL)keep
{
    int i;
    keep = keep && dspUp;
    if (!keep) dspStop();
    mi = (m + NMOVEMENTS) % NMOVEMENTS;
    sent = seen = 0;
    state = 0;
    for (i = 0; i < NVOICES; i++) amp[i] = peak[i] = 0;
    for (i = 0; i < movements[mi].count; i++) {     /* each voice's loudest target: its full light */
        int a = movements[mi].msgs[i].addr;
        float v = movements[mi].msgs[i].value / 8388608.0;
        if (a >= TGT_ADDR && a < TGT_ADDR + NVOICES && v > peak[a - TGT_ADDR]) peak[a - TGT_ADDR] = v;
    }
    for (i = 0; i < NSECTIONS; i++) { view->level[i] = 0; view->act[i] = 0; }
    view->kind = movements[mi].kind;
    view->nrings = view->kind == 1 ? 1 : NRINGS;
    view->centre = view->kind == 3 ? 0.0 : 0.6;
    view->cues = movements[mi].cues;
    view->ncues = 0;
    for (i = 0; i < NRINGS; i++) {
        view->turn[i] = 0;
        view->rfall[i] = view->kind == 3 ? 1.0 : 0.0;
        view->rlit[i] = view->kind == 3 ? 0.15 : 1.0;
    }
    view->title = [NSString stringWithCString:movements[mi].title];
    [view display];
    if (keep) {
        fresh = 0;
        titleUntil = nowMs() + BREATH_MS;
    } else {
        fresh = 1;
        if (!dspStart()) fprintf(stderr, "Messiah: the DSP could not be started\n");
        titleUntil = nowMs() + TITLE_MS;
    }
}
- (void)start:(int)m { [self start:m keep:NO]; }

/* out of the hold: the stream is already running, so the music starts at once */
- (void)begin:(id)sender
{
    if (!held) return;
    held = NO;
    view->hint = NO;
    titleUntil = nowMs();
}
- (void)next:(id)sender { if (held) [self begin:sender]; else [self start:mi + 1]; }
- (void)previous:(id)sender
{
    if (held) { [self begin:sender]; return; }
    if (state == 1 && nowMs() - t0 > 5000) [self start:mi];     /* this one from its start */
    else [self start:mi - 1];
}
- (void)toggleFullScreen:(id)sender { isFull = !isFull; [self place]; }
- (void)leaveFullScreen:(id)sender { if (isFull) { isFull = NO; [self place]; } }

- (void)tick:(NSTimer *)t
{
    const Movement *mv = &movements[mi];
    double now = nowMs(), play;
    int i, k, changed;
    if (state == 0) {
        if (held || now < titleUntil) return;
        state = 1;
        t0 = lastTick = lastGrow = now;
        if (fresh) baseT0 = t0;             /* the DSP fixes its base at the first message it gets */
        dspOff = (int)((t0 - baseT0) * 22.05 + 0.5);
        view->title = nil;
        if (view->kind) [view display];
        else [view displayRect:NSMakeRect(0, SH - 160, SW, 160)];
    }
    /* send what is due (half a second ahead), in one write */
    if (sent < mv->count && dspUp) {
        static int buf[3 * 512];
        k = 0;
        while (sent < mv->count && mv->msgs[sent].send <= now - t0 && k < 512) {
            buf[3 * k] = (mv->msgs[sent].time + dspOff) & 0xFFFFFF; buf[3 * k + 1] = mv->msgs[sent].addr; buf[3 * k + 2] = mv->msgs[sent].value;
            k++; sent++;
        }
        if (k && snddriver_dsp_write(cmd, buf, 3 * k, sizeof(int), SNDDRIVER_LOW_PRIORITY))
            fprintf(stderr, "Messiah: a write failed\n");
    }
    /* the light: the voices' amplitude targets as the DSP plays them */
    play = now - t0 - LEAD_MS;
    while (seen < mv->count && mv->msgs[seen].time * 1000.0 / 22050.0 <= play) {
        int a = mv->msgs[seen].addr;
        if (a >= TGT_ADDR && a < TGT_ADDR + NVOICES) amp[a - TGT_ADDR] = mv->msgs[seen].value / 8388608.0;
        seen++;
    }
    {
        int want[NSECTIONS];
        for (i = 0; i < NSECTIONS; i++) want[i] = 0;
        for (i = 0; i < NVOICES; i++) {         /* level = sqrt(amp / peak): full light at the voice's loudest */
            int s = mv->section[i], lv;
            if (s < 0 || peak[i] <= 0) continue;
            lv = (int)(sqrt(amp[i] / peak[i]) * LEVELS + 0.5);
            if (lv > LEVELS) lv = LEVELS;
            if (lv > want[s]) want[s] = lv;
        }
        for (i = 0; i < NSECTIONS; i++)         /* light rises at once, falls one level a tick (0.4 s) */
            view->level[i] = want[i] >= view->level[i] ? want[i] : view->level[i] - 1;
    }
    if (view->kind) {
        [self rings:now play:play];
        /* the end of the credits: hold on the lit rings (the right arrow starts the suite again) */
        if (sent >= mv->count && play > mv->seconds * 1000.0 + 2500 && mi + 1 < NMOVEMENTS) [self start:mi + 1 keep:YES];
        return;
    }
    for (i = 0, changed = 0; i < NSECTIONS && changed < 6; i++)
        if (view->level[i] != view->shown[i]) {
            [view displayRect:fieldRect(&stage[i])];
            changed++;
        }
    if (changed) [[view window] flushWindow];
    /* the end of a movement: the next one */
    if (sent >= mv->count && play > mv->seconds * 1000.0 + 2500) [self start:mi + 1 keep:(mi + 1 < NMOVEMENTS && movements[mi + 1].kind >= 2)];
}

/* the rings: the finale builds them up and turns them, pulses the centre on the acclamations and stops
 * on the last chord; "Wir setzen uns" lets them dim and fall apart (outer rings first); the chorale
 * re-lights them from the centre outward, one with each of its lines, the last on "erwecke mich" */
- (void)rings:(double)now play:(double)play
{
    const Movement *mv = &movements[mi];
    double dt = (now - lastTick) / 1000.0, p;
    float ens = 0, sp;
    int i, k, nv = 0;
    lastTick = now;
    for (i = 0; i < NSECTIONS; i++) view->act[i] = (float)view->level[i] / LEVELS;
    for (i = 0; i < NVOICES; i++) if (peak[i] > 0) { ens += amp[i] / peak[i]; nv++; }
    if (nv) ens /= nv;
    sp = 6.0;                           /* degrees a second, the inner ring; alternate rings the other way */
    if (mv->kind == 1) {
        int target = 1 + (int)(ens * 5 / 0.45);
        if (target > view->nrings && view->nrings < NRINGS && now - lastGrow > 1200) { view->nrings++; lastGrow = now; }
        view->centre = 0.55;
        for (i = 0; i < mv->nacc; i++)
            if (play >= mv->acc[i] && play < mv->acc[i] + 600) view->centre = 1.0 - 0.45 * (play - mv->acc[i]) / 600.0;
        if (play >= mv->finalMs) { view->centre = 1.0; sp = 0; view->nrings = NRINGS;
            for (i = 0; i < NSECTIONS; i++) view->act[i] = 1.0; }
    } else if (mv->kind == 2) {
        p = play / (mv->finalMs > 0 ? mv->finalMs : 1);
        if (p < 0) p = 0; if (p > 1) p = 1;
        for (k = 0; k < NRINGS; k++) {
            float f = p * 1.5 - (NRINGS - 1 - k) * 0.12;
            view->rfall[k] = f < 0 ? 0 : f > 1 ? 1 : f;
            view->rlit[k] = 1.0 - 0.85 * view->rfall[k];
        }
        view->centre = 0.6 * (1 - p) + 0.15;
        sp = 6.0 * (1 - p);
    } else if (mv->kind == 3) {
        for (k = 0; k < NRINGS && k < mv->nmarks; k++)
            if (play >= mv->marks[k]) {
                float f = 1.0 - (play - mv->marks[k]) / 2500.0;
                view->rfall[k] = f < 0 ? 0 : f;
                view->rlit[k] = 0.15 + 0.85 * (1.0 - view->rfall[k]);
            }
        view->centre = play >= mv->marks[0] ? 0.35 + 0.65 * (play >= mv->marks[mv->nmarks - 1]) : 0.0;
        sp = 3.0 * (1.0 - view->rfall[0]);
        while (view->ncues < mv->ncues && mv->cues[view->ncues].ms <= play) view->ncues++;
        if (play >= mv->finalMs) {      /* the last chord and the hold after it: every ring fully lit */
            sp = 0;
            view->centre = 1.0;
            for (k = 0; k < NRINGS; k++) { view->rfall[k] = 0; view->rlit[k] = 1.0; }
            for (i = 0; i < NSECTIONS; i++) view->act[i] = 0.9;     /* bright, the colours true (no pastel wash) */
        }
    }
    for (k = 0; k < NRINGS; k++) view->turn[k] += (k % 2 ? -1 : 1) * sp * (1 + 0.3 * k) * dt;
    if (now - lastDraw > 150) { [view display]; [[view window] flushWindow]; lastDraw = nowMs(); }
}

- (void)setUp
{
    int i, l;
    NSString *lod = [[[[[NSProcessInfo processInfo] arguments] objectAtIndex:0]
        stringByDeletingLastPathComponent] stringByAppendingPathComponent:@"messiah.lod"];
    if (SNDReadDSPfile((char *)[lod cString], &core, NULL)) fprintf(stderr, "Messiah: no %s\n", [lod cString]);
    view = [[Stage alloc] initWithFrame:NSMakeRect(0, 0, SW, SH)];
    view->groundImg = groundImage();
    for (i = 0; i < NSECTIONS; i++)
        for (l = 0; l <= LEVELS; l++) view->lit[i][l] = litImage(&stage[i], l);
    windowed = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 100, 840, 624)
        styleMask:NSTitledWindowMask | NSMiniaturizableWindowMask backing:NSBackingStoreBuffered defer:NO];
    [windowed setTitle:@"Messiah"];
    full = [[FullWindow alloc] initWithContentRect:NSMakeRect(0, 0, SW, SH)
        styleMask:NSBorderlessWindowMask backing:NSBackingStoreBuffered defer:NO];
    /* above the Dock (5) and every menu (20): real full screen covers them (26 Nov) */
    [full setLevel:NSMainMenuWindowLevel + 1];
    isFull = YES;
    held = view->hint = [[[NSProcessInfo processInfo] arguments] containsObject:@"-hold"];
    [self place];
    [self start:0];
    [NSTimer scheduledTimerWithTimeInterval:0.05 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
}

- (void)applicationWillTerminate:(NSNotification *)n { dspStop(); }
@end

int main(int argc, const char *argv[])
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSApplication *app = [NSApplication sharedApplication];
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Messiah"];
    Player *p = [[Player alloc] init];
    id item;

    item = [menu addItemWithTitle:@"Full Screen" action:@selector(toggleFullScreen:) keyEquivalent:@"f"];
    [item setTarget:p];
    item = [menu addItemWithTitle:@"Next Movement" action:@selector(next:) keyEquivalent:@""];
    [item setTarget:p];
    item = [menu addItemWithTitle:@"Previous Movement" action:@selector(previous:) keyEquivalent:@""];
    [item setTarget:p];
    [menu addItemWithTitle:@"Hide" action:@selector(hide:) keyEquivalent:@"h"];
    [menu addItemWithTitle:@"Quit" action:@selector(terminate:) keyEquivalent:@"q"];
    [app setMainMenu:menu];
    [app setDelegate:p];
    [p setUp];
    [app activateIgnoringOtherApps:YES];
    [app run];
    [pool release];
    return 0;
}
