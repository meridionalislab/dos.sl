; Copyright (c) 2026 David Lucius Severus

; keyb, ms-dos 4.00, ibm and microsoft.
(static kb_default (Str 16) (declare (used) (link-name "kb_default")) "KEYBOARD.SYS")
(static kb_root (Str 16) (declare (used) (link-name "kb_root")) "\\KEYBOARD.SYS")
(static kb_absent (Str 32) (declare (used) (link-name "kb_absent")) "KEYB has not been installed\r\n")
(static kb_code (Str 32) (declare (used) (link-name "kb_code")) "Current keyboard code: ")
(static kb_id (Str 32) (declare (used) (link-name "kb_id")) "Current keyboard ID: ")
(static kb_page (Str 16) (declare (used) (link-name "kb_page")) "  code page: ")
(static kb_console (Str 56) (declare (used) (link-name "kb_console")) "Active code page not available from CON device\r\n")
(static kb_bad_code (Str 40) (declare (used) (link-name "kb_bad_code")) "Invalid keyboard code specified\r\n")
(static kb_bad_id (Str 40) (declare (used) (link-name "kb_bad_id")) "Invalid keyboard ID specified\r\n")
(static kb_bad_page (Str 40) (declare (used) (link-name "kb_bad_page")) "Invalid code page specified\r\n")
(static kb_bad_file (Str 48) (declare (used) (link-name "kb_bad_file")) "Bad or missing Keyboard Definition File\r\n")
(static kb_overflow (Str 56) (declare (used) (link-name "kb_overflow")) "Unable to create KEYB table in resident memory\r\n")
(static kb_mismatch (Str 80) (declare (used) (link-name "kb_mismatch")) "Keyboard ID specified is inconsistent with the selected keyboard layout\r\n")
(static kb_delimiters (Array u8 5) (declare (used) (link-name "kb_delimiters")) (arr (9 32 44 47 0)))

; during parsing, 991900h holds language, id, page, filename and file end.
; preserve raw field delimiters for sysparse substitution.
(fn keyb_command () (declare (naked) (link-name "keyb_command"))
  (asm
    (mov 1 byte[@errorlevel]) (mov dword[@cmd_start] esi) (add 4 esi)
    (xor r12d r12d) (mov 0 dword[0x991900])
    (mov -1 dword[0x991904]) (mov -1 dword[0x991908])
    (mov 0 dword[0x99190c]) (mov @kb_next r11d) (jmp r11)))

(fn kb_next () (declare (naked) (link-name "kb_next"))
  (asm
    (mov esi r8d) (mov @parser_skip r11d) (call r11)
    (mov esi ebx) (mov byte[rbx] al)
    (test al al) (mov @kb_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al) (mov @kb_field r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @kb_scan r11d) (jmp r11)))

(fn kb_scan () (declare (naked) (link-name "kb_scan"))
  (asm
    (cmp 0x4081 word[rsi]) (mov @kb_field r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rsi] al) (mov @kb_delimiters edi) (mov 5 ecx) (repne scasb)
    (mov @kb_field r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @kb_scan r11d) (jmp r11)))

(fn kb_field () (declare (naked) (link-name "kb_field"))
  (asm
    (mov esi ebp) (mov @parser_skip r11d) (call r11)
    (cmp 47 byte[rbx]) (mov @kb_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rsi+1] eax) (cmp 44 byte[rsi]) (cmove eax esi)
    (test r12d r12d) (mov @kb_first r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 r12d) (mov @kb_second r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (mov @file_extra edi) (cmp 2 r12d) (mov @kb_slice r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc r12d) (cmp ebp ebx) (mov @kb_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rsi) (mov ebx esi) (mov ebp ecx) (sub ebx ecx)
    (mov 0x991800 edi) (mov edi dword[0x99190c])
    (rep movsb) (mov 0 byte[rdi]) (pop rsi) (mov @kb_next r11d) (jmp r11)))

(fn kb_switch () (declare (naked) (link-name "kb_switch"))
  (asm
    (mov @file_switch edi) (lea [rbx+4] edx) (cmp ebp edx) (mov @kb_slice r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[rbx] eax) (or 0x202000 eax) (cmp 0x3a64692f eax) (mov @kb_slice r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @kb_number r11d) (call r11)
    (test eax eax) (mov @kb_slice r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov eax dword[0x991904]) (mov r8d dword[0x991914]))
  (asm
    (lea [rsi+1] eax) (cmp 44 byte[rsi]) (cmove eax esi) (mov @kb_next r11d) (jmp r11)))

(fn kb_first () (declare (naked) (link-name "kb_first"))
  (asm
    (inc r12d) (mov ebx edx) (mov @kb_number r11d) (call r11)
    (test eax eax) (mov @kb_lang r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov eax dword[0x991904]) (mov @kb_next r11d) (jmp r11)))

(fn kb_lang () (declare (naked) (link-name "kb_lang"))
  (asm
    (mov @assign_invalid edi) (lea [rbx+2] eax) (cmp ebp eax) (mov @kb_slice r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rbx] al) (mov @uppercase r11d) (call r11)
    (mov al byte[0x991900]) (mov byte[rbx+1] al) (mov @uppercase r11d) (call r11)
    (mov al byte[0x991901]) (mov @kb_next r11d) (jmp r11)))

(fn kb_second () (declare (naked) (link-name "kb_second"))
  (asm
    (inc r12d) (cmp ebx ebp) (mov @kb_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx edx) (mov @kb_number r11d) (call r11)
    (mov @file_switch edi) (test eax eax) (mov @kb_slice r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov eax dword[0x991908]) (mov @kb_next r11d) (jmp r11)))

(fn kb_number () (declare (naked) (link-name "kb_number"))
  (asm
    (xor eax eax) (cmp edx ebp) (mov @kb_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @kb_digit r11d) (jmp r11)))

(fn kb_digit () (declare (naked) (link-name "kb_digit"))
  (asm
    (movzx byte[rdx] ecx) (sub 48 ecx) (cmp 9 ecx) (mov @kb_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 99 eax) (mov @kb_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rax+rax*4] eax) (lea [rcx+rax*2] eax)
    (inc edx) (cmp ebp edx) (mov @kb_digit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (ret)))

(fn kb_invalid () (declare (naked) (link-name "kb_invalid"))
  (asm
    (mov -1 eax) (ret)))

(fn kb_slice () (declare (naked) (link-name "kb_slice"))
  (asm
    (mov esi ebp) (mov edi esi) (mov @write r11d) (call r11)
    (mov r8d esi) (mov @kb_chars r11d) (jmp r11)))

(fn kb_chars () (declare (naked) (link-name "kb_chars"))
  (asm
    (cmp ebp esi) (mov @kb_line r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (mov @putc r11d) (call r11)
    (mov @kb_chars r11d) (jmp r11)))

(fn kb_line () (declare (naked) (link-name "kb_line"))
  (asm
    (mov @newline r11d) (call r11) (mov @prompt r11d) (jmp r11)))

(fn kb_end () (declare (naked) (link-name "kb_end"))
  (asm
    (test r12d r12d) (mov @kb_open r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_value edi) (mov dword[0x991914] r8d)
    (cmp -1 dword[0x991904]) (mov @kb_slice r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[@errorlevel]) (mov @kb_absent esi)
    (cmp 0 word[@kb_size]) (mov @kb_status_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @kb_table ebx) (cmp 0 word[rbx+22]) (mov @kb_status_id r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (mov @kb_code esi) (mov @write r11d) (call r11)
    (mov byte[rbx+22] al) (mov @putc r11d) (call r11)
    (mov byte[rbx+23] al) (mov @putc r11d) (call r11)
    (mov @kb_status_page r11d) (jmp r11)))

(fn kb_status_id () (declare (naked) (link-name "kb_status_id"))
  (asm
    (mov @kb_write_id r11d) (call r11) (mov @kb_status_page r11d) (jmp r11)))

(fn kb_write_id () (declare (naked) (link-name "kb_write_id"))
  (asm
    (mov @kb_id esi) (mov @write r11d) (call r11)
    (movzx word[rbx+26] eax) (mov @decimal r11d) (jmp r11)))

(fn kb_status_page () (declare (naked) (link-name "kb_status_page"))
  (asm
    (mov @kb_page esi) (mov @write r11d) (call r11)
    (movzx word[rbx+24] eax) (mov @kb_three r11d) (call r11) (mov @decimal r11d) (call r11) (mov @newline r11d) (call r11)
    (cmp 0 word[rbx+22]) (mov @kb_status_console r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 word[rbx+26]) (mov @kb_status_console r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @kb_write_id r11d) (call r11)
    (mov 10 al) (mov @putc r11d) (call r11))
  (asm
    (mov 13 al) (mov @putc r11d) (call r11)
    (mov @kb_status_console r11d) (jmp r11)))

(fn kb_three () (declare (naked) (link-name "kb_three"))
  (asm
    (cmp 999 eax) (mov @return r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov 10 ecx) (xor edx edx) (div ecx) (mov @kb_three r11d) (jmp r11)))

(fn kb_status_end () (declare (naked) (link-name "kb_status_end"))
  (asm
    (mov @write r11d) (call r11) (mov @kb_status_console r11d) (jmp r11)))

(fn kb_status_console () (declare (naked) (link-name "kb_status_console"))
  (asm
    (mov @kb_console esi) (mov @message r11d) (jmp r11)))

; the full kdf shares country.sys transient space. stage a filtered
; resident image at 991000h. keep the active copy on every error.
(fn kb_open () (declare (naked) (link-name "kb_open"))
  (asm
    (mov dword[0x99190c] esi) (mov @kb_default eax)
    (test esi esi) (cmove eax esi) (mov @source_file r11d) (call r11)
    (test eax eax) (mov @kb_read r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[0x99190c]) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @kb_root esi) (mov @source_file r11d) (call r11)
    (test eax eax) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @kb_read r11d) (jmp r11)))

(fn kb_file_error () (declare (naked) (link-name "kb_file_error"))
  (asm
    (mov 2 byte[@errorlevel]) (mov @kb_bad_file esi) (mov @message r11d) (jmp r11)))

(fn kb_read () (declare (naked) (link-name "kb_read"))
  (asm
    (cmp 65535 dword[r14+28]) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 28 dword[r14+28]) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 0x9a0000 edi) (mov @read_file r11d) (call r11)
    (mov edi dword[0x991910])
    (cmp 0x59454bff dword[0x9a0000]) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x20202042 dword[0x9a0004]) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[0x9a0018] ecx) (movzx word[0x9a001a] edx))
  (asm
    (mov 0x9a001c esi) (lea [rcx+rdx] eax) (mov @kb_bounds r11d) (call r11)
    (mov @kb_file_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp -1 dword[0x991904]) (mov @kb_by_id r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx ecx) (mov dword[0x991900] edx) (mov @kb_bad_code edi)
    (mov @kb_find_lang r11d) (jmp r11)))

(fn kb_by_id () (declare (naked) (link-name "kb_by_id"))
  (asm
    (lea [rdx+rdx*2] eax) (lea [rsi+rax*2] esi)
    (mov dword[0x991904] edx) (mov @kb_bad_id edi) (mov @kb_find_lang r11d) (jmp r11)))

; check the count before following any of the six-byte records.
(fn kb_bounds () (declare (naked) (link-name "kb_bounds"))
  (asm
    (lea [rax+rax*2] eax) (lea [rsi+rax*2] eax)
    (cmp dword[0x991910] eax) (ret)))

(fn kb_find () (declare (naked) (link-name "kb_find"))
  (asm
    (test ecx ecx) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test edx edx) (mov @kb_found r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (cmp dx word[rsi]) (mov @kb_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 6 esi) (dec ecx) (mov @kb_find r11d) (jmp r11)))

(fn kb_found () (declare (naked) (link-name "kb_found"))
  (asm
    (mov dword[rsi+2] eax) (mov 65536 edx)
    (cmp edx eax) (cmovae edx eax) (add 0x9a0000 eax) (ret)))

(fn kb_find_lang () (declare (naked) (link-name "kb_find_lang"))
  (asm
    (mov @kb_find r11d) (call r11)
    (mov edi esi) (test eax eax) (mov @message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rax+10] esi) (cmp dword[0x991910] esi) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov word[0x991900] dx) (test dx dx) (mov @kb_pages r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -1 dword[0x991904]) (mov @kb_pages r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (mov @kb_mismatch edi) (cmp dx word[rax]) (cmovne edi esi)
    (mov @message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @kb_pages r11d) (jmp r11)))

(fn kb_pages () (declare (naked) (link-name "kb_pages"))
  (asm
    (mov dword[rax+4] r12d) (cmp 65535 r12d) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (add 0x9a0000 r12d) (movzx byte[rax+9] ecx) (mov ecx eax)
    (mov @kb_bounds r11d) (call r11) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[0x991908] edx) (mov @kb_find r11d) (call r11)
    (mov @kb_bad_page esi) (test eax eax) (mov @message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (mov eax r13d) (add 6 eax) (cmp dword[0x991910] eax) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [r12+7] eax) (cmp dword[0x991910] eax) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[r12] ebp) (cmp 7 ebp) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 1989 ebp) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10))
  (asm
    (lea [r12+rbp] eax) (cmp dword[0x991910] eax) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @kb_stage r11d) (jmp r11)))

(fn kb_stage () (declare (naked) (link-name "kb_stage"))
  (asm
    (mov 0x991000 edi) (xor eax eax) (mov 47 ecx) (rep stosb)
    (mov 0xc0001000 dword[0x99100c]) (mov 0x10001 dword[0x991010])
    (mov word[0x991900] ax) (mov ax word[0x991016])
    (mov word[r13+2] ax) (mov ax word[0x991018])
    (mov dword[0x991904] eax) (xor edx edx) (test eax eax) (cmovs edx eax)
    (mov ax word[0x99101a]) (mov 0x110b word[0x991022])
    (lea [rbp+0x110b] eax) (mov ax word[0x991024])
    (mov word[r12+2] ax) (mov ax word[0x991026])
    (mov 0x3c3b word[0x991029]) (mov r12d esi) (mov ebp ecx) (rep movsb)
    (mov @kb_section r11d) (call r11))
  (asm
    (test eax eax) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi eax) (sub 0x98ff24 eax) (mov ax word[0x99101c]) (mov ax word[0x99101e])
    (mov r13d esi) (mov edi ebp) (mov @kb_section r11d) (call r11)
    (test eax eax) (mov @kb_file_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[0x991024] ax) (mov ax word[rbp])
    (mov @kb_room r11d) (jmp r11)))

; keybtbbl replaces a resident end of ffffh with the maximum kdf
; footprint. a reload into an allocated area copies the sentinel.
(fn kb_room () (declare (naked) (link-name "kb_room"))
  (asm
    (movzx word[0x9a0010] eax) (movzx word[0x9a0012] edx) (add edx eax)
    (movzx word[0x9a0014] edx) (lea [rax+rdx+0x110c] eax)
    (cmp 0x18dc eax) (mov @kb_full r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @kb_table esi) (mov 65535 ecx)
    (cmp 0 word[@kb_size]) (mov @kb_publish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rsi+32] edx) (cmp edx eax) (mov @kb_full r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10))
  (asm
    (cmp 65535 edx) (cmovne ecx eax) (mov @kb_publish r11d) (jmp r11)))

(fn kb_full () (declare (naked) (link-name "kb_full"))
  (asm
    (mov 3 byte[@errorlevel]) (mov @kb_overflow esi) (mov @message r11d) (jmp r11)))

(fn kb_publish () (declare (naked) (link-name "kb_publish"))
  (asm
    (mov ax word[0x991020])
    (mov edi ecx) (sub 0x991000 ecx) (mov cx word[@kb_size])
    (mov 0x991000 esi) (mov @kb_table edi) (rep movsb)
    (mov 0 word[@kb_extra]) (mov 0 byte[@kb_dead]) (mov 1 byte[@kb_national])
    (mov 0 byte[@errorlevel]) (mov @prompt r11d) (jmp r11)))

; copy only states marked for an enhanced at keyboard (g_kb).
(fn kb_section () (declare (naked) (link-name "kb_section"))
  (asm
    (lea [rsi+6] eax) (cmp dword[0x991910] eax) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0x9917fa edi) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rsi] ebx) (cmp 6 ebx) (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (add esi ebx) (cmp dword[0x991910] ebx) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10))
  (asm
    (mov 4 ecx) (rep movsb) (mov 65535 word[rdi-4]) (mov @kb_state_copy r11d) (jmp r11)))

(fn kb_state_copy () (declare (naked) (link-name "kb_state_copy"))
  (asm
    (lea [rsi+2] eax) (cmp ebx eax) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0x9917fe edi) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rsi] ecx) (test ecx ecx) (mov @kb_terminator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 ecx) (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10))
  (asm
    (lea [rsi+rcx] eax) (cmp ebx eax) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test 16 byte[rsi+4]) (mov @kb_state_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rdi+rcx] eax) (cmp 0x991800 eax) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (rep movsb) (mov @kb_state_copy r11d) (jmp r11)))

(fn kb_state_skip () (declare (naked) (link-name "kb_state_skip"))
  (asm
    (mov eax esi) (mov @kb_state_copy r11d) (jmp r11)))

(fn kb_terminator () (declare (naked) (link-name "kb_terminator"))
  (asm
    (mov 0 word[rdi]) (add 2 edi) (mov @success r11d) (jmp r11)))
