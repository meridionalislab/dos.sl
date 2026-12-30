; put the entry and the relocated segment above byte 65535.
bits 16
cpu 8086
section .text
    dw 5a4dh,0,129,1,2,0,1,0,0400h,0,0,1000h,01ch,0
    dw target-entry,1000h
    times 65536 db 0
entry:
    mov ax,cs
    cmp ax,[cs:target-entry]
    jne abort
    mov ax,4c17h
    int 21h
abort:
    mov ax,4c01h
    int 21h
target dw 1000h
    times 512*129-($-$$) db 0
