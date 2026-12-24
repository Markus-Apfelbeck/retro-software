/*
 * gfx.h -- drawing into four bit planes with the processor alone: the board, the men, the text (gfx.c). The same C draws on
 * the Amiga's screen, on the 68000 model and on a host, so that the tests see the picture itself. Our own code, MIT licence.
 */
#ifndef WILLI_GFX_H
#define WILLI_GFX_H

/* A picture: four planes of rows of row_bytes bytes, the leftmost point the highest bit. */
typedef struct {
    unsigned char *plane[4];
    int row_bytes, height;
} Canvas;

/* The inks; what colour each one is stands in the palettes of view.c. */
enum {
    INK_GROUND, INK_LIGHT, INK_DARK, INK_LINE,          /* the ground, the squares, the men's outline */
    INK_WHITE, INK_BONE, INK_BONE2, INK_BONE3,          /* bright text and White's men, from light to shade */
    INK_EBONY, INK_EBONY2, INK_EBONY3,                  /* Black's men */
    INK_PANEL, INK_DIM, INK_GOLD, INK_RED, INK_GREEN    /* panels, quiet text, the marks */
};

#define MAN_WIDTH 28
#define TEXT_ROWS 9                     /* seven above the line and two below */
#define ICON_WIDTH 8
#define ICON_ROWS 8

void gfx_fill(const Canvas *c, int ink, int x, int y, int w, int h);
void gfx_man(const Canvas *c, int black, int kind, int rows, int x, int y);   /* kind 0-5: P N B R Q K; rows 28 or 22 */
void gfx_dot(const Canvas *c, int ink, int x, int y);                         /* a round mark, 8 x 8 */
void gfx_corners(const Canvas *c, int ink, int x, int y, int w, int h);       /* the corners of a square */
void gfx_icon(const Canvas *c, int kind, int body, int edge, int x, int y);   /* a captured man, kind 0-4 */
int gfx_text(const Canvas *c, int ink, int x, int y, const char *s);          /* y: the top row; returns the x behind it */
int gfx_text_width(const char *s);
/* words x 16 points by rows, from any place on a word's edge to another */
void gfx_copy(const Canvas *to, int to_word, int to_y, const Canvas *from, int from_word, int from_y, int words, int rows);

#endif
