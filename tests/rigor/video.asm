; record the cursor, active page and cells around a small scroll window.
bits 16
cpu 8086
section .text

%macro place 2
    mov dx,(%1 << 8) | %2
    mov bh,2
    mov ah,2
    int 10h
%endmacro

%macro capture 2
    place %1,%2
    mov ah,8
    int 10h
    stosw
%endmacro

    mov di,report - $$ + 100h
    ; check cursor shape round-trip and restore the original shape.
    xor bh,bh
    mov ah,3
    int 10h
    push cx
    mov cx,0406h
    mov ah,1
    int 10h
    mov ah,3
    int 10h
    mov ax,cx
    stosw
    pop cx
    mov ah,1
    int 10h
    place 8,9
    mov ax,0941h
    mov bx,021eh
    mov cx,5
    int 10h
    mov ax,0a42h
    mov cx,3
    int 10h
    mov ah,3
    int 10h
    mov ax,dx
    stosw
    capture 8,9
    capture 8,12
    mov ax,0502h
    int 10h
    mov ah,0fh
    int 10h
    stosw
    mov al,bh
    stosb

    ; compare bios data area bytes for page, offset and cursor.
    push ds
    mov ax,40h
    mov ds,ax
    mov al,[62h]
    stosb
    mov ax,[4eh]
    stosw
    mov ax,[54h]
    stosw
    pop ds

    ; move the inner three cells down one row, preserving the border.
    mov ax,0701h
    mov bh,31h
    mov cx,080ah
    mov dx,0a0ch
    int 10h
    capture 8,9
    capture 8,10
    capture 8,13
    capture 9,10
    capture 9,12
    mov ax,0600h
    mov bh,27h
    mov cx,090ah
    mov dx,090bh
    int 10h
    capture 9,10
    capture 9,12
    mov ax,0500h
    int 10h
    capture 9,12

    ; check for a pending key after a read, without blocking.
    mov cx,3062h
    mov ah,5
    int 16h
    stosb
    mov ah,1
    int 16h
    pushf
    stosw
    pop ax
    and ax,40h
    stosw
    xor ah,ah
    int 16h
    stosw
    mov ah,1
    int 16h
    pushf
    pop ax
    and ax,40h
    stosw

    mov dx,report - $$ + 100h
    mov cx,di
    sub cx,dx
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
report:
