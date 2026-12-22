/* link.ld: the X68000 program as one piece from address 0, the entry first: text, read-only data, data, then the
 * BSS. The link keeps its relocations (--emit-relocs), from which tools/elf2x.py makes the .X file's table. */
ENTRY(start)
SECTIONS
{
    . = SHIFT;
    .text : { *(.text.start) *(.text .text.*) }
    .rodata : { *(.rodata .rodata.*) }
    .data : { *(.data .data.*) . = ALIGN(4); }
    .bss (NOLOAD) : { _x68_bss_start = .; *(.bss .bss.*) *(COMMON) . = ALIGN(4); _x68_bss_end = .; }
    /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
