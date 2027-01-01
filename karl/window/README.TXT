@NAME@ @EDITION@ @VERSION@
Engine: @ENGINE@

A game of chess against the computer, for Windows NT 4.0 on a Pentium Pro
or a later processor.

TO START IT

Copy CSCHESS.EXE and KARL.EXE into one folder on the hard disk and open
CSCHESS.EXE. It also runs from the floppy, but @PLAYER@ loads slowly there.

TO PLAY

You have White at the start. Draw a piece to its square, or click the piece
and then the square; dots show where it can go. With the keys the arrows
move a frame, and Enter does what a click does. A pawn on the last rank
offers four pieces.

Level   seconds or minutes a move, or minutes and hours for a whole game;
        eight weaker opponents under Weaker Play; the opening book on or off
Move    take back, let @PLAYER@ move now, choose your side, or two players
View    turn the board round; show or hide what @PLAYER@ is thinking;
        the language: English, German, French, or Japanese on a Windows
        that can show it
Game    a new game, open and save games (PGN)
Edit    copy the game or the position (FEN), paste either

TO REMOVE IT

Delete the two files. The window's place and your options are kept in one
key of the registry, HKEY_CURRENT_USER\Software\CalcSim\@NAME@.

KARL.EXE is a console program that speaks UCI and can be used without the
window.

@PLAYER@'s opening book comes from its own searches alone.

Tested on an emulated PC only, not on a real one. Its playing strength on
a Pentium Pro has not been measured.

Free software under the MIT licence (LICENSE.TXT); NOTICE.TXT has the terms
of the parts that come from the compiler. The source:
https://github.com/Markus-Apfelbeck/retro-software (karl/)
