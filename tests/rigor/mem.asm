; read the guest-visible layout before releasing a com program's allocation.
; the int 21h/52h pointer can have offset zero. back up one paragraph first.
bits 16
cpu 8086
org 100h
    mov ah,62h
    int 21h
    mov [psp],bx
    mov ax,[2]
    mov [ceiling],ax
    mov ax,[16h]
    mov [parent],ax
    mov ax,[2ch]
    mov [environment],ax
    mov ax,40h
    mov es,ax
    mov ax,[es:13h]
    mov [available],ax
    mov ah,52h
    int 21h
    mov ax,es
    mov [system],ax
    dec ax
    mov es,ax
    mov ax,[es:bx+14]
    mov [arena],ax
    mov ax,[psp]
    dec ax
    mov es,ax
    mov ax,[es:1]
    mov [owner],ax
    mov ax,[es:3]
    mov [size],ax
    mov dx,psp
    mov cx,limit-psp
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
psp dw 0
ceiling dw 0
parent dw 0
environment dw 0
available dw 0
system dw 0
arena dw 0
owner dw 0
size dw 0
limit:
