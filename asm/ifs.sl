; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft ifsfunc and filesys. the base configuration has
; no extra ifs drivers. it still installs the resident multiplex handler.
(static ifs_count u16 (declare (section ".data") (mutable) (used) (link-name "ifs_count")))
(static ifs_hidden (Array u8 27) (declare (section ".data") (mutable) (used) (link-name "ifs_hidden")))
(static ifs_config (Str 32) (declare (used) (link-name "ifs_config")) "Invalid configuration\r\n")
(static ifs_again (Str 32) (declare (used) (link-name "ifs_again")) "IFSFUNC already installed\r\n")
(static ifs_switch (Str 24) (declare (used) (link-name "ifs_switch")) "Invalid switch\r\n")
(static ifs_extra (Str 24) (declare (used) (link-name "ifs_extra")) "Too many parameters\r\n")
(static ifs_keyword (Str 24) (declare (used) (link-name "ifs_keyword")) "Invalid keyword\r\n")
(static ifs_range (Str 48) (declare (used) (link-name "ifs_range")) "Parameter value not in allowed range\r\n")
(static ifs_format (Str 32) (declare (used) (link-name "ifs_format")) "Parameter format not correct\r\n")
(static fs_empty (Str 24) (declare (used) (link-name "fs_empty")) "No entries found\r\n")
(static fs_absent (Str 24) (declare (used) (link-name "fs_absent")) "Invalid function\r\n")
(static fs_network (Str 48) (declare (used) (link-name "fs_network")) "NET809: Network request not supported\r\n")

; idispatch restores the fictitious ax on the caller's stack. al becomes
; ffh and bx reports the combined attributes of the empty driver chain.
(fn ifs_query () (declare (naked) (link-name "ifs_query"))
  (asm
    (cmp 0 word[@ifs_count]) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r15+22] eax) (shl 4 eax) (movzx word[r15+8] edx)
    (add edx eax) (inc eax) (and 0xfffff eax)
    (mov byte[rax+0x600000] al) (mov al byte[r15+1]) (mov 255 byte[r15])
    (mov 0 word[r15+6]) (and 0xfffe word[r15+18]) (mov @fetch r11d) (jmp r11)))

(fn ifs_assign () (declare (naked) (link-name "ifs_assign"))
  (asm
    (movzx byte[r15] eax) (sub 7 eax) (cmp 1 eax) (mov @ifs_local r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov -1 eax) (mov -50 edx) (cmp 0 word[@ifs_count]) (cmovne edx eax) (ret)))

(fn ifs_local () (declare (naked) (link-name "ifs_local"))
  (asm
    (movzx byte[r15+4] edx) (inc edx)
    (movzx byte[@last_drive] ecx) (cmp ecx edx)
    (mov @ifs_bad_drive r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (push rax) (mov edx eax) (mov @volume_valid r11d) (call r11) (pop rax)
    (mov @ifs_change r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx ecx) (shl 9 ecx) (cmp 0 byte[rcx+0x9e0000]) (mov @ifs_bad_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ifs_change r11d) (jmp r11)))

(fn ifs_bad_drive () (declare (naked) (link-name "ifs_bad_drive"))
  (asm
    (mov -15 eax) (ret)))

(fn ifs_change () (declare (naked) (link-name "ifs_change"))
  (asm
    (mov @ifs_hidden ebx) (mov al byte[rbx+rdx])
    (mov @last_detail ebx) (mov 1 byte[rbx+2])
    (mov @subst_cds r11d) (call r11) (movzx word[r15] eax) (ret)))

(fn ifsfunc_command () (declare (naked) (link-name "ifsfunc_command"))
  (asm
    (mov @ifs_again edi) (cmp 0 word[@ifs_count]) (mov @ifs_reject r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@cmd_start] esi) (add 7 esi) (mov @parser_skip r11d) (call r11)
    (mov 4 ebx) (cmp 0 byte[rsi]) (mov @ifs_install r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ifs_switch edi) (cmp 47 byte[rsi]) (mov @ifs_reject r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi ebp) (mov @ifs_seek r11d) (jmp r11)))

(fn ifs_seek () (declare (naked) (link-name "ifs_seek"))
  (asm
    (lodsb) (cmp 61 al) (mov @ifs_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test al al) (mov @ifs_seek r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ifs_extra edi) (mov @ifs_reject r11d) (jmp r11)))

(fn ifs_key () (declare (naked) (link-name "ifs_key"))
  (asm
    (mov @ifs_keyword edi) (mov dword[rbp] eax) (or 0x20202020 eax)
    (cmp 0x656d616e eax) (mov @ifs_reject r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rbp+4] al) (or 32 al) (cmp 115 al) (mov @ifs_reject r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov esi edx) (lea [rbp+5] esi) (mov @skip_spaces r11d) (call r11)
    (inc esi) (cmp edx esi) (mov @ifs_reject r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11) (mov @ifs_format edi) (xor ebx ebx)
    (mov @ifs_number r11d) (jmp r11)))

(fn ifs_number () (declare (naked) (link-name "ifs_number"))
  (asm
    (movzx byte[rsi] eax) (sub 48 eax) (cmp 9 eax) (mov @ifs_reject r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (imul 10 rbx rbx) (add rax rbx) (mov ebx eax)
    (cmp rax rbx) (mov @ifs_reject r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (movzx byte[rsi] eax) (sub 48 eax) (cmp 9 eax) (mov @ifs_number r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov byte[rsi] al) (mov @file_delimiters edi) (mov 7 ecx) (repne scasb)
    (mov @ifs_format edi) (mov @ifs_reject r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ifs_range edi) (cmp 255 ebx) (mov @ifs_reject r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (xor edx edx) (mov @file_after r11d) (call r11)
    (mov @ifs_extra edi) (cmp 0 byte[rsi]) (mov @ifs_reject r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ifs_install r11d) (jmp r11)))

(fn ifs_install () (declare (naked) (link-name "ifs_install"))
  (asm
    (inc ebx) (mov bx word[@ifs_count]) (mov 0 byte[@errorlevel])
    (mov @ifs_config esi) (mov @ifs_stderr r11d) (jmp r11)))

(fn ifs_reject () (declare (naked) (link-name "ifs_reject"))
  (asm
    (mov 255 byte[@errorlevel]) (mov edi esi) (mov @ifs_stderr r11d) (jmp r11)))

(fn ifs_stderr () (declare (naked) (link-name "ifs_stderr"))
  (asm
    (mov @filter_detach r11d) (call r11) (mov @write r11d) (call r11) (mov @filter_attach r11d) (call r11) (mov @prompt r11d) (jmp r11)))

(fn filesys_command () (declare (naked) (link-name "filesys_command"))
  (asm
    (mov dword[@cmd_start] esi) (add 7 esi) (xor ebp ebp) (xor r12d r12d)
    (mov @fs_next r11d) (jmp r11)))

(fn fs_next () (declare (naked) (link-name "fs_next"))
  (asm
    (mov @parser_skip r11d) (call r11) (mov esi ebx) (lodsb) (test al al) (mov @fs_result r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fs_token r11d) (jmp r11)))

(fn fs_token () (declare (naked) (link-name "fs_token"))
  (asm
    (lodsb) (mov @file_delimiters edi) (mov 7 ecx) (repne scasb) (mov @fs_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (mov esi ecx) (sub ebx ecx)
    (cmp 47 byte[rbx]) (mov @fs_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx edi) (mov 61 al) (repne scasb)
    (mov @ifs_keyword edx) (mov @fs_reject r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ifs_extra edx) (cmp 4 ebp) (mov @fs_reject r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @fs_accept r11d) (jmp r11)))

(fn fs_option () (declare (naked) (link-name "fs_option"))
  (asm
    (mov @ifs_switch edx) (mov byte[rbx+1] al) (or 32 al) (cmp 100 al) (mov @fs_reject r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2 ecx) (mov @fs_detach r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rbx+2]) (mov @fs_reject r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ifs_format edx) (mov @fs_reject r11d) (jmp r11)))

(fn fs_detach () (declare (naked) (link-name "fs_detach"))
  (asm
    (mov @ifs_format edx) (cmp 1 ebp) (mov @fs_reject r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 r12d) (mov @fs_accept r11d) (jmp r11)))

(fn fs_accept () (declare (naked) (link-name "fs_accept"))
  (asm
    (inc ebp) (xor edx edx) (mov @file_after r11d) (call r11) (mov @fs_next r11d) (jmp r11)))

(fn fs_reject () (declare (naked) (link-name "fs_reject"))
  (asm
    (mov edx esi) (mov 1 byte[@errorlevel]) (mov @message r11d) (jmp r11)))

(fn fs_result () (declare (naked) (link-name "fs_result"))
  (asm
    (mov @fs_empty esi) (mov 202 byte[@errorlevel]) (cmp 2 ebp) (mov @message r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    ; the us c runtime exits with the low byte left by its last call.
    (mov 132 eax) (mov 44 edx) (cmp 2 ebp) (cmovne eax edx)
    (test r12d r12d) (cmovne edx eax) (mov al byte[@errorlevel])
    (mov @fs_absent esi) (mov @fs_network eax) (cmp 0 word[@ifs_count]) (cmovne eax esi)
    (mov @ifs_stderr r11d) (jmp r11)))
