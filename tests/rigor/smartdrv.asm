; ibm and microsoft dos 4.00 smartaar probe. the test runner appends
; four-byte packets and a terminator. all results go to redirected stdout.
bits 16
cpu 8086
org 100h

%macro result 0
    stosw
    sbb ax, ax
    stosw
%endmacro

    cld
    mov dx, critical
    mov ax, 2524h
    int 21h
    mov di, report
    mov ax, 3d02h
    mov dx, name
    int 21h
    mov bp, ax
    result
    jnc installed
    jmp finish

installed:
    mov bx, bp
    mov ax, 4400h
    int 21h
    result
    mov ax, dx
    stosw
    mov ax, 4406h
    int 21h
    result
    mov ax, 4407h
    int 21h
    result
    mov cx, 1
    mov dx, packet
    mov ah, 3fh
    int 21h
    result
    mov ah, 40h
    int 21h
    result

    ; copy just the stable parts of the device header after nul.
    mov ah, 52h
    int 21h
    les bx, [es:bx+22h]
    mov ax, [es:bx+4]
    mov dx, [es:bx+10]
    mov cx, [es:bx+12]
    mov si, [es:bx+14]
    mov bx, [es:bx+16]
    push ds
    pop es
    stosw
    mov ax, dx
    stosw
    mov ax, cx
    stosw
    mov ax, si
    stosw
    mov ax, bx
    stosw

    ; a short status request leaves all 40 bytes alone.
    mov ax, 4402h
    mov bx, bp
    mov cx, 39
    lea dx, [di+4]
    int 21h
    result
    add di, 40
    mov si, commands

next:
    lodsb
    cmp al, 0ffh
    jne .packet
    jmp finish
.packet:
    mov [packet], al
    lodsb
    mov cl, al
    xor ch, ch
    lodsw
    mov [packet+1], ax
    mov al, [packet]
    cmp al, 90h
    je read_absolute
    cmp al, 91h
    je file_read
    cmp al, 80h
    jae bios
    mov bx, bp
    mov ax, 4403h
    mov dx, packet
    int 21h
    jmp capture

read_absolute:
    ; the reference bios partition begins at sector 63. port images
    ; have their bpb at the start of the disk.
    mov al, [packet+1]
    mov dx, 3150
    cmp al, 2
    jne .request
    sub dx, 63
.request:
    mov bx, buffer
    int 25h
    pop dx
    jnc .ok
    jmp failed
.ok:
    xor ax, ax
    jmp capture

file_read:
    mov al, [packet+1]
    add al, 'A'
    mov [file], al
    mov dx, file
    mov ax, 3d00h
    int 21h
    jnc .opened
    jmp failed
.opened:
    mov bx, ax
    mov dx, buffer
    mov cx, 512
    mov ah, 3fh
    int 21h
    jc failed
    push ax
    mov ah, 3eh
    int 21h
    pop ax
    jmp capture

bios:
    cmp cx, 4
    ja failed
    ; boot tests use a private, preseeded sector. only overwrite it
    ; after a complete match on the old contents and the designated chs.
    cmp al, 83h
    jne .transfer
    cmp cx, 1
    jne failed
    cmp word [packet+1], 0102h
    jne failed
    push si
    push di
    mov si, old_data
    mov di, buffer
    mov cx, 512
    repe cmpsb
    pop di
    pop si
    jne failed
    mov cx, 1
.transfer:
    mov bx, buffer
    mov ah, [packet]
    and ah, 7fh
    cmp ah, 3
    jne .read
    mov bx, new_data
.read:
    mov al, cl
    mov dh, [packet+1]
    mov dl, 80h
    mov ch, 3
    mov cl, [packet+2]
    int 13h
capture:
    result
    mov ax, 4402h
    mov bx, bp
    mov cx, 48
    lea dx, [di+4]
    int 21h
    result
    add di, 48
    jmp next

failed:
    mov ax, 4c01h
    int 21h

finish:
    mov cx, di
    sub cx, report
    mov bx, 1
    mov dx, report
    mov ah, 40h
    int 21h
    cmp byte [write_data], 0
    je .done
    mov dx, buffer
    mov cx, 512
    mov ah, 40h
    int 21h
.done:
    mov ax, 4c00h
    int 21h
critical:
    mov al, 3
    iret

name db 'smartaar', 0
file db 'A:\LINES.BIN', 0
packet dw 0, 0
old_data db 'MSD4TEST'
    times 504 db 0a5h
new_data db 'CACHE_OK'
    times 504 db 05ah
buffer times 2048 db 0
report times 4096 db 0cch
write_data db 0
commands db 0ffh
