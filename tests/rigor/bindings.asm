; device output bypasses the file attached to standard output
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)
%macro dos 1
    mov ah,%1
    int 21h
    jc fail
%endmacro
    mov dx,offset(label)
    mov ah,9
    int 21h
    mov bx,2
    mov dx,offset(error_text)
    mov cx,5
    dos 40h
    mov dx,offset(console)
    mov al,1
    dos 3dh
    mov bx,ax
    mov dx,offset(console_text)
    mov cx,5
    dos 40h
    dos 3eh
    mov dx,offset(name)
    xor cx,cx
    dos 3ch
    mov bx,ax
    mov cx,1
    dos 46h
    dos 3eh
    mov dx,offset(label2)
    mov ah,9
    int 21h
    mov dl,'!'
    mov ah,2
    int 21h
    mov dx,offset(ending)
    mov ah,09h
    int 21h
    mov ax,4c00h
    int 21h
fail:
    mov ax,4c01h
    int 21h
console: db 'CON',0
name: db 'SECOND.TXT',0
label: db 'First',13,10,'$'
label2: db 'Second$'
error_text: db 'Err',13,10
console_text: db 'Con',13,10
ending: db 13,10,'$'
