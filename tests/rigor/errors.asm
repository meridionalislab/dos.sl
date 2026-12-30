; dos 4.00 server calls and extended error return registers.
bits 16
cpu 8086
org 100h
mov bp,results
mov dx,regs
mov ax,5d01h
int 21h
jc early
cmp ax,5d01h
je committed
early:
mov ax,4c01h
int 21h
committed:
mov dx,regs
mov ax,5d0ah
int 21h
jc early
call report
; repeated queries leave the extended record intact.
mov ax,0beefh
call report
mov dx,missing
mov ax,3d00h
int 21h
call report
mov dx,missing
mov ah,3bh
int 21h
call report
mov dx,known
mov cx,0
mov ah,5bh
int 21h
call report
mov dx,known
mov ax,3d07h
int 21h
call report
mov bx,777
mov ah,3eh
int 21h
call report
mov dl,26
mov si,buffer
mov ah,47h
int 21h
call report
mov cx,0
mov dx,missing
mov ah,4eh
int 21h
call report
mov ah,4fh
int 21h
call report
mov bx,0ffffh
mov ah,48h
int 21h
call report
mov ax,3d02h
mov dx,ro
int 21h
call report
mov dx,buffer
mov cx,8
mov ah,5ah
int 21h
call report
mov bx,1
mov cx,bp
sub cx,results
mov dx,results
mov ah,40h
int 21h
mov ax,4c00h
int 21h
abort:
mov ax,4c01h
int 21h
report:
mov [bp],ax
mov ax,5900h
mov cx,0f1aah
xor bx,bx
mov di,0faceh
stc
int 21h
jc abort
mov [bp+2],ax
mov [bp+4],bx
mov [bp+6],cx
mov [bp+8],di
mov [bp+10],es
push ds
pop es
add bp,12
ret
regs dw 1234h,0502h,0400h,0,0,3210h,0,7654h,0,0,0
missing db 'absent',0
known db 'TEMP.COM',0
ro db 'RO',0
buffer times 128 db 0
results times 256 db 0
