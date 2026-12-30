; use one program for the parent and the child
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)
%macro dos 1
    mov ah,%1
    int 21h
    jc fail
%endmacro
    cmp byte [80h],0
    jne child
    mov sp,0ff0h
    mov bx,100h
    dos 4ah
    mov dx,offset(file)
    xor al,al
    dos 3dh
    mov bx,ax
    cmp bx,5
    jne fail
    dos 45h
    cmp ax,6
    jne fail
    ; leave one slot for exec before the child inherits fifteen aliases
    mov bx,247
    dos 67h
    mov bx,5
    mov si,239
duplicate:
    dos 45h
    dec si
    jnz duplicate
    call check_table
    mov bx,6
    mov cx,1
    mov dx,offset(char)
    dos 3fh
    cmp byte [offset(char)],'A'
    jne fail
    mov word [offset(block)+4],ds
    mov word [offset(block)+8],ds
    mov word [offset(block)+12],ds
    mov dx,offset(program)
    mov bx,offset(block)
    xor al,al
    dos 4bh
    mov ah,4dh
    int 21h
    cmp ax,42
    jne fail
    call check_table
    mov bx,5
    mov cx,1
    mov dx,offset(char)
    dos 3fh
    cmp byte [offset(char)],'C'
    jne fail
    mov ah,62h
    int 21h
    mov ax,ds
    cmp ax,bx
    jne fail
    mov dx,offset(ok)
    mov ah,9
    int 21h
    mov ax,4c00h
    int 21h
check_table:
    cmp word [32h],247
    jne fail
    push es
    mov ax,[36h]
    mov es,ax
    mov di,[34h]
    mov al,[es:di+5]
    cmp al,[es:di+245]
    jne fail
    cmp byte [es:di+246],255
    jne fail
    pop es
    ret
child:
    cmp word [32h],20
    jne fail
    cmp byte [80h],2
    jne fail
    cmp byte [82h],'X'
    jne fail
    mov ax,ds
    cmp ax,[16h]
    je fail
    mov bx,6
    dos 3eh
    mov dx,offset(extra)
    xor al,al
    dos 3dh
    mov bx,5
    mov cx,1
    mov dx,offset(char)
    dos 3fh
    cmp byte [offset(char)],'B'
    jne fail
    dos 3eh
    mov ax,4c2ah
    int 21h
fail:
    mov dx,offset(bad)
    mov ah,9
    int 21h
    mov ax,4c01h
    int 21h
block: dw 0,offset(tail),0,05ch,0,06ch,0
tail: db 2,' X',13
extra: db 'README.TXT',0
file: db 'ABC.TXT',0
program: db 'PROCESS.COM',0
char: db 0
ok: db 'Process passed',13,10,'$'
bad: db 'Process failed',13,10,'$'
