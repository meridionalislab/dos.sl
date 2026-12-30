; exercise the path boundary through dos 4.00 services on two volumes.
bits 16
cpu 8086
org 100h

%macro call21 1
    mov ax,%1
    int 21h
    jc fail
%endmacro
%macro expect 2
    cmp %1,%2
    jne fail
%endmacro

    ; verify the splice count, the source cds, its dpb and the host name.
    mov ah,52h
    int 21h
    expect byte [es:bx+20h],2
    expect byte [es:bx+34h],1
    les di,[es:bx+16h]
    add di,88
    expect word [es:di+67],6000h
    expect word [es:di+79],2
    mov si,mount
    mov cx,7
    push di
    repe cmpsb
    pop di
    jne fail
    les di,[es:di+69]
    expect byte [es:di],1
    push ds
    pop es

    ; a joined drive cannot be selected by its former drive letter.
    mov byte [stage],'B'
    mov dl,1
    mov ah,0eh
    int 21h
    mov ah,19h
    int 21h
    expect al,0
    mov si,mount
    mov di,buffer
    call21 6000h
    expect word [buffer],'B:'
    expect word [buffer+2],92
    mov dx,child
    call21 3b00h
    mov dl,1
    mov si,buffer
    call21 4700h
    mov si,logical
    mov di,buffer
    mov cx,8
    repe cmpsb
    jne fail

    mov byte [stage],'C'
    mov si,name
    mov di,buffer
    call21 6000h
    mov si,physical
    mov di,buffer
    mov cx,physical_end-physical
    repe cmpsb
    jne fail
    mov dx,mask
    xor cx,cx
    call21 4e00h
    expect word [80h+26],5

    ; alternate requests on two open files, retaining the findnext state.
    mov byte [stage],'D'
    mov dx,name
    call21 3d00h
    mov [second],ax
    mov dx,primary
    call21 3d00h
    mov [first],ax
    mov bx,[second]
    mov cx,5
    mov dx,buffer
    call21 3f00h
    expect word [buffer],'ch'
    expect byte [buffer+4],'d'
    call21 3e00h
    mov bx,[first]
    mov cx,4
    mov dx,buffer
    call21 3f00h
    expect word [buffer],'ho'
    expect word [buffer+2],'st'
    call21 3e00h
    call21 4f00h
    expect word [80h+26],6

    mov byte [stage],'E'
    mov dx,created
    xor cx,cx
    call21 3c00h
    mov bx,ax
    mov dx,primary
    call21 4300h
    mov dx,payload
    mov cx,7
    call21 4000h
    expect ax,7
    call21 3e00h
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
mount: db 'A:\MNT',0
child: db 'A:\MNT\DOC',0
logical: db 'MNT\DOC',0
name: db 'CHILD.TXT',0
mask: db '*.TXT',0
physical: db 'B:\DOC\CHILD.TXT',0
physical_end:
primary: db 'A:\HOST.TXT',0
created: db 'GUEST.BIN',0
payload: db 0,1,2,1ah,80h,0feh,0ffh
first: dw 0
second: dw 0
ok: db 'paths passed',13,10,'$'
bad: db 'failed at '
stage: db 'A',13,10,'$'
buffer: times 128 db 0
