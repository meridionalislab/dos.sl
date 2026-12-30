; chain a resident hook to the original int 21h service.
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)

; keep a file open in the resident job table. callers switch psps
; to read it, retaining the shared file position across shell loads.
    mov sp,0700h
    cmp byte [82h],'I'
    jne query
    mov dx,offset(path)
    mov ax,3d00h
    int 21h
    jc abort
    mov [offset(file)],ax
    mov ax,3521h
    int 21h
    mov [offset(old)],bx
    mov [offset(old)+2],es
    mov ax,2521h
    mov dx,offset(hook)
    int 21h
    mov ax,3105h
    mov dx,20h
    int 21h
abort:
    mov ax,4c01h
    int 21h
hook:
    cmp ax,0ee55h
    je special
    jmp far [cs:offset(old)]
special:
    mov ax,715ah
    iret
old dd 0
file dw 0
path db 'IN.TXT',0
query:
    mov ax,3521h
    int 21h
    cmp byte [82h],'U'
    je unload
    mov ax,0ee55h
    int 21h
    mov [offset(data)],ax
    mov ax,3000h
    int 21h
    mov [offset(data)+2],ax
    mov bx,es
    mov ah,50h
    int 21h
    mov bx,[es:offset(file)]
    mov cx,1
    mov dx,offset(data)+4
    mov ah,3fh
    int 21h
    jc abort
    mov bx,cs
    mov ah,50h
    int 21h
    mov bx,1
    mov cx,5
    mov dx,offset(data)
    mov ah,40h
    int 21h
    mov ax,4c00h
    int 21h
unload:
    lds dx,[es:offset(old)]
    mov ax,2521h
    int 21h
    mov ah,49h
    int 21h
    jc abort
    mov ax,4c00h
    int 21h
data times 5 db 0
