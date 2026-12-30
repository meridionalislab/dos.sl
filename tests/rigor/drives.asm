; compare the drive block and the media service against the boot sector
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)
%macro expect 2
    cmp %1,%2
    jne fail
%endmacro
    mov bx,offset(buffer)
    xor dx,dx
    mov cx,1
    xor ax,ax
    int 25h
    pop dx
    jc fail
    expect word [offset(buffer)+11],512
    mov dx,offset(media)
    mov ax,6900h
    mov bx,1
    int 21h
    jc fail
    mov ax,[offset(buffer)+39]
    expect ax,[offset(media)+2]
    mov ax,[offset(buffer)+41]
    expect ax,[offset(media)+4]
    push ds
    mov dl,1
    mov ah,32h
    int 21h
    expect al,0
    expect word [bx+2],512
    expect word [bx+6],1
    expect byte [bx+8],2
    expect word [bx+9],224
    expect word [bx+11],33
    expect word [bx+15],9
    expect word [bx+17],19
    pop ds
    mov ax,6c00h
    xor bx,bx
    xor cx,cx
    mov dx,1
    mov si,offset(filename)
    int 21h
    jc fail
    expect cx,1
    mov bx,ax
    mov ah,3eh
    int 21h
    jc fail
    mov ax,5801h
    mov bx,1
    int 21h
    jc fail
    mov ax,5800h
    int 21h
    expect ax,1
    mov dx,offset(ok)
    mov ah,9
    int 21h
    mov ax,4c00h
    int 21h
fail:
    push cs
    pop ds
    mov dx,offset(bad)
    mov ah,9
    int 21h
    mov ax,4c01h
    int 21h
ok: db 'Drive passed',13,10,'$'
bad: db 'Drive failed',13,10,'$'
filename: db 'README.TXT',0
media: times 25 db 0
buffer: times 512 db 0
