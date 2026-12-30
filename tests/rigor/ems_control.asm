; use only the pair returned to this client by the manager. normalize
; its timer-dependent value to an equality check before comparing runs.
bits 16
cpu 8086
org 100h

%macro request 1
 mov ax,%1
 mov bx,[lowword]
 mov cx,[highword]
 mov dx,4567h
 mov di,buffer
 int 67h
 mov di,[next]
 stosw
 mov ax,dx
 stosw
 mov ax,bx
 xor ax,[lowword]
 xor cx,[highword]
 or ax,cx
 stosw
 mov ax,[buffer]
 stosw
 mov [next],di
%endmacro

 mov di,result
 mov word [next],di
 request 5c00h
 request 5c99h
 request 5d02h
 request 5d03h
 mov ax,5d01h
 int 67h
 mov [lowword],bx
 mov [highword],cx
 mov di,[next]
 stosw
 mov [next],di
 request 5900h
 request 5901h
 request 5902h
 request 5b02h
 request 5b09h
 request 5c00h
 request 5d01h
 request 5d00h
 request 5900h
 request 5b02h
 request 5d02h
 request 5d02h
 mov ax,5d00h
 int 67h
 mov [lowword],bx
 mov [highword],cx
 mov di,[next]
 stosw
 mov [next],di
 request 5d01h
 request 5900h
 request 5d02h
 request 5900h
 mov cx,[next]
 mov dx,result
 sub cx,dx
 mov bx,1
 mov ah,40h
 int 21h
 mov ax,4c00h
 int 21h

lowword dw 01234h
highword dw 05678h
next dw result
buffer times 6 dw 0cccch
result times 256 db 0
