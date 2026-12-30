; short reads share the pending line through the console device
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)
    xor bx,bx
    mov cx,1
    mov dx,offset(buf)
    call read
    mov cx,2
    inc dx
    call read
    add dx,2
    mov cx,8
    mov ah,3fh
    int 21h
    jc fail
    cmp ax,3
    jne fail
    cmp word [offset(buf)],'ab'
    jne fail
    cmp word [offset(buf)+2],'cd'
    jne fail
    cmp word [offset(buf)+4],0a0dh
    jne fail
    mov dx,offset(ok)
    jmp report
read:
    mov ah,3fh
    int 21h
    jc fail
    cmp ax,cx
    jne fail
    ret
fail:
    mov dx,offset(bad)
report:
    mov ah,9
    int 21h
    mov ax,4c00h
    int 21h
ok: db 'Console passed',13,10,'$'
bad: db 'Console failed',13,10,'$'
buf: times 12 db 0
