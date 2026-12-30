; report successful dos operations with one byte each. include the first
; byte of the file to check local precedence and directory list ordering.
bits 16
org 100h

mov di,result
mov dx,plain
call read_first
mov dx,drive
call read_first
mov dx,qualified
call read_first
mov dx,local
call read_first
mov ax,6c00h
xor bx,bx
xor cx,cx
mov dx,1
mov si,plain
int 21h
call report_open

mov dx,fcb
mov ah,0fh
int 21h
stosb
test al,al
jnz size
mov ah,10h
int 21h
size:
mov dx,fcb
mov word [fcb+14],1
mov ah,23h
int 21h
stosb
mov dx,fcb
mov ah,11h
int 21h
stosb
mov dx,mask
mov ah,4eh
xor cx,cx
int 21h
sbb al,al
stosb

mov ax,0xb711
int 2fh
mov dx,armed
call read_first
mov si,armed
copy_name:
lodsb
stosb
test al,al
jnz copy_name
mov dx,result
mov cx,di
sub cx,dx
mov ah,40h
mov bx,1
int 21h
mov ax,4c00h
int 21h

read_first:
mov ax,3d00h
int 21h
report_open:
jc missed
mov bx,ax
mov dx,di
mov cx,1
mov ah,3fh
int 21h
inc di
mov ah,3eh
int 21h
ret
missed:
mov al,'-'
stosb
ret

plain db 'MARK.DAT',0
drive db 'A:MARK.DAT',0
qualified db '\OTHER\MARK.DAT',0
local db 'LOCAL.DAT',0
mask db 'MA?K.DAT',0
fcb db 0,'MARK    DAT'
times 25 db 0
armed db 'MARK.DAT',0
times 128 db 0
result times 160 db 0
