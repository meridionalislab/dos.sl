; greet [name] - 16-bit dos .com for fasm or nasm.
org 100h

; ds and es point to the program segment prefix (psp) on entry.
; byte 80h counts the command tail at 81h, including the leading space.
    xor cx,cx
    mov cl,[80h]
    cmp cl,127               ; stay within the psp
    ja failed
    mov si,81h
skip_spaces:
    jcxz use_default
    cmp byte [si],' '
    ja greet
    inc si
    dec cx
    jmp skip_spaces

use_default:
    mov si,world
    mov cx,world_end-world

greet:
    cld
    mov di,recipient
    rep movsb
    mov ax,0a0dh             ; carriage return and line feed
    stosw

; write cx bytes from ds:dx to standard output, including any '$'.
    mov dx,greeting
    mov cx,di
    sub cx,dx
    mov bx,1
    mov ah,40h
    int 21h
    jc failed
    cmp ax,cx                ; a short write can mean the disk is full
    jne failed
    mov ax,4c00h             ; return error level 0
    int 21h

failed:
    mov ax,4c01h
    int 21h

world db 'world'
world_end:
greeting db 'Hello, '
recipient: times 127+2 db 0  ; room for the command tail and line ending
