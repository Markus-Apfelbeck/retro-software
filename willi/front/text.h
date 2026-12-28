/*
 * text.h -- every text that the drawn boards show, in one table. A language is one more column: another list with the
 * same names (German, French and Japanese can follow; the face of font.txt holds ASCII only so far). %s and %d
 * stand for what the program fills in. Our own code, MIT licence.
 */
#ifndef WILLI_TEXT_H
#define WILLI_TEXT_H

#define TEXTS(T) \
    T(YOU, "You") \
    T(ENGINE, "Willi") \
    T(WHITE_SIDE, "White") \
    T(BLACK_SIDE, "Black") \
    T(MENU, "Menu") \
    T(YOUR_MOVE, "Your move: %s_") \
    T(WHITE_MOVES, "White to move: %s_") \
    T(BLACK_MOVES, "Black to move: %s_") \
    T(THINKING, "Willi is thinking ...") \
    T(PROMOTE, "Promote to: click a piece.") \
    T(DEPTH, "depth %d") \
    T(FROM_BOOK, "book") \
    T(SMALL_TABLE, "Little memory: a table of %ld KB, not %ld.") \
    T(SMALL_NO_BOOK, "Little memory: a table of %ld KB, no opening book.") \
    T(BOOK_NONE, "No opening book on this disk: Willi plays without.") \
    T(BOOK_BAD, "The opening book cannot be read: Willi plays without.") \
    T(BOOK_MEMORY, "No memory for the opening book: Willi plays without.") \
    T(ON, "on") \
    T(OFF, "off") \
    T(SOMETIMES, "sometimes") \
    T(OFTEN, "often") \
    T(NEW_WHITE, "New game, you have White") \
    T(NEW_BLACK, "New game, you have Black") \
    T(NEW_TWO, "New game for two players") \
    T(TAKE_BACK, "Take back a move") \
    T(CHANGE_SIDES, "Change sides: Willi moves") \
    T(LEVEL, "Seconds a move") \
    T(ON_AVERAGE, "%ld on average") \
    T(PONDER, "Willi thinks on your time") \
    T(SOUND, "Sound") \
    T(MUSIC, "Music in the menu") \
    T(GAMBITS_PLAYED, "Willi plays gambits") \
    T(COLOURS, "Colours") \
    T(MIDNIGHT, "midnight") \
    T(WALNUT, "walnut") \
    T(TURN_BOARD, "Turn the board") \
    T(LESSON, "What is a gambit?") \
    T(GAMBIT_LIST, "The gambits") \
    T(KEYS, "Keys and commands") \
    T(QUIT, "Quit") \
    T(BACK_TO_GAME, "Back to the game") \
    T(PAGE_NEXT, "More ...") \
    T(NEXT_STEP, "Next") \
    T(LAST_STEP, "Back") \
    T(DONE, "Done") \
    T(GIVES, "Gives: ") \
    T(GETS, "Gets: ") \
    T(NOTHING_TO_TAKE_BACK, "There is no move to take back.") \
    T(HELP_1, "Click a piece, then its square, or type e2e4.") \
    T(HELP_2, "Right button or Tab: the menu.") \
    T(HELP_3, "Esc: clears the line, leaves a menu.") \
    T(HELP_4, "Typed commands, each with Return:") \
    T(HELP_5, "new   back   go   flip   quit") \
    T(HELP_6, "time 15     average on / off") \
    T(HELP_7, "depth 4     a fixed depth instead") \
    T(HELP_8, "engine white / black / none") \
    T(HELP_9, "gambits off / sometimes / often") \
    T(HELP_10, "sound on / off     music on / off") \
    T(HELP_11, "fen ...     a position") \
    T(ABOUT_1, "Release %s, engine %s.") \
    T(ABOUT_2, "A neural network with 96 sums") \
    T(ABOUT_3, "for each side judges the positions.")

/* The long ones. No program holds this list: makefront.py packs it with the gambits' texts (front_long()). */
#define LONG_TEXTS(T) \
    T(LESSON_1, "A gambit is an opening in which a player offers a pawn, or more, on purpose. Not for nothing: the pieces come out faster, or lines open, or the centre is won.") \
    T(LESSON_2, "An example. White and Black each put a pawn in the centre.") \
    T(LESSON_3, "Now White offers the c-pawn: the Queen's Gambit. Black may take it.") \
    T(LESSON_4, "Black takes. That is a pawn more, but Black's pawn has left the centre.") \
    T(LESSON_5, "White opens a way for the bishop, which now looks at c4.") \
    T(LESSON_6, "Black brings out a knight, and White has the pawn back, with a piece in play.") \
    T(LESSON_7, "Many gambits do not win the pawn back so soon. The player then has to use the time before it runs out. The menu lists more of them.")

#define TEXT_ENUM(name, english) TXT_##name,
enum { TEXTS(TEXT_ENUM) TXT_COUNT };
#undef TEXT_ENUM

const char *text(int id);

#endif
