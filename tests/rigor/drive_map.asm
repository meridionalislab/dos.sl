; inspect assign through its multiplex api and exercise a mapped drive.
bits 16
cpu 8086
org 100h
    mov ax,0600h
    int 2fh
    cmp ax,06ffh
    je installed
    mov dx,missing
    jmp report
installed:
    mov ax,0601h
    int 2fh
    cmp ax,06ffh
    jne fail
    mov ax,0602h
    int 2fh
    cmp ax,0602h
    jne fail
    push ds
    push es
    pop ds
    mov bx,1
    mov cx,26
    mov dx,103h
    mov ah,40h
    int 21h
    pop ds
    jc fail
    cmp ax,26
    jne fail
    cmp byte [es:104h],1
    jne done
    mov dl,2
    mov ah,36h
    int 21h
    cmp ax,0ffffh
    je fail
    cmp cx,512
    jne fail
    mov dx,path
    mov ax,3d00h
    int 21h
    jc fail
    mov bx,ax
    mov dx,buffer
    mov cx,4
    mov ah,3fh
    int 21h
    jc fail
    cmp ax,4
    jne fail
    mov ah,3eh
    int 21h
    jc fail
    mov dl,1
    mov ah,0eh
    int 21h
    mov ah,19h
    int 21h
    cmp al,1
    jne fail
    xor dl,dl
    mov ah,0eh
    int 21h
    mov dx,buffer
    jmp report
fail:
    mov dx,bad
report:
    mov ah,9
    int 21h
done:
    mov ax,4c00h
    int 21h
missing: db 'absent$'
bad: db 'failed$'
path: db 'B:\MARK.DAT',0
buffer: db '....$'
