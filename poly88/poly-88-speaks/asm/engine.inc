; ---- 2. convert: norm -> phon (the NRL rules; in 2026 the dictionary, stress, single consonants) --
; phon: phoneme numbers 0-40 (NRL's IY ... WH), 41 a word gap, 42-45 the pauses , . ? -, 46 a stress
; mark (the next vowel is stressed), 80H+n the n-th word starts, FFH the end.
convert:
        LXI H,norm+1
        SHLD cur
        LXI H,phon
        SHLD op
        SHLD wstart
        XRA A
        STA ntok
        MVI A,1
        STA stressd
cvloop: LHLD cur
        MOV A,M
        ORA A
        JZ cvend
        CPI ' '
        JZ cvrule
        DCX H
        MOV A,M
        CPI ' '
        JNZ cvrule
        INX H                   ; a token starts here
        MOV A,M
        CALL alnum
        JC cvword
        LDA ntok                ; punctuation joins the word before it
        ORA A
        JNZ cvrule
cvword: LDA ntok                ; its word mark, and where it starts (for the screen)
        CPI 64
        JNC cvrule
        MOV C,A
        ORI WORD
        CALL opush
        MOV L,C
        MVI H,0
        DAD H
        LXI D,toks
        DAD D
        XCHG
        LHLD cur
        XCHG
        MOV M,E
        INX H
        MOV M,D
        MOV A,C
        INR A
        STA ntok
        LHLD op
        SHLD wstart
        MVI A,1
        STA stressd
        LDA mode
        ORA A
        JZ cvrule
        CALL dlook              ; 2026: the dictionary
        JC cvrule
        JMP cvloop
cvrule: CALL rules
        JMP cvloop
cvend:  MVI A,ENDB
        JMP opush

; A a letter or digit: carry set
alnum:  CPI '0'
        CMC
        RNC
        CPI '9'+1
        RC
        CPI 'A'
        CMC
        RNC
        CPI 'Z'+1
        RET

; the token at cur in the dictionary? Its entry to phon, cur past it (carry clear); else carry set,
; and in 2026 a word with a letter gets its stress from the rules (stressd 0)
dlook:  LHLD cur                ; the token's length
        MVI B,0
dlen:   MOV A,M
        CPI ' '
        JZ dlen2
        ORA A
        JZ dlen2
        INX H
        INR B
        JMP dlen
dlen2:  MOV A,B
        STA tlen
        LXI H,dict
dent:   MOV A,M                 ; an entry: length, letters, phonemes, FFH; 0 ends the list
        ORA A
        JZ dsuf
        CMP B
        JNZ dskip
        INX H
        XCHG
        LHLD cur
        XCHG                    ; DE the token, HL the entry's letters
        MOV C,B
dcmp:   LDAX D
        CMP M
        JNZ dnext
        INX D
        INX H
        DCR C
        JNZ dcmp
        XCHG                    ; a hit: cur past the token
        SHLD cur
        XCHG
dcopy:  MOV A,M
        CPI ENDB
        JZ dhit
        PUSH H
        CALL opush
        POP H
        INX H
        JMP dcopy
dhit:   ORA A
        RET
dnext:  MOV A,M                 ; to the entry's end
        INX H
        CPI ENDB
        JNZ dnext
        JMP dent
dskip:  INX H                   ; the length, then on to FFH
        JMP dnext
; the suffix step (iteration 3): the word's inflected form, tried in this order (src/engine.ts lookup)
dsuf:   LHLD cur
        LDA tlen
        MOV E,A
        MVI D,0
        DAD D
        DCX H
        SHLD tend               ; the last letter
        LDA tlen
        CPI 5
        JC dsS                  ; under 5 letters: only a plain -s
        MOV A,M
        CPI 'S'
        JZ dsI
        CPI 'D'
        JNZ dsING
dsI:    DCX H                   ; -ies / -ied: the word in -y
        MOV A,M
        CPI 'E'
        JNZ dsING
        DCX H
        MOV A,M
        CPI 'I'
        JNZ dsING
        LDA tlen
        SUI 3
        MOV B,A
        MVI C,'Y'
        CALL dtry
        JC dsING
        LHLD tend
        MOV A,M
        CPI 'S'
        MVI A,28                ; Z
        JZ dsone
        MVI A,20                ; D
dsone:  CALL opush
        JMP dsdone
dsING:  LDA tlen                ; -ing: the word, or the word in -e
        CPI 6
        JC dsED
        LHLD tend
        MOV A,M
        CPI 'G'
        JNZ dsED
        DCX H
        MOV A,M
        CPI 'N'
        JNZ dsED
        DCX H
        MOV A,M
        CPI 'I'
        JNZ dsED
        LDA tlen
        SUI 3
        MOV B,A
        MVI C,0
        CALL dtry
        JNC dsIN2
        LDA tlen
        SUI 3
        MOV B,A
        MVI C,'E'
        CALL dtry
        JC dsED
dsIN2:  MVI A,1                 ; IH NX
        CALL opush
        MVI A,36
        JMP dsone
dsED:   LHLD tend               ; -ed: the word, or the word in -e
        MOV A,M
        CPI 'D'
        JNZ dsES
        DCX H
        MOV A,M
        CPI 'E'
        JNZ dsES
        LDA tlen
        SUI 2
        MOV B,A
        MVI C,0
        CALL dtry
        JNC dsD
        LDA tlen
        DCR A
        MOV B,A
        MVI C,0
        CALL dtry
        JC dsES
dsD:    LDA dlast               ; T or D: IH D; a voiceless sound or S, SH, CH: T; else D
        CPI 19
        JZ dsID
        CPI 20
        JZ dsID
        CALL voicel
        JZ dsT
        CPI 27
        JZ dsT
        CPI 29
        JZ dsT
        CPI 32
        JZ dsT
        MVI A,20
        JMP dsone
dsT:    MVI A,19
        JMP dsone
dsID:   MVI A,1
        CALL opush
        MVI A,20
        JMP dsone
dsES:   LHLD tend               ; -es after s, x, z, ch or sh
        MOV A,M
        CPI 'S'
        JNZ dsmiss
        DCX H
        MOV A,M
        CPI 'E'
        JNZ dsS
        DCX H
        MOV A,M
        CPI 'S'
        JZ dsES2
        CPI 'X'
        JZ dsES2
        CPI 'Z'
        JZ dsES2
        CPI 'H'
        JNZ dsS
        DCX H
        MOV A,M
        CPI 'C'
        JZ dsES2
        CPI 'S'
        JNZ dsS
dsES2:  LDA tlen
        SUI 2
        MOV B,A
        MVI C,0
        CALL dtry
        JC dsS
        JMP dsIZ
dsS:    LDA tlen                ; a plain -s, not -ss
        CPI 4
        JC dsmiss
        LHLD tend
        MOV A,M
        CPI 'S'
        JNZ dsmiss
        DCX H
        MOV A,M
        CPI 'S'
        JZ dsmiss
        LDA tlen
        DCR A
        MOV B,A
        MVI C,0
        CALL dtry
        JC dsmiss
        LDA dlast               ; a sibilant: IH Z; a voiceless sound: S; else Z
        CPI 27
        JC dsS1
        CPI 31
        JC dsIZ                 ; S Z SH ZH (27-30)
        CPI 32
        JZ dsIZ
        CPI 33
        JZ dsIZ
dsS1:   CALL voicel
        MVI A,27
        JZ dsone
        MVI A,28
        JMP dsone
dsIZ:   MVI A,1
        CALL opush
        MVI A,28
        JMP dsone
dsdone: LHLD cur                ; a hit: cur past the token
        LDA tlen
        MOV E,A
        MVI D,0
        DAD D
        SHLD cur
        ORA A
        RET
dsmiss: JMP dmiss

; Z set when A is a voiceless sound (P T K F TH: 17 19 21 23 25)
voicel: CPI 17
        RZ
        CPI 19
        RZ
        CPI 21
        RZ
        CPI 23
        RZ
        CPI 25
        RET

; the stem of B letters at cur, and C (a letter, or 0) after them, in the dictionary: its phonemes to
; phon (dlast the last), carry clear; else carry set
dtry:   LHLD cur
        XCHG
        CALL dfind
        RC
dput:   MOV A,M
        CPI ENDB
        JZ dputx
        CPI STRESS
        JZ dput1
        STA dlast
dput1:  PUSH H
        CALL opush
        POP H
        INX H
        JMP dput
dputx:  ORA A
        RET

; DE the letters, B their count, C an extra last letter (0 for none): HL the entry's phonemes, carry
; clear; or carry set
dfind:  XCHG
        SHLD dfkey
        MOV A,B
        STA dfn
        MOV A,C
        STA dfx
        ORA A
        MOV A,B
        JZ dfl
        INR A
dfl:    STA dflen
        LXI H,dict
dfent:  MOV A,M
        ORA A
        JZ dfmiss
        MOV B,A
        INX H
        LDA dflen
        CMP B
        JNZ dfskip
        XCHG
        LHLD dfkey
        LDA dfn
        MOV C,A
dfc:    LDAX D
        CMP M
        JNZ dfno
        INX D
        INX H
        DCR C
        JNZ dfc
        LDA dfx
        ORA A
        JZ dfhit
        MOV C,A
        LDAX D
        CMP C
        JNZ dfno
        INX D
dfhit:  XCHG
        ORA A
        RET
dfno:   XCHG
dfskip: MOV A,M
        INX H
        CPI ENDB
        JNZ dfskip
        JMP dfent
dfmiss: STC
        RET

dmiss:  LHLD cur                ; a word with a letter takes its stress from the rules
        MVI C,1
dml:    MOV A,M
        CPI ' '
        JZ dmx
        CPI 'A'
        JC dmn
        CPI 'Z'+1
        JNC dmn
        MVI C,0
dmn:    INX H
        JMP dml
dmx:    MOV A,C
        STA stressd
        STC
        RET

; one rule at cur: the first of the character's rules whose match and contexts hold; its output to
; phon, cur past its match. No rule: cur on by one.
rules:  LHLD cur
        MOV A,M
        SUI ' '
        JC rnone
        CPI 40h
        JNC rnone
        ADD A
        MOV E,A
        MVI D,0
        LXI H,ridx
        DAD D
        MOV E,M
        INX H
        MOV D,M
        MOV A,D
        ORA E
        JZ rnone
        XCHG                    ; HL the character's rules
rtry:   MOV A,M                 ; a rule: match length, match, left length, left (reversed),
        ORA A                   ; right length, right, output length, output; 0 ends
        JZ rnone
        SHLD rp
        CALL rtest
        JNC rhit
        LHLD rp                 ; to the next rule
        MOV A,M
        INX H
        CALL rskip              ; the match
        MOV A,M
        INX H
        CALL rskip              ; the left
        MOV A,M
        INX H
        CALL rskip              ; the right
        MOV A,M
        INX H
        CALL rskip              ; the output
        JMP rtry
rskip:  MOV E,A
        MVI D,0
        DAD D
        RET
rnone:  LHLD cur
        INX H
        SHLD cur
        RET
rhit:   ; HL at the output length
        MOV B,M
        INX H
        MOV A,B
        ORA A
        JZ rhit2
rho:    MOV A,M
        PUSH H
        PUSH B
        CALL emit
        POP B
        POP H
        INX H
        DCR B
        JNZ rho
rhit2:  LHLD cur
        LDA mlen
        MOV E,A
        MVI D,0
        DAD D
        SHLD cur
        RET

; the rule at rp: carry clear when it applies (HL then at its output length)
rtest:  LHLD rp
        MOV B,M                 ; the match
        MOV A,B
        STA mlen
        INX H
        XCHG
        LHLD cur
        XCHG
rtm:    LDAX D
        CMP M
        STC
        RNZ
        INX D
        INX H
        DCR B
        JNZ rtm
        ; the left context, leftward from cur
        MOV B,M
        INX H
        XCHG
        LHLD cur
        SHLD pp
        XCHG
        MOV A,B
        ORA A
        JZ rtr
rtl:    MOV A,M
        PUSH H
        PUSH B
        CALL litem
        POP B
        POP H
        RC
        INX H
        DCR B
        JNZ rtl
rtr:    ; the right context, rightward from the match's end
        MOV B,M
        INX H
        PUSH H
        LHLD cur
        LDA mlen
        MOV E,A
        MVI D,0
        DAD D
        SHLD pp
        POP H
        MOV A,B
        ORA A
        RZ                      ; (carry clear from ORA)
rtrl:   MOV A,M
        PUSH H
        PUSH B
        CALL ritem
        POP B
        POP H
        RC
        INX H
        DCR B
        JNZ rtrl
        ORA A
        RET

; the character classes: cls[c] bit 0 vowel (AEIOUY), 1 consonant, 2 voiced (BDVGJLMNRWZ), 3 front
; (EIY), 4 sibilant (SCGZXJ), 5 the consonants before a long U (TSRDLZNJ)
clsof:  CPI 80h
        JNC cls0
        PUSH H
        MOV E,A
        MVI D,0
        LXI H,ctab
        DAD D
        MOV A,M
        POP H
        RET
cls0:   XRA A
        RET

; one left item A at pp (the character before it is at pp-1): pp moves left; carry set: no match
litem:  MOV C,A
        LHLD pp
        DCX H
        MOV A,M                 ; the character before
        MOV B,A
        MOV A,C
        CPI '#'
        JZ lvow
        CPI '*'
        JZ lcons1
        CPI '='
        JZ lvow2
        CPI ':'
        JZ lcons0
        CPI '^'
        JZ lc1
        CPI '.'
        JZ lvoi
        CPI '+'
        JZ lfro
        CPI '&'
        JZ lsib
        CPI '@'
        JZ lat
        MOV A,B                 ; a character
        CMP C
        STC
        RNZ
        SHLD pp
        ORA A
        RET
lvow:   MOV A,B                 ; one or more vowels
        CALL clsof
        RAR
        CMC
        RC
lvowl:  DCX H
        MOV A,M
        CALL clsof
        RAR
        JC lvowl
        INX H
        SHLD pp
        ORA A
        RET
lvow2:  MVI C,0                 ; two or more vowels
        INX H
lv2l:   DCX H
        MOV A,M
        CALL clsof
        RAR
        JNC lv2x
        INR C
        JMP lv2l
lv2x:   INX H
        MOV A,C
        CPI 2
        RC
        SHLD pp
        ORA A
        RET
lcons1: MOV A,B                 ; one or more consonants
        CALL clsof
        ANI 2
        STC
        RZ
lcons0: INX H                   ; zero or more consonants
lc0l:   DCX H
        MOV A,M
        CALL clsof
        ANI 2
        JNZ lc0l
        INX H
        SHLD pp
        ORA A
        RET
lc1:    MVI C,2                 ; one consonant
        JMP lbit
lvoi:   MVI C,4
        JMP lbit
lfro:   MVI C,8
lbit:   MOV A,B
        CALL clsof
        ANA C
        STC
        RZ
        SHLD pp
        ORA A
        RET
lsib:   MOV A,B                 ; S C G Z X J, or CH, SH
        CPI 'H'
        JNZ lsib1
        DCX H
        MOV A,M
        CPI 'C'
        JZ lok
        CPI 'S'
        JZ lok
        INX H
lsib1:  MVI C,16
        JMP lbit
lat:    MOV A,B                 ; T S R D L Z N J, or TH, CH, SH
        CPI 'H'
        JNZ lat1
        DCX H
        MOV A,M
        CPI 'T'
        JZ lok
        CPI 'C'
        JZ lok
        CPI 'S'
        JZ lok
        INX H
lat1:   MVI C,32
        JMP lbit
lok:    SHLD pp
        ORA A
        RET

; one right item A at pp: pp moves right; carry set: no match
ritem:  MOV C,A
        LHLD pp
        MOV A,M
        MOV B,A
        MOV A,C
        CPI '#'
        JZ rvow
        CPI '='
        JZ rvow2
        CPI ':'
        JZ rcons0
        CPI '^'
        JZ rc1
        CPI '.'
        JZ rvoi
        CPI '+'
        JZ rfro
        CPI '%'
        JZ rsuf
        CPI '&'
        JZ rsib
        CPI '@'
        JZ rat
        MOV A,B
        CMP C
        STC
        RNZ
        INX H
        SHLD pp
        ORA A
        RET
rvow:   MOV A,B
        CALL clsof
        RAR
        CMC
        RC
rvowl:  INX H
        MOV A,M
        CALL clsof
        RAR
        JC rvowl
        SHLD pp
        ORA A
        RET
rvow2:  MVI C,0
rv2l:   MOV A,M
        CALL clsof
        RAR
        JNC rv2x
        INR C
        INX H
        JMP rv2l
rv2x:   MOV A,C
        CPI 2
        RC
        SHLD pp
        ORA A
        RET
rcons0: MOV A,M
        CALL clsof
        ANI 2
        JZ rc0x
        INX H
        JMP rcons0
rc0x:   SHLD pp
        ORA A
        RET
rc1:    MVI C,2
        JMP rbit
rvoi:   MVI C,4
        JMP rbit
rfro:   MVI C,8
rbit:   MOV A,B
        CALL clsof
        ANA C
        STC
        RZ
        INX H
        SHLD pp
        ORA A
        RET
rsib:   MOV A,B
        CPI 'C'
        JZ rsh
        CPI 'S'
        JZ rsh
        JMP rsib1
rsh:    INX H
        MOV A,M
        CPI 'H'
        JZ rok
        DCX H
rsib1:  MVI C,16
        JMP rbit
rat:    MOV A,B
        CPI 'T'
        JZ rath
        CPI 'C'
        JZ rath
        CPI 'S'
        JZ rath
        JMP rat1
rath:   INX H
        MOV A,M
        CPI 'H'
        JZ rok
        DCX H
rat1:   MVI C,32
        JMP rbit
rok:    INX H
        SHLD pp
        ORA A
        RET
; the suffixes ING ELY ER ES ED E, in this order
rsuf:   LXI D,suffix
rsfl:   LDAX D
        ORA A
        STC
        RZ
        PUSH H
rsfc:   LDAX D
        ORA A
        JZ rsfok
        CMP M
        JNZ rsfno
        INX D
        INX H
        JMP rsfc
rsfok:  POP D                   ; HL past the suffix
        SHLD pp
        ORA A
        RET
rsfno:  POP H
rsfn2:  LDAX D                  ; to the next suffix
        INX D
        ORA A
        JNZ rsfn2
        JMP rsfl
suffix: DB "ING",0,"ELY",0,"ER",0,"ES",0,"ED",0,"E",0,0

; A to phon; in 2026 a consonant equal to the one before it in the word is dropped, and the first
; vowel of a rule word gets a stress mark
emit:   MOV B,A
        LDA mode
        ORA A
        JZ emitx
        MOV A,B
        CPI VLAST+1
        JC emv
        CPI GAP
        JNC emitx
        LHLD wstart             ; a consonant: the same as the last in this word?
        XCHG
        LHLD op
        MOV A,L
        CMP E
        JNZ emc
        MOV A,H
        CMP D
        JZ emitx
emc:    DCX H
        MOV A,M
        CMP B
        RZ
        JMP emitx
emv:    LDA stressd
        ORA A
        JNZ emitx
        MVI A,1
        STA stressd
        MVI A,STRESS
        CALL opush
emitx:  MOV A,B
opush:  LHLD op
        MOV M,A
        INX H
        SHLD op
        RET

; ---- 3. the voices: phon -> cues (kind, value): 0 a phoneme byte, 1 a clock, 2 a word; FFH ends ----
cpush:  LHLD cq                 ; A kind, B value
        MOV M,A
        INX H
        MOV M,B
        INX H
        SHLD cq
        RET
cph:    MOV B,A                 ; a phoneme byte
        XRA A
        JMP cpush

; the phoneme before (A = -1) or after (A = +1) the one at HL, word and stress marks skipped; FEH for none
nbr:    PUSH H
        MOV E,A
        MVI D,0
        CPI 1
        JZ nbrl
        MVI D,0FFh
nbrl:   DAD D
        MOV A,L                 ; before phon's start: none
        SUI phon&255
        MOV A,H
        SBI phon/256
        JC nbrn
        MOV A,M
        CPI ENDB
        JZ nbrn
        CPI WORD
        JNC nbrl
        CPI STRESS
        JZ nbrl
        POP H
        RET
nbrn:   MVI A,0FEh
        POP H
        RET

; the report's rule for the phoneme A at HL (its neighbours by nbr): its SC-01 phonemes to cues
; with the inflection in infl
vmap:   MOV C,A
        PUSH H
        MVI A,-1
        CALL nbr
        STA vl
        MVI A,1
        CALL nbr
        STA vr
        POP H
        PUSH H
        LXI H,vtrax             ; ph, left, right, count, phonemes; FFH ends
vml:    MOV A,M
        CPI ENDB
        JZ vmx
        CMP C
        JNZ vmn
        INX H
        MOV A,M
        CPI ENDB
        JZ vml2
        LDA vl
        CMP M
        JNZ vmn1
vml2:   INX H
        MOV A,M
        CPI ENDB
        JZ vml3
        LDA vr
        CMP M
        JNZ vmn2
vml3:   INX H
        MOV B,M
vmo:    INX H
        MOV A,M
        PUSH B
        PUSH H
        MOV B,A
        LDA infl
        RRC
        RRC
        ORA B
        CALL cph
        POP H
        POP B
        DCR B
        JNZ vmo
vmx:    POP H
        RET
vmn:    INX H
vmn1:   INX H
vmn2:   INX H
        MOV B,M
        INX H
        MOV E,B
        MVI D,0
        DAD D
        JMP vml

voice76:
        LXI H,cues
        SHLD cq
        MVI A,1
        MVI B,8
        CALL cpush              ; the clock at PAiA's setting 8
        XRA A
        STA infl
        LXI H,phon
v76l:   MOV A,M
        CPI ENDB
        JZ cend
        CPI WORD
        JC v76p
        ANI 7Fh
        MOV B,A
        MVI A,2
        PUSH H
        CALL cpush
        POP H
        JMP v76n
v76p:   CALL vmap
v76n:   INX H
        JMP v76l
cend:   MVI A,ENDB
        MVI B,0
        JMP cpush

; 2026: sentence by sentence
; the 2026 reduction: an unstressed EH after the word's stress, before N, L, S or M, becomes AX
reduce: LXI H,phon
        MVI C,0                 ; the word's stress seen
redl:   MOV A,M
        CPI ENDB
        RZ
        CPI WORD
        JC red1
        MVI C,0                 ; a word mark: a new word
        INX H
        JMP redl
red1:   CPI STRESS
        JNZ red2
        MVI C,1
        INX H                   ; the stressed vowel itself stays
        INX H
        JMP redl
red2:   CPI 3                   ; EH
        JNZ redn
        MOV A,C
        ORA A
        JZ redn
        INX H
        MOV A,M                 ; the next phoneme
        DCX H
        CPI 35                  ; N
        JZ redx
        CPI 37                  ; L
        JZ redx
        CPI 27                  ; S
        JZ redx
        CPI 34                  ; M
        JNZ redn
redx:   MVI M,11                ; AX
redn:   INX H
        JMP redl

voice26:
        CALL reduce
        XRA A
        STA wcnt                ; no word yet
        LXI H,cues
        SHLD cq
        MVI A,1
        MVI B,8
        CALL cpush
        LXI H,phon
        SHLD sk
v26s:   LHLD sk                 ; a sentence from sk: its end (a . or ? or the end)
        MOV A,M
        CPI ENDB
        JZ v26end
        LXI D,0FFFFh
        XCHG
        SHLD lstr               ; the last stress mark: none
        SHLD lwrd               ; the last word mark: none
        XCHG
        XRA A
        STA qflag
v26e:   MOV A,M
        CPI ENDB
        JZ v26e2
        CPI PERIOD
        JZ v26e1
        CPI QUEST
        JZ v26q
        CPI STRESS
        JNZ v26e3
        SHLD lstr
v26e3:  CPI WORD
        JC v26e4
        SHLD lwrd
v26e4:  INX H
        JMP v26e
v26q:   MVI A,1
        STA qflag
v26e1:  INX H                   ; the stop is part of the sentence
v26e2:  SHLD se
        XRA A
        STA strs
        STA clkd
        LHLD sk
v26l:   XCHG                    ; DE = the place
        LHLD se
        MOV A,E
        CMP L
        JNZ v26go
        MOV A,D
        CMP H
        JZ v26nx
v26go:  XCHG
        SHLD cp
        MOV A,M
        CPI WORD
        JC v26ph
        ; a word: in a question its last word goes one clock step up
        ANI 7Fh
        MOV C,A
        LDA qflag
        ORA A
        JZ v26w
        XCHG
        LHLD lwrd
        MOV A,E
        CMP L
        JNZ v26w0
        MOV A,D
        CMP H
        JNZ v26w0
        MVI A,1
        STA clkd
        PUSH B
        MVI A,1
        MVI B,7
        CALL cpush
        POP B
v26w0:  XCHG
v26w:   LDA wcnt                ; a PA0 between two words, unless a pause is there already
        INR A
        STA wcnt
        CPI 1
        JZ v26wm                ; the first word
        LHLD cq
        DCX H
        MOV B,M                 ; the last cue's value
        DCX H
        MOV A,M                 ; and its kind
        ORA A
        JNZ v26wg               ; not a phoneme
        MOV A,B
        ANI 3Fh
        CPI PA1
        JZ v26wm
        CPI PA0
        JZ v26wm
v26wg:  PUSH B
        MVI B,PA0
        XRA A
        CALL cpush
        POP B
v26wm:  MOV B,C
        MVI A,2
        CALL cpush
        JMP v26n
v26ph:  CPI STRESS
        JNZ v26p1
        MVI A,1
        STA strs
        JMP v26n
v26p1:  MOV C,A
        CALL infof              ; the inflection of the place in infl
        MOV A,C
        CPI GAP
        JZ v26gap
        CPI COMMA
        JNC v26pau
        CPI VLAST+1
        JC v26v
        LHLD cp                 ; a consonant: the report's rules
        CALL vmap
        JMP v26n
v26gap: LHLD cp                 ; a word gap: PA0 only where a vowel meets a vowel
        MVI A,-1
        CALL nbr
        CPI VLAST+1
        JNC v26n
        LHLD cp
        MVI A,1
        CALL nbr
        CPI VLAST+1
        JNC v26n
        MVI A,PA0
        JMP v26one
v26pau: CPI STRESS
        JNC v26n
        CPI QUEST
        JNZ v26pa
        LDA clkd
        ORA A
        JZ v26pa
        XRA A
        STA clkd
        MVI A,1
        MVI B,8
        CALL cpush
v26pa:  MVI B,PA1
        XRA A
        CALL cpush
        MOV A,C
        CPI PERIOD
        JZ v26pa2
        CPI QUEST
        JNZ v26n
v26pa2: MVI B,PA1
        XRA A
        CALL cpush
        JMP v26n
v26v:   ; a vowel: stressed, unstressed or the last before a pause; inflection 2 when stressed in a statement
        CALL isfinal
        MVI B,2
        JZ v26vf
        LDA strs
        ORA A
        MVI B,0
        JNZ v26vf
        MVI B,1
v26vf:  MOV A,C                 ; vtab: 3 variants x 2 bytes per vowel (FFH: none)
        ADD A
        MOV E,A
        ADD A
        ADD E                   ; x 6
        ADD B
        ADD B
        MOV E,A
        MVI D,0
        LXI H,vtab
        DAD D
        LDA strs                ; a stressed vowel 2, unless in a question's rise (3)
        ORA A
        JZ v26vi
        LDA infl
        CPI 3
        JZ v26vi
        MVI A,2
        STA infl
v26vi:  XRA A
        STA strs
        MOV A,M
        CALL v26put
        INX H
        MOV A,M
        CPI ENDB
        JZ v26n
        CALL v26put
        JMP v26n
v26one: CALL v26put
v26n:   LHLD cp
        INX H
        JMP v26l
v26nx:  LHLD se
        SHLD sk
        JMP v26s
v26end: LHLD cq                 ; a pause at the end unless one is there
        DCX H
        MOV B,M
        DCX H
        MOV A,M
        ORA A
        JNZ v26e5
        MOV A,B
        CPI PA1
        JZ cend
v26e5:  MVI B,PA1
        XRA A
        CALL cpush
        JMP cend
; A a phoneme with the inflection in infl to cues (HL kept)
v26put: PUSH H
        MOV B,A
        LDA infl
        RRC
        RRC
        ORA B
        CALL cph
        POP H
        RET

; the inflection at cp: 3 in a question after its last word mark, 0 in a statement after the place
; after its last stress mark, else 1
infof:  MVI A,1
        STA infl
        LDA qflag
        ORA A
        JZ inst
        LHLD lwrd
        INX H
        MOV A,H
        ORA L
        RZ                      ; no word mark (FFFFH + 1 = 0)
        DCX H
        XCHG
        LHLD cp
        MOV A,E                 ; cp > lwrd ?
        SUB L
        MOV A,D
        SBB H
        RNC
        MVI A,3
        STA infl
        RET
inst:   LHLD lstr
        INX H
        MOV A,H
        ORA L
        RZ                      ; HL = lstr + 1: cp > lstr + 1 ?
        XCHG
        LHLD cp
        MOV A,E
        SUB L
        MOV A,D
        SBB H
        RNC
        XRA A
        STA infl
        RET

; is the vowel at cp the last before a pause or the end? Z set when it is
isfinal:
        LHLD cp
isfl:   INX H
        MOV A,M
        CPI ENDB
        RZ
        CPI WORD
        JNC isfl
        CPI COMMA
        JC isf2
        CPI STRESS
        JC isfz                 ; a pause
        JMP isfl
isf2:   CPI VLAST+1
        JNC isfl
        ORI 1                   ; another vowel: NZ
        RET
isfz:   XRA A
        RET

cur:    DW 0
op:     DW 0
wstart: DW 0
rp:     DW 0
pp:     DW 0
cq:     DW 0
cp:     DW 0
sk:     DW 0
se:     DW 0
lstr:   DW 0
lwrd:   DW 0
mlen:   DB 0
ntok:   DB 0
stressd: DB 0
infl:   DB 0
qflag:  DB 0
strs:   DB 0
clkd:   DB 0
tlen:   DB 0                    ; dlook: the token's length
tend:   DW 0                    ; and its last letter
dlast:  DB 0                    ; the last phoneme a stem gave
dfkey:  DW 0
dfn:    DB 0
dfx:    DB 0
dflen:  DB 0
wcnt:   DB 0                    ; words so far (voice26: the gap between them)
vl:     DB 0
vr:     DB 0
