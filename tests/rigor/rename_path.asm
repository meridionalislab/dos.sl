; report carry, ax and the extended error for int 21h/56h.
bits 16
cpu 8086
org 100h

    mov dx,box
    mov ah,3bh
    int 21h
    jc failed
    mov si,cases
    mov bp,report
again:
    lodsw
    mov dx,ax
    lodsw
    mov di,ax
    mov ax,56a5h
    int 21h
    mov [bp+1],ax
    sbb ax,ax
    mov [bp],al
    jz success
    push ds
    push es
    push si
    push bp
    xor bx,bx
    mov ah,59h
    int 21h
    pop bp
    pop si
    pop es
    pop ds
success:
    mov [bp+3],ax
    add bp,5
    cmp si,ending
    jb again
    mov dx,root
    mov ah,3bh
    int 21h
    jc failed
    mov dx,report
    mov cx,5*((ending-cases)/4)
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
    dw %%old,%%new
    section .data
%%old db %1,0
%%new db %2,0
    section .text
%endmacro
cases:
    pair '','TARGET'
    pair 'ZZZ',''
    pair 'A:','TARGET'
    pair 'ZZZ','A:'
    pair 'ZZZ','A:\BOX'
    pair 'ZZZ','SUB\..'
    pair 'ZZZ','SUB\'
    pair 'ZZZ','NO\NUL'
    pair 'ZZZ','SUB\.'
    pair 'ZZZ','\BOX\'
    pair 'ZZZ','NO\'
    pair 'X.TXT\Y','NEW'
    pair 'X..TXT','NEW'
    pair '.TXT','NEW'
    pair 'MISSING','NO\Q'
    pair 'MISSING','NUL'
    pair 'MISSING','Z:Y'
    pair 'MISSING','A:'
    pair 'MISSING','*'
    pair 'A:\BOX','B:X'
    pair 'B:\','A:X'
    pair 'A:/BOX','\NEW'
    pair 'MISSING','OTHER'
    pair 'NO\Y','OTHER'
    pair 'Z:Y','OTHER'
    pair 'ZZZ','Z:OTHER'
    pair 'ZZZ','NO\Y'
    pair 'ZZZ','SUB\NO\Y'
    pair 'ZZZ','B:NEW'
    pair 'MISSING','B:NEW'
    pair 'ZZZ','ZZZ'
    pair 'ZZZ','SUB'
    pair 'ZZZ','X.TXT'
    pair 'X.TXT','HIDE'
    pair 'X.TXT','SYS'
    pair 'Z.TXT','NUL.BIN'
    pair 'CON','OTHER'
    pair 'ZZZ','SUB\CON'
    pair 'X.TXT','X.*'
    pair 'X.*','Y.TXT'
    pair 'W','?.BAK'
    pair '?.TXT','OTHER'
    pair 'AB*\X','OTHER'
    pair 'ZZZ','?\OTHER'
    pair 'Z:NO','*'
    pair 'Z:NO','NO\Y'
    pair 'NO\Y','Z:NO'
    pair 'ZZZ','\'
    pair 'ZZZ','SUB\'
    pair 'ZZZ','.'
    pair '\BOX','\BOX2'
    pair '.','\OTHER'
    pair '..','\OTHER'
    pair 'SUB','\NEWSUB'
    pair 'SUB','SUB\NESTED'
    pair 'SUB','SUB2'
    pair 'Z.TXT','PROTECT.TXT'
    pair 'HIDE','SHOWN'
    pair 'SYS','VISIBLE'
    pair 'x.txt','sub2\moved.bin'
    pair 'SUB2\MOVED.BIN','A:\BOX\TARGET'
    pair 'SUB2\..\ZZZ','SUB2\ABC'
    pair 'W','SUB2\NOTHING'
    pair 'T.B','TOOLONGNAME.LONG'
    pair 'A:ABCDEF12.ABC','ABC.DEF'
    pair 'SUB2','FINAL'
    pair '\ZZZ','\ROOT.DAT'
    pair '\ROOT.DAT','\BOX\FINAL\ABC'
    pair 'FINAL\ABC','FINAL\..\ZZZ'
    pair 'ZZZ','..'
    pair 'TARGET','\TARGET2'
    pair '\TARGET2','A:\BOX\TARGET'
ending:
report times 5*((ending-cases)/4) db 0
