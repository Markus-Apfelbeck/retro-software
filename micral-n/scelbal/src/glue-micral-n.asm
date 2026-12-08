* ---------------------------------------------------------------------------------------
* PROJECT GLUE FOR THE R2E MICRAL N - NOT PART OF SCELBAL
* (c) 2026 the calcsim project, MIT licence (see LICENSE)
*
* SCELBAL leaves its console, SAVE, LOAD and user-function routines to the user
* (S 11-1 to 11-6) and left page 00 free for them (S 11-6). This page supplies them for the
* Micral N:
*  - the console is the TTY coupler as the MIC 01 monitor wires it: input group 0,
*    channel 0 data, channel 1 status (bit 0 input ready, bit 7 output ready), output 8
*    (Micral N manual p. 80; 8008 Basic machine contract 3.1); the teleprinter on it is
*    an ASR-33 class set with a paper-tape reader and punch;
*  - SAVE punches, and LOAD reads, the user program buffer and its end pointer (S 11-5,
*    11-6) in Scelbi's hexadecimal paper-tape format (Update 01, pp. 2-3): ':', count,
*    address, type 00, data, checksum; a count of 00 ends the file; no parity bit;
*  - a user function (UDF) without a routine of its own ends in the core's FA error
*    (FAERR, 07 172): a project choice, the book leaves the routine to the user.
* Console rules (S 11-1): only A and B change, at most two stack levels. The output
* routine leaves the character in A.
* ---------------------------------------------------------------------------------------
         ORG 0
* power on: the work of the SCR command (11 012, S 12-26), which then enters the executive at
* 10 266 and prints READY. The book asks for SCR first (S 14-1); the Strings Supplement's pointers
* are set only by it, and a string stored before them would land in page 00.
         JMP 04412B            11 012
* (no restart slot is used: the code follows at 00 003)
* one character from the line, 7 bits, no echo (A only)
GETC     LAI 1                 status channel
         INP 0
         RRC                   bit 0: input ready
         JFC GETC
         XRA                   data channel
         INP 0
         RET
* console input (CINPUT, 03 221, jumps here): mark bit 8 (S 11-1), echo, return
USRIN    CAL GETC
         ORI 200B
*        falls through into the output routine: the echo
* console output (ECHO, 03 213, calls here): the character in A; only B changes
USROUT   LBA
TTYOW    LAI 1
         INP 0
         NDA                   bit 7: output ready
         JFS TTYOW
         LAB
         OUT 10B
         RET
*
* one hex digit from the line (the tape) as a nibble
GNIB     CAL GETC
         SUI 60B
         CPI 12B
         RTC
         SUI 7
         RET
* two hex digits from the line into A, summed into C; Z when the sum is zero
GHEX     CAL GNIB
         RLC
         RLC
         RLC
         RLC
         LDA
         CAL GNIB
         ADD
*        falls through: the checksum
* checksum: A added into C; A and D keep the byte (Z when the sum is zero)
SUM      LDA
         ADC
         LCA
         LAD
         RET
* two hex digits of A to the line, summed into the checksum C (B, D change)
HEX      CAL SUM
         RRC
         RRC
         RRC
         RRC
         CAL NIB
         LAD
NIB      NDI 17B
         ADI 60B               '0'
         CPI 72B
         JTC USROUT
         ADI 7                 'A' - '9' - 1
         JMP USROUT
* one block: E bytes from H,L (E = 0: the end-of-file block); C is 0 before and after
BLOCK    LAI 72B               ':'
         CAL USROUT
         LAE
         CAL HEX
         LAH
         CAL HEX
         LAL
         CAL HEX
         XRA                   type 00
         CAL HEX
BLK1     DCE
         JTS BLKEND
         LAM
         CAL HEX
         INL
         JFZ BLK1
         INH
         JMP BLK1
BLKEND   XRA                   checksum: minus the sum
         SUC
         CAL HEX
         LAI 15B               CR, LF
         CAL USROUT
         LAI 12B
         JMP USROUT
*
* SAVE (11 104 jumps here): blocks of 16 from 33 000 until past the end pointer at
* 26 364 (page) and 26 365 (S 11-5), then the pointer itself, then the end of file.
* The punch is switched on by hand before SAVE; SCELBAL's READY message begins with
* DC4 (01 353), which switches an ASR-33's punch off where the set has that option.
SAVE     LHI 33B
         LLI 0
         LCL                   the checksum starts at 0
SAV1     LEI 20B
         CAL BLOCK
         LDH                   D,E: the next address
         LEL
         LHI 26B
         LLI 365B
         LAM                   the end pointer minus D,E: a borrow when past it
         SUE
         DCL
         LAM
         SBD
         JTC SAV3
         LHD
         LLE
         JMP SAV1
SAV3     LEI 2                 H,L is 26 364 already: the pointer, 2 bytes
         CAL BLOCK
         INE                   E is 377 after a block: count 00, the end of file
         CAL BLOCK
         JMP EXEC              (S 11-6)
*
* LOAD (11 122 jumps here): the reader is started by hand; blocks go into memory up to
* the end-of-file block, whose line is read to its LF; then DC3 stops the reader (the
* ASR-33's automatic reader control, where the set has it). A block whose checksum does
* not come to zero ends in the error TE (tape error: this glue's code).
LOAD     LCI 0                 the checksum starts at 0 (a good block leaves 0)
LOAD1    CAL GETC
         CPI 72B               ':'
         JFZ LOAD1
         CAL GHEX
         LEA                   count
         CAL GHEX
         LHA                   address
         CAL GHEX
         LLA
         CAL GHEX              type
         LAE
         NDA
         JTZ LOAD4             count 00: end of file
LOAD2    CAL GHEX
         LMA
         INL                   a block never crosses a page (SAVE's are 16 from 33 000)
         DCE
         JFZ LOAD2
         CAL GHEX              checksum
         JTZ LOAD1
         LAI 23B               DC3: reader off
         CAL USROUT
         LHI 26B               no line number after the message (the core's
         LLI 340B              ERROR adds AT LINE n when 26 340 is not 0)
         LMI 0
         LAI 324B              'T'
         LCI 305B              'E'
         JMP ERROR
LOAD4    CAL GETC              the rest of the end-of-file line
         CPI 12B
         JFZ LOAD4
         LAI 23B               DC3: reader off
         CAL USROUT
         JMP EXEC              (S 11-6)
