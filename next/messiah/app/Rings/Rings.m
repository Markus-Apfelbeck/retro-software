/* Rings.m - Messiah.app, the finale (Messiah on the NeXT): five concentric rings of arc
 * segments around a yellow centre, separated by white gaps, each segment lit by the section of the
 * stage map it belongs to (rings.h, from stage.json). Draws a still with mixed activity and measures
 * full redraws a second with the rings turning (rings to /me/messiah/rings.log). */
#import <AppKit/AppKit.h>
#import <stdio.h>
#import <math.h>
#import "stage.h"
#import "rings.h"

#define SW 1120
#define SH 832
#define CX 560.0
#define CY 416.0
#define R0 46.0         /* the centre's radius */
#define GAP 9.0         /* the white gaps */
#define THICK 52.0      /* a ring's width */

@interface Rings : NSView
{
@public
    float act[NSECTIONS], centre, turn[5];
    int shown;          /* rings shown, from the centre outward */
}
@end

@implementation Rings
- (void)drawRect:(NSRect)r
{
    int i, k;
    float rout = R0 + shown * (THICK + GAP) + GAP;
    PSsetrgbcolor(ground[0] / 255.0, ground[1] / 255.0, ground[2] / 255.0);
    NSRectFill([self bounds]);
    PSsetrgbcolor(0.96, 0.96, 0.94);                  /* the white under the rings: the gaps */
    PSnewpath(); PSarc(CX, CY, rout, 0, 360); PSfill();
    for (i = 0; i < NSEGS; i++) {
        const Segment *s = &segs[i];
        const Section *sec = &stage[s->section];
        float rin, ro, a0, a1, ga, lv;
        k = s->ring;
        if (k >= shown) continue;
        rin = R0 + GAP + k * (THICK + GAP);
        ro = rin + THICK;
        ga = GAP / ((rin + ro) / 2) * 180 / M_PI;      /* the radial gap, in degrees at mid-ring */
        a0 = s->angle * 180 / M_PI + turn[k] + ga / 2;
        a1 = a0 + 360.0 / s->nseg - ga;
        lv = 0.45 + 0.55 * act[s->section];            /* unlit at 45 %, full when its section plays fully */
        PSsetrgbcolor(sec->rgb[0] * lv / 255.0, sec->rgb[1] * lv / 255.0, sec->rgb[2] * lv / 255.0);
        PSnewpath(); PSarc(CX, CY, ro, a0, a1); PSarcn(CX, CY, rin, a1, a0); PSclosepath(); PSfill();
    }
    PSsetrgbcolor(0.93 + 0.07 * centre, 0.79 + 0.12 * centre, 0.0 + 0.3 * centre);   /* the yellow centre */
    PSnewpath(); PSarc(CX, CY, R0 * (0.85 + 0.15 * centre), 0, 360); PSfill();
}
@end

static double now(void) { return [NSDate timeIntervalSinceReferenceDate]; }

int main(int argc, const char *argv[])
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSApplication *app = [NSApplication sharedApplication];
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Messiah"];
    NSWindow *window;
    Rings *v;
    FILE *f = fopen("/me/messiah/rings.log", "w");
    int i, n;
    double t0;

    [menu addItemWithTitle:@"Quit" action:@selector(terminate:) keyEquivalent:@"q"];
    [app setMainMenu:menu];
    window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, SW, SH)
        styleMask:NSBorderlessWindowMask backing:NSBackingStoreBuffered defer:NO];
    [window setLevel:NSFloatingWindowLevel];
    v = [[Rings alloc] initWithFrame:NSMakeRect(0, 0, SW, SH)];
    [window setContentView:v];
    v->shown = 5;
    for (i = 0; i < NSECTIONS; i++) v->act[i] = 0.5;
    [window makeKeyAndOrderFront:nil];
    [app activateIgnoringOtherApps:YES];
    t0 = now();
    for (n = 0; n < 30; n++) {
        for (i = 0; i < 5; i++) v->turn[i] = (i % 2 ? -1 : 1) * n * (1.5 + 0.5 * i);
        for (i = 0; i < NSECTIONS; i++) v->act[i] = 0.5 + 0.5 * sin(n * 0.3 + i);
        v->centre = (n % 8) == 0;
        [v display];
        [window flushWindow];
    }
    PSWait();
    fprintf(f, "rings, full redraw with all five turning (%d segments): %.1f frames/s\n", NSEGS, 30 / (now() - t0));
    fflush(f);
    /* the still: rings at mixed activity, the centre lit */
    for (i = 0; i < 5; i++) v->turn[i] = 0;
    for (i = 0; i < NSECTIONS; i++) v->act[i] = (i % 4) / 3.0;
    v->centre = 1;
    [v display];
    [window flushWindow];
    fclose(f);
    [app run];
    [pool release];
    return 0;
}
