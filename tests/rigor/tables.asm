; a job number uses a word even though its system slot is a byte
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)
%macro dos 1
    mov ah,%1
    int 21h
    jc fail
%endmacro
    mov sp,0f00h
    mov bx,100h
    dos 4ah
    mov bx,256
    dos 67h
    cmp word [32h],256
    jne fail
    mov bx,1
    mov cx,255
    dos 46h
    call check_alias
    mov bx,20
    mov ah,67h
    int 21h
    jnc fail
    cmp ax,4
    jne fail
    mov bx,65534
    dos 67h
    cmp word [32h],65534
    jne fail
    call check_alias
    mov bx,255
    dos 3eh
    mov bx,1
    mov cx,65533
    dos 46h
    mov bx,65533
    mov dx,offset(ok)
    mov cx,13
    dos 40h
    dos 3eh
    mov bx,1
    dos 67h
    cmp word [32h],20
    jne fail
    cmp word [34h],18h
    jne fail
    mov ax,4c00h
    int 21h
check_alias:
    push es
    mov ax,[36h]
    mov es,ax
    mov di,[34h]
    mov al,[es:di+1]
    cmp al,[es:di+255]
    jne fail
    pop es
    ret
fail:
    mov dx,offset(bad)
    mov ah,09h
    int 21h
    mov ax,4c01h
    int 21h
ok: db 'Jobs passed',13,10
bad: db 'Jobs failed',13,10,'$'
