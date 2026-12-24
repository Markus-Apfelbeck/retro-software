/* link-intro.ld: the intro (intro.s, intro.c), linked as link.ld links the program, with its BSS in one hunk. */
ENTRY(start)
BSS_SHIFT = DEFINED(BSS_SHIFT) ? BSS_SHIFT : 0;
SECTIONS
{
    . = 0;
    .text : { KEEP(*(.text.start)) *(.text .text.*) }
    .rodata : { *(.rodata .rodata.*) }
    .data : { *(.data .data.*) }
    .bss 0x800000 + BSS_SHIFT (NOLOAD) : { *(.bss .bss.*) *(COMMON) . = ALIGN(4); }
    /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
