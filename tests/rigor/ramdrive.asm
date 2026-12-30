; dos 4.00 ramdrive probe. emit only stable fields shared by all three
; kernels. guest addresses and next allocation hints are local to a boot.
bits 16
cpu 8086
org 100h

%macro service 1
    mov ah, %1
    int 21h
    jc failed
%endmacro

    cld
    mov al, [82h]
    and al, 0dfh
    cmp al, 'M'
    je memory
    mov [folder], al
    mov [source], al
    mov [target], al
    sub al, 'A' - 1
    mov [drive], al
    mov ah, 52h
    int 21h
    mov ax, [es:bx+20h]
    mov [report], ax
    mov dl, [drive]
    mov ah, 36h
    int 21h
    cmp ax, 0ffffh
    je failed
    mov [span], ax
    mov [free], bx
    mov [width], cx
    mov [total], dx
    mov ax, 4408h
    xor bx, bx
    mov bl, [drive]
    int 21h
    jc failed
    mov [fixed], ax
    mov dl, [drive]
    mov ah, 32h
    int 21h
    or al, al
    jnz failed
    mov si, bx
    push cs
    pop es
    mov di, dpb
    mov cx, 19
    rep movsb
    add si, 4
    movsb
    add si, 7
    movsw
    lds si, [bx+19]
    cmp word [si+4], 0800h
    jne failed
    cmp byte [si+10], 1
    jne failed
    push cs
    pop ds
    inc byte [stage]
    xor dx, dx
    call read_sector
    mov si, buffer
    mov di, boot
    mov cx, 128
    rep movsb
    mov dx, [dpb+6]
    call read_sector
    mov si, buffer
    mov di, fat
    mov cx, 16
    rep movsb
    mov dx, [dpb+17]
    call read_sector
    mov si, buffer
    mov di, label
    mov cx, 32
    rep movsb

    ; touch the last sector before allocating any clusters.
    inc byte [stage]
    mov di, pattern
    mov cx, length
    mov al, 7
.fill:
    stosb
    add al, 37
    loop .fill
    mov dx, [boot+19]
    dec dx
    mov ax, [drive]
    dec ax
    mov bx, pattern
    mov cx, 1
    int 26h
    pop ax
    jc failed
    mov dx, [boot+19]
    dec dx
    call read_sector
    mov si, buffer
    mov di, pattern
    mov cx, [width]
    repe cmpsb
    jne failed

    ; a subdirectory and a file spanning several allocation units.
    inc byte [stage]
    mov dx, folder
    service 39h
    mov dx, source
    xor cx, cx
    service 3ch
    mov bx, ax
    mov dx, pattern
    mov cx, length
    service 40h
    cmp ax, length
    jne failed
    xor cx, cx
    xor dx, dx
    mov al, 0
    service 42h
    mov dx, buffer
    mov cx, length
    service 3fh
    cmp ax, length
    jne failed
    mov si, buffer
    mov di, pattern
    mov cx, length
    repe cmpsb
    jne failed
    service 3eh

    inc byte [stage]
    mov dx, source
    mov di, target
    service 56h
    mov dx, target
    mov cx, 2
    mov al, 1
    service 43h
    mov al, 0
    service 43h
    test cx, 2
    jz failed
    mov cx, 2
    mov dx, target
    service 4eh
    cmp word [80h+26], length
    jne failed
    mov ah, 4fh
    int 21h
    jnc failed
    cmp ax, 18
    jne failed
    mov dx, target
    service 41h
    mov dx, folder
    service 3ah
    inc byte [stage]
    mov dl, [drive]
    mov ah, 36h
    int 21h
    cmp bx, [free]
    jne failed
    mov dx, report
    mov cx, end_report - report
    mov bx, 1
    service 40h
    mov ax, 4c00h
    int 21h

memory:
    ; check the transient ceiling and the largest free block after
    ; shrinking the psp to 256 paragraphs. exercise both mcb interfaces.
    mov ax, [2]
    mov [report], ax
    mov ax, cs
    dec ax
    mov es, ax
    mov ax, [es:3]
    mov [report+2], ax
    push cs
    pop es
    ; move the stack into the retained block before releasing the rest.
    mov sp, 0ffeh
    mov bx, 100h
    service 4ah
    mov bx, 0ffffh
    mov ah, 48h
    int 21h
    jnc failed
    mov [report+4], bx
    mov dx, report
    mov cx, 6
    mov bx, 1
    service 40h
    int 20h

read_sector:
    mov ax, [drive]
    dec ax
    mov bx, buffer
    mov cx, 1
    int 25h
    pop ax
    jc failed
    ret

failed:
    push cs
    pop ds
    mov dx, error
    mov ah, 9
    int 21h
    mov ax, 4c01h
    int 21h

error db 'RAMDrive probe failed at '
stage db '1',13,10,'$'
drive dw 0
folder db 'C:\CHECK',0
source db 'C:\CHECK\FILE.DAT',0
target db 'C:\CHECK\OTHER.DAT',0
report dw 0
span dw 0
free dw 0
width dw 0
total dw 0
fixed dw 0
dpb times 22 db 0
boot times 128 db 0
fat times 16 db 0
label times 32 db 0
end_report:
length equ 3077
pattern equ end_report
buffer equ pattern + length
