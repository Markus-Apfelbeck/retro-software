/*
 * The printer's paper: 168 dot columns a line (24 characters of 5 dots and 2 blank columns), seven
 * dots high with two blank rows between lines (printers/src/hp82143a.ts). On screen a dot is 1.6
 * points; printed, the paper is its real 2 1/4 inch wide.
 */
#import "HP41Paper.h"
#import <AppKit/psops.h>

#define DOT 1.6
#define LINE_ROWS 9

@implementation HP41Paper

- initWithFrame:(NSRect)f
{
    [super initWithFrame:f];
    lines = [[NSMutableArray alloc] init];
    return self;
}

- (BOOL)isFlipped { return YES; }

- (float)dot
{
    /* on paper: 168 columns in 2 1/4 inches (162 points) */
    return [[NSDPSContext currentContext] isDrawingToScreen] ? DOT : 162.0 / HP41_PRINT_COLS;
}

- (void)resize
{
    NSSize s = [self frame].size;
    float h = [lines count] * LINE_ROWS * DOT + 2 * DOT * 4;
    NSView *clip = [self superview];
    if (clip && h < [clip frame].size.height) h = [clip frame].size.height;
    [self setFrameSize:NSMakeSize(s.width, h)];
}

- (void)addLine:(const struct hp41_print_line *)line
{
    [lines addObject:[NSData dataWithBytes:line->cols length:HP41_PRINT_COLS]];
    [self resize];
    [self scrollPoint:NSMakePoint(0, [self frame].size.height)];
    [self setNeedsDisplay:YES];
}

- (void)clear
{
    [lines removeAllObjects];
    [self resize];
    [self setNeedsDisplay:YES];
}

- (void)drawRect:(NSRect)r
{
    float d = [self dot], x0, y;
    int i, c, b;
    const unsigned char *cols;
    /* thermal paper, a little warm on screen; white on a printer (a tint would be halftoned
     * over the whole page: measured on the NeXT 400 dpi printer) */
    if ([[NSDPSContext currentContext] isDrawingToScreen]) PSsetrgbcolor(0.97, 0.96, 0.92);
    else PSsetgray(1.0);
    PSrectfill(r.origin.x, r.origin.y, r.size.width, r.size.height);
    x0 = ([self frame].size.width - HP41_PRINT_COLS * d) / 2;
    if (x0 < 2) x0 = 2;
    /* the thermal dots: blue-black on screen, black on a printer (no halftone) */
    if ([[NSDPSContext currentContext] isDrawingToScreen]) PSsetrgbcolor(0.18, 0.20, 0.32);
    else PSsetgray(0.0);
    for (i = 0; i < (int)[lines count]; i++) {
        y = 4 * d + i * LINE_ROWS * d;
        if (y > NSMaxY(r) || y + LINE_ROWS * d < r.origin.y) continue;
        cols = [[lines objectAtIndex:i] bytes];
        for (c = 0; c < HP41_PRINT_COLS; c++)
            for (b = 0; b < 7; b++)
                if (cols[c] & (1 << b)) PSrectfill(x0 + c * d, y + b * d, d * 0.9, d * 0.9);
    }
}

@end
