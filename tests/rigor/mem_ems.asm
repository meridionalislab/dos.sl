; leave a sparse handle table for mem /debug. the second name contains
; an embedded zero and the third one occupies the full eight bytes.
bits 16
cpu 8086
org 100h

 mov bp,12
allocate:
 mov ax,5a00h
 xor bx,bx
 int 67h
 test ah,ah
 jnz failed
 dec bp
 jnz allocate
 mov dx,4
 mov ax,4500h
 int 67h
 mov dx,5
 mov si,first
 call name_handle
 mov dx,10
 mov bx,3
 mov ax,5100h
 int 67h
 mov si,second
 call name_handle
 mov dx,12
 mov si,third
 call name_handle
 mov ax,4c00h
 int 21h

name_handle:
 mov ax,5301h
 int 67h
 test ah,ah
 jnz failed
 ret
failed:
 mov ax,4c01h
 int 21h

first db 'LOW',0,0,0,0,0
second db 'test',0,'XYZ'
third db 'EIGHT123'
