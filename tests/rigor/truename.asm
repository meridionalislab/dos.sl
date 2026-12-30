; dos ah=60h consumes asciiz paths at ds:si. save the carry flag and
; ax, plus a bounded result and two bytes just beyond the destination.
bits 16
cpu 8086
org 100h

next:
    mov ah,3fh
    xor bx,bx
    mov cx,128
    mov dx,path
    int 21h
    jc failed
    or ax,ax
    jz done
    cmp ax,128
    jne failed
    mov di,buffer
    mov cx,130
    mov al,0a5h
    rep stosb
    mov si,path
    mov di,81h
    xor cx,cx
    mov cl,[80h]
    mov al,'s'
    or cx,cx
    jz separate
    repne scasb
    jne separate
    mov di,buffer

    ; a second pass uses the same source and destination address.
    mov cx,128
    rep movsb
    mov si,buffer
separate:
    mov di,buffer
    mov ax,60a5h
    int 21h
    mov [result],ax
    mov al,0
    adc al,0
    mov [result+2],al
    mov ah,40h
    mov bx,1
    mov dx,result
    mov cx,133
    int 21h
    jc failed
    jmp next
failed:
    mov ax,4c01h
    int 21h
done:
    mov ax,4c00h
    int 21h

path:   times 128 db 0
result: dw 0
        db 0
buffer: times 130 db 0
