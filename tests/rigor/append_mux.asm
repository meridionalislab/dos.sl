; print the resident mode, the version response and the asciiz list.
bits 16
org 100h
mov ax,0xb700
int 2fh
cmp ax,0xb7ff
jne missing
mov ax,0xb702
int 2fh
cmp ax,0xffff
jne bad
mov ax,0xb710
mov bx,0x4444
mov cx,0x3333
int 2fh
mov [result],ax
mov [result+2],dx
or bx,cx
jnz bad
mov ax,0xb706
int 2fh
cmp bx,[result]
jne bad
push bx
xor bx,1
mov ax,0xb707
int 2fh
mov ax,0xb706
int 2fh
pop ax
xchg ax,bx
xor ax,1
cmp bx,ax
jne bad
mov ax,0xb707
int 2fh
mov ax,0xb704
int 2fh
mov si,di
xor ax,ax
mov cx,128
repne scasb
jne bad
sub di,si
mov cx,di
add cx,3
push ds
push es
pop ds
pop es
mov di,result+4
push cx
sub cx,4
rep movsb
pop cx
push cs
pop ds
mov dx,result
jmp write
missing:
mov dx,absent
mov cx,6
jmp write
bad:
mov dx,failed
mov cx,3
write:
mov bx,1
mov ah,40h
int 21h
mov ax,4c00h
int 21h
absent db 'absent'
failed db 'bad'
result times 132 db 0
