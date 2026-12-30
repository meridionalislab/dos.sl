; move a transient routine just below the psp allocation limit.
; its offset is deliberately unrelated to the original ip.
bits 16
cpu 8086
org 100h

    jmp short start
target dw 80h,0
high db 'relocated', 13, 10, '$'

transient:
    mov dx,high
    mov ah,09h
    int 21h
    retf
transient_end:

start:
    mov ax,[2]
    sub ax,10h
    mov es,ax
    mov [target+2],ax
    mov di,80h
    mov si,transient
    mov cx,transient_end-transient
    cld
    rep movsb
    ; a second test drops the last four bytes of the input file.
    ; the assembly interpreter should still enforce the input end
    ; on retf even though the same data is present in guest ram.
    mov word [finish+1],4c07h
    mov word [finish+3],21cdh
    call far [target]
finish:
    mov ax,4c07h
    int 21h
