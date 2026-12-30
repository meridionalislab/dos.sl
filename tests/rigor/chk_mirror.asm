; toggle one unused byte of the second fat on the private chkdsk fixture.
; leave the mismatch visible so the test can check the entire mounted disk.
bits 16
cpu 8086
org 100h

    xor dx,dx
    call read
    cmp word [buffer+11],512
    jne failed
    cmp byte [buffer+16],2
    jne failed
    cmp word [buffer+39],0abcdh
    jne failed
    cmp word [buffer+41],1234h
    jne failed
    mov dx,[buffer+14]
    add dx,[buffer+22]
    push dx
    call read
    pop dx
    xor byte [buffer+511],1
    mov cx,1
    mov bx,buffer
    xor ax,ax
    int 26h
    pop dx
    jc failed
    mov ax,4c00h
    int 21h

read:
    mov cx,1
    mov bx,buffer
    xor ax,ax
    int 25h
    pop dx
    jc failed
    ret

failed:
    mov ax,4c01h
    int 21h

buffer:
    times 512 db 0
