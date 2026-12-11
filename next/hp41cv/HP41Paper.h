/* The 82143A's paper: the printed dot lines, drawn as the thermal printer's dots; printing it
 * goes through the NeXT print panel. */
#import <AppKit/AppKit.h>
#include "core/hp41.h"

@interface HP41Paper : NSView
{
    NSMutableArray *lines;   /* NSData: HP41_PRINT_COLS dot columns each */
}
- (void)addLine:(const struct hp41_print_line *)line;
- (void)clear;
@end
