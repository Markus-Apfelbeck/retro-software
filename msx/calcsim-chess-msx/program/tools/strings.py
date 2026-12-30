#!/usr/bin/env python3
"""strings: the language tables of CalcSim Chess MSX (English, German, Japanese).

Each string has an id (S_...), the same in every language. The compiled table (src/gen/strings.inc) holds, per
language, a table of 2-byte pointers in id order, then the strings, each ending in 00h.

Byte code (the font's code page, font.py): 20h-93h a glyph of the program's own Latin font; 1Fh hi lo a full-width
character from the machine's Kanji ROM, character number hi x 64 + lo (JIS level 1, read at run time through ports
D8h and D9h; text.asm). The table holds character numbers only, never font data.

JIS to character number (measured on the FS-A1ST's and FS-A1GT's Kanji ROMs, 10 Dec 2026):
non-kanji rows 21h-2Fh: (row - 20h) x 96 + (cell - 20h); kanji rows 30h-4Fh: 1024 + (row - 30h) x 96 + (cell - 20h).

Japanese text quality: the Japanese strings are machine-drafted and have not been checked by a native speaker.
`strings.py OUT.inc SHEET.md` also writes a review sheet with every Japanese string, its context and its limits."""

import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import font as FT          # noqa: E402
import kana as KN          # noqa: E402
import strings_kana as SK  # noqa: E402

LANGS = ('EN', 'DE', 'JA')
AVGLV = os.environ.get('AVGLV', '1') != '0'     # the levels' seconds are an average (src/avg.asm); build.sh sets both
XAVERIV = os.environ.get('XAVERIV', '1') != '0' # the engine is Xaver IV, with TABLES.BIN (src/datload.asm); likewise
XNET = os.environ.get('XNET', '1' if XAVERIV else '0') != '0'     # the network's engine and files are on the media (src/datload.asm): from 2026.9; likewise
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'RELEASE'), encoding='ascii') as f:      # build.sh: the one place for both
    NETREL, NETENGINE = f.read().split('\n')[:2]
RELNAME = NETREL if XNET else '2026.8' if XAVERIV else '2026.7' if AVGLV else '2026.6'   # the release in the title; NAMEF (src/panel.asm) too

# id, English, German, Japanese, context for the reviewer
STRINGS = [
    ('S_TITLE',   'CalcSim Chess MSX \u2013 ' + RELNAME, 'CalcSim Chess MSX \u2013 ' + RELNAME, 'CalcSim Chess MSX \u2013 ' + RELNAME, 'program name and release <year>.<release> (not translated; en dash)'),
    ('S_EDITION', 'Xaver III.1 for the MSX2 and the turbo R', 'Xaver III.1 für MSX2 und turbo R', 'MSX2・turbo R版 Xaver III.1', 'subtitle on the title screen'),
    ('S_L1', 'Maybe the second-best', 'Vielleicht das zweitbeste', 'たぶん、MSX2で', 'title screen, line 1 of the self-ironic motto'),
    ('S_L2', 'chess program for the MSX2.', 'Schachprogramm für den MSX2.', '二番目に良いチェスプログラム。', 'title screen, line 2 ("maybe the second-best chess program for the MSX2")'),
    ('S_L3', 'But still under construction:', 'Aber noch im Bau:', 'でも、まだ工事中です。', 'title screen, line 3 (next to a roadwork sign)'),
    ('S_L4', 'same 3.58 MHz, but new tricks.', 'dieselben 3,58 MHz, aber neue Tricks.', '同じ3.58MHzに、新しい技。', 'title screen, line 4 ("same clock speed, but new tricks")'),
    ('S_COPY', '\x8f 2026 Markus Apfelbeck', '\x8f 2026 Markus Apfelbeck', '\x8f 2026 Markus Apfelbeck', 'copyright line (name not translated)'),
    ('S_L5', 'Inspired by and derived from', 'Inspiriert von und abgeleitet aus', '原点と着想:', 'title screen: credit line 1 ("inspired by and derived from")'),
    ('S_L6', 'MicroChess \x8f 1976 Peter Jennings', 'MicroChess \x8f 1976 Peter Jennings', 'MicroChess \x8f 1976 Peter Jennings', 'credit line 2 (not translated)'),
    ('S_L7', 'MIT License: use it, change it, even', 'MIT-Lizenz: benutzen, ändern, sogar', 'MITライセンス:使ってよし、', 'licence line 1'),
    ('S_L8', 'sell it. If we ever meet, the wine', 'verkaufen. Wenn wir uns je treffen,', '変えてよし、売ってもよし。', 'licence line 2'),
    ('S_L9', 'is on you.', 'geht der Wein auf dich.', 'いつか会えたら、ワインはおごりで。', 'licence line 3 ("if we ever meet, the wine is on you")'),
    ('S_LANGQ', '1 English   2 Deutsch   3 ', '1 English   2 Deutsch   3 ', '1 English   2 Deutsch   3 ', 'language choice; the program appends the word Japanese in kanji'),
    ('S_NIHONGO', 'Japanese', 'Japanisch', '日本語', 'the word "Japanese" for the language choice'),
    ('S_PRESS', 'Press 1, 2 or 3', 'Taste 1, 2 oder 3', '1・2・3を押してください', 'prompt under the language choice'),
    ('S_NOKANJI', 'Japanese needs a Kanji ROM.', 'Japanisch braucht ein Kanji-ROM.', '漢字ROMがありません。', 'notice when the machine has no Kanji ROM'),
    ('S_STARTLD', 'Loading the opening book and the endgame tables …', 'Lade Eröffnungsbuch und Endspieltabellen …', '定跡と終盤データを読み込み中。', 'title screen, while the book and the KPK files load at start'),
    ('S_NOENG', 'CHESSENG.BIN is missing on the disk.', 'CHESSENG.BIN fehlt auf der Diskette.', 'CHESSENG.BINがありません。', 'notice when the engine file is missing'),
    # menu bar
    ('S_M_GAME', 'Game', 'Partie', '対局', 'menu bar: game menu (new, save, load)'),
    ('S_M_LEVEL', 'Level', 'Stufe', 'レベル', 'menu bar: playing strength by time per move'),
    ('S_M_SIDE', 'Side', 'Seite', '手番', 'menu bar: which side the computer plays'),
    ('S_M_MOVE', 'Move', 'Zug', '指し手', 'menu bar: take back, forward, hint'),
    ('S_M_VIEW', 'View', 'Ansicht', '表示', 'menu bar: flip board, highlights'),
    ('S_M_LANG', 'Language', 'Sprache', '言語', 'menu bar: language'),
    ('S_M_SOUND', 'Sound', 'Ton', '音', 'menu bar: sound on/off'),
    ('S_M_HELP', 'Help', 'Hilfe', 'ヘルプ', 'menu bar: help'),
    # key block (two rows in Latin, one row in Japanese: S_KEY2 is empty there)
    ('S_KEY1', 'F1 Side   F5 Level   F7 New   F3 Flip   ESC Menu', 'F1 Seite   F5 Stufe   F7 Neu   F3 Drehen   ESC Menü', 'F1 手番 F5 レベル ? ヒント F8 ヘルプ', 'key block row 1 (function keys; F6-F10 are SHIFT+F1-F5 on the MSX)'),
    ('S_KEY2', '? Hint   F8 Help   - Back   + Forward   SPACE Move now', '? Tipp   F8 Hilfe   - Zurück   + Vor   SPACE Zug jetzt', '', 'key block row 2'),
    # panel and status
    ('S_WHITE', 'White', 'Weiß', '白', 'clock label: White'),
    ('S_BLACK', 'Black', 'Schwarz', '黒', 'clock label: Black'),
    ('S_SAVING', 'Saving...', 'Speichern...', '保存中', 'status while the game is written to the disk'),
    ('S_SAVED', 'Saved', 'Gespeichert', '保存しました', 'status: the game was written to the disk (CHESS.PGN)'),
    ('S_DWP', 'Write-protected', 'Schreibschutz', '書込禁止', 'status: the disk is write-protected (nothing written)'),
    ('S_DNONE', 'No disk', 'Keine Diskette', 'ディスクなし', 'status: no disk in the drive'),
    ('S_DFULL', 'Disk full', 'Diskette voll', 'ディスク満杯', 'status: the disk is full'),
    ('S_DERR', 'Disk error', 'Diskfehler', 'ディスク異常', 'status: another disk error (6 full-width characters at most: ディスクエラー did not fit)'),
    ('S_DNOF', 'No saved game', 'Kein Spielstand', '保存なし', 'status: no GAME.SAV on the disk (status line: at most ~18 Latin or 6 full-width characters)'),
    ('S_DBAD', 'Bad save file', 'Datei defekt', 'データ不正', 'status: GAME.SAV is damaged or not this program\'s (the game goes on unchanged)'),
    ('S_LOADING', 'Loading...', 'Laden...', '読込中', 'status while a saved game is read from the disk'),
    ('S_LOADED', 'Game loaded', 'Partie geladen', '読込完了', 'status: the saved game was loaded'),
    ('S_SCSAVED', 'Score file written', 'Bilanz gesichert', '成績を保存', 'status at the game\'s end: the result and statistics were written to the disk (SCOREnnn.PGN)'),
    ('S_NAMEQ', 'Name:', 'Name:', '名前:', 'prompt for the player\'s name (typed after it; Latin letters only)'),
    ('S_YOURMOVE', 'Your move', 'Ihr Zug', 'あなたの番', 'status: the player is to move'),
    ('S_THINKING', 'Thinking', 'Denke', '考え中', 'status while the computer searches; depth and best move follow'),
    ('S_BOOK', 'Book move', 'Buchzug', '定跡手', 'status after an opening-book move of the computer'),
    ('S_CHECK', 'Check', 'Schach', '王手', 'status: king in check'),
    ('S_MATE', 'Checkmate', 'Schachmatt', '詰み', 'status: checkmate'),
    ('S_STALE', 'Stalemate', 'Patt', 'ｽﾃｲﾙﾒｲﾄ', 'status: stalemate (draw); half-width, since ステイルメイト (7 full-width characters) does not fit the status box'),
    ('S_WWINS', 'White wins', 'Weiß gewinnt', '白の勝ち', 'result'),
    ('S_BWINS', 'Black wins', 'Schwarz gewinnt', '黒の勝ち', 'result'),
    ('S_DRAW', 'Draw', 'Remis', '引き分け', 'result'),
    ('S_DRLIM', 'Draw: 200 moves', 'Remis: 200 Züge', '200手で引分', 'status and result: the game ends drawn at 200 moves (400 half-moves), the longest game the program can record (calcsim #4068; 手 counted as in the 50手ルール, one move of each side; 引分 as on a scoreboard: 引き分け did not fit the status line, measured on the FS-A1GT)'),
    ('S_ILLEGAL', 'Not a legal move', 'Kein gültiger Zug', '指せません', 'status after an illegal move attempt'),
    ('S_HINTRET', 'RETURN plays it', 'RETURN spielt ihn', 'RETURNで指す', 'status with a hint shown on the board (the hint\'s move marked there)'),
    ('S_PROMO', 'Promote: Q R B N', 'Figur: D T L S', '成る駒: Q R B N', 'status: choose the promotion piece by its letter (RETURN = queen)'),
    ('S_H0', 'Help', 'Hilfe', 'ヘルプ', 'help screen title, left of the program\'s name line NAMEF (check_help_title; 2026.4 r2: was "Keys and mouse", which the name overdrew in German)'),
    ('S_H1', 'Arrows: cursor   SPACE/RETURN: pick up, put down', 'Pfeile: Cursor   SPACE/RETURN: aufnehmen, absetzen', '矢印:カーソル  SPACE:駒を選ぶ・置く', 'help line: keyboard move entry'),
    ('S_H2', 'Mouse: click or drag a piece; right button cancels', 'Maus: Figur klicken oder ziehen; rechts bricht ab', 'マウス:クリックかドラッグ 右:取消', 'help line: mouse'),
    ('S_H3', 'F1 computer plays this side   F9 two players', 'F1 Computer spielt diese Seite   F9 zwei Spieler', 'F1:この手番をコンピュータに F9:二人', 'help line (F9 = SHIFT+F4)'),
    ('S_H4', 'F5 level (1-60 s a move)   F3 turn the board', 'F5 Stufe (1-60 s pro Zug)   F3 Brett drehen', 'F5:レベル(1-60秒) F3:盤を回す', 'help line'),
    ('S_H5', '? hint (RETURN plays it)   - back   + forward', '? Tipp (RETURN spielt ihn)   - zurück   + vor', '?:ヒント(RETURNで指す) -:戻す +:進む', 'help line'),
    ('S_H6', 'F2 language   F4 sound   F7 new game', 'F2 Sprache   F4 Ton   F7 neue Partie', 'F2:言語 F4:音 F7:新しい対局', 'help line (F7 = SHIFT+F2)'),
    ('S_H7', 'SPACE while the computer thinks: move now', 'SPACE während der Computer denkt: sofort ziehen', '考え中にSPACE:すぐ指す', 'help line'),
    ('S_H8', 'turbo R: F10 switches Z80 / R800', 'turbo R: F10 schaltet Z80 / R800 um', 'turbo R: F10でZ80とR800を切替', 'help line (F10 = SHIFT+F5)'),
    ('S_H9', 'Press any key', 'Beliebige Taste drücken', '何かキーを押してください', 'help screen: how to leave'),
    ('S_LEVEL', 'Level', 'Stufe', 'レベル', 'level line in the panel: "Level 3  10 s"'),
    ('S_SEC', ' s/move', ' s/Zug', '秒/手', 'unit after the seconds per move'),
    ('S_CPU', 'CPU', 'CPU', 'CPU', 'processor line (not translated)'),
    ('S_YOU', 'You', 'Sie', 'あなた', 'player name when none is entered'),
    ('S_COMPUTER', 'Computer', 'Computer', 'コンピュータ', 'the program as a player'),
    # pull-down menu items (menu.asm); the key shown at the right is not translated
    ('S_I_PGN', 'Export as PGN', 'Als PGN exportieren', 'PGNで書き出す', 'Game menu: write the game to the disk as CHESS.PGN (a text format for chess games)'),
    ('S_I_SAVE', 'Save game', 'Partie speichern', '対局を保存', 'Game menu: save the game to the disk (GAME.SAV) to go on later'),
    ('S_I_LOAD', 'Load game', 'Partie laden', '対局を読み込む', 'Game menu: load the saved game (GAME.SAV)'),
    ('S_I_NAME', 'Player name', 'Spielername', 'プレイヤー名', 'Game menu: type the player\'s name (used in the PGN and the score file)'),
    ('S_I_NEW', 'New game', 'Neue Partie', '新しい対局', 'Game menu: start a new game'),
    ('S_I_STATS', 'Statistics', 'Statistik', '統計', 'Game menu: show the statistics instead of the move list'),
] + [(f'S_I_LV{n}', f'Level {n}: {t} s a move', f'Stufe {n}: {t} s pro Zug', f'レベル{n}:{t}秒', f'Level menu: level {n}, {t} seconds per move')
     for n, t in ((1, 1), (2, 2), (3, 5), (4, 10), (5, 30), (6, 60))] + [
    ('S_I_CBLACK', 'Computer plays Black', 'Computer spielt Schwarz', 'コンピュータが黒', 'Side menu: the computer plays Black'),
    ('S_I_CWHITE', 'Computer plays White', 'Computer spielt Weiß', 'コンピュータが白', 'Side menu: the computer plays White'),
    ('S_I_TWOP', 'Two players', 'Zwei Spieler', '二人で対局', 'Side menu: two people play, the computer only watches'),
    ('S_I_NOW', 'Computer plays this side', 'Computer übernimmt diese Seite', 'この手番をコンピュータに', 'Side menu: the computer takes over the side to move'),
    ('S_I_BACK', 'Take back', 'Zug zurück', '一手戻す', 'Move menu: take back a move'),
    ('S_I_FWD', 'Forward', 'Zug vor', '一手進む', 'Move menu: replay a taken-back move'),
    ('S_I_HINT', 'Hint', 'Tipp', 'ヒント', 'Move menu: the computer suggests a move'),
    ('S_I_FLIP', 'Turn the board', 'Brett drehen', '盤を回す', 'View menu: Black at the bottom'),
    ('S_I_Z80', 'CPU Z80  3.58 MHz', 'CPU Z80  3,58 MHz', 'CPU Z80  3.58MHz', 'View menu (turbo R only): the Z80 processor'),
    ('S_I_R800', 'CPU R800  7.16 MHz', 'CPU R800  7,16 MHz', 'CPU R800  7.16MHz', 'View menu (turbo R only): the R800 processor'),
    ('S_I_EN', 'English', 'English', 'English', 'Language menu (each language in its own name)'),
    ('S_I_DE', 'Deutsch', 'Deutsch', 'Deutsch', 'Language menu'),
    ('S_I_SON', 'Sound on', 'Ton an', '音あり', 'Sound menu'),
    ('S_I_SOFF', 'Sound off', 'Ton aus', '音なし', 'Sound menu'),
    # statistics (F6, and at the game's end: CalcSim Chess C64 LEO II's statistics block)
    ('S_ST_MOVES', 'Moves', 'Züge', '手数', 'statistics: moves played'),
    ('S_ST_DEPTH', 'Average depth', 'Mittl. Tiefe', '平均深さ', "statistics: the computer's average search depth"),
    ('S_ST_NPS', 'Nodes/s', 'Knoten/s', 'ノード/秒', "statistics: the computer's search speed (positions per second)"),
    ('S_ST_LONG', 'Longest think', 'Längste Denkzeit', '最長思考', "statistics: the computer's longest decision"),
    ('S_ST_PLAY', 'Game in progress', 'Partie läuft', '対局中', 'statistics: the game has not ended'),
]
# the texts that name a level's time, when it is an average: id, English, German, Japanese, kana, context
# Xaver IV: the engine's name, and the help page's line on TABLES.BIN, drawn at the right of S_H9 (panel.asm HELP). The
# three follow each other in the order of RTST's values (datload.asm).
if XAVERIV:
    STRINGS = [(s[0], *(t.replace('Xaver III.1', 'Xaver IV') for t in s[1:4]), s[4]) if s[0] == 'S_EDITION' else s for s in STRINGS] + [
        ('S_HT0', 'Tables: off, not loaded', 'Tabellen: aus, nicht geladen', '評価表:未読込', 'help page, last line at the right: TABLES.BIN is missing or damaged, or a loader started the cartridge'),
        ('S_HT1', 'Tables: off, too little RAM', 'Tabellen: aus, zu wenig RAM', '評価表:RAM不足', 'the same place: the memory mapper has no segment left for the tables'),
        ('S_HT2', 'Tables: in use', 'Tabellen: aktiv', '評価表:使用中', 'the same place: the engine plays with the tables'),
    ]
    SK.KANA.update({'S_EDITION': SK.KANA['S_EDITION'].replace('Xaver III.1', 'Xaver IV'), 'S_HT0': 'ﾃｰﾌﾞﾙ: ﾅｼ (ﾐﾖﾐｺﾐ)',
                    'S_HT1': 'ﾃｰﾌﾞﾙ: ﾅｼ (ﾒﾓﾘ ﾌﾞｿｸ)', 'S_HT2': 'ﾃｰﾌﾞﾙ: ｼﾖｳﾁｭｳ'})
if XNET:                                        # Xaver V NN32 from 128 KB on. Without its network the program plays Xaver IV; the line says why
    # The title is drawn before the program knows its memory, so it names no generation: the help page does (panel.asm NAMEF, datload.asm).
    NET = {'S_EDITION': ('Xaver for the MSX2 and the turbo R', 'Xaver für MSX2 und turbo R', 'MSX2・turbo R版 Xaver', 'MSX2･turbo R ﾊﾞﾝ Xaver'),
           'S_HT0': ('Network: off, not loaded', 'Netz: aus, nicht geladen', 'NN評価:未読込', 'NN ﾋｮｳｶ: ﾅｼ (ﾐﾖﾐｺﾐ)'),
           'S_HT1': ('Network: off, too little RAM', 'Netz: aus, zu wenig RAM', 'NN評価:RAM不足', 'NN ﾋｮｳｶ: ﾅｼ (ﾒﾓﾘ ﾌﾞｿｸ)')}
    STRINGS = [(s[0], *NET[s[0]][:3], s[4]) if s[0] in NET else s for s in STRINGS] + [
        ('S_HT3', 'Network: in use', 'Netz: aktiv', 'NN評価:使用中', 'the same place: the engine plays with the neural network')]     # RTST 3
    SK.KANA.update({k: v[3] for k, v in NET.items()} | {'S_HT3': 'NN ﾋｮｳｶ: ｼﾖｳﾁｭｳ'})

if AVGLV:
    AVG = {'S_SEC': (' s avg.', ' s mittl.', 's ﾍｲｷﾝ', 's ﾍｲｷﾝ', 'panel, after the level\'s seconds: an average, "Lv 4  10 s avg."; the row is 11 lines high, so half-width kana'),
           'S_H4': ('F5 level: 1-60 s average, one move up to twice that', 'F5 Stufe: Schnitt 1-60 s, ein Zug bis zum Doppelten',
                    'F5:レベル 平均1-60秒 1手は最長で約2倍', 'F5 ﾚﾍﾞﾙ: ﾍｲｷﾝ 1-60ﾋﾞｮｳ, 1ﾃﾊ ｻｲﾁｮｳﾃﾞ ﾔｸ 2ﾊﾞｲ', 'help line: the level is an average; a single move may take about twice as long'),
           'S_H6': ('F2 language   F3 flip   F4 sound   F7 new game', 'F2 Sprache   F3 drehen   F4 Ton   F7 neue Partie',
                    'F2:言語 F3:盤を回す F4:音 F7:新しい対局', 'F2 ｹﾞﾝｺﾞ   F3 ﾊﾞﾝｦ ﾏﾜｽ   F4 ｵﾄ   F7 ｱﾀﾗｼｲ ﾀｲｷｮｸ', 'help line (F7 = SHIFT+F2)')}
    AVG.update({f'S_I_LV{n}': (f'Level {n}: {t} s average, up to about {2 * t} s', f'Stufe {n}: {t} s im Schnitt, bis etwa {2 * t} s',
                               f'レベル{n}:平均{t}秒 最長約{2 * t}秒', f'ﾚﾍﾞﾙ{n}: ﾍｲｷﾝ {t}ﾋﾞｮｳ, ｻｲﾁｮｳ ﾔｸ {2 * t}ﾋﾞｮｳ',
                               f'Level menu: level {n}, {t} seconds per move on average, a single move at most about {2 * t} seconds')
                for n, t in ((1, 1), (2, 2), (3, 5), (4, 10), (5, 30), (6, 60))})
    if XNET:                                    # The 1 s level on a Z80: its search keeps the whole second (src/decide.asm SLOW1), and the text names what a move then
        AVG['S_I_LV1'] = ('Level 1: 1 s average (Z80: 1.7 s)', 'Stufe 1: 1 s im Schnitt (Z80: 1,7 s)',         # takes, measured on the finished disk
                          'レベル1:平均1秒 (Z80は1.7秒)', 'ﾚﾍﾞﾙ1: ﾍｲｷﾝ 1ﾋﾞｮｳ (Z80: 1.7ﾋﾞｮｳ)',
                          'Level menu: level 1, 1 second per move on average; on a machine with the Z80 processor 1.7 seconds')
        STRINGS.append(('S_SEC1', '.7 s avg.', ',7 s mittl.', '.7s ﾍｲｷﾝ', 'panel, after the "1" of level 1 on a Z80: "Lv 1  1.7 s avg."; as S_SEC'))
        SK.KANA['S_SEC1'] = '.7s ﾍｲｷﾝ'
    STRINGS = [(s[0], *AVG[s[0]][:3], AVG[s[0]][4]) if s[0] in AVG else s for s in STRINGS]
    SK.KANA.update({k: v[3] for k, v in AVG.items()})

# The cartridge's own strings (2026.3 cartridge r2): assembled into the -DCART build only, after all others, so the
# disk edition and CHESS.BIN keep the tables, and the bytes, of 2026.3.
CART_STRINGS = [
    ('S_DNODRV', 'No disk drive', 'Kein Laufwerk', 'ドライブなし', 'status: the cartridge runs on a machine without a disk drive, so nothing can be saved'),
]

def jis_index(ch):
    """the Kanji ROM character number of a full-width character (JIS level 1 only)"""
    e = ch.encode('iso2022_jp')
    assert e[:3] == b'\x1b$B' and len(e) == 8, (ch, e)
    hi, lo = e[3], e[4]
    if hi < 0x30:
        return (hi - 0x20) * 96 + (lo - 0x20)
    assert hi <= 0x4F, f'{ch}: JIS level 2 (row {hi:02X}h) is not in a level-1 Kanji ROM'
    return 1024 + (hi - 0x30) * 96 + (lo - 0x20)

LATIN1 = {'Ä': 0x86, 'Ö': 0x87, 'Ü': 0x88, 'ä': 0x89, 'ö': 0x8A, 'ü': 0x8B, 'ß': 0x8C, '…': 0x8D, '\u2013': 0x94}

def encode(s):
    out = []
    for ch in s:
        o = ord(ch)
        if KN.code_of(ch) is not None:          # half-width katakana: the own kana font (kana.py, A1h-DFh)
            out.append(KN.code_of(ch))
        elif ch in LATIN1:
            out.append(LATIN1[ch])
        elif 0x20 <= o <= 0x7E or 0x80 <= o <= 0x93:
            out.append(o)
        elif ch == '・' or ch == '、' or ch == '。' or ch == ':' or o > 0x3000:
            if ch == ':':
                out.append(ord(':'))
                continue
            i = jis_index(ch)
            out += [0x1F, i >> 6, i & 63]
        else:
            raise ValueError(f'no code for {ch!r} in {s!r}')
    return out

def kana_text(s):
    """the half-width kana text of string s (strings_kana.py), or the Japanese text when it has no kana or kanji"""
    if s[0] in SK.KANA:
        return SK.KANA[s[0]]
    assert all(ord(ch) < 0x3000 for ch in s[3]), f'{s[0]}: no half-width kana text in strings_kana.py'
    return s[3]


def apart(s):
    """whether string s stands outside the language tables' file, which is full: Xaver IV's help line (compile_apart)"""
    return s[0].startswith('S_HT')


def shared_tails(kana):
    """the texts that are the end of another text: {(language, id): ((language, id) of the holder, offset)}. A text ends
    at its 0, so the shorter one needs no bytes of its own. The level texts name the longest move too, and without this
    the tables would reach the sprite patterns (main.asm's ASSERT)."""
    texts = [((lang, s[0]), bytes(encode(kana_text(s) if kana and lang == 'JA' else s[1 + li])))
             for li, lang in enumerate(LANGS) for s in STRINGS if not apart(s)]
    holders, tails = [], {}
    for key, b in sorted(texts, key=lambda t: -len(t[1])):      # stable: the first of equal texts holds it
        host = next(((k, len(h) - len(b)) for k, h in holders if h.endswith(b)), None)
        if host:
            tails[key] = host
        else:
            holders.append((key, b))
    return tails


def compile_inc(path, kana=False):
    """the language tables; kana=True: the Japanese table in half-width kana (CHESSSTK.BIN), labels prefixed K_.
    Both files start alike: LANGTAB, then the kana font (KANAF), so both sit at the same VRAM addresses."""
    p = 'K_' if kana else ''
    lines = ['; generated by tools/strings.py: the language tables (do not edit)', '']
    ids = [s[0] for s in STRINGS]
    cart = [s[0] for s in CART_STRINGS]

    def cart_only(block):           # the cartridge's strings, inside IFDEF CART (no bytes in the other builds)
        return ['        IFDEF   CART'] + block + ['        ENDIF'] if block else []

    def text_line(lang, li, s):
        t = kana_text(s) if kana and lang == 'JA' else s[1 + li]
        b = encode(t) + [0]
        assert len(b) <= 100, f'{s[0]} {lang}: {len(b)} bytes, GETSTR buffers hold 100'
        return f'{p}{lang}_{s[0]}: DB ' + ','.join(f'0x{v:02X}' for v in b) + f'    ; {t!r}'.replace('\x8f', '(c)')

    if not kana:
        for i, sid in enumerate(ids):
            lines.append(f'{sid:12} EQU {i}')
        lines.append(f'S_COUNT      EQU {len(ids)}')
        lines += cart_only([f'{sid:12} EQU {len(ids) + i}' for i, sid in enumerate(cart)])
        lines.append('')
    lines.append(f'{p}LANGTAB:     DW {p}STR_EN, {p}STR_DE, {p}STR_JA')
    lines += [f'{p}' + l if l.startswith('KANAF') else l for l in KN.inc_lines()]
    for li, lang in enumerate(LANGS):
        lines.append(f'{p}STR_{lang}:')
        for sid in ids:
            lines.append(f'        DW {p}{lang}_{sid}')
        lines += cart_only([f'        DW {p}{lang}_{sid}' for sid in cart])
    tails = shared_tails(kana) if AVGLV else {}
    for li, lang in enumerate(LANGS):
        for s in STRINGS:
            if apart(s):
                continue
            if (lang, s[0]) in tails:
                (hl, hid), off = tails[lang, s[0]]
                lines.append(f'{p}{lang}_{s[0]} EQU {p}{hl}_{hid} + {off}')
            else:
                lines.append(text_line(lang, li, s))
        lines += cart_only([text_line(lang, li, s) for s in CART_STRINGS])
    if kana:   # the kana table is drawn in the Latin layout: report strings much wider than the English one
        for s in STRINGS + CART_STRINGS:
            we, wk = width_px(s[1]), width_px(kana_text(s))
            if wk > we * 1.15 + 8:
                print(f'strings.py: kana {s[0]} {wk} px, English {we} px')
    open(path, 'w').write('\n'.join(lines) + '\n')


def compile_apart(path):
    """the strings that stand outside the language tables' file (apart): the same labels, for VRAM behind the loader of the
    data files (src/datload.asm). The kana file's tables point at them too; only their Japanese text is their own"""
    lines = ['; generated by tools/strings.py: the help line on TABLES.BIN (do not edit)', '']
    for s in filter(apart, STRINGS):
        for li, lang in enumerate(LANGS):
            lines.append(f'{lang}_{s[0]}: DB ' + ','.join(f'0x{v:02X}' for v in encode(s[1 + li]) + [0]) + f'    ; {s[1 + li]!r}')
            if lang != 'JA':
                lines.append(f'K_{lang}_{s[0]} EQU {lang}_{s[0]}')
        lines.append(f'K_JA_{s[0]}: DB ' + ','.join(f'0x{v:02X}' for v in encode(kana_text(s)) + [0]) + f'    ; {kana_text(s)!r}')
    open(path, 'w').write('\n'.join(lines) + '\n')


def width_px(t):
    """the drawn width (SCREEN 7 pixels) of a Latin/kana text"""
    w = 0
    for c in encode(t):
        w += 2 * (KN.width(c) if c >= KN.FIRST else FT.width(c)) + FT.GAP
    return w

# The status box (panel.asm DRAWSTAT): L_PW pixels wide (layout.py PW), the text from pixel 4, and it must end 4 pixels
# before the box's right edge, the margin SFIT keeps for the depth and the move. Up to 2026.3 revision 4 nothing
# checked this, and seven status lines ran into the edge, where the box cut them off (18 Dec 2026, calcsim #4413): in German
# "Kein erlaubter Zug", "Tipp: RETURN spielt ihn" and "Ergebnis gesichert", in English "Hint: RETURN plays it", in
# Japanese with the Kanji ROM ヒント:RETURNで指す, ステイルメイト and ディスクエラー. The build now stops on such a line.
STATUS_IDS = ('S_YOURMOVE', 'S_THINKING', 'S_BOOK', 'S_CHECK', 'S_MATE', 'S_STALE', 'S_DRAW', 'S_DRLIM', 'S_ILLEGAL',
              'S_HINTRET', 'S_PROMO', 'S_SAVING', 'S_SAVED', 'S_DWP', 'S_DNONE', 'S_DFULL', 'S_DERR', 'S_DNOF',
              'S_DBAD', 'S_LOADING', 'S_LOADED', 'S_SCSAVED', 'S_DNODRV')


def drawn_px(t):
    """the drawn width (SCREEN 7 pixels) of a text in any of the three scripts: a full-width character from the Kanji
    ROM is 24 pixels (text.asm widens its 16), a Latin glyph or a half-width kana 2 per art column and the gap"""
    w, b, i = 0, encode(t), 0
    while i < len(b):
        if b[i] == 0x1F:
            w, i = w + 24, i + 3
        else:
            w, i = w + 2 * (KN.width(b[i]) if b[i] >= KN.FIRST else FT.width(b[i])) + FT.GAP, i + 1
    return w


def check_level():
    """the panel's longest level line ("Lv 6  60 s avg." and the mute arrow) fits the panel; the overflows"""
    import layout
    s = next(s for s in STRINGS if s[0] == 'S_SEC')
    rows = [('EN', s[1]), ('DE', s[2]), ('JA', s[3]), ('JA kana', kana_text(s))]
    w = {n: drawn_px('Lv 6  60' + t + ' \x93') for n, t in rows}
    return [f'{n}: {v} px, the panel has {layout.PW - 4}' for n, v in w.items() if v > layout.PW - 4] if AVGLV else []


def check_status():
    """every status line, in every language and in both Japanese tables, fits the status box; the overflows"""
    import layout
    room = layout.PW - 4 - 4
    bad = []
    for s in STRINGS + CART_STRINGS:
        if s[0] not in STATUS_IDS:
            continue
        for name, t in (('EN', s[1]), ('DE', s[2]), ('JA', s[3]), ('JA kana', kana_text(s))):
            if drawn_px(t) > room:
                bad.append(f'{s[0]} {name} {t!r}: {drawn_px(t)} px, the status box has {room}')
    return bad


# The help page's title row (panel.asm HELP): S_H0 from pixel 16 (TINDENT), and the program's name line NAMEF in grey,
# ending at pixel 512 - 16 (its width rounded up to even). 2026.4 lengthened NAMEF by one character ("Xaver 1" to
# "Xaver II"), and in German "Tasten und Maus" then ran under the name; in English the two touched (calcsim #4440).
# The build now stops unless one Latin space (7 pixels) is left between them, in every language and both Japanese
# tables, and also when a help line S_H1-S_H9 runs past pixel 512 - 16 (none did; the widest, German S_H1, ends at
# 492). NAMEF is read from panel.asm, the only place it is defined.
HELP_X0 = 16
HELP_X1 = 512 - 16
HELP_GAP = 7
HELP_IDS = tuple(f'S_H{i}' for i in range(10))


def namef(path=os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src', 'panel.asm'), iv=XAVERIV, net=XNET):
    """NAMEF's text as the program draws it (94h, the en dash, as '–'): the network's (net) from RELEASE; panel.asm has the
    others, Xaver IV's (iv), AVGLV 1's, AVGLV 0's"""
    import re
    with open(path, encoding='utf-8') as f:
        lines = f.read().splitlines()
    found = []
    if net:
        return f'MSX – {NETREL} {NETENGINE}'            # (NAMEH: the help page's part of it)
    for line in lines:
        m = re.match(r'NAMEF:\s+DB\s+(.*?),\s*0\s*(;.*)?$', line)
        if m:
            out = ''
            for part in re.findall(r'"[^"]*"|[0-9A-Fa-f]+h', m.group(1)):
                out += part[1:-1] if part.startswith('"') else chr(int(part[:-1], 16)).replace('\x94', '–')
            found.append(out)
    if len(found) != 3:
        raise ValueError(f'{len(found)} NAMEF in {path}, 3 expected')
    return found[0 if iv else 1 if AVGLV else 2]


def check_help_title(name=None):
    """the help page's title S_H0 leaves HELP_GAP pixels before the name line, and every help line ends by HELP_X1, in
    every language and both Japanese tables; the overlaps"""
    name = namef() if name is None else name
    wn = drawn_px(name) + 1 & ~1
    bad = []
    for s in STRINGS:
        if s[0] not in HELP_IDS:
            continue
        for lang, t in (('EN', s[1]), ('DE', s[2]), ('JA', s[3]), ('JA kana', kana_text(s))):
            end = HELP_X0 + drawn_px(t)
            if s[0] == 'S_H0' and (HELP_X1 - wn) - end < HELP_GAP:
                bad.append(f'S_H0 {lang} {t!r}: {(HELP_X1 - wn) - end} px before {name!r} ({wn} px), {HELP_GAP} needed')
            elif end > HELP_X1:
                bad.append(f'{s[0]} {lang} {t!r}: ends at pixel {end}, the page at {HELP_X1}')
    # Xaver IV: the line on TABLES.BIN ends at HELP_X1 in the last line's row; S_H9 must stop HELP_GAP before it
    h9 = next(s for s in STRINGS if s[0] == 'S_H9')
    for s in STRINGS:
        if s[0].startswith('S_HT'):
            for lang, t, u in (('EN', s[1], h9[1]), ('DE', s[2], h9[2]), ('JA', s[3], h9[3]), ('JA kana', kana_text(s), kana_text(h9))):
                room = HELP_X1 - (drawn_px(t) + 1 & ~1) - HELP_X0 - drawn_px(u)
                if room < HELP_GAP:
                    bad.append(f'{s[0]} {lang} {t!r}: {room} px after {u!r}, {HELP_GAP} needed')
    return bad


def review_sheet(path):
    """the Japanese review sheet: every Japanese string with its context and limits, for a reviewer"""
    L = ['# CalcSim Chess MSX: Japanese UI strings, review sheet', '',
         'Status: machine-drafted, **not checked by a native speaker**. The reviewer',
         'marks each line OK or gives a better wording, with the reason. Constraints: JIS level 1 kanji only (the program',
         'reads glyphs from the machine\'s Kanji ROM); the panel line is at most 6 full-width characters, the menu bar items',
         'at most 6, the key block one line of about 20 full-width characters; half-width Latin letters and digits are',
         'allowed. Tone: friendly, short, polite form for prompts; the title-screen motto is self-ironic, as in English.', '',
         'The column "kana" is the half-width katakana version shown on machines without a Kanji ROM (all-katakana,',
         'words separated by spaces, as such text is written); it is reviewed the same way.', '',
         '| id | English (source) | Japanese (draft) | kana (draft) | context | review |', '|---|---|---|---|---|---|']
    for s in STRINGS + CART_STRINGS:
        if s[3] == s[1]:
            continue
        L.append(f'| {s[0]} | {s[1]} | {s[3]} | {kana_text(s)} | {s[4]} | |')
    L += ['', 'Generated by tools/strings.py from the same table the program is built from.']
    open(path, 'w').write('\n'.join(L).replace('\x8f', '©') + '\n')

if __name__ == '__main__':
    import sys
    over = check_status()
    if over:
        print('strings.py: status lines wider than the status box:\n  ' + '\n  '.join(over))
        sys.exit(1)
    over = check_help_title()
    if over:
        print('strings.py: the help page\'s title runs into the name line:\n  ' + '\n  '.join(over))
        sys.exit(1)
    over = check_level()
    if over:
        print('strings.py: the level line is wider than the panel:\n  ' + '\n  '.join(over))
        sys.exit(1)
    compile_inc(sys.argv[1])
    compile_inc(sys.argv[1].replace('strings.inc', 'strings-k.inc'), kana=True)
    compile_apart(sys.argv[1].replace('strings.inc', 'strings-x.inc'))
    if len(sys.argv) > 2:
        review_sheet(sys.argv[2])
