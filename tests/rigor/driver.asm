; examine dos's third logical drive. no disk writes.
bits 16
cpu 8086
org 100h

    mov di,report
    mov ah,52h
    int 21h
    mov ax,[es:bx+20h]
    mov [di],ax
    les bx,[es:bx+16h]
    add bx,88*2
    mov ax,[es:bx+67]
    mov [di+2],ax
    mov ax,[es:bx]
    mov [di+4],ax
    push ds
    pop es
    add di,6
    mov bx,3
    mov ax,4408h
    int 21h
    stosw
    mov ax,4409h
    int 21h
    mov ax,dx
    stosw
    mov ax,440eh
    int 21h
    stosw
    mov dx,params
    mov cx,0860h
    mov ax,440dh
    int 21h
    ; dos returns ioscnt over the generic packet, with ah equal to dl.
    sub ah,dl
    stosw
    mov byte [media],1
    mov dx,media
    mov cx,0860h
    mov ax,440dh
    int 21h
    mov dl,3
    mov ah,36h
    int 21h
    stosw
    mov ax,cx
    stosw
    mov ax,dx
    stosw
    push ds
    mov dl,3
    mov ah,32h
    int 21h
    or al,al
    jnz .bad
    mov ax,[bx]
    stosw
    les bx,[bx+19]
    mov ax,[es:bx+4]
    mov [cs:di],ax
.bad:
    pop ds
    mov dx,report
    mov cx,media+32-report
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
report: times 24 db 0
params: times 32 db 0
media: times 256 db 0
