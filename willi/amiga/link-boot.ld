/* link-boot.ld: the boot block (boot.s, boot.c), 1,024 bytes; mkadf.py fills in the sum and the three numbers at the end. */
ENTRY(start)
SECTIONS
{
    . = 0;
    .text : { KEEP(*(.text.start)) *(.text .text.*) *(.rodata .rodata.*) . = 1012; KEEP(*(.keys)) }
    ASSERT(. == 1024, "the boot block is too long")
    /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
