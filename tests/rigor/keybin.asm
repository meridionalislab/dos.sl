; capture both bios bytes for each physical key, ending at enter.
bits 16
cpu 8086
org 100h
    cld
    mov di,keys
again:
    xor ah,ah
    int 16h
    stosw
    cmp al,13
    je done
    cmp di,limit
    jb again
    mov ax,4c01h
    int 21h
done:
    mov dx,keys
    mov cx,di
    sub cx,dx
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
keys times 64 dw 0
limit:
