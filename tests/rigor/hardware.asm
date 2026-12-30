; compare the bios data area and service results with a 96 mib machine.
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)

    mov di,offset(data)
%macro get 2
    mov ax,%2
    stc
    int %1
    stosw
    pushf
    pop ax
    and ax,1
    stosw
    mov ax,cx
    stosw
    mov ax,dx
    stosw
%endmacro
    xor cx,cx
    xor dx,dx
    get 11h,0
    get 12h,0
    get 1ah,0
    get 1ah,2ffh
    get 1ah,4ffh
    get 15h,8800h
    get 15h,0c100h
    mov ax,es
    push cs
    pop es
    stosw
    ; queue a bios key without consuming it. the dos flush must also
    ; discard the pending bios word, then report no direct input.
    mov cx,1e61h
    mov ah,5
    int 16h
    mov ah,1
    int 16h
    jz abort
    cmp ax,1e61h
    jne abort
    mov ax,0c06h
    mov dl,0ffh
    int 21h
    jnz abort
    or al,al
    jnz abort
    mov ah,1
    int 16h
    jnz abort
    mov ax,58h
    int 29h
    int 28h
    mov cx,di
    sub cx,offset(data)
    mov dx,offset(data)
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
abort:
    mov ax,4c01h
    int 21h
data times 64 db 0
