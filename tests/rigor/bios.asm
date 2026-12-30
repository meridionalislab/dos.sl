; use a second text page without disturbing the command prompt
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)
%macro expect 2
    cmp %1,%2
    jne fail
%endmacro
    mov ah,0fh
    int 10h
    expect ax,5003h
    mov dx,0402h
    mov bh,1
    mov ah,2
    int 10h
    mov ax,0958h
    mov bx,011eh
    mov cx,3
    int 10h
    mov ah,8
    int 10h
    expect ax,1e58h
    mov ax,0501h
    int 10h
    mov ax,0601h
    mov bh,7
    mov cx,0302h
    mov dx,0404h
    int 10h
    mov dx,0302h
    mov bh,1
    mov ah,2
    int 10h
    mov ah,8
    int 10h
    expect ax,1e58h
    mov ax,0b800h
    mov es,ax
    expect word [es:1004h+3*160],1e58h
    mov ax,0500h
    int 10h
    mov cx,1e61h
    mov ah,5
    int 16h
    expect al,0
    mov ah,1
    int 16h
    jz fail
    expect ax,1e61h
    xor ah,ah
    int 16h
    expect ax,1e61h
    mov ah,2bh
    mov cx,2001
    mov dx,021dh
    int 21h
    expect al,255
    mov ah,2bh
    mov cx,2000
    mov dx,021dh
    int 21h
    expect al,0
    mov ah,2ah
    int 21h
    expect al,2
    expect cx,2000
    expect dx,021dh
    mov ah,2dh
    mov cx,1800h
    xor dx,dx
    int 21h
    expect al,255
    mov dx,offset(ok)
    mov ah,9
    int 21h
    mov ax,4c00h
    int 21h
fail:
    mov ax,0500h
    int 10h
    mov dx,offset(bad)
    mov ah,9
    int 21h
    mov ax,4c01h
    int 21h
ok: db 'BIOS passed',13,10,'$'
bad: db 'BIOS failed',13,10,'$'
