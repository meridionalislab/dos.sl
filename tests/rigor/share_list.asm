; read the master file table through a dos parameter list.
bits 16
cpu 8086
org 100h

; give the caller a nonzero remote identity. local files still have uid zero.
    mov [dpl+12],ds
    mov word [dpl+18],1234h
    mov word [dpl+20],5678h
    mov dx,critical
    mov ax,2524h
    int 21h

    call list
    mov dx,first
    call op
    mov [one],bx
    mov dx,10
    call claim
    mov bx,[one]
    mov ah,45h
    int 21h
    jc abort
    mov [alias],ax
    mov bx,ax
    mov dx,22
    call claim
    mov dx,second
    call op
    mov [two],bx
; this overlaps the first descriptor and should add no lock.
    mov dx,12
    call claim
    mov dx,third
    call op
    mov [three],bx
    call list
    mov bx,[one]
    call close
    call list
    mov bx,[alias]
    call close
    call list
; reuse a lower descriptor slot while the other open survives.
    mov dx,third
    call op
    mov dx,34
    call claim
    call list
    mov bx,[three]
    call close
    call list
    mov bx,[two]
    call close
    call list

    mov dx,report
    mov cx,[p]
    sub cx,dx
    mov bx,1
    mov ah,40h
    int 21h
    cmp ax,cx
    jne abort
    mov ax,4c00h
    int 21h
abort:
    mov ax,4c01h
    int 21h
critical:
    mov al,3
    iret
op:
    mov ax,3d42h
    int 21h
    jc abort
    mov bx,ax
    ret
close:
    mov ah,3eh
    int 21h
    jc abort
    ret
claim:
    mov ax,5c00h
    xor cx,cx
    xor si,si
    mov di,3
    int 21h
    ret

; each snapshot contains 4 file indices times 3 independent opens.
; fill bx and cx with unrelated values to check the dpl indirection.
list:
    mov word [dpl+2],0
next:
    mov word [dpl+4],0
sft:
    mov bx,0aaaah
    mov cx,0bbbbh
    mov di,0cccch
    mov dx,dpl
    mov ax,5d05h
    int 21h
; preserve ax, bx, cx, carry and the asciiz bytes behind es:di.
    mov si,[p]
    mov [si],ax
    mov [si+2],bx
    mov [si+4],cx
    sbb ax,ax
    mov [si+6],ax
    or ax,ax
    jnz skip
    add si,8
    mov cx,39
copy_name:
    mov al,[es:di]
    mov [si],al
    inc di
    inc si
    test al,al
    loopnz copy_name
skip:
    push ds
    pop es
    add word [p],48
    inc word [dpl+4]
    cmp word [dpl+4],3
    jb sft
    inc word [dpl+2]
    cmp word [dpl+2],4
    jb next
    ret

first db 'one.txt',0
second db '.\ONE.TXT',0
third db 'sub\file.dat',0
dpl times 22 db 0
one dw 0
alias dw 0
two dw 0
three dw 0
p dw report
report times 48*12*7 db 0
