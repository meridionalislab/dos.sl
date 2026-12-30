; try a rename while two handles refer to the same file.
bits 16
cpu 8086
org 100h

    mov dx,critical
    mov ax,2524h
    int 21h
    mov si,modes
    mov bp,report
next:
    lodsb
    mov dx,source
    mov ah,3dh
    int 21h
    jc fail
    mov bx,ax
    mov ah,45h
    int 21h
    jc fail
    push ax
    push bx
    mov di,dest
    mov dx,source
    mov ah,56h
    int 21h
    mov [bp],ax
    sbb ax,ax
    jz store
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
store:
    mov [bp+2],ax
    pop bx
    call check
    pop bx
    call check
    add bp,4
    cmp word [bp-12],12h
    jne advance
    mov di,source
    mov dx,dest
    mov ah,56h
    int 21h
    jc fail
advance:
    cmp si,ending
    jb next
    mov bx,1
    mov dx,report
    mov cx,12*(ending-modes)
    mov ah,40h
    int 21h
    jc fail
    mov ax,4c00h
    int 21h
check:
    mov dx,byte1
    mov cx,1
    mov ah,3fh
    int 21h
    mov [bp+4],ax
    mov ah,3eh
    int 21h
    mov [bp+6],ax
    add bp,4
    ret
critical:
    mov al,3
    iret
fail:
    mov ax,4c01h
    int 21h

source db 'BOX\X.TXT',0
dest db 'BOX\REN.TXT',0
byte1 db 0
modes db 0,1,2,10h,20h,30h,40h,41h,42h
ending:
report times 12*(ending-modes) db 0
