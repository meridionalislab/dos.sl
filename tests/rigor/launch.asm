; run a large mz file and a resident com child from a suspended parent.
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)

; load a flat overlay, then the mz overlay with one relocated word.
    mov sp,700h
    mov di,offset(data)
    mov ax,cs
    add ax,300h
    mov [offset(overlay)],ax
    dec ax
    mov [offset(overlay)+2],ax
    mov dx,offset(flat)
    call load
    mov dx,offset(mz)
    call load
    mov ax,[offset(overlay)+2]
    sub [di-2],ax
; reject an out-of-range fixup without modifying the destination.
    cmp byte [82h],'T'
    jne shrink
    mov bx,offset(overlay)
    mov dx,offset(bad)
    mov ax,4b03h
    int 21h
    jnc abort
    stosw
    call readback
    mov ax,[offset(overlay)+2]
    sub [di-2],ax
shrink:
    mov bx,80h
    mov ah,4ah
    int 21h
    jc abort
    mov ax,cs
    mov [offset(block)+4],ax
    mov [offset(block)+8],ax
    mov [offset(block)+12],ax
    mov bx,offset(block)
    ; a rejected load-only request must leave the parent current
    ; and return every paragraph reserved for the environment and psp.
    cmp byte [82h],'T'
    jne execute
    call largest
    push bx
    mov bx,offset(block)
    mov dx,offset(bad)
    mov ax,4b01h
    int 21h
    jnc abort
    cmp ax,11
    jne abort
    mov ah,62h
    int 21h
    mov ax,cs
    cmp ax,bx
    jne abort
    call largest
    pop ax
    cmp ax,bx
    jne abort
    mov bx,offset(block)
execute:
    mov dx,offset(large)
    mov ax,4b00h
    int 21h
    jc abort
    mov ah,4dh
    int 21h
    stosw
    mov dx,offset(tsr)
    mov bx,offset(block)
    mov ax,4b00h
    int 21h
    jc abort
    mov ah,4dh
    int 21h
    stosw
    mov ah,4dh
    int 21h
    stosw
    int 60h
    stosw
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
largest:
    mov bx,0ffffh
    mov ah,48h
    int 21h
    jnc abort
    ret
load:
    mov bx,offset(overlay)
    mov ax,4b03h
    int 21h
    jc abort
    stosw
readback:
    push ds
    mov ds,[offset(overlay)]
    xor si,si
    movsw
    movsw
    pop ds
    ret
tail db 2,' I',13
tsr db 'TSR.COM',0
large db 'BIG.EXE',0
flat db 'FLAT.OVL',0
mz db 'MZ.OVL',0
bad db 'BAD.OVL',0
block dw 0,offset(tail),0,5ch,0,6ch,0
overlay dw 0,1234h
data times 30 db 0
