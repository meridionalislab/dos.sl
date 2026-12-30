; determine the available share slots and verify release on final close.
bits 16
cpu 8086
org 100h
mov di,results
mov ax,3d42h
mov dx,path
int 21h
jc abort
mov bx,ax
mov dx,1
again:
call lock_byte
jc full
add dx,2
cmp dx,101
jb again
full:
stosw
mov ax,dx
shr ax,1
stosw
mov ah,3eh
int 21h
mov ax,3d42h
mov dx,path
int 21h
jc abort
mov bx,ax
mov dx,1
call lock_byte
stosw
mov ah,3eh
int 21h
mov bx,1
mov dx,results
mov cx,6
mov ah,40h
int 21h
mov ax,4c00h
int 21h
lock_byte:
push di
mov ax,5c00h
xor cx,cx
xor si,si
mov di,1
int 21h
pop di
ret
abort:
mov ax,4c01h
int 21h
path db 'LOCK.TXT',0
results times 6 db 0
