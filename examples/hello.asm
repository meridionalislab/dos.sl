; dos client for the version and console services
bits 16
org 100h
mov ah,30h
int 21h
cmp ax,4
jne fail
cmp bh,0ffh
jne fail
mov dx,hello
mov ah,9
int 21h
mov ax,4c00h
int 21h
fail:
mov ax,4c01h
int 21h
hello db 'Hello from a DOS program',13,10,'$'
