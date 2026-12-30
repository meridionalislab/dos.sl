; lim 4.0 alternate register sets. record es:di in a psp-independent
; form and sample the first mapped word after each request.
bits 16
cpu 8086
org 100h

%macro test 1-3 0a55ah,0abcdh
 mov ax,%1
 mov bx,%2
 mov dx,06677h
 mov di,%3
 int 67h
 mov cx,es
 push di
 push ds
 pop es
 mov di,[next]
 stosw
 mov ax,bx
 stosw
 mov ax,dx
 stosw
 mov ax,ds
 cmp ax,cx
 jne %%other
 mov cx,0ffffh
%%other:
 mov ax,cx
 stosw
 pop ax
 stosw
 push es
 mov es,[frame]
 mov ax,[es:0]
 pop es
 stosw
 mov ax,[context]
 stosw
 mov ax,[context+2]
 stosw
 mov [next],di
%endmacro

 mov ax,4100h
 int 67h
 mov [frame],bx
 mov bx,3
 mov ax,4300h
 int 67h
 xor bx,bx
 mov ax,4400h
 int 67h
 push es
 mov es,[frame]
 mov word [es:0],1234h
 pop es
 test 5b00h
 test 5b01h,0a501h
 test 5b02h
 test 5b04h,0a500h
 test 5b04h,0a501h
 test 5b05h
 test 5b06h
 test 5b07h
 test 5b08h
 test 5b09h
 test 5b01h,0a510h
 test 5b04h,0a5ffh
 test 5b03h
 test 5b01h,0a501h
 test 5b00h
 mov ax,4400h
 mov bx,1
 mov dx,1
 int 67h
 push es
 mov es,[frame]
 mov word [es:0],8765h
 pop es
 test 5b04h,0a501h
 test 5b03h
 test 5b01h,0a501h
 xor ax,ax
 mov es,ax
 test 5b01h,0a500h,0
 test 5b00h
 test 5b01h,0a502h
 test 5b04h,0a501h
 test 5b01h,0a501h
 test 5b03h
 test 5b01h,0a500h,context
 test 5b00h
 ; alter the first page in the supplied context. a get operation
 ; writes the active map back to the same user buffer.
 inc word [context+2]
 test 5b01h,0a500h,context
 mov word [context+2],4444h
 test 5b00h
 test 5b01h,0a501h
 test 5b00h
 test 5b04h,0a502h
 mov bp,15
fill:
 test 5b03h
 dec bp
 jnz fill
 test 5b01h,0a50fh
 test 5b04h,0a50fh
 test 5b04h,0a50eh
 test 5b03h
 test 5b00h
 mov cx,[next]
 mov dx,result
 sub cx,dx
 mov bx,1
 mov ah,40h
 int 21h
 mov ax,4c00h
 int 21h

frame dw 0
next dw result
context times 40 dw 0
result times 60*16 db 0
