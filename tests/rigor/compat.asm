; check local dos services, the live stack pointer and cp/m entry.
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)

; save each returned ax and carry. feed standard input from a file.
%macro sample 1
    mov ax,%1
    stc
    int 21h
    pushf
    stosw
    pop ax
    and al,1
    stosb
%endmacro
%macro convert 1
    mov si,%1
    mov bp,di
    add di,33
    sample 5300h
%endmacro

    cld
    mov di,offset(report)
    mov dx,di
    add di,16
    sample 5e00h
    mov ax,cx
    stosw
    cmp byte [82h],'Q'
    jne first
    jmp done
first:
    sample 18a5h
    sample 1da5h
    sample 1ea5h
    sample 20a5h
    sample 61a5h
    mov dx,offset(path)
    mov ax,3d02h
    int 21h
    jc abort
    mov bx,ax
    mov cx,3
    mov ah,46h
    int 21h
    jc abort
    sample 680dh
    sample 6a88h
    sample 0300h
    mov dl,'Z'
    sample 0400h
    sample 680dh
    sample 6a88h
    mov bx,0ffffh
    sample 6800h
    sample 6a00h
    mov dx,offset(namebuf)
    mov cx,1234h
    sample 5e01h
    convert offset(floppy)
    convert offset(hard)
    convert offset(big)
    convert offset(nonfat)
    mov ax,sp
    sub ax,[2eh]
    stosw
    mov ax,[30h]
    mov bx,ss
    sub ax,bx
    stosw
    ; copy save_world before a push or an irq reuses the caller's
    ; stack. normalize segment values and positions in this com.
    mov bp,5236h
    mov si,1999h
    mov bx,0998h
    mov cx,3064h
    mov dx,3099h
    cli
    xor ax,ax
    mov ax,19ffh
    stc
    int 21h
back:
    mov si,[2eh]
    mov cx,12
    rep movsw
    sti
    mov ax,cs
    sub [di-10],ax
    sub [di-8],ax
    sub [di-4],ax
    sub word [di-6],offset(back)
    lea ax,[di-24]
    sub [di-14],ax
    and word [di-2],0241h
    sample 0c00h
    sample 0c09h
    sample 0c01h
    mov dl,0ffh
    sample 0c06h
    sample 0c07h
    sample 0c08h
    mov dx,offset(line)
    sample 0c0ah
    mov dl,0ffh
    mov ax,0c06h
    int 21h
    pushf
    stosw
    pop ax
    and ax,40h
    stosw
    mov si,offset(line)
    mov cx,6
    rep movsb
    ; the release floppy can boot with a20 enabled. ask the bios for
    ; the one mib wrap needed by the original, unmodified psp entry.
    call wrapped
    je direct
    mov ax,2400h
    int 15h
    jc abort
    inc byte [offset(restore)]
    call wrapped
    jne abort
direct:
    mov cl,19h
    call $$ + 5 - 100h
    stosw
    mov cl,30h
    call $$ + 5 - 100h
    mov bx,cs
    and bx,0ff00h
    sub ax,bx
    stosw
    cmp byte [offset(restore)],0
    je done
    mov ax,2401h
    int 15h
    jc abort
done:
    mov dx,offset(report)
    mov cx,di
    sub cx,dx
    mov bx,1
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
abort:
    mov ax,4c01h
    int 21h
wrapped:
    push ds
    xor ax,ax
    mov ds,ax
    mov bx,[0c0h]
    dec ax
    mov ds,ax
    cmp bx,[0d0h]
    pop ds
    ret
restore db 0
path db 'AUXDATA.TXT',0
namebuf db 'TEST NAME      ',0
line db 10,0
    times 11 db 0
%macro bpb 8
    dw 512
    db %1
    dw %2
    db %3
    dw %4,%5
    db %6
    dw %7,18,2
    dd 0,%8
%endmacro
floppy: bpb 1,1,2,224,2880,0f0h,9,0
hard:   bpb 1,1,2,512,8192,0f8h,32,0
big:    bpb 4,3,2,512,0,0f8h,200,170000
nonfat: bpb 1,1,0,0,0,0,0,0
report times 300 db 0a5h
