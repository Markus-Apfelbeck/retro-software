/* link.ld -- the program linked at 0 without gaps, as ../../willi/tools/elf2prg.py wants it: GEMDOS loads text, data and
 * BSS one after the other and adds the program's address to every long on the relocation list. The stack is the end of
 * the BSS. build.sh links a second time with LINK_BASE moved, for elf2prg's --check. */
ENTRY(start)
LINK_BASE = DEFINED(LINK_BASE) ? LINK_BASE : 0;
SECTIONS
{
    . = LINK_BASE;
    .text : { *(.text.start) *(.text .text.*) *(.rodata .rodata.*) . = ALIGN(4); }
    .data : { *(.data .data.*) . = ALIGN(4); }
    .bss (NOLOAD) : { *(.bss .bss.*) *(COMMON) . = ALIGN(4); . += 16384; stack_top = .; }
    /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
