; Copyright (c) 2026 David Lucius Severus

; the cursor is a text cell offset
(static cursor u32 (declare (link-name "cursor") (section ".data") (mutable) (used)))

(fn clear () (declare (naked) (link-name "clear"))
  (asm
    (mov 0xb8000 edi) (mov 0x0720 eax) (mov 2000 ecx) (rep stosw)
    (mov @bios_snapshot r11d) (call r11)
    (xor ebx ebx)
    (mov @cursor_update r11d) (jmp r11)))

; write a byte from al to the debug port and the serial and video consoles
(fn putc () (declare (naked) (link-name "putc"))
  (asm
    (cmp 0 dword[@output])
    (mov @redirect_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (push rax) (push rbx) (push rcx) (push rdx) (push rdi) (push rsi)
    (out al 0xe9) (mov al bl)
    (mov 0x3fd edx)
    (mov @tx_wait r11d) (jmp r11)))

(fn tx_wait () (declare (naked) (link-name "tx_wait"))
  (asm
    (in dx al) (test 32 al)
    (mov @tx_wait r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov bl al) (mov 0x3f8 edx) (out al dx)
    (mov dword[@cursor] ebx)
    (cmp 13 al)
    (mov @carriage r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @linefeed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @backspace r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 al)
    (mov @advance r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 al)
    (mov @tab r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 7 ah) (mov 0xb8000 edi)
    (mov ax word[rdi+rbx*2])
    (mov dword[@bios_active] edi) (shl 12 edi)
    (mov ax word[rdi+rbx*2+0x6b8000]) (inc ebx)
    (mov @advance r11d) (jmp r11)))

(fn tab () (declare (naked) (link-name "tab"))
  (asm
    (and -8 ebx) (add 8 ebx)
    (mov @advance r11d) (jmp r11)))

(fn carriage () (declare (naked) (link-name "carriage"))
  (asm
    (mov 0 byte[@cooked_column])
    (mov ebx eax) (xor edx edx) (mov 80 ecx) (div ecx)
    (sub edx ebx)
    (mov @advance r11d) (jmp r11)))

(fn linefeed () (declare (naked) (link-name "linefeed"))
  (asm (add 80 ebx) (mov @advance r11d) (jmp r11)))

(fn backspace () (declare (naked) (link-name "backspace"))
  (asm
    (lea [rbx-1] eax) (test ebx ebx) (cmovne eax ebx)
    (mov @advance r11d) (jmp r11)))

(fn advance () (declare (naked) (link-name "advance"))
  (asm
    (cmp 2000 ebx)
    (mov @video_done r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (sub 80 ebx)
    (mov 0xb8000 edi) (mov 0xb80a0 esi) (mov 1920 ecx) (rep movsw)
    (mov 0x0720 eax) (mov 80 ecx) (rep stosw)
    (mov @bios_snapshot r11d) (call r11)
    (mov @video_done r11d) (jmp r11)))

(fn video_done () (declare (naked) (link-name "video_done"))
  (asm
    (mov @cursor_update r11d) (call r11)
    (pop rsi) (pop rdi) (pop rdx) (pop rcx) (pop rbx) (pop rax)
    (ret)))

(fn cursor_update () (declare (naked) (link-name "cursor_update"))
  (asm
    (mov ebx dword[@cursor])
    (mov @bios_sync_cursor r11d) (call r11)
    (mov 0x3d4 edx)
    (mov 14 al) (out al dx) (inc edx) (mov bh al) (out al dx) (dec edx)
    (mov 15 al) (out al dx) (inc edx) (mov bl al) (out al dx)
    (ret)))

; write a zero terminated byte string from rsi
(fn write () (declare (naked) (link-name "write"))
  (asm
    (lodsb) (test al al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (mov @write r11d) (jmp r11)))

(fn done () (declare (naked) (link-name "return")) (asm (ret)))

(fn newline () (declare (naked) (link-name "newline"))
  (asm (mov @crlf esi) (mov @write r11d) (jmp r11)))
(static crlf (Str 4) (declare (used) (link-name "crlf")) "\r\n")

; print unsigned eax
(fn decimal () (declare (naked) (link-name "decimal"))
  (asm
    (xor ecx ecx) (mov 10 edi)
    (mov @digit_divide r11d) (jmp r11)))

(fn digit_divide () (declare (naked) (link-name "digit_divide"))
  (asm
    (xor edx edx) (div edi) (add 48 edx) (push rdx) (inc ecx)
    (test eax eax)
    (mov @digit_divide r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @digit_write r11d) (jmp r11)))

(fn digit_write () (declare (naked) (link-name "digit_write"))
  (asm
    (pop rax)
    (mov @putc r11d) (call r11)
    (dec ecx)
    (mov @digit_write r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))
