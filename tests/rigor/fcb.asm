; exercise the file control block interface from a real mode client
bits 16
cpu 8086
section .text
%define offset(x) (x - $$ + 100h)

%assign check 0
%macro expect 2
    %assign check check+1
    cmp %1,%2
    je %%pass
    mov byte [offset(stage)],'0'+(check/10)
    mov byte [offset(stage)+1],'0'+(check % 10)
    jmp fail
%%pass:
%endmacro

%macro service 2
    mov dx,offset(%2)
    mov ah,%1
    int 21h
%endmacro

%macro fcb 3
    service %1,%2
    expect al,%3
%endmacro

; parse an optional separator and preserve missing fields
    mov si,offset(spec)
    mov di,offset(parsed)
    mov ax,2901h
    int 21h
    expect al,1
    expect si,offset(stop)
    expect byte [offset(parsed)],1
    expect word [offset(parsed)+1],'SE'
    expect word [offset(parsed)+7],'??'
    expect word [offset(parsed)+9],'B?'
    expect byte [offset(parsed)+11],'N'
    expect word [offset(parsed)+12],0
    expect word [offset(parsed)+14],0
    mov si,offset(extension)
    mov ax,2906h
    int 21h
    expect al,0
    expect byte [offset(parsed)],1
    expect word [offset(parsed)+1],'SE'
    expect word [offset(parsed)+9],'TX'
    mov si,offset(invalid)
    mov ax,2900h
    int 21h
    expect al,0ffh

; read records across a block boundary and pad the last partial record
    service 1ah,buf
    fcb 0fh,seed,0
    expect byte [offset(seed)],1
    expect word [offset(seed)+14],128
    expect word [offset(seed)+16],10
    mov word [offset(seed)+14],4
    fcb 23h,seed,0
    expect word [offset(seed)+33],3
    fcb 14h,seed,0
    expect word [offset(buf)],'AB'
    expect word [offset(buf)+2],'CD'
    expect byte [offset(seed)+32],1
    fcb 24h,seed,0
    expect word [offset(seed)+33],1
    fcb 21h,seed,0
    expect word [offset(buf)],'EF'
    expect byte [offset(seed)+32],1
    mov cx,3
    fcb 27h,seed,3
    expect cx,2
    expect word [offset(buf)+4],'IJ'
    expect word [offset(buf)+6],0
    expect word [offset(seed)+33],3
    expect byte [offset(seed)+32],3
    fcb 14h,seed,1

; clip a block at the segment limit and reject a physical wrap
    ; keep the final six bytes clear of the int 21h return frame.
    mov sp,0f000h
    mov word [offset(seed)+33],0
    mov dx,0fffah
    mov ah,1ah
    int 21h
    mov cx,2
    fcb 27h,seed,2
    expect cx,1
    expect word [0fffah],'AB'
    push ds
    mov ax,0ffffh
    mov ds,ax
    mov dx,14
    mov ah,1ah
    int 21h
    pop ds
    mov cx,1
    fcb 27h,seed,2
    expect cx,0
    fcb 11h,seed,0ffh
    push ds
    mov ax,0ffffh
    mov ds,ax
    mov ah,0fh
    mov dx,15
    int 21h
    pop ds
    expect al,0ffh
    service 1ah,buf
    fcb 10h,seed,0

; a single random write preserves a gap and a zero block truncates
    fcb 16h,output,0
    mov word [offset(output)+14],4
    mov word [offset(buf)],'AB'
    mov word [offset(buf)+2],'CD'
    fcb 15h,output,0
    expect byte [offset(output)+32],1
    mov word [offset(output)+33],2
    mov word [offset(buf)],'IJ'
    mov word [offset(buf)+2],'KL'
    fcb 22h,output,0
    expect byte [offset(output)+32],2
    expect word [offset(output)+16],12
    mov word [offset(output)+33],1
    fcb 21h,output,0
    expect word [offset(buf)],0
    expect word [offset(buf)+2],0
    mov word [offset(buf)],'EF'
    mov word [offset(buf)+2],'GH'
    mov word [offset(buf)+4],'IJ'
    mov word [offset(buf)+6],'KL'
    mov cx,2
    fcb 28h,output,0
    expect cx,2
    expect word [offset(output)+33],3
    mov word [offset(output)+33],2
    xor cx,cx
    fcb 28h,output,0
    expect cx,0
    expect word [offset(output)+16],8
    fcb 10h,output,0
    fcb 17h,duplicate,0ffh
    fcb 17h,rename,0

; a wildcard search resumes from the original directory after a change
    fcb 11h,pattern,0
    expect byte [offset(buf)],1
    expect byte [offset(buf)+5],'1'
    expect word [offset(buf)+29],1
    service 3bh,subdir
    jc fail
    fcb 12h,pattern,0
    expect byte [offset(buf)+5],'2'
    fcb 12h,pattern,0ffh
    fcb 16h,local,0
    service 3bh,root
    jc fail
    mov byte [offset(local)+32],127
    mov word [offset(local)+14],5
    mov word [offset(buf)],'12'
    mov word [offset(buf)+2],'34'
    mov byte [offset(buf)+4],'5'
    fcb 15h,local,0
    expect word [offset(local)+12],1
    expect byte [offset(local)+32],0
    fcb 10h,local,0
    fcb 17h,wildrename,0
    fcb 11h,pattern,0ffh
    fcb 13h,backup,0
    fcb 13h,backup,0ffh

; a prefixed block carries the attribute byte into the transfer area
    fcb 11h,label,0
    expect byte [offset(buf)],255
    expect byte [offset(buf)+6],8
    expect byte [offset(buf)+7],1
    expect word [offset(buf)+8],'MS'
    expect byte [offset(buf)+19],8
    fcb 16h,hidden,0
    fcb 10h,hidden,0
    fcb 11h,normal,0ffh
    fcb 11h,hidden,0
    expect byte [offset(buf)+19],22h
    fcb 13h,hidden,0
    fcb 0fh,readonly,0
    fcb 15h,readonly,1
    fcb 10h,readonly,0
    fcb 13h,readonly,0ffh
    fcb 16h,readonly,0ffh
    fcb 0fh,baddrive,0ffh
    service 09h,success
    mov ax,4c00h
    int 21h
fail:
    service 09h,failure
    mov ax,4c01h
    int 21h

success db 'FCB passed',13,10,'$'
failure db 'FCB failed '
stage db '--',13,10,'$'
spec db ' ; a:se*.b?n'
stop db ' more',0
extension db '.txt',0
invalid db 'Z:bad',0
subdir db 'SUB',0
root db 92,0
parsed times 37 db 0ffh
seed db 0,'SEED    BIN'
times 25 db 0
output db 0,'OUTPUT  BIN'
times 25 db 0
local db 0,'LOCAL   DAT'
times 25 db 0
duplicate db 0,'OUTPUT  BIN',0,0,0,0,0,'SEED    BIN'
rename db 0,'OUTPUT  BIN',0,0,0,0,0,'RESULT  BIN'
pattern db 0,'TEST?   DAT'
times 25 db 0
wildrename db 0,'TEST?   DAT',0,0,0,0,0,'????????BAK'
backup db 0,'TEST?   BAK'
label db 255,0,0,0,0,0,8,0,'???????????'
times 25 db 0
hidden db 255,0,0,0,0,0,2
normal db 0,'SECRET  TMP'
times 25 db 0
readonly db 0,'LOCKED  DAT'
times 25 db 0
baddrive db 2,'SEED    BIN'
times 25 db 0
buf times 256 db 0a5h
