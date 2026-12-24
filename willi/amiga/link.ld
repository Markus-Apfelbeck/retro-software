/* link.ld: the A500 program, linked so that tools/elf2hunk.py can cut it into AmigaDOS hunks.
 * The code hunk (text, read-only data and data, in that order, the entry first) is linked at 0
 * and the BSS hunk at BSS_BASE, apart from it, so that every address the program holds names
 * its hunk by its range alone: [0, end of code] or [a BSS base, that base + its size]. The link
 * keeps its relocations (--emit-relocs): each R_68K_32 becomes a HUNK_RELOC32 entry. build.py
 * links a second time with -Ttext and BSS_SHIFT moved, for elf2hunk's --check.
 *
 * The BSS is four hunks, not one (24 Dec 2026). A stock A500 has its 1 MB in two halves, about 458
 * and 493 KB of them free at the program's start; one BSS block of 250 KB beside the code left no
 * block of 256 KB for the transposition table in either half, with 200 KB free in all. The largest
 * arrays stand in two hunks of their own (-fdata-sections names their sections). The rest is in two, and the last goes
 * into chip memory (elf2hunk --chip-bss): the expansion memory then keeps one free block of more than
 * 32 KB for the opening book, and chip memory holds the screen, the sounds, the stack, the table and little else. */
ENTRY(start)
BSS_BASE = 0x800000;
BSS_SHIFT = DEFINED(BSS_SHIFT) ? BSS_SHIFT : 0;
SECTIONS
{
    . = 0;
    .text : { _willi_code_start = .; *(.text.start) *(.text .text.*) }
    .rodata : { *(.rodata .rodata.*) }
    .data : { *(.data .data.*) }
    .bss1 BSS_BASE + BSS_SHIFT (NOLOAD) : { _willi_bss1_start = .;
        *(.bss.net_product .bss.net_ring) . = ALIGN(4); _willi_bss1_end = .; }
    .bss2 BSS_BASE + 0x100000 + 2 * BSS_SHIFT (NOLOAD) : { _willi_bss2_start = .;
        *(.bss.board .bss.piece_sq) . = ALIGN(4); _willi_bss2_end = .; }
    /* the compiler makes addresses a little beyond history and countermove: pv_tri has to stand behind them */
    .bss3 BSS_BASE + 0x200000 + 3 * BSS_SHIFT (NOLOAD) : { _willi_bss3_start = .;
        *(.bss.history .bss.countermove) *(.bss.pv_tri .bss.pawn_table) . = ALIGN(4); _willi_bss3_end = .; }
    .bss BSS_BASE + 0x300000 + 4 * BSS_SHIFT (NOLOAD) : { _willi_bss_start = .;
        *(.bss .bss.*) *(COMMON) . = ALIGN(4); _willi_bss_end = .; }
    /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
