; test the emmxxxx0 character device separately from the int 67h vector.
bits 16
cpu 8086
org 100h

%macro result 0
 stosw
 sbb ax,ax
 stosw
%endmacro

 mov dx,critical
 mov ax,2524h
 int 21h
 mov di,report
 mov dx,name
 mov ax,3d02h
 int 21h
 mov bx,ax
 result
 jc done
 mov ax,4400h
 int 21h
 result
 mov ax,dx
 stosw
 mov ax,4406h
 int 21h
 result
 mov ax,4407h
 int 21h
 result
 mov cx,16
 mov dx,buffer
 mov ax,4402h
 int 21h
 result
 mov ax,4403h
 int 21h
 result
 mov ax,3f00h
 int 21h
 result
 mov ax,4000h
 int 21h
 result
 mov si,buffer
 mov cx,16
 rep movsb
 mov ax,3e00h
 int 21h
 result
 mov si,name
 mov ax,6000h
 int 21h
 add di,16
 mov ah,52h
 int 21h
 les bx,[es:bx+22h]
 push ds
 mov ax,es
 mov ds,ax
 pop es
 lea si,[bx+4]
 movsw
 lea si,[bx+10]
 mov cx,8
 rep movsb
 push es
 pop ds
done:
 mov cx,di
 mov dx,report
 sub cx,dx
 mov bx,1
 mov ah,40h
 int 21h
 mov ax,4c00h
 int 21h
critical:
 mov al,3
 iret
name db 'emmxxxx0',0
buffer db "UNCHANGED-012345"
report times 160 db 0
