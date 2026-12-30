; compare server closes of inherited handles and the parent job table.
bits 16
cpu 8086
org 100h

%macro dos 1
    mov ah,%1
    int 21h
    jc abort
%endmacro

    cmp byte [82h],'X'
    je child
    mov sp,1ff0h
    mov bx,200h
    dos 4ah
    ; a nonstandard parent table has one alias beyond the inherited range.
    mov bx,247
    dos 67h
    mov dx,first
    call open
    mov bx,ax
    dos 45h
    mov cx,212
    dos 46h
    mov dx,third
    call open
    mov al,[82h]
    mov [letter],al
    mov [tail+3],al
    mov di,report
    call slots
    mov [params+4],ds
    mov [params+8],ds
    mov [params+12],ds
    mov dx,program
    mov bx,params
    mov ax,4b00h
    int 21h
    jc abort
    mov ah,4dh
    int 21h
    or ax,ax
    jnz abort
    mov di,report+4
    call slots
    call gather
    jmp save

child:
    mov al,[83h]
    mov [letter],al
    mov dx,first
    call open
    mov di,report
    call slots
    mov [dpl+12],ds
    mov word [dpl+6],full
    ; a requests the parent pid, b our own, c every open of one.txt.
    mov ax,[16h]
    mov [dpl+20],ax
    mov ax,5d04h
    cmp byte [letter],'A'
    je request
    mov [dpl+20],ds
    cmp byte [letter],'B'
    je request
    mov ax,5d02h
request:
    mov dx,dpl
    int 21h
    jc abort
    call slots
    call gather
    mov bx,8
    call read
    mov byte [who],'C'
save:
    mov dx,dest
    xor cx,cx
    dos 3ch
    mov bx,ax
    mov dx,report
    mov cx,di
    sub cx,dx
    dos 40h
    mov ax,4c00h
    int 21h
abort:
    mov ax,4c01h
    int 21h
open:
    mov ax,3d42h
    int 21h
    jc abort
    ret
slots:
    push ds
    lds si,[34h]
    add si,5
    movsw
    movsb
    cmp word [es:32h],20
    je fourth
    add si,204
fourth:
    movsb
    pop ds
    ret
gather:
    mov bx,5
    call read
    mov bx,6
    call read
    mov bx,7
    call read
    mov bx,212
read:
    mov dx,buf
    mov cx,1
    mov ax,3f00h
    int 21h
    stosw
    sbb ax,ax
    stosw
    ret
program db 'PARENT.COM',0
first db 'one.txt',0
third db 'sub\file.dat',0
full db 'A:\ONE.TXT',0
dest db 'RUN'
who db 'P'
letter db 'A.BIN',0
params dw 0,tail,0,05ch,0,06ch,0
tail db 3,' XA',13
dpl times 22 db 0
buf db 0
report times 64 db 0
