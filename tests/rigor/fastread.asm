; reopen the same names under two parents. read across cluster boundaries
; and seek both ways, including a second read within the same extent.
bits 16
cpu 8086
org 100h
    mov al,[82h]
    mov [path],al
    mov bp,positions
again:
    mov dx,path
    mov ax,3d00h
    int 21h
    jc failed
    mov bx,ax
    xor cx,cx
    mov dx,[bp]
    mov ax,4200h
    int 21h
    jc failed
    cmp ax,[bp]
    jne failed
    mov cx,49
    mov dx,buffer
    mov ah,3fh
    int 21h
    jc failed
    cmp ax,49
    jne failed
    mov ah,3eh
    int 21h
    jc failed
    mov bx,1
    mov cx,49
    mov dx,buffer
    mov ah,40h
    int 21h
    jc failed
    xor byte [subdir],1
    add bp,2
    cmp bp,limit
    jb again
    mov ax,4c00h
    int 21h
failed:
    mov ax,4c01h
    int 21h
path db 'A:\D'
subdir db '0\DATA.BIN',0
positions dw 1020,1020,3071,4093,123,100,6111,8189,525,4101,1020,1020
limit:
buffer times 49 db 0
