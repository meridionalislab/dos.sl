; files limits independent system opens. share /f accounts for one
; canonical name per file. a duplicated handle must retain both charges.
bits 16
cpu 8086
org 100h

    cld
    mov sp,3ff0h
    mov bx,400h
    mov ah,4ah
    int 21h
    jc fail
    mov bx,300
    mov ah,67h
    int 21h
    jc fail
    mov dx,critical
    mov ax,2524h
    int 21h
    mov si,18h
    mov di,report
    mov cx,5
    rep movsb

    xor bx,bx
    mov bl,[80h]
    mov byte [81h+bx],0
    mov si,81h
skip:
    lodsb
    cmp al,32
    je skip
    dec si
    mov [file],si
    mov di,first
copy:
    lodsb
    cmp al,32
    jbe copied
    stosb
    jmp copy
copied:
    mov byte [si-1],0
    mov byte [di],0
    sub si,6
    mov [digit],si
    xor si,si
    jmp short again
fail:
    mov ax,4c01h
    int 21h

again:
    mov dx,[file]
    mov ax,3d40h
    int 21h
    jc limit
    mov [handles+si],ax
    add si,2
    mov bx,[digit]
    mov cx,3
next:
    inc byte [bx]
    cmp byte [bx],'9'
    jbe again
    mov byte [bx],'0'
    dec bx
    loop next
    jmp fail

limit:
    mov [primary],ax
    mov ax,si
    shr ax,1
    mov [count],ax
    push es
    mov ax,5900h
    xor bx,bx
    int 21h
    pop es
    mov [extended],ax
    mov [details],bx
    mov [locus],ch
    or si,si
    jz fail

    mov bx,[handles]
    mov ah,45h
    int 21h
    jc fail
    mov [alias],ax
    call close
    mov dx,[file]
    call try_open
    mov [held],ax
    mov dx,first
    call try_open
    mov [repeated],ax
    mov bx,[alias]
    call close
    mov dx,[file]
    call try_open
    mov [released],ax

leave:
    sub si,2
    jz write
    mov bx,[handles+si]
    call close
    jmp leave
write:
    mov dx,filename
    mov ah,3ch
    xor cx,cx
    int 21h
    jc fail
    mov bx,ax
    mov ah,40h
    mov cx,report_end-report
    mov dx,report
    int 21h
    jc fail
    call close
    mov ax,4c00h
    int 21h

try_open:
    mov ax,3d40h
    int 21h
    jc failed
    mov bx,ax
    call close
    xor ax,ax
failed:
    ret
close:
    mov ah,3eh
    int 21h
    jc fail
    ret
critical:
    mov al,3
    iret

filename db 'RESULT.BIN',0
file dw 0
digit dw 0
alias dw 0
report times 5 db 0
count dw 0
primary dw 0
extended dw 0
details dw 0
locus db 0
held dw 0
repeated dw 0
released dw 0
report_end:
first times 128 db 0
handles:
