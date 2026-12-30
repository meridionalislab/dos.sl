; a zero maximum allocation places the relocated image just below the ceiling
bits 16
cpu 8086
section .text
    dw 5a4dh,0,1,1,2,0,0,0,01deh,0,0,0,01ch,0
    dw fixup-entry,0
entry:
    mov ax,cs
    cmp ax,[cs:fixup-entry]
    jne fail
    add ax,30
    cmp ax,[2]
    jne fail
    mov dx,ok-entry
    jmp report
fail:
    mov dx,bad-entry
report:
    push cs
    pop ds
    mov ah,09h
    int 21h
    mov ax,4c00h
    int 21h
fixup: dw 0
ok: db 'Relocation passed',13,10,'$'
bad: db 'Relocation failed',13,10,'$'
times 512-($-$$) db 0
