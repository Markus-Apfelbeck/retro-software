/* menu.h -- the menu of the drawn board and the pages it leads to (menu.c). Our own code, MIT licence. */
#ifndef WILLI_MENU_H
#define WILLI_MENU_H

typedef struct {
    long seconds;                       /* a move; 0: a fixed depth */
    int average;                        /* ... as an average, not as the most */
    int sound, music, gambits, walnut, ponder;
} MenuState;

/* Shows the menu until the player chooses: line is then the command to run, or empty. row keeps the chosen row
 * from call to call. Result 1: the choice was a switch, and the menu should come back. */
int menu_choose(const MenuState *m, int *row, char line[40]);

#endif
