/* StageMap.m - Messiah.app, step 1 (Messiah on the NeXT): the stage map on the NeXTdimension.
 * Each section of the choir and orchestra is a framed colour field (the reference palette) at its place
 * on the stage (stage.h, shared with the sound); its light (a soft glow composited PlusLighter) follows
 * the section's activity. Measures the frames per second of dirty-field redraws (all 11 fields lit
 * differently each frame, then 6) to /me/messiah/stage.log, then keeps the map up for a screenshot. */
#import <AppKit/AppKit.h>
#import <stdio.h>
#import <math.h>
#import "stage.h"

#define LEVELS 8
#define SW 1120
#define SH 832

static NSColor *rgbc(const int c[3], float k)
{
    return [NSColor colorWithCalibratedRed:c[0] * k / 255.0 green:c[1] * k / 255.0 blue:c[2] * k / 255.0 alpha:1.0];
}

/* a soft glow the size of the field, tinted towards white, at intensity lv/LEVELS (premultiplied) */
static NSImage *glow(const Section *s, int lv)
{
    int w = s->w + 40, h = s->h + 40, x, y;
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:w pixelsHigh:h
        bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO
        colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:w * 4 bitsPerPixel:32];
    unsigned char *p = [rep bitmapData];
    NSImage *img = [[NSImage alloc] initWithSize:NSMakeSize(w, h)];
    int tint[3], k;
    for (k = 0; k < 3; k++) tint[k] = (s->rgb[k] + 255 * 2) / 3;
    for (y = 0; y < h; y++)
        for (x = 0; x < w; x++) {
            int dx = (2 * x - w) * 256 / w, dy = (2 * y - h) * 256 / h;
            int d = (dx * dx + dy * dy) / 256;               /* 0..256 inside the ellipse */
            int a = d < 256 ? (256 - d) * (256 - d) / 256 : 0;
            a = a * lv * 150 / (LEVELS * 256);                 /* at most 150/255 of the tint */
            *p++ = tint[0] * a / 255; *p++ = tint[1] * a / 255; *p++ = tint[2] * a / 255; *p++ = a;
        }
    [img addRepresentation:rep];
    return img;
}

static NSRect fieldRect(const Section *s)
{
    return NSMakeRect(s->x - s->w / 2, SH - s->y - s->h / 2, s->w, s->h);
}

static NSRect lightRect(const Section *s)
{
    return NSInsetRect(fieldRect(s), -20, -20);
}

/* one framed field at brightness k (0.8 unlit .. 1.0 full), its origin at (ox, oy): the brushed plane
 * and its frame bands (left and top) */
static void drawField(const Section *s, float k, float ox, float oy)
{
    int j;
    float w = s->w, h = s->h;
    [rgbc(s->rgb, k) set];
    NSRectFill(NSMakeRect(ox, oy, w, h));
    for (j = 0; j < (int)h; j += 3) {
        float kk = k + ((j * 7919) % 11 - 5) / 180.0;
        [rgbc(s->rgb, kk > 1.0 ? 1.0 : kk) set];
        NSRectFill(NSMakeRect(ox, oy + j, w, 1));
    }
}

/* the stage without light: night ground, the framed fields (brushed), their names */
static NSImage *groundImage(void)
{
    NSImage *img = [[NSImage alloc] initWithSize:NSMakeSize(SW, SH)];
    NSDictionary *attrs = [NSDictionary dictionaryWithObjectsAndKeys:
        [NSFont systemFontOfSize:10.0], NSFontAttributeName,
        [NSColor colorWithCalibratedWhite:0.75 alpha:1.0], NSForegroundColorAttributeName, nil];
    int i, j;
    [img lockFocus];
    [rgbc(ground, 1.0) set];
    NSRectFill(NSMakeRect(0, 0, SW, SH));
    for (i = 0; i < NSECTIONS; i++) {
        const Section *s = &stage[i];
        NSRect r = fieldRect(s);
        drawField(s, 0.80, r.origin.x, r.origin.y);        /* unlit: the field at 80 % */
        [rgbc(s->band, 1.0) set];                        /* the frame bands: left and top */
        NSRectFill(NSMakeRect(r.origin.x - 8, r.origin.y - 3, 8, r.size.height + 6));
        NSRectFill(NSMakeRect(r.origin.x - 8, r.origin.y + r.size.height, r.size.width + 8, 6));
        [[NSString stringWithCString:s->name] drawAtPoint:NSMakePoint(r.origin.x, r.origin.y - 16) withAttributes:attrs];
    }
    [@"audience" drawAtPoint:NSMakePoint(SW / 2 - 24, 20) withAttributes:attrs];
    [img unlockFocus];
    return img;
}

@interface Stage : NSView
{
@public
    NSImage *groundImg, *glows[NSECTIONS][LEVELS + 1], *lit[NSECTIONS][LEVELS + 1];
    int level[NSECTIONS], mode;          /* 0 glow PlusLighter, 1 lit image copied, 2 solid fill */
}
@end

@implementation Stage
- (void)drawRect:(NSRect)r
{
    int i;
    if (mode == 0) {
        [groundImg compositeToPoint:r.origin fromRect:r operation:NSCompositeCopy];
        for (i = 0; i < NSECTIONS; i++)
            if (level[i] > 0 && NSIntersectsRect(r, lightRect(&stage[i])))
                [glows[i][level[i]] compositeToPoint:lightRect(&stage[i]).origin operation:NSCompositePlusLighter];
        return;
    }
    if (NSWidth(r) > 400)                 /* a full redraw: the ground first (a field's own update covers it) */
        [groundImg compositeToPoint:r.origin fromRect:r operation:NSCompositeCopy];
    for (i = 0; i < NSECTIONS; i++)
        if (NSIntersectsRect(r, fieldRect(&stage[i]))) {
            if (mode == 1)
                [lit[i][level[i]] compositeToPoint:fieldRect(&stage[i]).origin operation:NSCompositeCopy];
            else {
                [rgbc(stage[i].rgb, 0.8 + 0.2 * level[i] / LEVELS) set];
                NSRectFill(fieldRect(&stage[i]));
            }
        }
}
@end

/* the field at activity lv: the unlit field from the ground, with a white veil composited over it */
static NSImage *litImage(NSImage *g, const Section *s, int lv)
{
    NSRect r = fieldRect(s);
    NSImage *img = [[NSImage alloc] initWithSize:r.size];
    [img lockFocus];
    drawField(s, 0.80 + 0.20 * lv / LEVELS, 0, 0);          /* brighter with activity */
    if (lv > LEVELS * 3 / 4) {                               /* the top levels: a little white light */
        [[NSColor colorWithCalibratedWhite:1.0 alpha:0.10 * (lv - LEVELS * 3 / 4) / (LEVELS / 4)] set];
        PScompositerect(0, 0, r.size.width, r.size.height, NSCompositeSourceOver);
    }
    [img unlockFocus];
    return img;
}

static double now(void) { return [NSDate timeIntervalSinceReferenceDate]; }

static double bench(Stage *st, NSWindow *w, int changing, int frames)
{
    int f, i;
    double t0 = now(), t1;
    for (f = 0; f < frames; f++) {
        for (i = 0; i < changing; i++) {
            st->level[i] = (int)(LEVELS / 2 + LEVELS / 2 * sin((f + 13 * i) * 0.4) + 0.5);
            [st displayRect:st->mode == 0 ? lightRect(&stage[i]) : fieldRect(&stage[i])];
        }
        [w flushWindow];
    }
    PSWait();
    t1 = now();
    return frames / (t1 - t0);
}

int main(int argc, const char *argv[])
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSApplication *app = [NSApplication sharedApplication];
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Messiah"];
    NSWindow *window;
    Stage *st;
    FILE *f = fopen("/me/messiah/stage.log", "w");
    int i, l;
    double t0;

    [menu addItemWithTitle:@"Quit" action:@selector(terminate:) keyEquivalent:@"q"];
    [app setMainMenu:menu];
    window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, SW, SH)
        styleMask:NSBorderlessWindowMask backing:NSBackingStoreBuffered defer:NO];
    st = [[Stage alloc] initWithFrame:NSMakeRect(0, 0, SW, SH)];
    t0 = now();
    st->groundImg = groundImage();
    fprintf(f, "stage ground drawn: %.2f s\n", now() - t0);
    /* (the glows composited PlusLighter, measured 26 Nov: 1.7 / 4.4 / 10.0 frames/s with 11 / 6 / 3
     * fields changing, 40 s to render on the 68040: not used) */
    t0 = now();
    for (i = 0; i < NSECTIONS; i++)
        for (l = 0; l <= LEVELS; l++) st->lit[i][l] = litImage(st->groundImg, &stage[i], l);
    fprintf(f, "lit field images (%d x %d) drawn by the window server: %.2f s\n", NSECTIONS, LEVELS + 1, now() - t0);
    fflush(f);
    [window setContentView:st];
    [window setLevel:NSFloatingWindowLevel];
    [window makeKeyAndOrderFront:nil];
    [app activateIgnoringOtherApps:YES];
    [st display]; PSWait();
    for (l = 1; l < 3; l++) {
        static const char *names[] = {"glow composited PlusLighter", "lit image copied", "solid fill"};
        st->mode = l;
        fprintf(f, "%s: all %d changing %.1f, 6 changing %.1f, 3 changing %.1f frames/s\n", names[l], NSECTIONS,
            bench(st, window, NSECTIONS, 30), bench(st, window, 6, 30), bench(st, window, 3, 30));
        fflush(f);
    }
    st->mode = 1;
    fflush(f);
    for (i = 0; i < NSECTIONS; i++) st->level[i] = (i * 3) % (LEVELS + 1);   /* a still: mixed activity */
    [st display];
    [window flushWindow];
    fclose(f);
    [app run];
    [pool release];
    return 0;
}
