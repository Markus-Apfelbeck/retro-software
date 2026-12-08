# Chess on the IBM 5100, 5110 and 5120: a search for historical programs

Search date: 8 December 2026. Scope: any chess (or other board-game) program written for, or distributed for, the
IBM 5100 (1975), 5110 (1978) or 5120 (1980), in BASIC, APL or PALM machine code.

## Verdict

**No chess program for the IBM 5100, 5110 or 5120 is documented in any IBM source that was examined, and no listing
or tape of one is known to survive.** IBM's catalogues and libraries for these machines are entirely business,
scientific and educational. The only contemporary trace of a chess program connected with the 5100 is a third-party,
machine-independent BASIC book (Scientific Research Instruments, *BASIC Software Library, Volume VII*, 1977) that a
modern game database lists with an "IBM 5100" platform; the book itself names no machine, and its listing is written
in a BASIC dialect the 5100 does not accept without porting (details below). A 5100 owner interviewed in early 1977
had checkers among some 30 games and said he would *like* to add chess, which points the same way: there was no
chess program for the machine to obtain at the time.

The board games that are documented on these machines are checkers (the 1977 interview), Mastermind in APL (a
German IBM APL games listing, see below) and the "eight queens" style puzzles common in APL teaching. None of them
is a chess-playing program.

Consequence for the lane: there is nothing to recover as a tape. The new programs (5100 BASIC, APL, and PALM) are
original work of 2026 and are labelled so.

## Sources examined, with findings

### IBM program catalogues and libraries

| Source | Form number / identifier | Finding |
|---|---|---|
| IBM 5110/5120 Computing Systems Bibliography, 2nd ed., Sep 1980 | GH30-0232-1 (56 pp., OCR of the archive copy) | Lists every IBM publication and program product for the 5110/5120: business, statistics, mathematics, education (training courses), customer support. No game, no chess. |
| IBM 5120 software, Oct 1985, part 1 (titles) and part 2 (prices), and the 1985 notice update | IBM 5120 software catalogue (voidstar78 docs collection, PDFs_5120) | Program products (5799/5798/5735/5738 numbers). Only "education" hits are administrative packages (EPIC SOCRATES EDUCATION, 5735-E91; EDUCATIONAL FUND-RAISING, 5798-RNY). No game, no chess. |
| Datapro reports on the 5100, 5110 and 5120, 1975-1982 | M11-491-20 (7510, 7601, 7608, 7705, 7903), M11-491-25 (7805, 7903, 8004), M11-491-20 (8004, 8204) | The 5100 libraries are the three IBM "problem solver" libraries (business analysis, mathematics, statistics), in APL and BASIC on tape cartridges. Zero matches for "game", "chess" or "recreation" in all ten reports. |
| IBM 5100 BASIC and APL computer-aided instruction courses (German) | SR12-8037-0, SN12-0490, SR12-8036-1 | Teaching material; no games. |
| IBM 5100 "Statik" demonstration programs (German) | ZM12-1045-0 | Structural engineering demonstrations; no games. |
| "APL-Spiele" (German, 3 pp., archive `reference/manuals/5100/aplspiele.pdf`) | no form number | A listing of a Mastermind game in German-keyword APL ("Mit wievielen Ziffern willst Du spielen"). A board game, but not chess. |

### Magazines and newsletters, 1975-1985

| Source | Finding |
|---|---|
| *Personal Computing*, Jan/Feb 1977, p. 34: "What Your Wife Doesn't Know ...", an interview with an owner of a 32K APL and BASIC 5100 | An IBM 5100 owner (32K, APL and BASIC). He bought it "to play games", has "30 to 35 games" including "a very sophisticated Star Trek", blackjack, hangman, biorhythms and "checkers"; "One or two I got from IBM". On chess: "I'm going to put in backgammon. I'd like to put in chess also." This is the strongest contemporary evidence on the question: an active 5100 game collector had no chess program at the end of 1976. |
| *BYTE*, Aug 1977, Scientific Research advertisement | Announces that "a 12K chess game, in Basic, will also be released" for the machine-independent *BASIC Software Library*; the advertisement names no IBM machine. |
| Scientific Research Instruments, *BASIC Software Library, Volume VII: Professional Programs*, R. W. Brown, 1st printing Sep 1977 (book; copy at colorcomputerarchive.com, `Documents/Books/Basic Software Library/`, SHA-1 418f818aac22298aba57028225d272a7f8b15523, 114 pp.) | The chess program, book p. 1105 ff.: "written in Basic and should run in most extended Basics with little or no modification in systems with 12K of free memory"; "plays a beginner's game"; "requires 3 minutes for the first move"; no castling, no en passant; a known bug in check detection (lines 3355, 4330, 5140, 5170). The listing uses double-quoted strings, `MID$` and `V(9,150)`. **5100 BASIC (SA21-9217-3) has no `MID$` (it has `STR(X$,y,z)`), quotes strings with apostrophes, and limits names to one letter plus one digit**, so the listing does not run on a 5100 as printed. The book names no computer. The library is marked "reproduction ... strictly forbidden" (Scientific Research Instruments, copyright 1977): it is third-party material and would need permission before any reuse. |
| MobyGames entry for the same volume (game id 170842) | According to the search engine's summary, the entry lists 1977 releases for Sol-20, Altair 8800, Poly-88, SWTPC 6800, **IBM 5100**, mainframe and CP/M. The page refuses automated reading (HTTP 403), so the basis of the IBM 5100 attribution could not be checked. The volume I entry (game id 112789) also carries the IBM 5100 platform. The most likely reading is that the database files the machine-independent books under every machine the publisher's advertisements named. A hand check is listed below. |
| *Creative Computing* (Nov/Dec 1976, May 1979), *Kilobaud* (Feb and Oct 1977), *Interface Age* (1979-1981), *CHIP* (1980-1981), *Computerworld* (1975-1982 issues in the archive), *PC Magazine* Nov 1983, *PC World* Oct 1983, *Think* (IBM) 1975-1978, *BYTE* 1975-1982 issues in the archive | Searched full text for chess/Schach/checkers/othello/backgammon near "5100", "5110" or "5120". Chess hits concern other machines (SPOC for the IBM PC, 1983; Microchess; Sargon) or general articles. No 51xx chess program. |
| CORE (National Association of Owners and Operators of Small IBM Computers) newsletter, Sep 1982, and the PC51 material (1984) | Hardware (disk) and business-software news for 5110/5120 owners. No games. |

### APL conference proceedings and newsletters

| Source | Finding |
|---|---|
| *APL Quote Quad: The Early Years* (SHARE APL\360 newsletter reprints, 1969 ff.) | A 1969 item draws a chess **board** with an outer product (`CHESSBD`); no chess-playing program. |
| *Vector* (British APL Association) 1-4 (1985) and 6-2 (1989) | Chess mentioned only in passing; no 51xx program. |
| Chess Programming Wiki, list of historic programs | One APL chess program is recorded: "The Fox" by Charles Wilkes (a tournament entry on a mainframe APL system); nothing ties it to the 5100. |

### Collections

| Source | Finding |
|---|---|
| Computer History Museum catalogue (computerhistory.org) | IBM 5100 hardware, brochures, reference cards, and "APL Plot Programs for the IBM 5100/5102" (1977). The chess holdings centre on Microchess (8080, TRS-80) and other microcomputer programs. No 51xx chess. |
| softwarepreservation.org (CHM), APL section | IBM 5100 APL manuals; no 5100 game software. |
| bitsavers.org, `pdf/ibm/5100`, `pdf/ibm/5110`, `pdf/ibm/5120` | Manuals and maintenance documents (mirrored in the archive). No program listings of games. |
| The project's IBM 5100 source archive (869 files: manuals, catalogues, literature, the voidstar78 docs collection) | As above. The voidstar78 collection holds a 2025 PALM side-scroller demonstration and its design notes, a modern work. |
| Retro forums (vcfed.org, retrocomputingforum.com, cctalk) | Modern 5100/5110 work: a PALM side-scroller (2025), a SPACEWAR port shown by a collector, emulator projects. No historical chess. |

## Open checks (hand fetch)

These pages refuse automated reading; one look by a person settles them:

1. https://www.mobygames.com/game/170842/basic-software-library-volume-vii-professional-programs/ (platform list and
   the "IBM 5100" release entry: does it cite a 5100 tape or advertisement?)
2. https://www.mobygames.com/game/170842/basic-software-library-volume-vii-professional-programs/releases/
3. https://www.mobygames.com/platform/ibm-5100/ (the full 5100 list)

Even if MobyGames cites a Scientific Research advertisement offering the library "for the IBM 5100", the program on
such a tape would be the generic listing above, ported by the publisher; no copy of such a tape is known.

## How the search was run

- Full-text search (pdftotext text layers and the archive's OCR text) of every document in the archive for chess,
  Schach, checkers, draughts, othello, reversi, backgammon, mastermind, tic-tac-toe and nim, then a proximity filter
  for "5100", "5110" and "5120" within 1,500 characters.
- New OCR (tesseract, 200 dpi) of the image-only catalogues: GH30-0232-1, the 1985 5120 software catalogue (3 parts),
  the 1982 CORE newsletter, the PC51 manual, the APL games listing.
- Web searches (extended mode) for IBM 5100/5110/5120 chess, games, user groups and newsletters, APL chess listings
  in Quote Quad and APL conference proceedings, and the CHM chess and software collections.
- Every acquisition was documentation only (one book PDF, recorded above with its SHA-1). No software was fetched.
