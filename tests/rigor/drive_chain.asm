; follow the live block device list and cross-check each cds far pointer.
bits 16
cpu 8086
org 100h

    mov di,report
    mov ah,52h
    int 21h
    mov ax,[es:bx+20h]
    mov [di],ax
    add di,2
    mov cx,ax
    xor ch,ch
    cmp cx,26
    ja .end
    jcxz .end
    lds si,[es:bx+16h]
    les bx,[es:bx]
.check:
    mov ax,[es:bx]
    mov [cs:di],ax
    mov ax,[si+67]
    mov [cs:di+2],ax
    mov ax,es
    cmp [si+69],bx
    jne .end
    cmp [si+71],ax
    jne .end
    push es
    push bx
    les bx,[es:bx+19]
    mov ax,[es:bx+4]
    mov [cs:di+4],ax
    mov al,[es:bx+10]
    mov [cs:di+6],al
    pop bx
    pop es
    add di,7
    add si,88
    les bx,[es:bx+25]
    loop .check
    mov ax,es
    mov [cs:di],bx
    add di,2
    mov [cs:di],ax
    add di,2
.end:
    push cs
    pop ds
    mov dx,report
    mov cx,di
    sub cx,dx
    mov ah,40h
    mov bx,1
    int 21h
    mov ax,4c00h
    int 21h
report:
