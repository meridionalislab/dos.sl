; exercise dos 5ah with a mutable asciz argument and report actual file names.
bits 16
cpu 8086
org 100h
mov dx,critical
mov ax,2524h
int 21h
mov cx,112fh
mov dx,2637h
mov ah,2dh
int 21h
mov si,cases
next:
lodsw
cmp ax,0ffffh
je done
mov cx,ax
mov di,buffer
copy:
lodsb
stosb
test al,al
jnz copy
push si
mov dx,buffer
mov ah,5ah
int 21h
jc failure
mov bx,ax
mov dx,marker
mov cx,1
mov ah,40h
int 21h
jc failure
mov ah,3eh
int 21h
jc failure
mov dx,buffer
mov ax,4300h
int 21h
jc failure
test cl,1
jz success
push cx
mov ax,3d01h
int 21h
pop cx
jnc failure
cmp ax,5
jne failure
success:
mov ah,cl
mov al,0
jmp short record
failure:
mov ah,al
mov al,1
record:
mov [status],ax
mov di,buffer
xor al,al
mov cx,128
repne scasb
mov dx,status
mov cx,di
sub cx,dx
mov bx,1
mov ah,40h
int 21h
inc byte [marker]
pop si
jmp next
done:
mov ax,4c00h
int 21h
critical:
mov al,3
iret
cases:
dw 0
db 0
dw 0
db '\',0
dw 0
db 'a:',0
dw 1
db 'a:\',0
dw 2
db 'tmp',0
dw 4
db 'tmp\',0
dw 27h
db 'tmp/',0
dw 20h
db '.',0
dw 0
db 'absent',0
dw 0
db 'z:\',0
dw 8
db 'tmp',0
dw 10h
db 'tmp',0
dw 40h
db 'tmp',0
dw 100h
db 'tmp',0
dw 0ffffh
marker db 'A'
status dw 0
buffer times 128 db 0
