; compare legacy country changes, nonresident table queries and cx limits.
; the offsets for the callback and the tables depend on the guest layout.
bits 16
cpu 8086
org 100h

    cld
    mov di,results
    xor ax,ax
    mov cx,(requests_end-requests)/8*154
    rep stosw
    mov bp,requests
    mov si,results
next:
    mov di,reply
    mov ax,0a5a5h
    mov cx,22
    rep stosw
    mov di,reply
    mov ax,[bp]
    mov bx,[bp+2]
    mov cx,[bp+4]
    mov dx,[bp+6]
    int 21h
    mov [si],ax
    mov [si+2],bx
    mov [si+4],cx
    mov [si+6],dx
    sbb byte [si+8],0
    jnc success
    push es
    mov ax,5900h
    xor bx,bx
    int 21h
    pop es
    mov [si+302],ax
    mov [si+304],bx
    mov [si+306],cx
    jmp store
success:
    cmp byte [bp+1],38h
    jne extended
    cmp dx,-1
    je store
    mov word [di+18],0
    mov word [di+20],0
    jmp short store
extended:
    cmp byte [bp+1],65h
    jne store
    cmp byte [bp],1
    jne pointer
    mov word [di+25],0
    mov word [di+27],0
    jmp short store
pointer:
    mov bx,di
    mov di,si
    push ds
    lds si,[bx+1]
    lodsw
    mov word [es:reply+1],0
    mov word [es:reply+3],0
    cmp ax,256
    ja fail
    mov [es:di+54],ax
    mov cx,ax
    ; nlsfunc reads a 256-byte record including the ten-byte header.
    ; avoid treating bytes beyond that buffer as table data.
    cmp ax,246
    jbe copy
    mov cx,246
copy:
    push di
    add di,56
    rep movsb
    pop si
    pop ds
store:
    push si
    lea di,[si+9]
    mov si,reply
    mov cx,44
    rep movsb
    pop si
    add si,308
    add bp,8
    cmp bp,requests_end
    jae report
    jmp next
fail:
    mov ax,4c01h
    int 21h
report:
    mov dx,results
    mov cx,si
    sub cx,dx
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h

requests:
    dw 3800h,0a5a5h,41,reply
    dw 3821h,0a5a5h,41,reply
    dw 38ffh,358,41,reply
    dw 38ffh,999,41,reply
    dw 3800h,0a5a5h,41,reply
    dw 6501h,850,41,33
    dw 6501h,-1,41,33
    dw 6501h,850,41,-1
    dw 6501h,0,41,45
    dw 6501h,0,41,999
    dw 6501h,852,41,33
    dw 6501h,850,4,33
    dw 6501h,850,5,33
    dw 6501h,850,24,33
    dw 6501h,850,80,33
    dw 6500h,850,41,33
    dw 6503h,850,41,33
    dw 6502h,850,41,33
    dw 6504h,850,41,33
    dw 6505h,850,41,33
    dw 6506h,850,41,33
    dw 6507h,932,41,81
    dw 6507h,934,41,82
    dw 6501h,437,41,81
    dw 6501h,437,41,88
    dw 6501h,-1,41,-1
    dw 3800h,0a5a5h,41,-1
    dw 3821h,0a5a5h,41,-1
    dw 3800h,0a5a5h,41,reply
    dw 6601h,0a5a5h,41,-1
    dw 6501h,-1,41,-1
    dw 38ffh,358,41,-1
    dw 3800h,0a5a5h,41,reply
    dw 6601h,0a5a5h,41,-1
    dw 38ffh,999,41,-1
    dw 3800h,0a5a5h,41,reply
    dw 3851h,0a5a5h,41,-1
    dw 6507h,-1,41,-1
    dw 6501h,-1,41,-1
    dw 6602h,0,41,437
    dw 6601h,0a5a5h,41,-1
    dw 6602h,437,41,437
    dw 6501h,-1,41,-1
    dw 6602h,852,41,437
    dw 6602h,65535,41,437
    dw 6501h,65535,41,0
    dw 6501h,0,41,33
    dw 6503h,-1,41,-1
    dw 6503h,850,41,999
    dw 6507h,936,41,86
    dw 6501h,938,41,88
    dw 6501h,862,41,972
    dw 6501h,863,41,2
    dw 6501h,864,41,785
    dw 6501h,860,41,351
    dw 6501h,865,41,45
requests_end:
reply times 44 db 0
results:
