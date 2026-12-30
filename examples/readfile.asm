; the relocation word supplies the data segment of this executable
bits 16
dw 5a4dh, endfile % 512, (endfile + 511) / 512, 1, 2, 32, 0ffffh
dw 10h, 0100h, 0, 0, 0, 01ch, 0
dw fixup - entry, 0
entry:
db 0b8h
fixup dw 0
mov ds,ax
mov dx,name-entry
mov ax,3d00h
int 21h
jc fail
mov bx,ax
mov cx,128
mov dx,buffer-entry
mov ah,3fh
int 21h
jc fail
mov cx,ax
mov ah,3eh
int 21h
mov bx,1
mov ah,40h
int 21h
jc fail
mov ax,4c00h
int 21h
fail:
mov ax,4c01h
int 21h
name db 'README.TXT',0
buffer times 128 db 0
endfile equ $-$$
