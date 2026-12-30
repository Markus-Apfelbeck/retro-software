( word.fs: the first small part of the tape, as it is typed on an Ace with a 48K pack; then SAVE chess, and the recording is src/word.tap )
( ROOM looks at 15419, the first address behind the data stack, which lies behind the newest word: the program begins at 16384. )
( CHESS writes 0 to 5 at 4000h, 6000h .. E000h and reads all six back: a pack that answers at a second address can't pass. )
( GO goes back to a loaded game: 32253 holds a jump, 195, to a place in the program that looks whether anything was written into it meanwhile. )
: ROOM 15419 @ 16320 U< 0= IF CR ." NOT ENOUGH ROOM" CR QUIT THEN ;
: CHESS ROOM 6 0 DO I I 8192 * 16384 + C! LOOP 1 6 0 DO I 8192 * 16384 + C@ I = AND LOOP IF CR ." LOADING CALCSIM CHESS" CR ." ABOUT 4 MINUTES" CR 0 0 BLOAD 16384 CALL ELSE CR ." NEEDS A 48K PACK" CR QUIT THEN ;
: GO ROOM 32253 C@ 195 = IF 32253 CALL ELSE CR ." LOAD CHESS FIRST" CR THEN ;
