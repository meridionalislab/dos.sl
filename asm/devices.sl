; Copyright (c) 2026 David Lucius Severus

; character output follows standard output even after a forced duplicate
(static character_active u8 (declare (section ".data") (mutable) (used) (link-name "character_active")))
(static character_byte u8 (declare (section ".data") (mutable) (used) (link-name "character_byte")))
(static reading_console u8 (declare (section ".data") (mutable) (used) (link-name "reading_console")))
(static console_pos u32 (declare (section ".data") (mutable) (used) (link-name "console_pos")))
(static console_end u32 (declare (section ".data") (mutable) (used) (link-name "console_end")))
(static console_text (Array u8 128) (declare (section ".data") (mutable) (used) (link-name "console_text")))

(fn open_device () (declare (naked) (link-name "open_device"))
  (asm
    (cmp 16 byte[@open_request])
    (mov @already_exists r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@descriptor] ebx)
    (mov 0 dword[rbx]) (mov 0 dword[rbx+4]) (mov dl byte[rbx+10])
    (mov 0xc0 eax) (mov 0xc4 ecx) (cmp 6 dl) (cmove ecx eax)
    (mov 0xd3 ecx) (cmp 7 dl) (cmove ecx eax)
    (mov al byte[rbx+11])
    (mov @register_open r11d) (jmp r11)))

(fn guest_output () (declare (naked) (link-name "guest_output"))
  (asm
    (push rcx) (mov 1 ecx) (mov @number_output r11d) (call r11)
    (pop rcx) (ret)))

(fn number_output () (declare (naked) (link-name "number_output"))
  (asm
    (mov dword[@handle_shadow] r10d)
    (cmp 255 byte[r10+rcx])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov al byte[@character_byte]) (mov 1 byte[@character_active])
    (push rax) (push rbx) (push rcx) (push rdx) (push rsi) (push rdi)
    (push rbp) (push r12) (push r13) (push r14) (push r15)
    (mov qword[r15] rax) (push rax)
    (mov cx word[r15+6]) (mov 1 word[r15+2])
    (mov @handle_write r11d) (call r11)
    (pop rax) (pop r15) (mov rax qword[r15])
    (pop r14) (pop r13) (pop r12) (pop rbp)
    (pop rdi) (pop rsi) (pop rdx) (pop rcx) (pop rbx) (pop rax)
    (mov 0 byte[@character_active])
    (ret)))

(fn character_pointer () (declare (naked) (link-name "character_pointer"))
  (asm
    (mov @character_byte esi) (mov 1 eax)
    (ret)))

; retain unread console bytes between short handle reads
(fn read_console () (declare (naked) (link-name "read_console"))
  (asm
    (cmp 0 word[r15+2])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@console_pos] esi) (cmp dword[@console_end] esi)
    (mov @console_take r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 1 byte[@reading_console]) (mov @console_text edi)
    (mov @filter_detach r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn console_key () (declare (naked) (link-name "console_key"))
  (asm
    (cmp 13 al)
    (mov @console_enter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @console_enter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 al)
    (mov @console_stop r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al)
    (mov @console_stop r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @console_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @console_text edx) (add 126 edx) (cmp edx edi)
    (mov @poll r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (stosb)
    (mov @putc r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn console_erase () (declare (naked) (link-name "console_erase"))
  (asm
    (cmp @console_text edi)
    (mov @poll r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec edi) (mov @erase_key esi)
    (mov @write r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn console_enter () (declare (naked) (link-name "console_enter"))
  (asm
    (mov 0x0a0d ax) (stosw)
    (mov @console_stop r11d) (jmp r11)))

(fn console_stop () (declare (naked) (link-name "console_stop"))
  (asm
    (mov 0 byte[@reading_console]) (mov @console_text eax)
    (mov eax dword[@console_pos]) (mov edi dword[@console_end])
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @console_take r11d) (jmp r11)))

(fn console_take () (declare (naked) (link-name "console_take"))
  (asm
    (mov @data_pointer r11d) (call r11)
    (mov esi edi) (mov dword[@console_pos] esi) (mov dword[@console_end] ecx)
    (sub esi ecx) (movzx word[r15+2] edx) (cmp edx ecx) (cmova edx ecx)
    (cmp ecx eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov ecx eax) (rep movsb) (mov esi dword[@console_pos])
    (ret)))
