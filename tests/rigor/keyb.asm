; save registers and cf after each keybi2f request. copy all of the
; active shared table, including the final zero-length state.
bits 16
cpu 8086
org 100h

    mov bp,data
    mov si,pairs
next:
    push si
    mov ax,0123h
    mov es,ax
    mov di,0456h
    mov bx,[si+2]
    mov ax,[si]
    mov cx,1234h
    mov dx,2345h
    stc
    int 2fh
    pushf
    mov [bp],ax
    mov [bp+2],bx
    mov [bp+4],cx
    mov [bp+6],dx
    mov [bp+8],es
    mov [bp+10],di
    pop ax
    and ax,1
    mov [bp+12],ax
    add bp,14
    pop si
    add si,4
    cmp si,endp
    jb next
    cmp word [bp-14],-1
    jne done
    mov si,[es:di+30]
    add si,4
state:
    mov ax,[es:si]
    or ax,ax
    jz header
    add si,ax
    jc error
    cmp si,18dah
    jbe state
error:
    mov ax,4c01h
    int 21h
header:
    mov cx,si
    sub cx,di
    add cx,2
    cmp cx,2048
    ja error
copy:
    mov al,[es:di]
    mov [bp],al
    inc di
    inc bp
    loop copy
done:
    mov bx,1
    mov dx,data
    mov cx,bp
    sub cx,dx
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h

pairs dw 0ad80h,6666h, 0ad81h,437, 0ad81h,850, 0ad81h,999
      dw 0ad82h,1, 0ad82h,0, 0ad82h,-1, 0ad85h,120, 0ad80h,0aah
endp:
data times 9*14+2048 db 0
