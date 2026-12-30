; touch all four 4 kib partitions of every allocated 16 kib ems page.
; walk in reverse to catch overlapping backing regions and wrong strides.
bits 16
cpu 8086
org 100h
 mov ax,4100h
 int 67h
 mov es,bx
 mov ax,4200h
 int 67h
 mov [count],bx
 mov [total],dx
 mov ax,4300h
 int 67h
 test ah,ah
 jnz report
 xor bx,bx
fill:
 mov ax,4400h
 int 67h
 test ah,ah
 jnz report
 mov [es:0],bx
 mov [es:1000h],bx
 mov [es:2000h],bx
 mov [es:3ffeh],bx
 inc bx
 cmp bx,[count]
 jb fill
check:
 dec bx
 mov ax,4400h
 int 67h
 test ah,ah
 jnz report
 cmp [es:0],bx
 jne report
 cmp [es:1000h],bx
 jne report
 cmp [es:2000h],bx
 jne report
 cmp [es:3ffeh],bx
 jne report
 inc word [checked]
 test bx,bx
 jnz check
 mov ax,4500h
 int 67h
report:
 mov [status],ax
 mov dx,count
 mov cx,8
 mov bx,1
 mov ah,40h
 int 21h
 mov ax,4c00h
 int 21h
count dw 0
total dw 0
checked dw 0
status dw 0
