; use the installed handler and the current graphics vector independently
bits 16
cpu 8086
section .text

    mov ax,0b000h
    int 2fh
    cmp ax,0b0ffh
    je present
    cmp ax,0b000h
    jne fail
    ; the pc firmware already supplies the upper half of the default font
    mov ax,351fh
    int 21h
    mov ax,es
    or ax,bx
    jz absent
    mov dx,bx
    push es
    pop ds
    mov bx,1
    mov cx,1024
    mov ah,40h
    int 21h
    jc fail
    cmp ax,cx
    jne fail
absent:
    mov ax,4c07h
    int 21h

present:
    mov ax,0b0f7h
    int 2fh
    cmp ax,0b0ffh
    jne fail
    mov ax,0b0f8h
    int 2fh
    cmp ax,0b0f8h
    jne fail

    ; the second word wraps into the start of the scratch segment
    mov ax,cs
    add ax,1000h
    mov ds,ax
    mov bx,0fffeh
    mov word [bx],0ffffh
    mov word [0],0ffffh
    mov ax,0b001h
    int 2fh
    cmp ax,0b0ffh
    jne fail
    cmp bx,0fffeh
    jne fail
    mov si,[bx]
    mov di,[0]
    push cs
    pop ds
    mov ax,351fh
    int 21h
    cmp bx,si
    jne fail
    mov ax,es
    cmp ax,di
    jne fail
    cmp byte [80h],0
    je report
    cmp byte [82h],'v'
    je vector
    ; a change in the last byte must invalidate the entire record
    xor byte [es:bx+1039],1
    jmp done
vector:
    xor ax,ax
    mov es,ax
    push ds
    mov ds,ax
    xor dx,dx
    mov ax,251fh
    int 21h
    pop ds
    ; the resident address is independent of the current vector
    mov bx,400h
    mov word [bx],0ffffh
    mov word [bx+2],0ffffh
    mov ax,0b001h
    int 2fh
    cmp ax,0b0ffh
    jne fail
    cmp [bx],si
    jne fail
    cmp [bx+2],di
    jne fail
    cmp word [es:7ch],0
    jne fail
    cmp word [es:7eh],0
    jne fail
    jmp done
fail:
    mov ax,4c13h
    int 21h
report:
    mov dx,bx
    push es
    pop ds
    mov bx,1
    mov cx,1040
    mov ah,40h
    int 21h
    jc fail
    cmp ax,cx
    jne fail
done:
    mov ax,4c00h
    int 21h
