; a rejected handle must leave the pending disk fault for the real
; commit. query extended error before retrying with the other alias.
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)

    mov dx,offset(path)
    xor cx,cx
    mov ah,3ch
    int 21h
    jc fail
    mov bx,ax
    mov si,ax
    mov dx,offset(payload)
    mov cx,4
    mov ah,40h
    int 21h
    jc fail
    cmp ax,4
    jne fail
    mov di,6800h
    cmp byte [82h],'A'
    jne first
    mov di,6a00h
first:
    mov bx,0ffffh
    mov ax,di
    int 21h
    jnc fail
    cmp ax,6
    jne fail
    mov bx,si
    mov ax,di
    int 21h
    jnc fail
    cmp ax,29
    jne fail
    push si
    push di
    xor bx,bx
    mov ax,5900h
    int 21h
    pop di
    pop si
    cmp ax,29
    jne fail
    mov bx,si
    mov ax,di
    xor ah,2
    int 21h
    jc fail
    cmp ax,6805h
    jne fail
    mov ax,4c1dh
    int 21h
fail:
    mov ax,4c01h
    int 21h
path db 'FAULT.TXT',0
payload db 'data'
