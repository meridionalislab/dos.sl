; probe ioctl and both dos 4 fastinit vectors without installing an entry.
; fastinit uses bx, cx, dx and di as scratch registers. record them too.
bits 16
cpu 8086
org 100h
    mov bl,[82h]
    sub bl,'A'-1
    mov ax,4408h
    int 21h
    jc fail
    mov [fixed],ax
    mov bp,reply
    mov bx,1
next:
    push bx
    mov ax,122ah
    mov si,0ffffh
    stc
    int 2fh
    pushf
    mov [bp],ax
    mov [bp+2],bx
    mov [bp+4],cx
    mov [bp+6],dx
    mov [bp+8],si
    mov [bp+10],di
    pop ax
    and ax,1
    mov [bp+12],ax
    pop bx
    add bp,14
    inc bx
    cmp bx,3
    jb next
    mov dx,fixed
    mov cx,limit-fixed
    mov bx,1
    mov ah,40h
    int 21h
    jc fail
    mov ax,4c00h
    int 21h
fail:
    mov ax,4c01h
    int 21h
fixed dw 0
reply times 14 dw 0
limit:
