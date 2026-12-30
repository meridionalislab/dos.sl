; exercise non-power-of-two records across fat clusters on a real dos floppy.
bits 16
cpu 8086
org 100h

%macro service 2
    mov dx,%2
    mov ah,%1
    int 21h
    stosb
%endmacro

    mov di,report
    mov dx,buf
    mov ah,1ah
    int 21h
    service 0fh,source
    mov word [source+14],173
    service 23h,source
    mov ax,[source+33]
    stosw
    mov word [source+33],1
    mov cx,12
    service 27h,source
    mov ax,cx
    stosw
    mov ax,[source+33]
    stosw
    service 10h,source

    service 16h,target
    mov word [target+14],173
    mov cx,12
    service 28h,target
    mov ax,cx
    stosw
    mov ax,[target+16]
    stosw
    mov word [target+33],4
    xor cx,cx
    service 28h,target
    mov ax,[target+16]
    stosw
    service 10h,target

    service 0fh,target
    mov word [target+14],173
    mov word [target+33],14
    service 22h,target
    mov ax,[target+16]
    stosw
    service 10h,target

    mov bx,1
    mov dx,report
    mov cx,di
    sub cx,dx
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h

source db 0,'INPUT   DAT'
    times 25 db 0
target db 0,'DEST    DAT'
    times 25 db 0
report times 64 db 0
buf times 2076 db 0e5h
