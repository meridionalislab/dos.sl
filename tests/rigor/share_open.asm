; record the dos outcome of every pair of access and sharing modes.
bits 16
cpu 8086
org 100h
mov dx,critical
mov ax,2524h
int 21h
mov di,results
mov si,modes
outer:
lodsb
call open_file
jc fail
mov [handle],ax
push si
mov si,modes
inner:
lodsb
call open_file
jc error
mov bx,ax
mov ah,3eh
int 21h
xor ax,ax
jmp short save
error:
push di
push es
push si
push ax
mov ax,5900h
xor bx,bx
int 21h
mov ah,al
pop bx
pop si
pop es
pop di
mov al,bl
save:
stosw
cmp si,end_modes
jb inner
mov bx,[handle]
mov ah,3eh
int 21h
pop si
cmp si,end_modes
jb outer
mov dx,results
mov cx,450
mov bx,1
mov ah,40h
int 21h
mov ax,4c00h
int 21h
open_file:
mov dx,path
mov ah,3dh
int 21h
ret
critical:
mov al,3
iret
fail:
mov ax,4c01h
int 21h
path db 'LOCK.TXT',0
handle dw 0
modes db 0,1,2,10h,11h,12h,20h,21h,22h,30h,31h,32h,40h,41h,42h
end_modes:
results times 450 db 0
