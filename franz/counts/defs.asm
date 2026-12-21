; defs.asm: the data layout the counted fragments assume (../DESIGN.md, sections 4 and 5). Addresses are examples;
; only their pages and alignments matter to a count.

; ---- the ply's frame: one direct page per ply; DP moves with the ply -------------------------------------------------
        SETDP 0
KEY     EQU $00         ; 4  Zobrist key
MG      EQU $04         ; 2  middle-game score, White's view
EG      EQU $06         ; 2  end-game score minus the middle game's
HMC     EQU $08         ; 1  half-moves since a capture or a pawn move
CASTL   EQU $09         ; 1  castling rights
EPSQ    EQU $0A         ; 1  e.p. square, $80 none
PHASE   EQU $0B         ; 1  0 to 24
CHILD   EQU $0C         ; 2  the child's frame (constant)
ALPHA   EQU $10         ; 2
BETA    EQU $12         ; 2
DEPTH   EQU $14         ; 1
NFLAGS  EQU $15         ; 1  node flags: in check, stages owed
MOVE    EQU $16         ; 2  the move made from this node: from, to
MFROM   EQU $16
MTO     EQU $17
MSLOT   EQU $18         ; 1  its piece
MCAP    EQU $19         ; 1  its victim, 0 none
LCUR    EQU $1A         ; 2  the list: next score
LEND    EQU $1C         ; 2  its end
KIL1    EQU $1E         ; 2
KIL2    EQU $20         ; 2
TTMOVE  EQU $22         ; 2
STAND   EQU $24         ; 2  static score
GFROM   EQU $30         ; generator: from
GSLOT   EQU $31
GATT    EQU $32         ; generator: 7 - attacker's kind
KSQ     EQU $33         ; the side's king
LEGAL   EQU $34
PHW     EQU $36         ; 2  phase weight as a fraction of 32768
SEET    EQU $38
SEEPT   EQU $3A         ; 2
SAVE    EQU $3C         ; 4  scratch of the MC6809 forms

; ---- fixed pages -----------------------------------------------------------------------------------------------------
BRD     EQU $0300       ; 0x88 board: 0 empty, $10-$1F White's slots, $20-$2F Black's, $80 off the board
PLIST   EQU $0400       ; square by slot, $80 when captured
KIND    EQU $0440       ; kind by slot (1 P, 2 N, 3 K, 5 B, 6 R, 7 Q)
MVV     EQU $0480       ; capture order score by the victim's slot
PPAGE   EQU $04C0       ; high byte of the piece's records by slot
SLOTPH  EQU $0500       ; phase weight by slot
CRM     EQU $0580       ; castling rights kept by a move from or to a square
SATK    EQU $0680       ; kinds that attack over a 0x88 difference (centre of a page)
DIRT    EQU $0780       ; step along the line of a 0x88 difference (centre of a page)
HISTP   EQU $0880       ; history page of the piece in hand (centre of a page)
NODES   EQU $0A00       ; 4
REC     EQU $2000       ; piece-square records, 512 bytes a piece: 4 * square: key, 4 * square + 32: mg, eg
RMG     EQU 32
REG     EQU 34
TTWIN   EQU $C000       ; the transposition table's 8 KB window
MMUTT   EQU $FFA6       ; its MMU register
ENEMY   EQU $20         ; colour bits, White to move
ZSIDE   EQU $5A3C
