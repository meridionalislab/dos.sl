; report the resident installation, selected and system pages, and
; high-byte mappings without depending on the guest segment layout.
cpu 8086
bits 16
org 100h
mov ax,1400h
int 2fh
mov [result],al
mov ax,6601h
int 21h
mov [result+1],bx
mov [result+3],dx
mov ax,6501h
mov cx,41
mov dx,-1
mov bx,-1
mov di,info
int 21h
mov [result+5],ax
mov ax,[info+5]
mov [result+7],ax
mov dx,80h
mov ax,6520h
int 21h
mov [result+9],dl
mov di,result+10
mov ax,6502h
call table
mov ax,6504h
call table
mov ax,6506h
call table
mov dx,result
mov cx,di
sub cx,dx
mov bx,1
mov ah,40h
int 21h
mov ax,4c00h
int 21h
table:
push di
mov cx,5
mov dx,-1
mov bx,-1
mov di,info
int 21h
pop di
jc fail
push ds
lds si,[info+1]
lodsw
cmp ax,256
ja fail
mov cx,ax
rep movsb
pop ds
ret
fail:
mov ax,4c01h
int 21h
info times 41 db 0
result times 522 db 0
