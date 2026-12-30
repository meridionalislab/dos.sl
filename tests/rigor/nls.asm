; call the country mapper and copy the pointed tables into a portable report
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)

%macro success 1
    mov ax,%1
    stc
    int 21h
    jc fail
%endmacro

%macro rejected 1
    mov ax,%1
    clc
    int 21h
    jnc fail
    cmp ax,1
    jne fail
%endmacro

%macro query 4
    mov di,offset(%2)
    mov bx,-1
    mov dx,-1
    mov cx,%3
    success 6500h+%1
    cmp ax,437
    jne fail
    cmp cx,%4
    jne fail
    cmp byte [di],%1
    jne fail
%endmacro

%macro table 3
    query %1,reply,41,5
    push ds
    lds si,[di+1]
    cmp word [si],%3
    jne fail
    mov di,offset(%2)
    mov cx,%3+2
    rep movsb
    pop ds
%endmacro

    cld
    success 6601h
    cmp ax,6601h
    jne fail
    cmp bx,437
    jne fail
    cmp dx,437
    jne fail
    rejected 6602h
    mov bx,850
    rejected 6602h
    rejected 6600h

    mov dx,-1
    rejected 3800h
    rejected 382ch
    success 3801h
    mov dx,offset(legacy)
    rejected 382ch
    success 3800h
    cmp ax,1
    jne fail
    cmp bx,1
    jne fail
    success 38ffh
    mov ax,7f61h
    call far [offset(legacy)+18]
    cmp ax,7f61h
    jne fail
    mov al,82h
    call far [offset(legacy)+18]
    cmp ax,7f45h
    jne fail

    mov di,offset(partial)
    mov cx,4
    mov bx,437
    mov dx,1
    rejected 6501h
    cmp byte [di],0aah
    jne fail
    mov cx,5
    success 6501h
    cmp cx,5
    jne fail
    cmp word [di+1],2
    jne fail
    cmp byte [di+5],0aah
    jne fail
    mov cx,8
    success 6501h
    cmp cx,8
    jne fail
    mov bx,850
    rejected 6501h
    mov bx,437
    mov dx,44
    rejected 6502h
    mov dx,1
    rejected 6503h
    rejected 6508h
    query 1,extended,64,41
    ; omit process dependent pointers from the report
    mov si,offset(legacy)+18
    add di,25
    mov cx,2
    repe cmpsw
    jne fail
    xor ax,ax
    mov [si-2],ax
    mov [si-4],ax
    mov [di-2],ax
    mov [di-4],ax
    table 2,upper,128
    table 4,fileupper,128
    table 5,filechars,22
    table 6,collate,256
    table 7,dbcs,0

    mov dx,4201h
    success 6301h
    mov dx,4200h
    success 6302h
    cmp dx,4200h
    jne fail
    success 6300h
    cmp word [si],0
    jne fail
    sub si,2
    cmp si,[cs:offset(reply)+1]
    jne fail
    mov ax,ds
    push cs
    pop ds
    cmp ax,[offset(reply)+3]
    jne fail

    mov dx,4261h
    success 6520h
    cmp dx,4241h
    jne fail
    cmp ax,6541h
    jne fail
    mov dx,4282h
    success 6520h
    cmp dx,4245h
    jne fail
    mov dx,offset(counted)
    xor cx,cx
    success 6521h
    cmp ax,6521h
    jne fail
    mov cx,4
    success 6521h
    cmp ax,6543h
    jne fail
    mov dx,offset(terminated)
    success 6522h
    cmp ax,6500h
    jne fail
    mov dl,'Y'
    success 6523h
    cmp ax,1
    jne fail
    mov dl,'y'
    success 6523h
    cmp ax,1
    jne fail
    mov dl,'N'
    success 6523h
    test ax,ax
    jnz fail
    mov dl,'n'
    success 6523h
    test ax,ax
    jnz fail
    mov dl,'?'
    success 6523h
    cmp ax,2
    jne fail
    rejected 65a0h

    mov dx,offset(report)
    mov cx,end_report-report
    mov bx,1
    success 4000h
    mov ax,4c07h
    int 21h
fail:
    mov ax,4c01h
    int 21h

reply: times 5 db 0
report:
legacy: times 25 db 0aah
partial: times 9 db 0aah
extended: times 42 db 0aah
upper: times 130 db 0
fileupper: times 130 db 0
filechars: times 24 db 0
collate: times 258 db 0
dbcs: dw 0
counted: db 'a',0,82h,'cd'
terminated: db 'x',81h,'z',0,'q'
end_report:
