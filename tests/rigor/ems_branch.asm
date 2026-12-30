; lim 4.0 map-and-call and map-and-jump. measure the guest stack and
; inspect the first window inside the target and after its return.
bits 16
cpu 8086
org 100h

%macro request 1-2 1
 mov si,desc
 mov ax,%1
 mov bx,0a55ah
 mov cx,1234h
 mov dx,%2
 mov word [entered],0
 mov word [inside],0
 mov word [depth],0
 mov word [mask],0
 mov [initial],sp
 stc
 int 67h
 call record
%endmacro

 mov [desc+2],cs
 mov [inner+2],cs
 mov [inner+7],ds
 mov [inner+12],ds
 mov [desc+7],ds
 mov [desc+12],ds
 mov ax,4100h
 int 67h
 mov [frame],bx
 mov bx,3
 mov ax,4300h
 int 67h
 mov bx,1
 mov ax,4400h
 int 67h
 push es
 mov es,[frame]
 mov word [es:0],0bbaah
 mov word [es:10h],66b8h
 mov word [es:12h],0cb77h
 pop es
 xor bx,bx
 mov ax,4400h
 int 67h
 push es
 mov es,[frame]
 mov word [es:0],0efcdh
 pop es
 request 5602h
 request 5603h
 request 5502h
 request 5600h,3
 request 5500h,3
 mov byte [desc+9],30
 request 5600h
 mov byte [desc+9],1
 mov byte [desc+4],30
 request 5600h
 mov byte [desc+4],1
 mov word [newmap],3
 request 5600h
 request 5500h
 mov word [newmap],1
 mov word [newmap+2],30
 request 5600h
 mov word [newmap+2],0
 request 5600h
 mov ax,[frame]
 mov [newmap+2],ax
 mov [oldmap+2],ax
 request 5601h
 mov word [newmap+2],0
 mov word [oldmap+2],0
 mov byte [desc+9],0
 request 5600h
 mov byte [desc+9],1
 mov byte [desc+4],0
 request 5600h
 mov byte [desc+4],1
 mov word [desc],10h
 mov ax,[frame]
 mov [desc+2],ax
 request 5600h
 mov word [desc],nested
 mov [desc+2],cs
 request 5600h
 mov word [desc],jumped
 request 5500h
 jmp end_test
jumped:
 mov [entered],ax
 mov [depth],sp
 call record
end_test:
 mov cx,[next]
 mov dx,result
 sub cx,dx
 mov bx,1
 mov ah,40h
 int 21h
 mov ax,4c00h
 int 21h

; the nested target switches to page zero, then back to one. the
; outer return still uses its saved caller map and stack position.
nested:
 mov si,inner
 mov ax,5600h
 int 67h
 push es
 mov es,[frame]
 mov bx,[es:0]
 pop es
 retf

target:
 mov [entered],ax
 mov [depth],sp
 pushf
 pop word [mask]
 push es
 mov es,[frame]
 mov ax,[es:0]
 mov [inside],ax
 pop es
 mov ax,0defeh
 mov bx,6789h
 mov dx,4567h
 clc
 retf

record:
 mov di,[next]
 stosw
 pushf
 pop ax
 and ax,201h
 stosw
 mov ax,bx
 stosw
 mov ax,cx
 stosw
 mov ax,dx
 stosw
 mov ax,[entered]
 stosw
 mov ax,[inside]
 stosw
 mov ax,[initial]
 cmp word [depth],0
 jne here
 xor ax,ax
here:
 sub ax,[depth]
 stosw
 mov ax,[mask]
 and ax,201h
 stosw
 mov ax,[initial]
 sub ax,sp
 sub ax,2
 stosw
 push es
 mov es,[frame]
 mov ax,[es:0]
 pop es
 stosw
 push di
 mov di,context
 mov ax,4e00h
 int 67h
 pop di
 mov ax,[context+2]
 stosw
 mov [next],di
 ret

desc dw target,0
 db 1
 dw newmap,0
 db 1
 dw oldmap,0
 times 4 dw 0
inner dw target,0
 db 1
 dw oldmap,0
 db 1
 dw newmap,0
 times 4 dw 0
newmap dw 1,0
oldmap dw 0,0
frame dw 0
initial dw 0
entered dw 0
inside dw 0
depth dw 0
mask dw 0
next dw result
context times 80 db 0
result times 30*24 db 0
