; the first expanded ramdrive is handle one. show the real allocation
; and exercise an alias of its final sector through dos absolute i/o.
bits 16
cpu 8086
org 100h

 mov di,result
 mov ax,4200h
 int 67h
 mov ax,bx
 stosw
 mov ax,dx
 stosw
 mov ax,4b00h
 int 67h
 mov ax,bx
 stosw
 mov ax,4d00h
 int 67h
 mov dx,1
 mov ax,4c00h
 int 67h
 test ah,ah
 jnz report
 mov [pages],bx
 mov ax,4400h
 xor bx,bx
 int 67h
 test ah,ah
 jnz report
 mov di,boot
 mov ax,4100h
 int 67h
 mov [frame],bx
 push ds
 mov ds,bx
 xor si,si
 mov cx,33
 rep movsb
 pop ds
 mov bx,[pages]
 dec bx
 mov dx,1
 mov ax,4400h
 int 67h
 test ah,ah
 jnz report
 push es
 mov es,[frame]
 mov word [es:3ffeh],5612h
 pop es
 mov dx,[pages]
 mov cl,5
 shl dx,cl
 dec dx
 mov ax,2
 mov bx,buffer
 mov cx,1
 int 25h
 pop ax
 jc report
 mov ax,[buffer+510]
 mov [through_dos],ax
 mov word [buffer+510],0daceh
 mov dx,[pages]
 mov cl,5
 shl dx,cl
 dec dx
 mov ax,2
 mov bx,buffer
 mov cx,1
 int 26h
 pop ax
 jc report
 mov es,[frame]
 mov ax,[es:3ffeh]
 mov [mapped],ax
report:
 mov dx,result
 mov cx,limit-result
 mov bx,1
 mov ah,40h
 int 21h
 mov ax,4c00h
 int 21h
frame dw 0
pages dw 0
result times 18 db 0ffh
boot times 33 db 0
through_dos dw 0
mapped dw 0
limit:
buffer times 512 db 0
