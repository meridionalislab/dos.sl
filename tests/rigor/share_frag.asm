; leave two small holes in a full share pool. the long name fits
; only after dos moves live records. exercise a second independent
; open across that move and check failed creates and replacements.
bits 16
cpu 8086
org 100h

    mov sp,3ff0h
    mov bx,400h
    mov ah,4ah
    int 21h
    jc fail
    mov bx,100
    mov ah,67h
    int 21h
    jc fail
    mov dx,critical
    mov ax,2524h
    int 21h
    mov di,handles
again:
    mov dx,name
    mov ax,3d40h
    int 21h
    jc fail
    stosw
    inc byte [ones]
    cmp byte [ones],'9'
    jbe check
    mov byte [ones],'0'
    inc byte [ones-1]
check:
    cmp di,handles+150
    jb again
    mov di,results
    mov dx,newfile
    mov ax,5b00h
    call attempt
    mov dx,overwrite
    mov ax,3c00h
    call attempt
    mov dx,name
    mov ax,3d00h
    call attempt
    mov dx,name
    mov ax,3d40h
    call attempt
    mov si,overwrite
    mov ax,6c00h
    mov bx,42h
    mov dx,12h
    call attempt
    mov si,name
    mov ax,6c00h
    mov bx,42h
    mov dx,1
    call attempt
    mov si,newfile
    mov ax,6c00h
    mov bx,42h
    mov dx,10h
    call attempt
    mov dx,alias
    mov ax,3d40h
    call attempt
    mov [other],ax
    mov bx,[handles+10]
    call close
    mov bx,[handles+30]
    call close
    mov dx,longfile
    mov ax,3d40h
    call attempt
    mov [big],ax
    ; compaction moved these records. the alias still has two opens.
    mov word [dpl+2],8
    mov word [dpl+4],1
    mov si,aliasname
    call verify
    mov word [dpl+2],73
    mov word [dpl+4],0
    mov si,physical
    call verify
    mov bx,[handles+18]
    call close
    mov dx,name
    mov ax,3d40h
    call attempt
    mov bx,[other]
    call close
    mov dx,name
    mov ax,3d40h
    call attempt
    mov bx,[big]
    call close
    mov dx,shortfile
    mov ax,3d40h
    call attempt
    mov dx,report
    mov ah,3ch
    xor cx,cx
    int 21h
    jc fail
    mov bx,ax
    mov dx,results
    mov cx,di
    sub cx,dx
    mov ah,40h
    int 21h
    jc fail
    call close
    mov ax,4c00h
    int 21h
fail:
    mov ax,4c01h
    int 21h
close:
    mov ah,3eh
    int 21h
    jc fail
    ret
attempt:
    xor cx,cx
    int 21h
    jc error
    push ax
    xor ax,ax
    stosw
    stosw
    pop ax
    ret
error:
    stosw
    mov ax,5900h
    xor bx,bx
    push di
    push es
    int 21h
    pop es
    pop di
    stosw
    ret
critical:
    mov al,3
    iret

verify:
    push di
    push es
    mov dx,dpl
    mov ax,5d05h
    int 21h
    jc fail
compare:
    lodsb
    cmp al,[es:di]
    jne fail
    inc di
    test al,al
    jnz compare
    pop es
    pop di
    ret

name db 'F00000'
ones db '0.TST',0
alias db '.\F000009.TST',0
aliasname db 'A:\F000009.TST',0
physical db 'A:\'
longfile db '12345678\12345678\12345678\12345678\LONGNAME.DAT',0
newfile db 'NEWNAME.DAT',0
overwrite db 'TRUNCATE.DAT',0
shortfile db 'F000005.TST',0
report db 'RESULT.BIN',0
other dw 0
big dw 0
dpl times 22 db 0
results times 48 db 0
handles:
