; invoke twice on the same boot. store page data, check live aliases,
; restore several maps and recover the named handle from a new psp.
bits 16
cpu 8086
org 100h

%macro call67 1
 mov ax,%1
 int 67h
 mov di,[next]
 stosw
 mov [next],di
%endmacro

%macro sample 2
 push es
 mov ax,[frame]
 add ax,%1
 mov es,ax
 mov ax,[es:%2]
 pop es
 mov di,[next]
 stosw
 mov [next],di
%endmacro

 mov ax,4100h
 int 67h
 mov [frame],bx
 mov si,tag
 mov ax,5401h
 int 67h
 test ah,ah
 jz recover
 mov bx,3
 call67 4300h
 mov si,tag
 call67 5301h
 mov di,handle_name
 mov ax,5300h
 int 67h
 xor bx,bx
 call67 4400h
 call67 4401h
 inc bx
 call67 4402h
 push es
 mov es,[frame]
 mov word [es:0],1234h
 mov word [es:3fffh],0a5b6h
 mov word [es:5234h],8765h
 mov word [es:8000h],0cdefh
 pop es
 sample 0,0
 sample 0,1234h
 sample 0,3fffh
 sample 0,4000h
 sample 0,7fffh
 sample 0,8000h
 ; distinct handles cannot take an existing eight-byte name.
 push dx
 mov bx,1
 call67 4300h
 mov si,tag
 call67 5301h
 call67 4500h
 pop dx
 call67 4700h
 mov di,context
 mov ax,4e00h
 int 67h
 mov si,by_number
 mov cx,3
 call67 5000h
 sample 0,0
 sample 0,4000h
 call67 4800h
 sample 0,0
 sample 0,4000h
 mov ax,[frame]
 mov [segments+2],ax
 mov [by_segment+2],ax
 add ax,400h
 mov [segments+4],ax
 mov [by_segment+6],ax
 mov si,segments
 mov di,partial
 mov ax,4f00h
 int 67h
 mov si,by_segment
 mov cx,2
 call67 5001h
 sample 0,0
 mov si,partial
 call67 4f01h
 sample 0,0
 sample 0,4000h
 mov si,by_number
 mov cx,3
 call67 5000h
 mov si,context
 call67 4e01h
 sample 0,0
 sample 0,4000h
 sample 0,8000h
 mov si,corrupt
 call67 4e01h
 mov si,corrupt
 call67 4f01h
 mov si,bad_slot
 call67 5000h
 mov si,bad_segment
 call67 5001h
 jmp short report
recover:
 mov di,handle_name
 mov ax,5300h
 int 67h
 sample 0,0
 sample 0,8000h
 xor bx,bx
 call67 4403h
 sample 0,0c000h
 call67 4500h
 mov si,tag
 call67 5401h
report:
 mov dx,result
 mov cx,[next]
 sub cx,dx
 mov bx,1
 mov ah,40h
 int 21h
 mov ax,4c00h
 int 21h

frame dw 0
tag db 'MSDOS400'
segments dw 2,0,0
by_number dw 1,0,1,1,0,2
by_segment dw 1,0,1,0
bad_slot dw 0,255
bad_segment dw 0,0d001h
corrupt dw 0ffffh
context times 80 db 0ffh
next dw samples
result:
handle_name times 8 db 0
partial times 10 db 0
samples times 128 db 0
