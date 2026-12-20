#!/usr/bin/env python3
"""strings.py - every word CalcSim Chess T100 shows, in English, German and half-width katakana.

The panel beside the board is 21 characters wide; every string has its limit here and the build stops on a longer one.
The T100's character generator has no umlauts (its codes A0h-DFh are Greek and mathematics), so German is written with
ae, oe, ue. The Pasopia's has the half-width katakana of JIS X 0201 at A1h-DFh, so Japanese is offered there only.
**The Japanese texts are machine-drafted and no native speaker has checked them.**

A language is a block of STRMAX bytes: a checksum word (the sum of the bytes after it), the offsets of the strings (a word each, from the block's start), then
the strings, each ended by 00h. English is part of the program; the others lie on the disk, a track each, and are read
over it.

usage: strings.py OUTDIR    (writes strid.inc, the ids; lang-en.bin, lang-de.bin, lang-ja.bin)"""
import os
import sys

STRMAX = 2560
W = 21
# id, limit, English, German, katakana
T = [
    ('WHITE', 8, 'White', 'Weiss', 'ｼﾛ'),
    ('BLACK', 8, 'Black', 'Schwarz', 'ｸﾛ'),
    ('YOU', 5, 'You', 'Sie', 'ｱﾅﾀ'),
    ('PLET', 8, ' PNK?BRQ', ' BSK?LTD', ' PNK?BRQ'),
    ('PROMO', W, 'Promote: Q R B N', 'Figur: D T L S', 'ﾅﾙ ｺﾏ: Q R B N'),
    ('PROKEY', 4, 'qrbn', 'dtls', 'qrbn'),
    # the levels
    ('AVG', 14, ' s average', ' s im Schnitt', ' ﾋﾞｮｳ ﾍｲｷﾝ'),
    ('FIX', 14, ' s fixed', ' s fest', ' ﾋﾞｮｳ ｺﾃｲ'),
    ('T40', 15, '40 moves in ', '40 Zuege in ', '40ﾃ ﾃﾞ '),
    ('HOUR', 6, ' h', ' h', ' ｼﾞｶﾝ'),
    ('GAME', 15, 'Game in ', 'Partie in ', '1 ﾀｲｷｮｸ '),
    ('MIN', 6, ' min', ' min', ' ﾌﾝ'),
    ('INF', W, 'Until SPACE', 'Bis SPACE', 'SPACE ﾏﾃﾞ'),
    ('LEVELS', W, 'Time for the computer', 'Zeit des Computers', 'ｺﾝﾋﾟｭｰﾀﾉ ｼﾞｶﾝ'),
    ('LEVKEY', W, 'Arrows, RETURN', 'Pfeile, RETURN', 'ﾔｼﾞﾙｼ, RETURN'),
    # the status
    ('YOURMOVE', W, 'Your move', 'Ihr Zug', 'ｱﾅﾀﾉ ﾊﾞﾝ'),
    ('WMOVE', W, 'White to move', 'Weiss am Zug', 'ｼﾛﾉ ﾊﾞﾝ'),
    ('BMOVE', W, 'Black to move', 'Schwarz am Zug', 'ｸﾛﾉ ﾊﾞﾝ'),
    ('CHECK', W, 'Check', 'Schach', 'ｵｳﾃ'),
    ('THINK', W, 'Thinking', 'Denke', 'ｶﾝｶﾞｴﾁｭｳ'),
    ('NOWKEY', W, 'SPACE: move now', 'SPACE: sofort ziehen', 'SPACE: ｽｸﾞ ｻｽ'),
    ('BOOK', W, 'Book move', 'Buchzug', 'ｼﾞｮｳｾｷ'),
    ('ONLY', W, 'Only move', 'Einziger Zug', 'ﾕｲｲﾂﾉ ﾃ'),
    ('DEPTH', 8, 'Depth ', 'Tiefe ', 'ﾌｶｻ '),
    ('HINT', 10, 'Hint: ', 'Tipp: ', 'ﾋﾝﾄ: '),
    ('HINTKEY', W, 'RETURN plays it', 'RETURN spielt ihn', 'RETURNﾃﾞ ｻｽ'),
    ('ILLEGAL', W, 'Not a legal move', 'Kein gueltiger Zug', 'ｻｾﾏｾﾝ'),
    ('NOPIECE', W, 'Take a piece first', 'Erst Figur nehmen', 'ｺﾏｦ ｴﾗﾝﾃﾞ ｸﾀﾞｻｲ'),
    ('OVER', W, 'The game is over', 'Partie ist zu Ende', 'ﾀｲｷｮｸﾊ ｵﾜﾘﾏｼﾀ'),
    ('NOBACK', W, 'No move to take back', 'Kein Zug zurueck', 'ﾓﾄﾞｽ ﾃｶﾞ ﾅｲ'),
    ('NOFWD', W, 'No move ahead', 'Kein Zug voraus', 'ｽｽﾑ ﾃｶﾞ ﾅｲ'),
    ('WAIT', W, 'One moment', 'Einen Moment', 'ｵﾏﾁ ｸﾀﾞｻｲ'),
    ('SNDON', W, 'Sound on', 'Ton an', 'ｵﾄ ｱﾘ'),
    ('SNDOFF', W, 'Sound off', 'Ton aus', 'ｵﾄ ﾅｼ'),
    ('NEWQ', W, 'New game? Y / N', 'Neue Partie? J / N', 'ｱﾀﾗｼｲ ﾀｲｷｮｸ? Y/N'),
    # the end of a game
    ('MATE', W, 'Checkmate', 'Schachmatt', 'ﾂﾐ'),
    ('STALE', W, 'Stalemate', 'Patt', 'ｽﾃｲﾙﾒｲﾄ'),
    ('REP', W, 'Threefold repetition', 'Dreimal wiederholt', '3 ｶｲ ｵﾅｼﾞ ｷｮｸﾒﾝ'),
    ('FIFTY', W, 'Fifty-move rule', '50-Zuege-Regel', '50ﾃ ﾙｰﾙ'),
    ('INSUF', W, 'Too little material', 'Zu wenig Material', 'ｺﾏ ﾌﾞｿｸ'),
    ('TIME', W, 'Out of time', 'Zeit abgelaufen', 'ｼﾞｶﾝ ｷﾞﾚ'),
    ('LIMIT', W, '200 moves', '200 Zuege', '200ﾃ'),
    ('WWINS', W, '1-0  White wins', '1-0  Weiss gewinnt', '1-0  ｼﾛﾉ ｶﾁ'),
    ('BWINS', W, '0-1  Black wins', '0-1  Schwarz gewinnt', '0-1  ｸﾛﾉ ｶﾁ'),
    ('DRAW', W, '1/2-1/2  Draw', '1/2-1/2  Remis', '1/2-1/2  ﾋｷﾜｹ'),
    # the statistics
    ('STATS', W, 'Statistics', 'Statistik', 'ﾄｳｹｲ'),
    ('STMOVES', 14, 'Searches ', 'Suchen ', 'ﾀﾝｻｸ ﾉ ｶｽﾞ '),
    ('STDEPTH', 16, 'Average depth ', 'Mittl. Tiefe ', 'ﾍｲｷﾝ ﾌｶｻ '),
    ('STNPS', 14, 'Nodes/s ', 'Knoten/s ', 'ﾉｰﾄﾞ/ﾋﾞｮｳ '),
    ('STLONG', 15, 'Longest (s) ', 'Laengste (s) ', 'ｻｲﾁｮｳ ﾋﾞｮｳ '),
    ('STMEAN', 15, 'Mean (s) ', 'Mittel (s) ', 'ﾍｲｷﾝ ﾋﾞｮｳ '),
    ('ANYKEY', W, 'Any key: back', 'Jede Taste: zurueck', 'ｷｰｦ ｵｽﾄ ﾓﾄﾞﾙ'),
    # the set-up
    ('SETUP', W, 'Set up a position', 'Stellung aufbauen', 'ｷｮｸﾒﾝｦ ﾂｸﾙ'),
    ('SU1', W, 'Arrows: the square', 'Pfeile: das Feld', 'ﾔｼﾞﾙｼ: ﾏｽ'),
    ('SU2', W, 'P N B R Q K: White', 'P N B R Q K: Weiss', 'P N B R Q K: ｼﾛ'),
    ('SU3', W, '  with SHIFT: Black', '  mit SHIFT: Schwarz', '  SHIFT: ｸﾛ'),
    ('SU3B', W, '(N knight, B bishop)', '(N Springer, R Turm,', '(N ﾅｲﾄ, B ﾋﾞｼｮｯﾌﾟ)'),
    ('SU3C', W, '', ' B Laeufer, Q Dame)', ''),
    ('SU4', W, 'SPACE: empty', 'SPACE: leer', 'SPACE: ｹｽ'),
    ('SU5', W, 'C: clear the board', 'C: Brett leeren', 'C: ｾﾞﾝﾌﾞ ｹｽ'),
    ('SU6', W, 'I: starting position', 'I: Grundstellung', 'I: ﾊｼﾞﾒﾉ ｷｮｸﾒﾝ'),
    ('SU7', W, 'X: the other side', 'X: andere Seite zieht', 'X: ﾃﾊﾞﾝｦ ｶｴﾙ'),
    ('SU8', W, 'RETURN: done', 'RETURN: fertig', 'RETURN: ｶﾝﾘｮｳ'),
    ('SU9', W, 'ESC: give up', 'ESC: abbrechen', 'ESC: ﾔﾒﾙ'),
    ('BADPOS', W, 'Not a legal position', 'Stellung ungueltig', 'ﾀﾀﾞｼｸ ﾅｲ ｷｮｸﾒﾝ'),
    # the disk
    ('SLOTW', W, 'Write game as 1-8?', 'Partie als 1-8?', 'ﾎｿﾞﾝ 1-8?'),
    ('SLOTL', W, 'Load game 1-8?', 'Partie 1-8 laden?', 'ﾖﾐｺﾐ 1-8?'),
    ('USEDQ', W, 'In use. Replace? Y/N', 'Belegt, ersetzen? J/N', 'ｱﾘ. ｶｷｶｴﾙ? Y/N'),
    ('WRITING', W, 'Writing', 'Schreibe', 'ﾎｿﾞﾝﾁｭｳ'),
    ('LOADING', W, 'Loading', 'Lade', 'ﾖﾐｺﾐﾁｭｳ'),
    ('WRITTEN', W, 'Game written', 'Partie gesichert', 'ﾎｿﾞﾝ ｼﾏｼﾀ'),
    ('LOADED', W, 'Game loaded', 'Partie geladen', 'ﾖﾐｺﾐ ｶﾝﾘｮｳ'),
    ('NOTOURS', W, 'Not the program disk', 'Nicht die Programm-', 'ﾌﾟﾛｸﾞﾗﾑﾉ ﾃﾞｨｽｸﾃﾞ'),
    ('PROT', W, 'Write-protected', 'Schreibschutz', 'ｶｷｺﾐ ｷﾝｼ'),
    ('DERR', W, 'Disk error', 'Diskettenfehler', 'ﾃﾞｨｽｸ ｴﾗｰ'),
    ('NOGAME', W, 'No game there', 'Keine Partie dort', 'ﾎｿﾞﾝ ﾅｼ'),
    ('NOTOUR2', W, '', 'diskette', 'ﾊ ｱﾘﾏｾﾝ'),
    # the three key rows under the panel, then the help page
    ('K1', W, 'PF8 all keys  ? hint', 'PF8 Tasten  ? Tipp', 'PF8 ｷｰ  ? ﾋﾝﾄ'),
    ('K2', W, 'PF5 time  PF7 new', 'PF5 Zeit  PF7 neu', 'PF5 ｼﾞｶﾝ  PF7 ｼﾝｷ'),
    ('K3', W, 'V other board picture', 'V anderes Brettbild', 'V ﾊﾞﾝﾉ ｶﾞｿﾞｳ'),
    ('H0', W, 'Keys', 'Tasten', 'ｷｰ'),
    ('H1', W, 'e2e4   type a move', 'e2e4   Zug tippen', 'e2e4   ﾃｦ ｳﾂ'),
    ('H2', W, 'Arrows cursor', 'Pfeile Cursor', 'ﾔｼﾞﾙｼ  ｶｰｿﾙ'),
    ('H3', W, 'SPACE  take, put down', 'SPACE  nehmen, setzen', 'SPACE  ﾄﾙ, ｵｸ'),
    ('H4', W, 'ESC    cancel', 'ESC    abbrechen', 'ESC    ﾄﾘｹｼ'),
    ('H5', W, 'PF1 computer: my side', 'PF1 Computer: m. Zug', 'PF1 ｺﾉ ﾃﾊﾞﾝｦ ｺﾝﾋﾟｭｰﾀ'),
    ('H6', W, 'PF2 two players', 'PF2 zwei Spieler', 'PF2 ﾌﾀﾘﾃﾞ'),
    ('H7', W, 'PF3 turn the board', 'PF3 Brett drehen', 'PF3 ﾊﾞﾝｦ ﾏﾜｽ'),
    ('H8', W, 'PF4 sound', 'PF4 Ton', 'PF4 ｵﾄ'),
    ('H9', W, 'PF5 thinking time', 'PF5 Bedenkzeit', 'PF5 ｼﾞｶﾝ'),
    ('H10', W, 'PF6 statistics', 'PF6 Statistik', 'PF6 ﾄｳｹｲ'),
    ('H11', W, 'PF7 new game', 'PF7 neue Partie', 'PF7 ｱﾀﾗｼｲ ﾀｲｷｮｸ'),
    ('H12', W, '?   hint', '?   Tipp', '?   ﾋﾝﾄ'),
    ('H13', W, '-   take a move back', '-   Zug zurueck', '-   ｲｯﾃ ﾓﾄﾞｽ'),
    ('H14', W, '+   forward again', '+   wieder vor', '+   ｲｯﾃ ｽｽﾑ'),
    ('H15', W, 'S   set up a position', 'S   Stellung aufbauen', 'S   ｷｮｸﾒﾝｦ ﾂｸﾙ'),
    ('H16', W, 'W   write the game', 'W   Partie sichern', 'W   ﾎｿﾞﾝ'),
    ('H17', W, 'L   load a game', 'L   Partie laden', 'L   ﾖﾐｺﾐ'),
    ('H18', W, 'V   board picture', 'V   Brettbild', 'V   ﾊﾞﾝﾉ ｶﾞｿﾞｳ'),
    ('H19', W, 'T   language', 'T   Sprache', 'T   ｹﾞﾝｺﾞ'),
    # the question about the board's picture, in the 80-column text mode
    ('P0', 70, 'The picture of the board', 'Das Bild des Bretts', 'ﾊﾞﾝﾉ ｶﾞｿﾞｳ'),
    ('P1', 70, 'RETURN   fine: 160 x 200 dots (suggested)', 'RETURN   fein: 160 x 200 Punkte (Vorschlag)',
     'RETURN   160 x 200 ﾄﾞｯﾄ (ｵｽｽﾒ)'),
    ('P2', 70, '2        standard: 160 x 100 dots', '2        Standard: 160 x 100 Punkte', '2        ﾋｮｳｼﾞｭﾝ: 160 x 100 ﾄﾞｯﾄ'),
    ('P3', 70, 'If no chess board appears after RETURN, press V: the standard picture', 'Erscheint nach RETURN kein Schachbrett, V druecken: dann kommt das',
     'ﾊﾞﾝｶﾞ ﾃﾞﾅｲ ﾄｷﾊ V ｦ ｵｼﾃ ｸﾀﾞｻｲ: ﾋｮｳｼﾞｭﾝﾉ ｶﾞｿﾞｳﾆ ﾅﾘﾏｽ.'),
    ('P4', 70, 'comes instead. V changes between the two at any time.', 'Standardbild. V wechselt jederzeit zwischen beiden.',
     'V ﾃﾞ ｲﾂﾃﾞﾓ ｷﾘｶｴﾗﾚﾏｽ.'),
    ('P5', 70, 'In the game PF8 shows all keys.', 'In der Partie zeigt PF8 alle Tasten.', 'ﾀｲｷｮｸﾁｭｳ PF8 ﾃﾞ ｷｰﾉ ｾﾂﾒｲｦ ﾐﾗﾚﾏｽ.'),
]


def enc(s, i, lang):
    b = s.encode('shift_jis')
    bad = [c for c in b if not (0x20 <= c < 0x7f or (lang == 'ja' and 0xa1 <= c <= 0xdf))]
    if bad:
        raise SystemExit(f'strings.py: {lang} {i}: characters the machine has not: {bad}')
    return b


def block(col, lang):
    off, text = [], bytearray()
    base = 2 + 2 * len(T)
    for t in T:
        b = enc(t[col], t[0], lang)
        if len(b) > t[1]:
            raise SystemExit(f'strings.py: {lang} {t[0]}: {len(b)} characters, at most {t[1]}: {t[col]}')
        off.append(base + len(text))
        text += b + b'\0'
    body = b''.join(o.to_bytes(2, 'little') for o in off) + bytes(text)
    if len(body) + 2 > STRMAX:
        raise SystemExit(f'strings.py: {lang}: {len(body) + 2} bytes, at most {STRMAX}')
    body += bytes(STRMAX - 2 - len(body))
    return (sum(body) & 0xffff).to_bytes(2, 'little') + body, base + len(text)


if __name__ == '__main__':
    d = sys.argv[1]
    with open(os.path.join(d, 'strid.inc'), 'w') as f:
        f.write('; generated by tools/strings.py (do not edit)\nSTRMAX  EQU %d\n' % STRMAX)
        for n, t in enumerate(T):
            f.write(f'S_{t[0]:9} EQU {n}\n')
    for c, l in ((2, 'en'), (3, 'de'), (4, 'ja')):
        b, n = block(c, l)
        with open(os.path.join(d, f'lang-{l}.bin'), 'wb') as f:
            f.write(b)
        print(f'lang-{l}: {n} of {STRMAX} bytes')
