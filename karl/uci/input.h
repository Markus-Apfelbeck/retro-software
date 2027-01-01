/*
 * input.h -- Karl: the lines a GUI sends, also while the engine thinks.
 *
 * Our own code, MIT licence.
 */
#ifndef KARL_INPUT_H
#define KARL_INPUT_H

/* The longest line, and what may wait unread: the longest game the rules allow without a claim, some 11,900 half-moves of up to
 * six characters with their spaces, few of them promotions. */
#define INPUT_MAX 65536

/* The next line without its end, waiting for it; 0 when the input has ended. A line that does not fit is cut. */
int input_line(char *line, int size);

/* During a search, called at its polls (search_look, c/search.h): answers "isready", and gives 1 once the search shall
 * end: at "stop", or, in a search without a limit of its own, at "quit" or the end of the input. Any other line is left for
 * input_line() and holds back what follows it, so that lines sent ahead of time through a pipe keep their order. */
int input_look(int endless);

/* After an endless search that has come to its end by itself: waits for the next line. 1 at "stop" and before any other line but
 * "isready", which it answers. 0: nothing yet, ask again (a signal may have come). */
int input_rest(void);

/* The system's part: up to size bytes of the input. wait: 1 waits a while for at least one. 0: none is there. -1: the
 * input has ended. */
int input_bytes(char *to, int size, int wait);

#endif
