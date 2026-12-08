; progload.inc: a track loader that reports its progress, for programs too large to be read in
; silence. Shared by the opening pieces; it adds nothing to the boot sector and uses only the
; boot sector's own read routine (BOOT_READ in hw.inc, boot.z80), one track a call.
;
; How a piece uses it: the disk builder gives the boot sector a small first stage to load
; (count = 1 track, or as few as it needs) in place of the whole program. The first stage sets
; the screen up, shows what it wants to show, switches the motor on again (the boot sector
; switched it off before it jumped: `ld a,40h` / `out (FD_CTRL),a`; the disk still turns), and then
;
;         .include progload.inc      ; once, anywhere in the first stage (after hw.inc)
;         ...
;         ld hl,destination          ; where the first track goes; each track is 4096 bytes
;         ld e,first_track           ; the boot sector's numbering: 0 = cylinder 1 side 0
;         ld b,tracks
;         ld ix,progress             ; called after each track that was read
;         call PROGLOAD
;         jr c,failed                ; a track could not be read in the boot sector's five tries
;
; `progress` is the piece's own routine: it is called with A = tracks read so far (1 on) and
; C = tracks in all, and may change every register but IX; it returns with RET. Draw there.
;
; Conditions: D000h-D0FFh (the boot sector) untouched and not inside the destination; the stack
; the caller's; interrupts off; the motor running. Nothing else of the machine is used.
PROGLOAD:
        ld c,b
        ld d,0
progload_next:
        push bc
        push de
        push hl
        ld b,1
        call BOOT_READ
        pop hl
        pop de
        pop bc
        ret c
        ld a,h
        add a,10h
        ld h,a
        inc e
        inc d
        push bc
        push de
        push hl
        ld a,d
        call progload_call
        pop hl
        pop de
        pop bc
        djnz progload_next
        or a
        ret
progload_call:
        jp (ix)
