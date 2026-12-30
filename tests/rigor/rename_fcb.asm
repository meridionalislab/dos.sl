; rename through int 21h/17h in a private directory. report the status
; and extended error of each operation, then return to the root.
bits 16
cpu 8086
org 100h

    mov dx,box
    mov ah,3bh
    int 21h
    jc failed
    mov di,report
    mov si,cases
again:
    mov dx,si
    mov ah,17h
    int 21h
    stosb
    test al,al
    jz success
    push ds
    push es
    push si
    push di
    xor bx,bx
    mov ah,59h
    int 21h
    pop di
    pop si
    pop es
    pop ds
    jmp short status
success:
    xor ax,ax
status:
    stosw
    add si,37
    cmp si,ending
    jb again
    mov dx,root
    mov ah,3bh
    int 21h
    jc failed
    mov dx,report
    mov cx,3*((ending-cases)/37)
    mov bx,1
    mov ah,40h
    int 21h
    jc failed
    mov ax,4c00h
    int 21h
failed:
    mov ax,4c01h
    int 21h

box db 'BOX',0
root db '\',0
%macro pair 2
    db 0,%1,0,0,0,0,0,%2
    times 9 db 0
%endmacro
cases:
    pair 'MISSING DAT','NEW     DAT'
    pair 'Z       TXT','Z       TXT'
    pair 'Z       TXT','PROTECT TXT'
    pair 'X       TXT','NUL     BIN'
    pair 'ZZZ        ','SUB        '
    pair 'W          ','HIDE       '
    pair 'T       B  ','SYS        '
    pair 'HIDE       ','SHOWN      '
    pair 'SYS        ','VISIBLE    '
    pair '????????TXT','????????BAK'
    pair '????????BAK','COMMON  BAK'
    pair 'ZZZ        ','?Q      BIN'
    pair 'COMMON  BAK','RENAMED DAT'
    pair 'T       B  ','T       C  '
ending:
report times 3*((ending-cases)/37) db 0
