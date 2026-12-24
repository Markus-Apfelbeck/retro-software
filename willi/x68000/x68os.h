/* x68os.h -- the calls of x68os.s: Human68k's DOS calls and the ROM's IOCS calls, by the names and pages of the
 * Programmer's Manual of Sharp's C compiler PRO-68K 2.0. Our own code, MIT licence. */
#ifndef WILLI_X68OS_H
#define WILLI_X68OS_H

long x68_read(long handle, void *to, long n);
long x68_write(long handle, const void *from, long n);
long x68_malloc(unsigned long n);
long x68_mfree(void *block);
long x68_conctrl(long mode, long value);
#define FUNCTION_KEY_LINE 14            /* CONCTRL: 2 shows none; the mode before is returned */
#define SCREEN_MODE 16                  /* 1: 768 x 512 with 16 colours of graphics; the mode before is returned */
#define CURSOR_ON 17
#define CURSOR_OFF 18

long x68_iocs(long number, long d1, long d2, void *a1);
extern unsigned long x68_iocs_d1;       /* the last IOCS call's second result */
#define B_KEYINP 0x00                   /* 252 */
#define B_KEYSNS 0x01                   /* 254 */
#define TGUSEMD 0x0e                    /* 265 */
#define FNTGET 0x19                     /* 285 */
#define MS_INIT 0x70                    /* 418 */
#define MS_CURON 0x71
#define MS_CUROF 0x72
#define MS_GETDT 0x74                   /* 422 */
#define MS_CURGT 0x75                   /* 424 */
#define MS_CURST 0x76
#define MS_LIMIT 0x77                   /* 426 */
#define SKEY_MOD 0x7d                   /* 435 */
#define ONTIME 0x7f                     /* 438 */
#define G_CLR_ON 0x90                   /* 460 */
#define GPALET 0x94                     /* 461 */

#endif
