; use runtime segments to exercise far transfers on all three systems
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)

    mov bp,sp
    mov [offset(pair)+2],cs
    mov [offset(direct_call)+3],cs
    mov [offset(direct_jump)+3],cs
    mov [offset(last)+2],cs
    xor dx,dx
    les bx,[offset(pair)]
    mov ax,es
    mov cx,cs
    cmp ax,cx
    jne fail
    cmp bx,offset(routine)
    jne fail
    lds si,[offset(pair)]
    cmp bx,si
    jne fail
    push ax
    call far [offset(pair)]
    cmp sp,bp
    jne fail
    push bx
direct_call:
    db 09ah
    dw offset(routine),0
    cmp sp,bp
    jne fail
    mov di,offset(near_proc)
    push cx
    call di
    cmp sp,bp
    jne fail
    push word [offset(pair)]
    pop cx
    cmp cx,bx
    jne fail
    jmp far [offset(last)]
fail:
    mov ax,4c13h
    int 21h

routine:
    inc dx
    retf 2
near_proc:
    inc dx
    ret 2
last: dw offset(direct_jump),0
pair: dw offset(routine),0

direct_jump:
    db 0eah
    dw offset(checks),0
checks:
    cmp dx,3
    jne fail
    stc
    inc word [offset(counter)]
    jnc fail
    dec word [offset(counter)]
    jnz fail
    cmc
    jc fail
    mov ah,0d5h
    sahf
    mov ah,0
    lahf
    cmp ah,0d7h
    jne fail
    std
    pushf
    cld
    popf
    xor di,di
    mov ax,20cdh
    scasw
    cld
    jne fail
    cmp di,0fffeh
    jne fail
    mov si,0ffffh
    lodsb
    test si,si
    jnz fail

    ; the segment override must survive either prefix order
    mov bx,offset(payload)
    push ds
    xor ax,ax
    mov ds,ax
    mov si,bx
    mov di,offset(report)
    mov cx,2
    db 02eh,0f3h,0a5h
    mov cx,2
    db 0f3h,02eh,0a4h
    mov al,6
    cs xlat
    stosb
    pop ds
    ; the program prefix exposes the dos entry followed by a far return
    mov [offset(service)+2],cs
    mov [offset(quit)+2],cs
    mov ax,3000h
    call far [offset(service)]
    cmp ax,4
    jne broken
    cmp bp,sp
    jne broken

    ; two descending transfers cross zero in separate scratch segments
    push ds
    mov ax,cs
    add ax,1000h
    mov ds,ax
    add ax,1000h
    mov es,ax
    xor si,si
    mov di,1
    mov cx,2
    std
    rep movsb
    cld
    cmp si,0fffeh
    jne broken
    cmp di,0ffffh
    jne broken
    test cx,cx
    jnz broken
    xor si,si
    mov di,1
    mov cx,2
    std
    rep movsw
    cld
    pop ds
    cmp si,0fffch
    jne broken
    cmp di,0fffdh
    jne broken
    test cx,cx
    jnz broken

    ; split the length and payload across a segment boundary in spare memory
    mov ax,cs
    add ax,1000h
    mov es,ax
    mov word [es:0],0aaaah
    mov di,0fffdh
    mov ax,6501h
    mov bx,-1
    mov dx,-1
    mov cx,5
    int 21h
    jc broken
    cmp word [es:0],1
    jne broken
    cmp word [es:0fffeh],2
    jne broken
    mov di,0ffffh
    mov ax,6502h
    mov cx,5
    int 21h
    jc broken
    cmp byte [es:0ffffh],2
    jne broken
    push ds
    lds si,[es:0]
    cmp word [si],128
    pop ds
    jne broken
    push ds
    push es
    pop ds
    mov dx,0fffeh
    mov ax,3800h
    int 21h
    jc broken
    cmp word [0],36
    pop ds
    jne broken
    push cs
    pop es
    mov dx,offset(report)
    mov cx,7
    mov bx,1
    mov ah,40h
    int 21h
    jmp far [offset(quit)]
broken:
    mov ax,4c1fh
    int 21h

service: dw 50h,0
quit: dw 0,0

counter: dw 0
payload: db 'match',13,10
report: times 7 db 0
