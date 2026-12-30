; exercise dos/misc createcopy with an expanded parent table. record
; the public psps separately from operations on the live handles.
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)
%macro dos 1
    mov ah,%1
    int 21h
    jc abort
%endmacro

    cld
    mov sp,0f00h
    cmp byte [82h],'W'
    je wrap
    mov bx,1000h
    dos 4ah
    mov bx,32
    dos 67h
    mov dx,offset(path)
    xor al,al
    dos 3dh
    mov bx,ax
    mov cx,19
    dos 46h
    mov dx,offset(path)
    mov al,80h
    dos 3dh
    mov byte [53h],0a5h
    mov byte [7fh],0e1h
    mov byte [0ffh],0e2h
    mov di,offset(report)
    mov dx,cs
    call snapshot
    ; a new vector must replace the saved value in both copies.
    mov dx,offset(handler)
    mov ax,dx
    stosw
    mov ax,2523h
    int 21h
    mov dx,cs
    add dx,500h
    mov si,0ab12h
    mov ax,266ah
    stc
    call invoke
    call snapshot
    mov ax,516bh
    stc
    call query
    mov dx,cs
    add dx,600h
    mov si,dx
    add si,123h
    mov ax,556ch
    stc
    call invoke
    call snapshot
    mov ax,626dh
    clc
    call query

    ; the child is current, but 26h still copies the caller's cs.
    mov dx,cs
    add dx,700h
    mov ax,266eh
    clc
    call invoke
    call snapshot
    mov ax,516fh
    stc
    call query

    ; the first file is shared, the second is private. keep an alias
    ; above 19 in the child across switches and a subsequent shrink.
    mov bx,5
    call read
    mov bx,6
    call read
    mov bx,5
    mov ah,3eh
    call invoke
    mov bx,33
    dos 67h
    mov bx,19
    mov cx,32
    dos 46h
    mov bx,cs
    mov ax,5070h
    stc
    call invoke
    mov bx,5
    call read
    mov bx,6
    call read
    mov bx,32
    call read
    mov bx,cs
    add bx,600h
    mov ax,5071h
    clc
    call invoke
    mov bx,32
    call read
    dos 3eh
    mov bx,20
    dos 67h
    mov dx,cs
    add dx,600h
    call snapshot
    mov bx,cs
    mov ax,5072h
    stc
    call invoke
    mov ax,6273h
    stc
    call query
    mov bx,5
    call read
    mov dx,offset(report)
    mov cx,di
    sub cx,dx
write:
    mov bx,1
    dos 40h
    mov ax,4c00h
    int 21h
abort:
    mov ax,4c01h
    int 21h
handler:
    iret

; only on a port's private guest bus. the public file-number pointer
; wraps at offset ffffh, and the 26h destination wraps after 16 bytes.
wrap:
    mov word [34h],0fffch
    mov [36h],cs
    mov word [0fffch],0bbaah
    mov byte [0ffh],0e2h
    mov dx,0ffffh
    mov ah,26h
    int 21h
    xor ax,ax
    mov es,ax
    cmp word [es:8],0bbaah
    jne abort
    cmp word [es:12],20cdh
    jne abort
    cmp byte [es:0efh],0e2h
    jne abort
    ; a 55h child at the top of conventional memory gets the live
    ; handles despite that change to the public pointer.
    mov dx,09ff0h
    mov si,0a000h
    mov ah,55h
    int 21h
    mov ah,62h
    int 21h
    cmp bx,dx
    jne abort
    mov es,bx
    cmp word [es:6],0
    jne abort
    cmp word [es:8],12
    jne abort
    mov ax,[18h]
    cmp ax,[es:18h]
    jne abort
    mov bx,cs
    mov ah,50h
    int 21h
    mov dx,offset(ok)
    mov cx,9
    jmp write
ok db 'wrapped',13,10

snapshot:
    mov ax,dx
    stosw
    push ds
    mov ds,dx
    xor si,si
    mov cx,256
    rep movsb
    pop ds
    ret
query:
    call invoke
    mov ax,bx
    stosw
    ret
read:
    mov dx,di
    mov byte [di],0
    inc di
    mov cx,1
    mov ah,3fh
invoke:
    int 21h
    pushf
    stosw
    pop ax
    and al,1
    stosb
    ret
path db 'DATA',0
report:
