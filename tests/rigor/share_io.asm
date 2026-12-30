; attempt reads and writes through a distinct open instance and the owner.
bits 16
cpu 8086
org 100h
mov dx,critical
mov ax,2524h
int 21h
mov ah,3dh
mov al,42h
mov dx,path
int 21h
jc abort
mov bx,ax
mov [owner],ax
mov ax,5c00h
mov dx,4
xor cx,cx
xor si,si
mov di,4
int 21h
mov ax,3d42h
mov dx,path
int 21h
jc abort
mov bx,ax
mov di,results
call transfers
mov bx,[owner]
call transfers
mov bx,1
mov dx,results
mov cx,24
mov ah,40h
int 21h
mov ax,4c00h
int 21h

transfers:
mov cx,4
call read
mov cx,1
call read
mov cx,1
mov dx,buffer
mov ah,40h
call capture
mov ax,4200h
xor cx,cx
mov dx,8
int 21h
mov cx,1
call read
ret
read:
mov dx,buffer
mov ah,3fh
capture:
int 21h
stosw
sbb al,al
stosb
ret
critical:
mov al,3
iret
abort:
mov ax,4c01h
int 21h
path db 'LOCK.TXT',0
owner dw 0
buffer times 8 db 0
results times 24 db 0
