; dos 4.00 redirector calls with no installable filesystem drivers.
bits 16
cpu 8086
org 100h
mov bp,results
; ah=52h returns the system variables including the ifs header chain.
mov ah,52h
int 21h
mov ax,[es:bx+3bh]
mov [bp],ax
mov ax,[es:bx+3dh]
mov [bp+2],ax
add bp,10
push ds
pop es
mov ax,1100h
mov bx,0beefh
mov cx,1234h
mov dx,5678h
mov si,5600h
push si
clc
int 2fh
pop si
call record
%macro test_ifs 2-3 0
mov ax,5f00h + %1
mov bx,%2
xor cx,cx
mov dx,%3
mov si,device
mov di,params
int 21h
call record
mov ax,5900h
mov bx,0
mov cx,33h
int 21h
call record
push ds
pop es
%endmacro
test_ifs 0,2
test_ifs 2,0
test_ifs 3,2
test_ifs 4,0
test_ifs 5,0
test_ifs 6,0
test_ifs 7,0
test_ifs 0ffh,0
test_ifs 7,0,25
test_ifs 8,0,25
test_ifs 8,0,0
call cds
mov dl,1
mov ah,36h
int 21h
mov [bp],ax
add bp,10
mov ax,5900h
mov bx,0
mov cx,33h
int 21h
call record
push ds
pop es
test_ifs 7,0
call cds
mov dx,results
mov cx,bp
sub cx,dx
mov bx,1
mov ah,40h
int 21h
mov ax,4c00h
int 21h
cds:
mov ah,52h
int 21h
les di,[es:bx+16h]
mov ax,[es:di+67]
push ds
pop es
mov [bp],ax
add bp,10
ret
record:
mov [bp],ax
mov [bp+2],bx
mov [bp+4],cx
mov [bp+6],dx
pushf
pop ax
and ax,1
mov [bp+8],ax
add bp,10
ret
device db 'Z:',0
times 128 db 0
params dw name,0
times 128 db 0
name db 'LOCAL',0
results times 300 db 0
