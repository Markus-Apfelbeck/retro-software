; textkeys.asm - the key page from its fourth line on (textcold.asm has the first three)
          DB "0 deletes; SPACE: engine moves", 0
          DB "CAPS 5-8 cursor; ENTER takes,", 0
          DB "  ENTER again puts down", 0
          DB 0
          DB "N new game      B a move back", 0
          DB "R a move ahead  S swap sides", 0
          DB "T time control  H hint", 0
          DB "M two players   C clocks", 0
          DB "F flip board    I or ? keys", 0
        IF !NET48                       ; (the 48K with the network: the key itself says so)
          DB "P pondering: not in Xaver", 0
        ENDIF
          DB "E set up: e4wn, e4, c, i; w/b", 0
          DB "Keys as in Quirkafleeg 48K", 0
          DB 0
        IF NET48
          DB "Any key: back to game", 0
        ELSE
          DB "Any key: back to the game", 0
        ENDIF
          DB 0FFh
