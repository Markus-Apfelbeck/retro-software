CalcSim Chess X68000                                engine Willi II.4 light

A game of chess against the computer, for the X68000 with 2 MB of memory
under Human68k. Start the machine with Human68k in the first drive and this
disk in the second, then type at the prompt:

    B:CHESS

By mouse: click a piece, then the square it goes to. A promoted pawn offers
four pieces; click one. "New game" and "Quit" ask once more in a running game.

By keyboard, on the board's bottom line, each line ended by RETURN:

    e2e4, e7e8q     a move, with the piece a pawn becomes
    go              the computer takes the side to move and moves
    new             a new game, the computer with Black
    time 8          seconds a move (15 at the start; the button offers 5 to 180)
    depth 6         a fixed depth instead of a time
    engine white    the computer plays white, black or none
    fen ...         a position
    position        the position on the board
    quit            back to Human68k

At the prompt, B:CHESS PLAY prints its board as text, and B:CHESS BOARD -T 5
-C WHITE starts with five seconds a move and the computer with White.

The program is free software under the MIT licence. Its source:
https://github.com/Markus-Apfelbeck/retro-software (willi/)
