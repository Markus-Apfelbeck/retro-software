/* The application: the machine and its clock, the windows, the menus, the module preferences,
 * the printer's paper, the card reader's cards, the beeper and continuous memory. */
#import <AppKit/AppKit.h>
#include "core/hp41.h"

@class HP41Face, HP41Paper;

@interface HP41Controller : NSObject
{
    struct hp41 machine;
    HP41Face *face;
    NSWindow *window, *paperWindow, *prefsPanel;
    HP41Paper *paper;
    NSTimer *timer;
    unsigned long shownVersion;
    double lastTick;
    BOOL fast;
    /* modules (preferences) */
    NSButton *checks[5];
    NSPopUpButton *printerMode;
    NSString *romDir;
    /* cards */
    struct hp41_card lastCard;
    BOOL haveLastCard;
    NSString *cardFile;
    /* the beeper: flag-out edges in processor cycles */
    unsigned long edgeAt[4096];
    unsigned char edgeLevel[4096];
    int nedges, quietTicks;
    /* continuous memory */
    double lastSave;
}
- (struct hp41 *)machine;
- (void)press:(int)code;
- (void)release:(int)code;
- (void)tap:(int)code;
- (NSString *)xString;
- (void)enterNumber:(NSString *)s;
- (void)copyX:sender;
- (void)pasteX:sender;
- (void)printerLine:(const struct hp41_print_line *)line;
- (void)cardEjected:(const struct hp41_card *)card wrote:(BOOL)wrote;
- (void)toneEdge:(int)fo;
- (void)playTone;
@end
