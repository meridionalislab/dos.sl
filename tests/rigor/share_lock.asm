; exercise independent opens, a duplicated handle and byte-range ownership.
bits 16
cpu 8086
org 100h

mov dx,critical
mov ax,2524h
int 21h
mov di,report
mov ax,1000h
int 2fh
stosw
mov bx,0fffeh
call lock_region
mov ax,3d42h
call open
mov [first],bx
mov ax,3d42h
call open
mov [second],bx
mov bx,[first]
mov ah,45h
int 21h
jc abort
mov [alias],ax

call lock_region
call lock_region
mov ax,5c01h
dec si
dec dx
call capture
mov bx,[second]
call lock_region
mov ax,5c01h
call capture
mov bx,[alias]
mov ax,5c01h
call capture
mov bx,[first]
call lock_region
mov bx,[second]
mov ax,5c00h
mov dx,10
call capture
mov ax,5c00h
mov dx,8
call capture
mov ax,5c00h
mov dx,2
call capture
mov bx,[first]
mov ax,5c02h
call capture
mov ax,5c01h
mov dx,6
call capture
mov ax,5c01h
call capture
mov ax,5c00h
xor si,si
call capture
mov ax,5c01h
call capture

mov bx,[alias]
mov ah,3eh
int 21h
mov bx,[first]
call lock_region
mov ah,3eh
int 21h
mov bx,[second]
call lock_region
mov ah,3eh
int 21h
mov ax,3d12h
call open
mov [first],bx
mov ax,3d40h
mov dx,path
call capture
mov bx,[first]
mov ah,3eh
int 21h
mov ax,3d40h
mov dx,path
call capture
mov dx,report
mov cx,di
sub cx,dx
mov bx,1
mov ah,40h
int 21h
mov ax,4c00h
int 21h

critical:
mov al,3
iret
open:
mov dx,path
int 21h
jc abort
mov bx,ax
ret
abort:
mov ax,4c01h
int 21h
lock_region:
mov dx,6
mov si,4
mov ax,5c00h
capture:
xor cx,cx
push di
xor di,di
xchg si,di
int 21h
xchg si,di
pop di
stosw
sbb al,al
stosb
ret
path db 'LOCK.TXT',0
first dw 0
second dw 0
alias dw 0
report times 128 db 0
