.------------------------------------------------------------------------------------------------
. BOOT: the cassette's first record. The hardware RESTART (Reference Manual p. 6-1) rewinds the
. rear deck, loads this record at 0000H and starts it at 0000H. It reads the program from the
. records that follow: each is one page, [page][256 bytes][check], the check making the sum of
. the 258 bytes 0; a record [0FFH][start low][start high] ends the load and starts the program.
. A record with a bad check is read again after a backspace (BSP), three times at most; then
. the screen shows TAPE ERROR and the processor halts (RUN tries again).
. Device addresses (RM Table 5-2): the tape unit 360 (octal), the CRT and keyboard 341.
. Tape status (RM p. 8-1): bit 0 deck ready, 2 read ready, 4 inter-record gap.
.------------------------------------------------------------------------------------------------
        ORG     0
BOOT    JMP     LDR             ; 0000H: also the 1 ms interrupt's address (the 2026 edition
        DB      0               ;        puts JMP TICK here once loaded)
LDR     LA      0360            ; the tape unit
        EX      ADR
        EX      DECK1           ; the rear deck: the one RESTART read
LDNEXT  LD      3               ; tries for this record
LDTRY   CALL    LDRDY
        EX      RBK             ; read the next record
        CALL    LDGET
        LHA                     ; the page (or 0FFH: the start record)
        LBA                     ; B: the sum
        CP      0FFH
        JTZ     LDSTART
        LL      0
LDPAGE  CALL    LDGET
        LMA
        ADB
        LBA
        LAL
        AD      1
        LLA
        JFZ     LDPAGE
        CALL    LDGET           ; the check
        ADB
        LCA                     ; C: 0 when the record is good
        CALL    LDEND
        LAC
        ORA
        JTZ     LDNEXT
        JMP     LDAGAIN         ; bad: back over the record and read it again
LDSTART CALL    LDGET
        LLA
        CALL    LDGET
        LHA
        CALL    LDEND
        LDH                     ; location 0 becomes a RETURN: a 1 ms interrupt taken before the
        LEL                     ; program installs its own handler (the 2026 edition) returns at once
        LH      0
        LL      0
        LA      007
        LMA
        LHD
        LLE
        PUSH                    ; H:L onto the PC stack, then RETURN = a jump to the start
        RET
. LDGET: the next character of the record into A (waits for read ready; a gap = a short record)
LDGET   INPUT
        LCA
        ND      4
        JFZ     LDGOT
        LAC
        ND      020             ; inter-record gap: the record ended early
        JTZ     LDGET
        JMP     LDBAD
LDGOT   EX      DATA
        INPUT
        EX      STATUS
        RET
. LDEND: wait for the gap after the record and for the deck to stand (deck ready)
LDEND   INPUT
        ND      020
        JTZ     LDEND
. LDRDY: wait until the deck reports ready (status bit 0).
LDRDY   INPUT
        ND      1
        JTZ     LDRDY
        RET
LDBAD   CALL    LDRDY           ; a short record counts as a bad check
LDAGAIN LAD
        SU      1
        LDA
        JTZ     LDFAIL
        EX      BSP
        CALL    LDEND
        JMP     LDTRY
LDFAIL  LA      0341            ; TAPE ERROR on the top line, then HALT
        EX      ADR
        LA      0
        EX      COM3
        LL      LO(LDMSG)
        LH      HI(LDMSG)
        LC      0
LDF1    LAC
        EX      COM2
LDF2    INPUT
        ND      1
        JTZ     LDF2
        LAM
        EX      WRITE
        LAL
        AD      1
        LLA
        LAC
        AD      1
        LCA
        CP      10
        JFZ     LDF1
        HALT
        JMP     LDR
LDMSG   DB      'TAPE ERROR'
BOOTEND EQU     *
        ASSERT  BOOTEND <= 100H,"the boot record fits in page 0"
