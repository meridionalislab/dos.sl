; use paragraph operations before touching the file services
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)
%macro dos 1
    mov ah,%1
    int 21h
    jc fail
%endmacro
    mov bx,1000h
    dos 4ah
    mov bx,12h
    dos 48h
    mov es,ax
    mov bx,22h
    dos 4ah
    dos 49h
    mov dx,offset(name)
    xor cx,cx
    dos 3ch
    mov bx,ax
    mov dx,offset(data)
    mov cx,1025
    dos 40h
    cmp ax,cx
    jne fail
    xor cx,cx
    ; seek to the largest absolute offset then wrap both words
    mov cx,0ffffh
    mov dx,cx
    xor al,al
    dos 42h
    cmp dx,0ffffh
    jne fail
    cmp ax,dx
    jne fail
    xor cx,cx
    mov dx,1
    mov al,1
    dos 42h
    or ax,dx
    jnz fail
    mov dx,4
    xor al,al
    dos 42h
    xor cx,cx
    dos 40h
    xor dx,dx
    xor al,al
    dos 42h
    mov dx,offset(buf)
    mov cx,8
    dos 3fh
    cmp ax,4
    jne fail
    cmp word [offset(buf)],4241h
    jne fail
    cmp word [offset(buf)+2],4443h
    jne fail
    dos 3eh
    mov dx,offset(name)
    xor cx,cx
    dos 4eh
    cmp word [80h+26],4
    jne fail
    mov dx,offset(success)
    mov ah,09h
    int 21h
    mov ax,4c00h
    int 21h
fail:
    mov ax,4c01h
    int 21h
name db 'RESULT.DAT',0
success db 'Services passed',13,10,'$'
buf times 8 db 0
data db 'ABCD'
times 1021 db 55h
