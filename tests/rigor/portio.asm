; exercise string port i/o and aux over com1 loopback.
bits 16
cpu 386
section .text
%define offset(x) (x - $$ + 100h)

    mov di,offset(data)
    mov dx,3ffh
    mov si,offset(scratch)+1
    mov cx,2
    std
    rep outsb
    cld
    mov cx,2
    rep insb
    mov dx,3fch
    mov al,1fh
    out dx,al
    mov dx,3f8h
    mov al,58h
    out dx,al
    mov ah,03h
    int 21h
    stosw
    mov dl,59h
    mov ah,04h
    int 21h
    stosw
    mov dx,3f8h
    in al,dx
    stosb
    mov dx,3fch
    mov al,8
    out dx,al
    mov cx,di
    sub cx,offset(data)
    mov dx,offset(data)
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
scratch db 9ah,45h
data times 8 db 0
