; read two lines from a file or pipe with a short second buffer
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)
    mov ah,0bh
    int 21h
    cmp al,255
    jne fail
    mov dx,offset(buf)
    mov ah,0ah
    int 21h
    cmp byte [offset(buf)+1],3
    jne fail
    cmp byte [offset(buf)+5],13
    jne fail
    mov byte [offset(buf)],3
    mov byte [offset(buf)+1],0
    mov ah,0ah
    int 21h
    cmp byte [offset(buf)+1],2
    jne fail
    cmp word [offset(buf)+2],'xy'
    jne fail
    cmp byte [offset(buf)+4],13
    jne fail
    mov ah,07h
    int 21h
    cmp al,10
    jne fail
    mov ah,0bh
    int 21h
    or al,al
    jnz fail
    mov dx,offset(ok)
    mov ah,09h
    int 21h
    mov ax,4c00h
    int 21h
fail:
    mov dx,offset(bad)
    mov ah,09h
    int 21h
    mov ax,4c01h
    int 21h
buf: db 8,0
    times 8 db 0
ok: db 10,'ok',9,'done',13,10,'$'
bad: db 'Read failed',13,10,'$'
