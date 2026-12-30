; report startup and live dos flags. keep the high byte of dx visible.
bits 16
cpu 8086
org 100h

    mov di,report
    mov ax,0e00h
    xor dx,dx
    int 21h
    stosb
    mov ax,3300h
    call test_call
    mov ax,5400h
    call test_call
    mov ax,3301h
    call test_call
    mov ax,3300h
    call test_call
    mov ax,3302h
    mov dx,0fe2h
    call invoke
    mov ax,3300h
    call test_call
; cpsw calls in dos 4.00 leave dl unchanged. function 5 returns a.
    mov ax,3303h
    call test_call
    mov ax,3304h
    call test_call
    mov ax,3305h
    call test_call
    mov ax,3306h
    call test_call
    mov ax,33ffh
    call test_call
; a final exchange and verify setting remain visible to command.
    mov ax,3302h
    call test_call
    mov ax,2e01h
    xor dx,dx
    call invoke
    mov ax,5400h
    call test_call
    mov dx,report
    mov cx,di
    sub cx,dx
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
test_call:
    mov dx,0cafh
invoke:
    stc
    int 21h
    stosw
    mov ax,dx
    stosw
    sbb al,al
    stosb
    ret
report times 128 db 0
