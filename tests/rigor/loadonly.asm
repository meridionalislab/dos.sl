; exec 4b01h returns to the caller on its original stack. the child
; exit returns there a second time with the parent psp active.
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)

    mov sp,700h
    mov bx,80h
    mov ah,4ah
    int 21h
    mov ax,cs
    mov [offset(block)+4],ax
    mov [offset(block)+8],ax
    mov [offset(block)+12],ax
    mov bx,offset(block)
    mov dx,offset(path)
    cmp byte [82h],'M'
    jne load
    mov dx,offset(large)
load:
    mov ax,4b01h
    int 21h
back:
    jc abort
    cmp byte [cs:offset(reported)],0
    jne returned
    inc byte [cs:offset(reported)]
    push cs
    pop es
    mov di,offset(data)
    stosw
    mov ax,sp
    stosw
    mov ah,62h
    int 21h
    mov ax,bx
    stosw
    mov ax,[offset(block)+14]
    stosw
    mov ax,[offset(block)+16]
    sub ax,bx
    stosw
    mov ax,[offset(block)+18]
    stosw
    mov ax,[offset(block)+20]
    sub ax,bx
    stosw
    mov ax,ss
    mov cx,cs
    sub ax,cx
    stosw
    lds si,[offset(block)+14]
    lodsw
    stosw
    lodsw
    stosw
    mov ds,bx
    mov ax,[0ah]
    sub ax,offset(back)
    stosw
    mov ax,[0ch]
    sub ax,cx
    stosw
    mov ax,[16h]
    sub ax,cx
    stosw
    push cs
    pop ds
    mov ah,2fh
    int 21h
    mov [di],bx
    inc di
    inc di
    mov cx,di
    sub cx,offset(data)
    mov dx,offset(data)
    mov bx,1
    mov ah,40h
    int 21h
    ; enter exactly where dos told the loader to start, with the
    ; child psp in ds and es and the initial fcb status popped into ax.
    mov ah,62h
    int 21h
    mov ds,bx
    mov es,bx
    cli
    mov ss,[cs:offset(block)+16]
    mov sp,[cs:offset(block)+14]
    sti
    pop ax
    jmp far [cs:offset(block)+18]
returned:
    mov ah,4dh
    int 21h
    mov [offset(data)],ax
    mov dx,offset(data)
    mov cx,2
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
abort:
    mov ax,4c01h
    int 21h
reported db 0
path db 'DATA.COM',0
large db 'BIG.EXE',0
block dw 0,80h,0,5ch,0,6ch,0,0,0,0,0
data times 80 db 0
