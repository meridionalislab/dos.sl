; exercise independent current directories through the dos guest interface.
bits 16
cpu 8086
org 100h

%macro request 1
    mov ax,%1
    int 21h
    jc fail
%endmacro
%macro expect 2
    cmp %1,%2
    jne fail
%endmacro

    ; change c's current directory without selecting it.
    mov dx,child
    request 3b00h
    mov ah,19h
    int 21h
    expect al,0
    mov si,buffer
    mov dl,3
    request 4700h
    expect word [buffer],'SU'
    expect word [buffer+2],'B'

    ; check the drive count and the packed cds fields from h/cds.h.
    mov byte [stage],'B'
    mov dl,2
    mov ah,0eh
    int 21h
    expect al,26
    mov ah,19h
    int 21h
    expect al,2
    xor dl,dl
    mov ah,0eh
    int 21h
    mov ah,52h
    int 21h
    expect byte [es:bx+21h],26
    les di,[es:bx+16h]
    add di,2*88
    expect word [es:di+67],5000h
    expect word [es:di+79],5
    mov si,physical
    mov cx,10
    repe cmpsb
    jne fail
    push ds
    pop es

    ; the canonical result contains the physical path, including the root.
    mov byte [stage],'C'
    mov si,relative
    mov di,buffer
    request 6000h
    mov si,full
    mov di,buffer
    mov cx,full_end-full
    repe cmpsb
    jne fail
    mov dx,relative
    request 3d00h
    mov bx,ax
    mov cx,5
    mov dx,buffer
    request 3f00h
    expect ax,5
    expect word [buffer],'ch'
    expect word [buffer+2],'il'
    expect byte [buffer+4],'d'
    request 3e00h

    ; a search and an fcb open must use the same directory as the handle.
    mov byte [stage],'D'
    mov dx,relative
    xor cx,cx
    request 4e00h
    expect word [80h+26],5
    mov dx,fcb
    mov ah,0fh
    int 21h
    expect al,0
    expect byte [fcb],3
    expect word [fcb+16],5
    mov dx,fcb
    mov ah,10h
    int 21h
    expect al,0

    ; traversing above c's root must never read a's private file.
    mov byte [stage],'E'
    mov dx,escape
    mov ax,3d00h
    int 21h
    jnc fail
    mov dx,created
    xor cx,cx
    request 3c00h
    mov bx,ax
    mov dx,payload
    mov cx,7
    request 4000h
    expect ax,7
    request 3e00h
    mov dx,ok
    mov ah,9
    int 21h
    mov ax,4c00h
    int 21h
fail:
    mov dx,bad
    mov ah,9
    int 21h
    mov ax,4c01h
    int 21h
child: db 'C:\SUB',0
relative: db 'C:ONE.TXT',0
physical: db 'A:\NT\SUB',0
full: db 'A:\NT\SUB\ONE.TXT',0
full_end:
escape: db 'C:\..\SECRET',0
created: db 'C:GUEST.BIN',0
payload: db 0,1,2,1ah,80h,0feh,0ffh
fcb: db 3,'ONE     TXT'
    times 25 db 0
ok: db 'paths passed',13,10,'$'
bad: db 'failed at '
stage: db 'A',13,10,'$'
buffer: times 128 db 0
