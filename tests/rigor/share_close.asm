; compare file release by canonical name, uid and uid plus pid.
bits 16
cpu 8086
org 100h

; select one parameter list from a single letter argument.
    mov al,[82h]
    cmp al,'A'
    jb abort
    cmp al,'L'
    ja abort
    mov [letter],al
    sub al,'A'
    xor ah,ah
    mov si,ax
    shl si,1
    shl si,1
    shl si,1
    add si,requests
    mov ax,[si]
    mov [dpl+6],ax
    mov ax,[si+2]
    mov [dpl+18],ax
    mov ax,[si+4]
    cmp ax,-1
    jne have_pid
    mov ax,ds
have_pid:
    mov [dpl+20],ax
    mov [dpl+12],ds
    mov ax,[si+6]
    mov [service],ax
    mov dx,critical
    mov ax,2524h
    int 21h
    mov dx,first
    call op
    mov [one],bx
    mov dx,10
    mov ax,5c00h
    xor cx,cx
    xor si,si
    mov di,3
    int 21h
    mov bx,[one]
    mov ah,45h
    int 21h
    jc abort
    mov [alias],ax
    mov dx,second
    call op
    mov [two],bx
    mov dx,third
    call op
    mov [three],bx

; save the job table before and after the call. check handles, the
; remaining file list and the old reference counts returned by close.
    mov di,report
    call slots
    mov dx,dpl
    mov ax,[service]
    call capture
    call slots
    mov bx,[one]
    call read
    mov bx,[alias]
    call read
    mov bx,[two]
    call read
    mov bx,[three]
    call read
    mov dx,dpl
    mov ax,5d05h
    call capture
    mov word [dpl+2],1
    mov ax,5d05h
    call capture
    mov bx,[one]
    call close
    mov bx,[alias]
    call close
    mov bx,[two]
    call close
    mov bx,[three]
    call close

    mov dx,dest
    xor cx,cx
    mov ah,3ch
    int 21h
    jc abort
    mov bx,ax
    mov dx,report
    mov cx,di
    sub cx,dx
    mov ah,40h
    int 21h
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
slots:
    mov si,18h+5
    movsw
    movsw
    ret
close:
    mov ax,3e00h
    jmp capture
read:
    mov dx,buf
    mov cx,1
    mov ax,3f00h
capture:
    push di
    push es
    int 21h
    pop es
    pop di
    stosw
    sbb ax,ax
    stosw
    ret

first db 'one.txt',0
second db '.\ONE.TXT',0
third db 'sub\file.dat',0
full db 'A:\ONE.TXT',0
relative db 'ONE.TXT',0
lower db 'A:\one.txt',0
missing db 'A:\MISSING',0
subfile db 'A:\SUB\FILE.DAT',0

; name, user, process (-1 is our psp) and dos call.
requests:
dw full,0,0,5d02h
dw 0,0,0,5d03h
dw 0,0,0,5d04h
dw relative,0,0,5d02h
dw lower,0,0,5d02h
dw missing,0,0,5d02h
dw subfile,0,0,5d02h
dw 0,4,0,5d03h
dw 0,0,30,5d04h
dw 0,0,-1,5d04h
dw 0,7,-1,5d04h
dw full,8,6,5d02h

dest db 'CLOSE'
letter db 'A.BIN',0
service dw 0
dpl times 22 db 0
one dw 0
alias dw 0
two dw 0
three dw 0
buf db 0
report times 128 db 0
