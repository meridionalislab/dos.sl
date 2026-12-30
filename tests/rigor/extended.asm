; use 386 instructions with real-mode word operands and addresses.
bits 16
cpu 386
section .text
%define offset(x) (x - $$ + 100h)

; each pair records setcc to memory and the matching near branch.
; lea and stosb preserve the flags for the next pair.
%macro condition 1
    set%1 byte [di]
    lea di,[di+1]
    mov al,1
    j%1 near %%save
    mov al,0
%%save:
    stosb
%endmacro

    ; a one-byte instruction may have fourteen prefixes. with a
    ; nonempty command tail, attempt a fifteenth on the ports only.
    cmp byte [80h],0
    je limit
    db 26h
limit:
    times 14 db 26h
    nop
    cld
    mov di,offset(data)
    mov ax,2505h
    mov dx,offset(handler)
    int 21h
    mov bl,85h
    movzx ax,bl
    stosw
    movsx ax,bl
    stosw
    cmp ax,-123
    sete al
    setne ah
    stosw
    jne near abort
    je near ok
    jmp abort
ok:
    mov ax,-123
    imul ax,ax
    stosw
    mov ax,4000h
    imul ax,ax
    seto ah
    setc al
    stosw
    mov bx,2050h
    bsf ax,bx
    stosw
    bsr ax,bx
    stosw
    xor bx,bx
    bsr ax,bx
    setz al
    mov ah,0
    stosw
    bts bx,15
    bts bx,5
    bt bx,5
    setc al
    btr bx,5
    btc bx,1
    setnc ah
    stosw
    mov ax,bx
    stosw
    mov bx,-2
    bts word [offset(values)+2],bx
    mov ax,[offset(values)]
    stosw
    mov ax,8001h
    mov dx,5123h
    shld ax,dx,4
    stosw
    mov cl,1
    shrd ax,dx,cl
    stosw
    mov ax,ds
    mov fs,ax
    mov gs,ax
    mov bx,fs
    cmp bx,ax
    jne abort
    mov bx,gs
    cmp bx,ax
    jne abort
    mov [offset(ptrs)+2],ds
    lfs bx,[offset(ptrs)]
    push fs
    pop gs
    mov ax,[gs:bx]
    stosw
    mov ax,[fs:bx]
    stosw
    lgs si,[offset(ptrs)]
    mov ax,[gs:si]
    stosw
    mov [offset(ptrs)],sp
    lss sp,[offset(ptrs)]
    xor ax,ax
    bound ax,[offset(range)]
    mov ax,6
    bound ax,[offset(range)]
    stosw
    mov si,offset(flagsets)
    mov cx,32
flags:
    lodsw
    push ax
    popf
    condition o
    condition no
    condition b
    condition ae
    condition z
    condition nz
    condition be
    condition a
    condition s
    condition ns
    condition p
    condition np
    condition l
    condition ge
    condition le
    condition g
    dec cx
    jnz near flags
    mov cx,di
    sub cx,offset(data)
    mov dx,offset(data)
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
abort:
    mov ax,4c01h
    int 21h
handler:
    mov ax,3
    iret
range dw -1,4
values dw 2,0
ptrs dw offset(values),0
flagsets:
%assign mask 0
%rep 32
    dw 202h | (mask & 1) | ((mask & 2) << 1) | ((mask & 12) << 4) | ((mask & 16) << 7)
%assign mask mask + 1
%endrep
data times 34+32*32 db 0
