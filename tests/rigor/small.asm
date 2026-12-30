; leave one paragraph above the image then allocate from the remaining arena
bits 16
cpu 8086
section .text
    dw 5a4dh,0,1,0,2,0,1,0,01deh,0,0,0,01ch,0
    dw 0,0
entry:
    mov ax,ds
    add ax,47
    cmp ax,[2]
    jne fail
    ; setmem uses the final grant (47 - 16 paragraphs) for call 5.
    cmp word [6],01f0h
    jne fail
    cmp word [8],0ffedh
    jne fail
    mov bx,16
    mov ah,48h
    int 21h
    jc fail
    mov es,ax
    mov ah,49h
    int 21h
    jc fail
    mov dx,ok-entry
    jmp report
fail:
    mov dx,bad-entry
report:
    push cs
    pop ds
    mov ah,9
    int 21h
    mov ax,4c00h
    int 21h
ok: db 'Maximum passed',13,10,'$'
bad: db 'Maximum failed',13,10,'$'
times 512-($-$$) db 0
