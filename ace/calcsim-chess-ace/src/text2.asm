; text2.asm - words that lie at 4D00h-4D9Fh; the tape has them at 4C00h (main.asm)
T_SETKEYS: DB "E4WN KNIGHT", 0           ; the set-up's keys, in the panel's rows 9 to 14
          DB "E4 EMPTY", 0
          DB "C CLEARS", 0
          DB "I START", 0
          DB "W/B MOVES", 0
          DB "E OLD GAME", 0
T_WHAT:   DB "NOT A MOVE|OR A COMMAND", 0
T_NOFWD:  DB "NO MOVE|AHEAD", 0
T_TAKE:   DB "TAKE ONE OF|YOUR PIECES", 0
T_CLKNEW: DB "NEW LEVEL|CLOCKS ANEW", 0
T_HINTING: DB "FINDING|A HINT", 0
