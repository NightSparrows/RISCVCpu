.section .text.boot
.global _start

_start:
    li sp, 1024
    call main
    ebreak