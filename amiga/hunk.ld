SECTIONS { .text : { *(.text .text.*) *(.rodata .rodata.*) *(.data .data.*) . = ALIGN(4); end = .; } /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) *(.bss) } }
