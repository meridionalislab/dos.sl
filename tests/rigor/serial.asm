; read com1 through both interfaces. save the original line control
; before inspecting the divisor latch, then exercise the bios initializer.
bits 16
cpu 8086
org 100h

    mov di,report
    call sample
    mov ax,00e3h
    xor dx,dx
    int 14h
    stosw
    call sample
    mov ax,0002h
    xor dx,dx
    int 14h
    stosw
    call sample
    mov ax,03aah
    mov dx,1
    int 14h
    stosw

    mov dx,0
    mov ax,0121h
    int 14h
    stosw
    mov ax,0222h
    int 14h
    stosw
    mov ax,0455h
    int 14h
    stosw
    mov ax,0707h
    int 14h
    stosw
    call sample
    ; a looped-back byte never reaches a host character device.
    mov dx,03fch
    mov al,1bh
    out dx,al
    mov dx,03f8h
    mov al,5ah
    out dx,al
    mov dx,03fdh
    in al,dx
    stosb
    mov dx,03f8h
    in al,dx
    stosb
    mov dx,03fdh
    in al,dx
    stosb
    mov dx,03fch
    mov al,08h
    out dx,al
    mov dx,03feh
    in al,dx
    mov dx,03ffh
    mov al,71h
    out dx,al
    in al,dx
    stosb
    mov cx,di
    mov dx,report
    sub cx,dx
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h

sample:
    xor dx,dx
    mov ax,0300h
    int 14h
    stosw
    mov dx,03fbh
    in al,dx
    stosb
    mov bl,al
    or al,80h
    out dx,al
    mov dx,03f8h
    in al,dx
    stosb
    inc dx
    in al,dx
    stosb
    mov al,bl
    mov dx,03fbh
    out dx,al
    inc dx
    in al,dx
    stosb
    inc dx
    in al,dx
    stosb
    inc dx
    in al,dx
    stosb
    ret
report:
