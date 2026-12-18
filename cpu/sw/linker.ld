ENTRY(_start)

SECTIONS
{
    . = 0x00000000;

    .text :
    {
        KEEP(*(.text.boot))
        *(.text .text.*)
    }
}