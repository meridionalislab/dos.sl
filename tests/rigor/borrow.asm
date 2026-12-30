; check an ah=26h copy and an application-built table.
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)

; a 26h copy and an application-built inline table borrow live slots.
    mov dx,offset(path)
    mov ax,3d00h
    int 21h
    jc abort
    mov bp,ax
    mov ax,cs
    add ax,100h
    mov dx,ax
    mov ah,26h
    int 21h
    mov bx,dx
    mov ah,50h
    int 21h
    mov di,offset(report)
    call read
    mov bx,cs
    mov ah,50h
    int 21h
    mov ax,cs
    add ax,200h
    mov es,ax
    push di
    xor di,di
    xor si,si
    mov cx,128
    rep movsw
    mov [es:36h],ax
    mov bx,bp
    mov byte [es:bx+18h],0ffh
    pop di
    mov bx,es
    push cs
    pop es
    mov ah,50h
    int 21h
    call read
    mov bx,cs
    mov ah,50h
    int 21h
    call read
    mov dx,offset(report)
    mov cx,di
    sub cx,dx
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
abort:
    mov ax,4c01h
    int 21h
read:
    mov byte [di],0
    mov dx,di
    mov bx,bp
    mov cx,1
    mov ah,3fh
    int 21h
    inc di
    stosw
    ret
path db 'IN.TXT',0
report times 9 db 0
