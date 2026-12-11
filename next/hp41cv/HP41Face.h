/* The calculator's face: the LCD and the keyboard, drawn in Display PostScript; mouse and
 * keyboard input; X to and from the pasteboard and the Services menu. */
#import <AppKit/AppKit.h>

@class HP41Controller;

@interface HP41Face : NSView
{
    HP41Controller *controller;
    int pressedKey;          /* index into the key table, -1: none */
    int heldCode;            /* the HP-41 key code the mouse holds, -1: none */
    int typedCode;           /* the code a computer key holds, -1: none */
}
- initWithFrame:(NSRect)frame controller:(HP41Controller *)aController;
+ (NSSize)faceSize;
+ (NSRect)lcdRect;
@end
