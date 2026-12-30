; read the startup country and page, then request the same country
; explicitly. strip the two case mapper addresses from the report.
bits 16
cpu 8086
org 100h

    cld
    mov ax,3800h
    mov bx,0a5a5h
    mov dx,legacy
    int 21h
    mov [result],ax
    mov [result+2],bx
    sbb byte [result+4],0
    mov word [legacy+18],0
    mov word [legacy+20],0
    mov ax,6501h
    mov bx,-1
    mov cx,41
    mov dx,-1
    mov di,info
    int 21h
    mov [extended],ax
    mov [extended+2],cx
    sbb byte [extended+4],0
    mov word [info+25],0
    mov word [info+27],0

    mov ax,38ffh
    mov bx,[result+2]
    mov dx,-1
    int 21h
    mov [selected],ax
    mov [selected+2],bx
    sbb byte [selected+4],0
    mov ax,6507h
    mov bx,[info+5]
    mov dx,[info+3]
    mov cx,5
    mov di,pointer
    int 21h
    mov [ranges],ax
    mov [ranges+2],cx
    sbb byte [ranges+4],0
    jc output
    push ds
    lds si,[pointer+1]
    lodsw
    mov [es:length],ax
    cmp ax,16
    ja restore
    mov cx,ax
    mov di,lead
    rep movsb
restore:
    pop ds
    push ds
    mov ax,6300h
    int 21h
    mov [es:interim],ax
    sbb byte [es:interim+2],0
    mov cx,[es:length]
    cmp cx,16
    ja finish
    mov di,table
    rep movsb
finish:
    pop ds
output:
    mov dx,result
    mov cx,final-result
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h

result times 5 db 0
legacy times 34 db 0a5h
extended times 5 db 0
info times 41 db 0a5h
selected times 5 db 0
ranges times 5 db 0
length dw 0
lead times 16 db 0
interim times 3 db 0
table times 16 db 0
final:
pointer times 5 db 0
