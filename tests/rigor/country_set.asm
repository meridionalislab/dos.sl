; report ax, bx, dx and carry for set, get and an unsupported set.
cpu 8086
bits 16
org 100h
mov ax,6502h
mov cx,5
mov bx,-1
mov dx,-1
mov di,info
int 21h
mov di,data
mov ax,6602h
mov bx,850
mov dx,437
call query
mov ax,6601h
call query
mov ax,6602h
mov bx,852
call query
push ds
lds si,[info+1]
mov al,[si+2]
pop ds
stosb
mov dx,data
mov cx,22
mov bx,1
mov ah,40h
int 21h
mov ax,4c00h
int 21h
query:
int 21h
stosw
mov ax,bx
stosw
mov ax,dx
stosw
sbb al,al
stosb
ret
info times 5 db 0
data times 22 db 0
