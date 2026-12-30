; debug.com test program. watch ax and bx change, then exit with status 0.
bits 16
org 100h

mov ax, 1234h
mov bx, 3
add ax, bx
inc ax
dec bx
nop
mov ax, 4c00h
int 21h
