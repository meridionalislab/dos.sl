; independent 8086 client for the dos 4.00 file action and ioctl interfaces
bits 16
cpu 8086
org 100h

%macro require 2
    cmp %1,%2
    jne fail
%endmacro
%macro request 1
    mov ax,%1
    int 21h
    jc fail
%endmacro
%macro refused 2
    mov ax,%1
    int 21h
    jnc fail
    require ax,%2
%endmacro
%macro attempt 2
    mov si,filename
    mov bx,%1
    xor cx,cx
    mov dx,%2
%endmacro
%macro opened 3
    attempt %1,%2
    request 6c00h
    require cx,%3
    mov bx,ax
%endmacro
%macro check_info 1
    request 4400h
    require dx,%1
%endmacro

    ; reject empty, reserved and impossible actions before creating anything
    attempt 2,0
    refused 6c00h,1
    attempt 2,3
    refused 6c00h,1
    attempt 2,201h
    refused 6c00h,1
    attempt 2,2
    refused 6c00h,2
    attempt 2,1
    refused 6c00h,2
    mov byte [stage],'B'
    opened 2,10h,2
    check_info 40h
    request 4406h
    require al,0
    mov dx,payload
    mov cx,5
    request 4000h
    require ax,5
    check_info 0
    request 4407h
    require al,255
    request 3e00h
    mov byte [stage],'C'
    ; an exclusive create and rejected open modes leave the file intact
    attempt 2,10h
    refused 6c00h,80
    attempt 8,1
    refused 6c00h,12
    attempt 50h,1
    refused 6c00h,12
    opened 0,101h,1
    check_info 40h
    request 4406h
    require al,255
    mov cx,5
    mov dx,buffer
    request 3f00h
    require ax,5
    require word [buffer],'he'
    require word [buffer+2],'ll'
    require byte [buffer+4],'o'
    request 4406h
    require al,0
    mov byte [stage],'D'
    ; files retain their low flags and accept the disk full bit
    mov dx,120h
    request 4401h
    request 440ah
    require dx,140h
    check_info 40h
    request 3e00h
    opened 2,11h,1
    request 3e00h
    opened 2,12h,3
    mov cx,5
    mov dx,buffer
    request 3f00h
    require ax,0
    mov cx,2
    mov dx,payload
    request 4000h
    require ax,2
    request 3e00h
    mov byte [stage],'E'
    ; device status belongs to the underlying descriptor
    mov dx,null
    request 3d02h
    mov bx,ax
    check_info 80c4h
    request 4406h
    require al,255
    mov cx,1
    mov dx,buffer
    request 3f00h
    require ax,0
    check_info 8084h
    request 4500h
    mov si,ax
    mov dx,20h
    request 4401h
    request 3e00h
    mov bx,si
    check_info 80a0h
    request 440ah
    require dx,0a0h
    mov dx,200h
    refused 4401h,13
    check_info 80a0h
    request 3e00h
    refused 4407h,6
    mov byte [stage],'F'
    ; compare drive status and the two independent ways to read the media id
    mov bx,26
    refused 4408h,15
    refused 4409h,15
    mov bx,1
    request 4408h
    require ax,0
    request 4409h
    require dx,842h
    mov dx,media
    request 6900h
    mov dx,second
    mov cx,866h
    request 440dh
    mov si,media
    mov di,second
    mov cx,25
    repe cmpsb
    jne fail
    mov byte [stage],'G'
    mov si,filename
    mov di,buffer
    request 6000h
    mov si,expected
    mov di,buffer
    mov cx,expected_end-expected
    repe cmpsb
    jne fail
    push ds
    mov dl,1
    mov ah,1ch
    int 21h
    mov bl,[bx]
    pop ds
    require bl,0f0h
    require al,1
    require cx,512
    require dx,2847
    ; a nonstandard vector is restored after the round trip
    mov byte [stage],'H'
    request 3562h
    push es
    push bx
    mov dx,payload
    request 2562h
    request 3562h
    require bx,payload
    mov ax,es
    mov bx,ds
    require ax,bx
    pop dx
    pop ds
    request 2562h
    push cs
    pop ds
    mov byte [stage],'I'
    ; create two nonadjacent holes and distinguish the three allocation policies
    push ds
    pop es
    mov bx,1000h
    request 4a00h
    mov bx,40h
    request 4800h
    mov [first],ax
    mov bx,8
    request 4800h
    mov bx,20h
    request 4800h
    mov [best],ax
    mov bx,8
    request 4800h
    mov [last],ax
    mov ax,[first]
    mov es,ax
    request 4900h
    mov ax,[best]
    mov es,ax
    request 4900h
    mov bx,1
    request 5801h
    mov bx,10h
    request 4800h
    require ax,[best]
    mov bx,2
    request 5801h
    mov bx,10h
    request 4800h
    cmp ax,[last]
    jbe fail
    xor bx,bx
    request 5801h
    mov bx,10h
    request 4800h
    require ax,[first]
    mov dx,ok
    mov ah,9
    int 21h
    mov ax,4c00h
    int 21h
fail:
    push cs
    pop ds
    mov dx,bad
    mov ah,9
    int 21h
    mov ax,4c01h
    int 21h
ok db 'DOS services passed',13,10,'$'
bad db 'Failed at '
stage db 'A',13,10,'$'
filename db 'actions.dat',0
expected db 'A:\ACTIONS.DAT',0
expected_end:
null db 'NUL',0
payload db 'hello'
first dw 0
best dw 0
last dw 0
media times 25 db 0
second times 25 db 0
buffer times 128 db 0
