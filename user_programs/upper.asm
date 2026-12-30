; upper <input.txt >output.txt - 16-bit dos .com for fasm or nasm.
org 100h

read_block:
    xor bx,bx                ; standard input
    mov dx,buffer
    mov cx,buffer_end-buffer
    mov ah,3fh
    int 21h
    jc failed
    or ax,ax
    jz done                  ; zero bytes means end of file

; convert only ascii a through z. keep all other bytes unchanged.
    mov si,buffer
    mov cx,ax
next_byte:
    cmp byte [si],'a'
    jb advance
    cmp byte [si],'z'
    ja advance
    sub byte [si],'a'-'A'
advance:
    inc si
    loop next_byte

    mov bx,1                 ; standard output
    mov dx,buffer
    mov cx,si
    sub cx,dx                ; the final block can be short
    mov ah,40h
    int 21h
    jc failed
    cmp ax,cx
    jne failed
    jmp read_block

done:
    mov ax,4c00h
    int 21h
failed:
    mov ax,4c01h
    int 21h

buffer: times 512 db 0
buffer_end:
