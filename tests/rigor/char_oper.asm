; exercise getset $char_oper twice, leaving the new switch character
; in place for another process on the first invocation.
bits 16
cpu 8086
org 100h

    mov bx,0ffffh
    mov ah,3eh
    int 21h
    mov di,report
    mov ax,3700h
    mov dx,0a531h
    stc
    call invoke
    mov ax,3702h
    mov dx,0a532h
    clc
    call invoke
    mov ax,3703h
    mov dx,0a500h
    stc
    call invoke
    mov ax,3702h
    mov dx,0a534h
    stc
    call invoke
    mov ax,3704h
    mov dx,0a535h
    clc
    call invoke
    mov ax,37ffh
    mov dx,0a536h
    stc
    call invoke
    mov ax,3701h
    mov dx,0a52dh
    cmp byte [80h],0
    je short set_switch
    mov dl,'/'
set_switch:
    stc
    call invoke
    mov ax,3700h
    mov dx,0a538h
    clc
    call invoke
    xor bx,bx
    push di
    push es
    mov ax,5900h
    int 21h
    pop es
    pop di
    stosw
    mov dx,report
    mov cx,di
    sub cx,dx
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h

invoke:
    int 21h
    pushf
    stosw
    mov ax,dx
    stosw
    pop ax
    and al,1
    stosb
    ret

report:
