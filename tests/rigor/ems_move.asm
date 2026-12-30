; lim 4.0 move and exchange. save registers, both conventional buffers
; and both sides of the first frame boundary after every operation.
bits 16
cpu 8086
org 100h

 mov ax,4100h
 int 67h
 mov [frame],bx
 mov bx,4
 mov ax,4300h
 int 67h
 xor bx,bx
 mov ax,4400h
 int 67h
 inc bx
 mov ax,4401h
 int 67h
 mov bx,3
 mov ax,4300h
 int 67h
 push es
 mov es,[frame]
 mov di,3ff0h
 mov cx,32
 mov al,'-'
 rep stosb
 pop es

 ; known markers at both ends of a 64 kib conventional range.
 push es
 mov ax,5000h
 mov es,ax
 mov di,3fe0h
 mov ax,615ah
 mov cx,32
 rep stosw
 mov word [es:0],1234h
 mov word [es:0fffeh],9876h
 pop es
 mov di,result
 mov si,cases
again:
 lodsb
 mov ah,57h
 cmp word [si+9],0ffffh
 jne dest
 mov [si+9],ds
dest:
 cmp word [si+16],0ffffh
 jne invoke
 mov [si+16],ds
invoke:
 mov bx,1234h
 mov cx,5678h
 mov dx,09abch
 cmp si,zero_dx+1
 jb request
 xor dx,dx
request:
 int 67h
 stosw
 mov ax,bx
 stosw
 mov ax,cx
 stosw
 mov ax,dx
 stosw
 push si
 mov si,left
 mov cx,64
 rep movsb
 push ds
 mov ds,[frame]
 mov si,3ff0h
 mov cx,32
 rep movsb
 pop ds
 pop si
 add si,18
 cmp si,stop
 jb again
 mov cx,di
 mov dx,result
 sub cx,dx
 mov bx,1
 mov ah,40h
 int 21h
 mov ax,4c00h
 int 21h

frame dw 0
left db 'abcdefghijklmnopqrstuvwxyz012345'
right db 'ABCDEFGHIJKLMNOPQRSTUVWXYZ678901'

%macro region 10
 db %1
 dd %2
 db %3
 dw %4,%5,%6
 db %7
 dw %8,%9,%10
%endmacro
cases:
 ; forward, backward, identical and overlapping conventional ranges.
 region 0,13,0,9,left,0ffffh,0,7,right,0ffffh
 region 1,9,0,0,right+4,0ffffh,0,0,left+16,0ffffh
 region 0,11,0,0,left,0ffffh,0,0,left+2,0ffffh
 region 0,9,0,0,right+2,0ffffh,0,0,right,0ffffh
 region 1,5,0,0,left+1,0ffffh,0,0,left,0ffffh
 region 0,4,0,0,left,0ffffh,0,0,left,0ffffh
 ; crossing a page boundary must leave the old mapping in place.
 region 0,23,0,0,left,0ffffh,1,1,3ff5h,0
 region 0,19,1,1,3ff7h,0,0,0,right+2,0ffffh
 region 1,21,0,0,right,0ffffh,1,1,3ff6h,0
 region 1,15,1,1,3ff8h,0,0,0,left,0ffffh
 region 0,17,1,1,3ff4h,0,1,1,3ffbh,0
 region 0,19,1,1,3ffah,0,1,1,3ff3h,0
 region 0,13,1,1,3ffdh,0,1,1,3ffdh,0
 region 1,14,1,1,3ffdh,0,1,1,4,1
 region 0,24,0,0,right,0ffffh,1,2,3ff4h,1
 region 0,23,1,1,3ff6h,0,1,2,3ff1h,1
 region 0,21,1,2,3ff3h,1,0,0,right,0ffffh
 region 1,24,1,2,3ff4h,1,1,1,3ff8h,0
 region 0,24,1,2,3ff4h,1,0,0,left,0ffffh
 ; handle zero has a conventional alias. both accesses use it.
 region 0,8,0,0,left,0ffffh,1,0,3ffch,17
 region 0,8,0,0,3ffch,8400h,0,0,right,0ffffh
 ; length and memory type validation precede the page accesses.
 region 2,0,3,7,0,0,4,7,0,0
 region 0,0,3,7,0,0,4,7,0,0
 region 1,100001h,3,7,0,0,4,7,0,0
 region 0,1,2,1,0,0,0,0,right,0ffffh
 region 0,1,0,0,left,0ffffh,3,1,0,0
 region 0,1,1,255,0,0,1,1,0,0
 region 0,1,1,1,0,0,1,3,0,0
 region 0,1,1,1,4000h,4,1,2,0,0
 region 0,1,1,1,4000h,0,1,2,0,0
 region 0,2,1,1,3fffh,3,1,2,0,0
 region 0,2,1,1,0,0,1,2,3fffh,2
 region 0,10h,0,0,0f0h,0fff0h,1,1,0,0
 region 0,1,1,1,0,0,0,0,0,0d000h
 region 0,1,0,0,0,0d400h,1,1,0,0
 region 1,8,1,255,0,0,1,255,1,0
 region 0,100000h,0,0,0,0,1,1,0,0
 ; long transfers span four pages, also check both ends after a
 ; backward overlapping move and a forward overlapping move.
 region 0,10000h,0,0,0,5000h,1,1,0,0
 region 0,2,1,1,0,0,0,0,left,0ffffh
 region 0,2,1,1,3ffeh,3,0,0,right,0ffffh
 region 0,0fffch,1,1,0,0,1,1,4,0
 region 0,2,1,1,4,0,0,0,left+2,0ffffh
 region 0,0fffch,1,1,4,0,1,1,0,0
 region 0,2,1,1,0,0,0,0,right+2,0ffffh
zero_dx:
 region 0,4,0,0,left,0ffffh,1,1,0,0
 region 0,4,1,1,0,0,0,0,right,0ffffh
 region 0,4,1,1,0,0,1,2,0,0
stop:
result times (stop-cases)/19*104 db 0
