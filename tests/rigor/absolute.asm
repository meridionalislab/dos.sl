; use only the last sector of the disposable test floppy and restore its bytes
bits 16
cpu 8086
org 100h

%macro packet_io 2
    mov word [packet+6],%2
    mov bx,packet
    mov cx,0ffffh
    xor ax,ax
    int %1
    pop dx
    jc fail
%endmacro

    mov ax,ds
    mov [packet+8],ax
    mov [stack_top],sp
    packet_io 25h,saved
    packet_io 26h,pattern
    mov bx,copy
    mov dx,2879
    mov cx,1
    xor ax,ax
    int 25h
    pop dx
    jc fail
    mov byte [stage],'B'
    mov si,pattern
    mov di,copy
    mov cx,512
    repe cmpsb
    jne fail
    mov bx,saved
    mov dx,2879
    mov cx,1
    xor ax,ax
    int 26h
    pop dx
    jc fail
    mov byte [stage],'C'
    packet_io 25h,copy
    mov si,saved
    mov di,copy
    mov cx,512
    repe cmpsb
    jne fail
    cmp sp,[stack_top]
    jne fail
    mov byte [stage],'D'
    ; set the serial with ioctl and restore it with function 69h
    mov bx,1
    mov dx,media
    mov ax,6900h
    int 21h
    jc fail
    mov cx,846h
    mov dx,newid
    mov ax,440dh
    int 21h
    jc fail
    mov dx,checkid
    mov ax,6900h
    int 21h
    jc fail
    cmp word [checkid+2],3210h
    jne fail
    cmp word [checkid+4],7654h
    jne fail
    mov dx,media
    mov ax,6901h
    int 21h
    jc fail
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
ok db 'Sector transfers passed',13,10,'$'
bad db 'Failed at '
stage db 'A',13,10,'$'
stack_top dw 0
packet dd 2879
       dw 1,0,0
newid dw 0,3210h,7654h
      times 19 db 0
media times 25 db 0
checkid times 25 db 0
pattern times 256 dw 0a55ah
saved times 512 db 0
copy times 512 db 0
