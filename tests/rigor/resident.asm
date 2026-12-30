; install two independent counters via ah=31h and int 27h.
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)

    mov sp,700h
    cmp byte [82h],'I'
    je install
    cmp byte [82h],'J'
    je old
    mov ax,3560h
    int 21h
    mov dx,es
    test dx,dx
    jz fail
    int 60h
    mov [offset(result)],ax
    mov ax,3561h
    int 21h
    mov dx,es
    test dx,dx
    jz fail
    int 61h
    mov [offset(result)+2],ax
    mov dx,offset(result)
    mov cx,4
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
install:
    mov ax,2560h
    mov dx,offset(handler)
    int 21h
    mov dx,20h
    mov ax,3107h
    int 21h
    jmp fail
old:
    mov ax,2561h
    mov dx,offset(handler)
    int 21h
    mov byte [offset(count)+1],2
    mov dx,1ffh
    int 27h
fail:
    mov ax,4c01h
    int 21h
handler:
    inc word [cs:offset(count)]
    mov ax,[cs:offset(count)]
    iret
count dw 100h
result dd 0
