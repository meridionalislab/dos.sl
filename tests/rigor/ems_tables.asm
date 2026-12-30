bits 16
cpu 8086
org 100h
%macro request 2
 mov di,%2
 mov ax,%1
 int 67h
%endmacro
 mov ax,3567h
 int 21h
 cmp word [es:0ah],4d45h
 push ds
 pop es
 jne done
 request 5800h,physical
 mov [count],cx
 request 5900h,hardware
 request 5400h,directory
 request 4e00h,initial
 ; preserve an invalid handle if the small pool cannot satisfy this request.
 mov dx,0ffffh
 mov ax,4300h
 mov bx,6
 int 67h
 xor bx,bx
 mov ax,4400h
 int 67h
 mov ax,4401h
 int 67h
 inc bx
 mov ax,4402h
 int 67h
 request 4e00h,changed
 mov ax,4500h
 int 67h
 request 4e00h,deleted
 mov dx,result
 mov cx,limit-result
 mov bx,1
 mov ah,40h
 int 21h
done: mov ax,4c00h
 int 21h
result:
count dw 0
hardware times 12 db 255
directory times 10 db 255
initial times 96 db 255
changed times 96 db 255
deleted times 96 db 255
physical times 192 db 255
limit:
