ENTRY(_start)
MEMORY { RAM (rwx) : ORIGIN = 0, LENGTH = (DEFINED(__ram_bytes) ? __ram_bytes : 524288) }
SECTIONS {
 .text : { KEEP(*(.text.start)) *(.text .text.*) } > RAM
 .rodata : { *(.rodata .rodata.*) } > RAM
 .data : { *(.data .data.*) *(.sdata .sdata.*) } > RAM
 . = ALIGN(4);
 __global_pointer$ = . + 0x800;
 .bss (NOLOAD) : { __bss_start = .; *(.bss .bss.*) *(.sbss .sbss.*) *(COMMON) . = ALIGN(4); __bss_end = .; } > RAM
 __heap_start = __bss_end;
 __stack_top = ORIGIN(RAM)+LENGTH(RAM)-16;
 ASSERT(__bss_end < __stack_top-32768, "Firmware leaves insufficient stack space")
}
