/*
 * The HP-41CV's face in Display PostScript: the LCD (fourteen segments per character, slanted,
 * with punctuation and the annunciator row; shapes from our browser HP-41's font41.ts through
 * core/tables41.h), the four switches and the 35 keys with their gold and blue legends. The mouse
 * holds a key while the button is down; the computer keyboard follows the browser HP-41's key map
 * (hp41/src/ui/pckeys41.ts), letters type ALPHA characters while ALPHA is on.
 */
#import "HP41Face.h"
#import "HP41Controller.h"
#import <AppKit/psops.h>
#import <math.h>
#include "core/hp41.h"
#include "core/tables41.h"

#define FACE_W 360.0
#define FACE_H 588.0

struct key41 {
    const char *id;
    int col, row;          /* logical column and row: the key code */
    const char *label;     /* markup: {s} Symbol font, {n} back to the label font, {^} superscript */
    const char *gold;
    const char *alpha;
    int grid;              /* 5: one of five in the row, 4: one of four */
    int pos, span;
    int kind;              /* 0 plain, 1 shift, 2 switch */
};

static const struct key41 KEYS[] = {
    { "on", 4, 7, "ON", 0, 0, 0, 0, 1, 2 },
    { "user", 4, 6, "USER", 0, 0, 0, 1, 1, 2 },
    { "prgm", 4, 5, "PRGM", 0, 0, 0, 2, 1, 2 },
    { "alpha", 4, 4, "ALPHA", 0, 0, 0, 3, 1, 2 },
    { "sigma", 0, 0, "{s}S{n}+", "{s}S{n}-", "A", 5, 0, 1, 0 },
    { "recip", 1, 0, "1/x", "y{^}x", "B", 5, 1, 1, 0 },
    { "sqrt", 2, 0, "{s}\326{n}x", "x{^}2", "C", 5, 2, 1, 0 },
    { "log", 3, 0, "LOG", "10{^}x", "D", 5, 3, 1, 0 },
    { "ln", 4, 0, "LN", "e{^}x", "E", 5, 4, 1, 0 },
    { "xy", 0, 1, "x{s}\253{n}y", "CL{s}S", "F", 5, 0, 1, 0 },
    { "rdn", 1, 1, "R{s}\257", "%", "G", 5, 1, 1, 0 },
    { "sin", 2, 1, "SIN", "SIN{^}-1", "H", 5, 2, 1, 0 },
    { "cos", 3, 1, "COS", "COS{^}-1", "I", 5, 3, 1, 0 },
    { "tan", 4, 1, "TAN", "TAN{^}-1", "J", 5, 4, 1, 0 },
    { "shift", 0, 2, "", 0, 0, 5, 0, 1, 1 },
    { "xeq", 1, 2, "XEQ", "ASN", "K", 5, 1, 1, 0 },
    { "sto", 2, 2, "STO", "LBL", "L", 5, 2, 1, 0 },
    { "rcl", 3, 2, "RCL", "GTO", "M", 5, 3, 1, 0 },
    { "sst", 4, 2, "SST", "BST", 0, 5, 4, 1, 0 },
    { "enter", 0, 3, "ENTER {s}\255", "CATALOG", "N", 5, 0, 2, 0 },
    { "chs", 2, 3, "CHS", "ISG", "O", 5, 2, 1, 0 },
    { "eex", 3, 3, "EEX", "RTN", "P", 5, 3, 1, 0 },
    { "back", 4, 3, "{s}\254", "CL X/A", 0, 5, 4, 1, 0 },
    { "minus", 0, 4, "{s}-", "x=y ?", "Q", 4, 0, 1, 0 },
    { "7", 1, 4, "7", "SF", "R", 4, 1, 1, 0 },
    { "8", 2, 4, "8", "CF", "S", 4, 2, 1, 0 },
    { "9", 3, 4, "9", "FS?", "T", 4, 3, 1, 0 },
    { "plus", 0, 5, "+", "x{s}\243{n}y ?", "U", 4, 0, 1, 0 },
    { "4", 1, 5, "4", "BEEP", "V", 4, 1, 1, 0 },
    { "5", 2, 5, "5", "P{s}\256{n}R", "W", 4, 2, 1, 0 },
    { "6", 3, 5, "6", "R{s}\256{n}P", "X", 4, 3, 1, 0 },
    { "times", 0, 6, "{s}\264", "x>y ?", "Y", 4, 0, 1, 0 },
    { "1", 1, 6, "1", "FIX", "Z", 4, 1, 1, 0 },
    { "2", 2, 6, "2", "SCI", "=", 4, 2, 1, 0 },
    { "3", 3, 6, "3", "ENG", "?", 4, 3, 1, 0 },
    { "divide", 0, 7, "{s}\270", "x=0 ?", ":", 4, 0, 1, 0 },
    { "0", 1, 7, "0", "{s}p", "SPACE", 4, 1, 1, 0 },
    { "point", 2, 7, "{s}\267", "LAST x", ",", 4, 2, 1, 0 },
    { "rs", 3, 7, "R/S", "VIEW", 0, 4, 3, 1, 0 },
};
#define NKEYS ((int)(sizeof KEYS / sizeof KEYS[0]))

static int code_of(const struct key41 *k)
{
    return !strcmp(k->id, "on") ? HP41_KEY_ON : hp41_key_code(k->col, k->row);
}

/* the key's rectangle (flipped view: y down) */
static NSRect key_rect(const struct key41 *k)
{
    float x, w, y, h = 27;
    if (k->kind == 2) {
        x = k->pos < 2 ? 22 + k->pos * 62 : FACE_W - 22 - 54 - (3 - k->pos) * 62;
        return NSMakeRect(x, 132, 54, 14);
    }
    y = 186 + k->row * 50;
    if (k->grid == 5) { x = 21 + k->pos * 66; w = k->span == 2 ? 120 : 54; }
    else { x = 14 + k->pos * 88; w = 68; }
    return NSMakeRect(x, y, w, h);
}

/* ---- text in PostScript, upright in the flipped view ------------------------------------------ */

static float markup_width(const char *m, float size)
{
    float w = 0, x, y;
    char buf[64];
    const char *font = "Helvetica-Bold";
    float s = size;
    while (*m) {
        if (*m == '{') {
            if (m[1] == 's') font = "Symbol"; else if (m[1] == 'n') { font = "Helvetica-Bold"; s = size; } else if (m[1] == '^') s = size * 0.7;
            m += 3;
            continue;
        }
        { int n = 0; while (m[n] && m[n] != '{' && n < 63) n++; memcpy(buf, m, n); buf[n] = 0; m += n; }
        PSselectfont(font, s);
        PSstringwidth(buf, &x, &y);
        w += x;
    }
    return w;
}

/* draws markup with its baseline at y, centred on cx */
static void draw_markup(const char *m, float cx, float y, float size, float r, float g, float b, const char *base)
{
    float x = cx - markup_width(m, size) / 2, w, h, rise = 0, s = size;
    char buf[64];
    const char *font = base;
    PSsetrgbcolor(r, g, b);
    while (*m) {
        if (*m == '{') {
            if (m[1] == 's') font = "Symbol";
            else if (m[1] == 'n') { font = base; s = size; rise = 0; }
            else if (m[1] == '^') { s = size * 0.7; rise = size * 0.4; }
            m += 3;
            continue;
        }
        { int n = 0; while (m[n] && m[n] != '{' && n < 63) n++; memcpy(buf, m, n); buf[n] = 0; m += n; }
        PSselectfont(font, s);
        PSgsave();
        PStranslate(x, y - rise);
        PSscale(1, -1);
        PSmoveto(0, 0);
        PSshow(buf);
        PSgrestore();
        PSstringwidth(buf, &w, &h);
        x += w;
    }
}

static void rect_fill(float x, float y, float w, float h, float r, float g, float b)
{
    PSsetrgbcolor(r, g, b);
    PSrectfill(x, y, w, h);
}

/* a punctuation dot (a small square at this size) */
static void dot(float cx, float cy, float r)
{
    PSmoveto(cx - r, cy - r);
    PSlineto(cx + r, cy - r);
    PSlineto(cx + r, cy + r);
    PSlineto(cx - r, cy + r);
    PSclosepath();
    PSfill();
}

@implementation HP41Face

+ (NSSize)faceSize { return NSMakeSize(FACE_W, FACE_H); }

- initWithFrame:(NSRect)frame controller:(HP41Controller *)aController
{
    [super initWithFrame:frame];
    controller = aController;
    pressedKey = -1;
    heldCode = -1;
    typedCode = -1;
    return self;
}

- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }

- (void)drawLCD
{
    struct hp41 *m = [controller machine];
    float x0 = 30, y0 = 32, scale = 0.62, pitch = 25.0, t = tan(8.0 * M_PI / 180.0);
    int i, s, k, code, mask, ann = hp41_annunciators(m), on = m->display_on;
    static const char *names[12] = { "BAT", "USER", "G", "RAD", "SHIFT", "0", "1", "2", "3", "4", "PRGM", "ALPHA" };
    static const float annx[12] = { 0, 24, 54, 66, 86, 118, 128, 138, 148, 158, 190, 230 };
    /* the window: dark frame, grey-green reflector */
    rect_fill(14, 14, FACE_W - 28, 84, 0.10, 0.10, 0.10);
    rect_fill(22, 22, FACE_W - 44, 68, 0.66, 0.70, 0.63);
    if (!on) return;
    for (i = 0; i < HP41_LCD; i++) {
        code = hp41_display_code(m, i);
        mask = LCD_SEGS[code & 0x1ff];
        PSgsave();
        PStranslate(x0 + i * pitch, y0);
        {
            float mat[6];
            mat[0] = 1; mat[1] = 0; mat[2] = -t; mat[3] = 1; mat[4] = t * LCD_CELL_H * scale; mat[5] = 0;
            PSconcat(mat);
        }
        PSscale(scale, scale);
        PSsetrgbcolor(0.13, 0.14, 0.13);
        for (s = 0; s < 14; s++) {
            if (!(mask & (1 << s))) continue;
            PSmoveto(LCD_POLY[s].xy[0], LCD_POLY[s].xy[1]);
            for (k = 1; k < LCD_POLY[s].n; k++) PSlineto(LCD_POLY[s].xy[2 * k], LCD_POLY[s].xy[2 * k + 1]);
            PSclosepath();
            PSfill();
        }
        /* punctuation: period, colon, comma (font41.ts PUNCT41); next to a "1" the period meets
         * the slanted bar's foot, as on the real LCD */
        k = (code >> 6) & 3;
        if (k) dot(LCD_PERIOD[0], LCD_PERIOD[1], LCD_PERIOD[2]);
        if (k == 2) dot(LCD_COLON[0], LCD_COLON[1], LCD_COLON[2]);
        if (k == 3) {
            PSmoveto(LCD_TAIL[0], LCD_TAIL[1]); PSlineto(LCD_TAIL[2], LCD_TAIL[3]); PSlineto(LCD_TAIL[4], LCD_TAIL[5]);
            PSlineto(LCD_TAIL[6], LCD_TAIL[7]); PSclosepath(); PSfill();
        }
        PSgrestore();
    }
    for (i = 0; i < 12; i++) {
        if (!((ann >> (11 - i)) & 1)) continue;
        PSselectfont("Helvetica", 8);
        PSsetrgbcolor(0.13, 0.14, 0.13);
        PSgsave();
        PStranslate(36 + annx[i], 84);
        PSscale(1, -1);
        PSmoveto(0, 0);
        PSshow(names[i]);
        PSgrestore();
    }
}

- (void)drawKey:(int)i
{
    const struct key41 *k = &KEYS[i];
    NSRect r = key_rect(k);
    BOOL down = (i == pressedKey);
    float d = down ? 1.0 : 0.0;
    if (k->kind == 2) {
        /* the slide switches and mode keys above the keyboard */
        rect_fill(r.origin.x, r.origin.y, r.size.width, r.size.height, 0.06, 0.06, 0.06);
        rect_fill(r.origin.x + 1 + d, r.origin.y + 1 + d, r.size.width - 2, r.size.height - 2, down ? 0.35 : 0.22, down ? 0.35 : 0.22, down ? 0.35 : 0.22);
        draw_markup(k->label, NSMidX(r), r.origin.y - 4, 8, 0.85, 0.85, 0.85, "Helvetica");
        return;
    }
    if (k->gold) draw_markup(k->gold, NSMidX(r), r.origin.y - 4, 8, 0.86, 0.66, 0.27, "Helvetica");
    /* the key: a dark cap with a lighter top edge, pressed one pixel down */
    rect_fill(r.origin.x, r.origin.y + 2, r.size.width, r.size.height, 0.02, 0.02, 0.02);
    if (k->kind == 1) rect_fill(r.origin.x + d, r.origin.y + d, r.size.width, r.size.height, 0.86, 0.60, 0.20);
    else {
        rect_fill(r.origin.x + d, r.origin.y + d, r.size.width, r.size.height, 0.20, 0.19, 0.18);
        rect_fill(r.origin.x + d + 2, r.origin.y + d + 2, r.size.width - 4, r.size.height - 5, down ? 0.30 : 0.12, down ? 0.29 : 0.12, down ? 0.28 : 0.11);
    }
    if (k->label[0]) draw_markup(k->label, NSMidX(r) + d, r.origin.y + 18 + d, 12, 0.95, 0.95, 0.95, "Helvetica-Bold");
    if (k->alpha) draw_markup(k->alpha, r.origin.x + r.size.width - 6, r.origin.y + r.size.height + 10, 8, 0.45, 0.65, 0.92, "Helvetica");
}

/* only what the rectangle touches: the LCD alone changes often, and redrawing 39 keys with their
 * legends costs the emulated machine more than the calculator's own work */
- (void)drawRect:(NSRect)rect
{
    int i;
    if (NSMinY(rect) < 118) {
        rect_fill(0, 0, FACE_W, 118, 0.66, 0.66, 0.66);
        rect_fill(0, 116, FACE_W, 2, 0.30, 0.29, 0.28);
        [self drawLCD];
        draw_markup("hp", 30, 112, 11, 0.15, 0.15, 0.15, "Helvetica-Bold");
        draw_markup("41CV", FACE_W - 44, 112, 11, 0.15, 0.15, 0.15, "Helvetica-Bold");
    }
    if (NSMaxY(rect) > 118) {
        rect_fill(NSMinX(rect), NSMinY(rect) < 118 ? 118 : NSMinY(rect), NSWidth(rect), NSMaxY(rect) - (NSMinY(rect) < 118 ? 118 : NSMinY(rect)), 0.13, 0.12, 0.11);
        for (i = 0; i < NKEYS; i++) if (NSIntersectsRect(NSInsetRect(key_rect(&KEYS[i]), -40, -14), rect)) [self drawKey:i];
    }
}

/* the LCD's part of the face */
+ (NSRect)lcdRect { return NSMakeRect(14, 14, FACE_W - 28, 84); }

- (void)redrawKey:(int)i
{
    if (i >= 0) [self setNeedsDisplayInRect:NSInsetRect(key_rect(&KEYS[i]), -4, -4)];
}

/* ---- the mouse ------------------------------------------------------------------------------- */

- (int)keyAt:(NSPoint)p
{
    int i;
    for (i = 0; i < NKEYS; i++) if (NSPointInRect(p, NSInsetRect(key_rect(&KEYS[i]), -3, -3))) return i;
    return -1;
}

- (void)mouseDown:(NSEvent *)e
{
    NSPoint p = [self convertPoint:[e locationInWindow] fromView:nil];
    int i = [self keyAt:p];
    if (i < 0) return;
    pressedKey = i;
    heldCode = code_of(&KEYS[i]);
    [controller press:heldCode];
    [self redrawKey:i];
}

- (void)mouseUp:(NSEvent *)e
{
    if (heldCode >= 0) [controller release:heldCode];
    heldCode = -1;
    [self redrawKey:pressedKey];
    pressedKey = -1;
}

/* ---- the computer keyboard (hp41/src/ui/pckeys41.ts) ----------------------------------------- */

static int index_of(const char *id)
{
    int i;
    for (i = 0; i < NKEYS; i++) if (!strcmp(KEYS[i].id, id)) return i;
    return -1;
}

/* the key ids one character types: in ALPHA mode the key with that blue legend (shifted where the
 * legend is the gold one: digits, + - * / .), otherwise the PC map */
static int keys_for(unichar c, BOOL alpha, const char **ids)
{
    static char one[2];
    int i;
    if (c == '\r' || c == 3) { ids[0] = "enter"; return 1; }
    if (c == 0x7f || c == 8 || c == 0x1b) { ids[0] = "back"; return 1; }
    if (c == '\t') { ids[0] = "shift"; return 1; }
    if (alpha) {
        char u = (char)(c >= 'a' && c <= 'z' ? c - 32 : c);
        if (c == ' ') { ids[0] = "0"; return 1; }
        if (c == ',') { ids[0] = "point"; return 1; }
        for (i = 0; i < NKEYS; i++) if (KEYS[i].alpha && KEYS[i].alpha[0] == u && !KEYS[i].alpha[1]) {
            if (c >= 'a' && c <= 'e') { ids[0] = "shift"; ids[1] = KEYS[i].id; return 2; }
            ids[0] = KEYS[i].id; return 1;
        }
        if (c >= '0' && c <= '9') { one[0] = (char)c; one[1] = 0; ids[0] = "shift"; ids[1] = one; return 2; }
        ids[0] = "shift";
        if (c == '+') { ids[1] = "plus"; return 2; }
        if (c == '-') { ids[1] = "minus"; return 2; }
        if (c == '*') { ids[1] = "times"; return 2; }
        if (c == '/') { ids[1] = "divide"; return 2; }
        if (c == '.') { ids[1] = "point"; return 2; }
        return 0;
    }
    if (c >= '0' && c <= '9') { one[0] = (char)c; one[1] = 0; ids[0] = one; return 1; }
    switch (c) {
    case '.': case ',': ids[0] = "point"; return 1;
    case '+': ids[0] = "plus"; return 1;
    case '-': ids[0] = "minus"; return 1;
    case '*': ids[0] = "times"; return 1;
    case '/': ids[0] = "divide"; return 1;
    case 'e': ids[0] = "eex"; return 1;
    case 'n': ids[0] = "chs"; return 1;
    case 'x': ids[0] = "xeq"; return 1;
    case 's': ids[0] = "sto"; return 1;
    case 'r': ids[0] = "rcl"; return 1;
    case 'a': ids[0] = "alpha"; return 1;
    case 'p': ids[0] = "prgm"; return 1;
    case 'u': ids[0] = "user"; return 1;
    default: return 0;
    }
}

- (void)keyDown:(NSEvent *)e
{
    NSString *chars = [e characters];
    const char *ids[2];
    int n, i;
    if ([e isARepeat] || ![chars length]) return;
    if ([e modifierFlags] & NSCommandKeyMask) { [super keyDown:e]; return; }
    n = keys_for([chars characterAtIndex:0], (hp41_annunciators([controller machine]) & 1) != 0, ids);
    if (!n) { [super keyDown:e]; return; }
    for (i = 0; i < n - 1; i++) [controller tap:code_of(&KEYS[index_of(ids[i])])];
    if (typedCode >= 0) [controller release:typedCode];
    pressedKey = index_of(ids[n - 1]);
    typedCode = code_of(&KEYS[pressedKey]);
    [controller press:typedCode];
    [self redrawKey:pressedKey];
}

- (void)keyUp:(NSEvent *)e
{
    if (typedCode >= 0) [controller release:typedCode];
    typedCode = -1;
    [self redrawKey:pressedKey];
    pressedKey = -1;
}

/* ---- X on the pasteboard, and the Services menu ---------------------------------------------- */

- (void)copy:sender { [controller copyX:sender]; }
- (void)paste:sender { [controller pasteX:sender]; }

- validRequestorForSendType:(NSString *)sendType returnType:(NSString *)returnType
{
    if ((!sendType || [sendType isEqual:NSStringPboardType]) && (!returnType || [returnType isEqual:NSStringPboardType])) return self;
    return [super validRequestorForSendType:sendType returnType:returnType];
}

- (BOOL)writeSelectionToPasteboard:(NSPasteboard *)pb types:(NSArray *)types
{
    NSString *x = [controller xString];
    if (![types containsObject:NSStringPboardType] || !x) return NO;
    [pb declareTypes:[NSArray arrayWithObject:NSStringPboardType] owner:nil];
    return [pb setString:x forType:NSStringPboardType];
}

- (BOOL)readSelectionFromPasteboard:(NSPasteboard *)pb
{
    NSString *s = [pb stringForType:NSStringPboardType];
    if (!s) return NO;
    [controller enterNumber:s];
    return YES;
}

@end
