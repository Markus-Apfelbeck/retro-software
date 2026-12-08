; The key line's fixed texts (bank 1 in the MegaROM); the character set's name, the flags and the
; function keys' labels (M_KEYS0-2, by language) come from the core.
status_text:
        DB      " CSTERM ",0
status_flags:
        IF      REPLAY
        DB      " R"
        ENDIF
        IF      MEGA
        DB      " M"
        ENDIF
        DB      0
