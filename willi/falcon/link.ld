/* link.ld: the Falcon program, linked so that tools/elf2prg.py can write it as a GEMDOS program.
 * GEMDOS loads text, data and BSS one after the other and adds one address, the program's, to every
 * long on the relocation list, so the link stands at 0 without gaps and keeps its relocations
 * (--emit-relocs). The program's stack is the end of the BSS. build.py links a second time with
 * LINK_BASE moved, for elf2prg's --check. */
ENTRY(start)
LINK_BASE = DEFINED(LINK_BASE) ? LINK_BASE : 0;
STACK_BYTES = 98304;            /* 96 KB: a500.c's 72 KB of search stack and what lies below it */
SECTIONS
{
    . = LINK_BASE;
    .text : { _willi_code_start = .; *(.text.start) *(.text .text.*) *(.rodata .rodata.*) . = ALIGN(4); }
    .data : { *(.data .data.*) . = ALIGN(4); }
    .bss (NOLOAD) : {
        _willi_bss_start = .; *(.bss .bss.*) *(COMMON) . = ALIGN(4); _willi_bss_end = .;
        _willi_stack = .; . += STACK_BYTES; _willi_stack_top = .;
    }
    /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
