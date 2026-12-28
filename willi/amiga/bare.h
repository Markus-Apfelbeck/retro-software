/* bare.h -- the machine without AmigaDOS (bare.c). Our own code, MIT licence. */
#ifndef WILLI_BARE_H
#define WILLI_BARE_H

/* What the boot block finds and hands to the intro, and the intro, with the display, to the program. 0 in amiga_bare: AmigaDOS runs. */
typedef struct {
    unsigned long display;              /* the picture's block in chip memory, or 0 */
    unsigned long key[3];               /* the header blocks of c/intro, c/willi.pak and s/willi.book */
} Bare;
extern Bare *amiga_bare;                /* amigaos.s, intro.s */

/* The display's block: four planes of 40 bytes a row, 256 rows, then the copper list, then the pointer. */
#define BARE_PLANE (40 * 256ul)
#define BARE_LIST (4 * BARE_PLANE)
#define BARE_POINTER (BARE_LIST + 256)
#define BARE_DISPLAY (BARE_POINTER + 64)

/* Classes of messages, with the numbers they have in intuition.library. */
#define BARE_MOUSE 0x8ul
#define BARE_RAW 0x400ul
#define BARE_LETTER 0x200000ul
#define BARE_TICK 0x400000ul

int bare_rows(void);                            /* 256 on a PAL machine, 200 on an NTSC one */
int bare_open(unsigned long display, int fresh);        /* fresh: the list and the pointer are not made yet */
void bare_close(void);                          /* the picture stays */
void bare_colours(const unsigned short *rgb, int n);
void bare_letters(int on);                      /* keys as characters, or by their numbers */
int bare_take(unsigned long *class, unsigned short *code, int *x, int *y);      /* 0: nothing has come */
int bare_key_waits(void);
void bare_sleep(void);                          /* until something has come */
void bare_field(void);                          /* until the beam begins the next picture */
unsigned long bare_ticks(void);                 /* 1/50 s since bare_open() */
void bare_say(const char *text);                /* alone on the picture, lines of 38 characters at most, until a key or a click */

int bare_file(unsigned long key);               /* the file with this header block; 0: the disk cannot be read */
long bare_read(unsigned char *to, long n);      /* as dos Read() */
void bare_file_end(void);

#endif
