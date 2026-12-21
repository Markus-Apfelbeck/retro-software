/* link.ld: the A500 program, linked so that tools/elf2hunk.py can cut it into AmigaDOS hunks.
 * The code hunk (text, read-only data and data, in that order, the entry first) is linked at 0
 * and the BSS hunk at BSS_BASE, apart from it, so that every address the program holds names
 * its hunk by its range alone: [0, end of code] or [BSS_BASE, BSS_BASE + its size]. The link
 * keeps its relocations (--emit-relocs): each R_68K_32 becomes a HUNK_RELOC32 entry. build.py
 * links a second time with -Ttext and -Tbss moved, for elf2hunk's --check. */
ENTRY(start)
BSS_BASE = 0x800000;
SECTIONS
{
    . = 0;
    .text : { _willi_code_start = .; *(.text.start) *(.text .text.*) }
    .rodata : { *(.rodata .rodata.*) }
    .data : { *(.data .data.*) }
    . = BSS_BASE;
    .bss (NOLOAD) : { _willi_bss_start = .; *(.bss .bss.*) *(COMMON) . = ALIGN(4); _willi_bss_end = .; }
    /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
