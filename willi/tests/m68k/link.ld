/* link.ld: Willi's freestanding 68k test build, linked to run from 0x1000 in tools/m68k-run's
 * flat RAM (the exception vectors and the runner's stubs sit below). The heap starts at _end. */
ENTRY(start)
SECTIONS
{
    . = 0x1000;
    .text : { *(.text.start) *(.text .text.*) }
    .rodata : { *(.rodata .rodata.*) }
    .data : { *(.data .data.*) }
    .bss : { *(.bss .bss.*) *(COMMON) }
    __end = .;          /* the C name _end, with the build's leading underscore */
    /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
