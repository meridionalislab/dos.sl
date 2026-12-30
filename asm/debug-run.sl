; Copyright (c) 2026 David Lucius Severus

; debug stores ip separately. all other registers use the guest
; interpreter's own register block and modr/m numbering.
(static db_active u8 (declare (section ".data") (mutable) (used) (link-name "db_active")))

(fn db_registers () (declare (naked) (link-name "db_registers"))
  (asm
    (cmp 0 byte[rsi]) (mov @db_register_dump r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rsi] eax) (and 0xdfdf eax)
    (inc esi) (cmp 0 byte[rsi]) (mov @db_register_single r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @db_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 0xff00 eax) (mov @db_register_single r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (mov @db_regs edi) (mov 14 ecx) (repne scasw)
    (mov @db_register_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 13 ebp) (sub ecx ebp)
    (mov ebp eax) (mov @db_register_name r11d) (call r11) (mov @db_space r11d) (call r11)
    (mov ebp eax) (mov @db_register_pointer r11d) (call r11)
    (mov edi dword[0x9e8450]) (movzx word[rdi] eax)
    (mov @db_word r11d) (call r11) (mov @newline r11d) (call r11))
  (asm
    (mov 58 al) (mov @putc r11d) (call r11) (mov @db_line r11d) (call r11)
    (test eax eax) (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi]) (mov @db_loop r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11))
  (asm
    (cmp 0 byte[rsi]) (mov @db_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9e8450] edi) (mov ax word[rdi]) (mov @db_loop r11d) (jmp r11)))

(fn db_register_bad () (declare (naked) (link-name "db_register_bad"))
  (asm
    (mov @db_bad_reg esi) (mov @db_message r11d) (jmp r11)))

(fn db_register_single () (declare (naked) (link-name "db_register_single"))
  (asm
    (cmp 70 al) (mov @db_register_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_display_flags r11d) (call r11) (mov @db_space r11d) (call r11)
    (mov 45 al) (mov @putc r11d) (call r11) (mov @db_line r11d) (call r11)
    (test eax eax) (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ebp ebp) (mov @db_flag_next r11d) (jmp r11)))

(fn db_flag_next () (declare (naked) (link-name "db_flag_next"))
  (asm
    (mov @db_skip r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @db_loop r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rsi] eax) (and 0xdfdf eax)
    (mov @db_flags edi) (mov 16 ecx) (repne scasw)
    (mov @db_flag_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 15 eax) (sub ecx eax)
    (mov eax edx) (and 0xfe edx) (mov @db_masks edi) (movzx word[rdi+rdx] edx))
  (asm
    (test edx ebp) (mov @db_flag_duplicate r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or edx ebp) (mov @regs edi) (mov edx ecx) (not ecx)
    (and cx word[rdi+18]) (xor ecx ecx) (test 1 eax) (cmove ecx edx)
    (or dx word[rdi+18]) (add 2 esi) (mov @db_flag_next r11d) (jmp r11)))

(fn db_flag_bad () (declare (naked) (link-name "db_flag_bad"))
  (asm
    (mov @db_bad_flag esi) (mov @db_message r11d) (jmp r11)))

(fn db_flag_duplicate () (declare (naked) (link-name "db_flag_duplicate"))
  (asm
    (mov @db_dup_flag esi) (mov @db_message r11d) (jmp r11)))

(fn db_register_pointer () (declare (naked) (link-name "db_register_pointer"))
  (asm
    (mov @regs edi) (lea [rdi+rax*2] edi) (mov 0x9e8420 edx)
    (cmp 13 eax) (cmove edx edi) (ret)))

(fn db_register_name () (declare (naked) (link-name "db_register_name"))
  (asm
    (mov @db_regs edi) (mov @db_name_pair r11d) (jmp r11)))

(fn db_name_pair () (declare (naked) (link-name "db_name_pair"))
  (asm
    (lea [rdi+rax*2] edi) (mov byte[rdi] al) (mov @putc r11d) (call r11)
    (mov byte[rdi+1] al) (mov @putc r11d) (jmp r11)))

(fn db_register_dump () (declare (naked) (link-name "db_register_dump"))
  (asm
    (mov @db_show r11d) (call r11) (mov @db_loop r11d) (jmp r11)))

(fn db_show () (declare (naked) (link-name "db_show"))
  (asm
    (xor ebx ebx) (mov @db_register_one r11d) (jmp r11)))

(fn db_register_one () (declare (naked) (link-name "db_register_one"))
  (asm
    (mov @db_order edi) (movzx byte[rdi+rbx] ebp)
    (mov ebp eax) (mov @db_register_name r11d) (call r11)
    (mov 61 al) (mov @putc r11d) (call r11)
    (mov ebp eax) (mov @db_register_pointer r11d) (call r11)
    (movzx word[rdi] eax) (mov @db_word r11d) (call r11) (mov @db_two r11d) (call r11)
    (inc ebx) (cmp 8 ebx) (mov @db_register_row r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 13 ebx) (mov @db_register_one r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @db_space r11d) (call r11) (mov @db_display_flags r11d) (call r11) (mov @newline r11d) (call r11)
    (mov @db_pc r11d) (call r11)
    (mov 1 byte[0x9e845c]) (mov eax r12d) (mov 1 r15d) (mov @db_unasm r11d) (jmp r11)))

(fn db_register_row () (declare (naked) (link-name "db_register_row"))
  (asm
    (mov @newline r11d) (call r11) (mov @db_register_one r11d) (jmp r11)))

(fn db_display_flags () (declare (naked) (link-name "db_display_flags"))
  (asm
    (xor ebx ebx) (mov @db_flag_one r11d) (jmp r11)))

(fn db_flag_one () (declare (naked) (link-name "db_flag_one"))
  (asm
    (mov @db_masks edi) (movzx word[rdi+rbx*2] ecx) (mov @regs edi)
    (xor eax eax) (test cx word[rdi+18]) (setne al)
    (lea [rax+rbx*2] eax) (mov @db_flags edi)
    (mov @db_name_pair r11d) (call r11) (mov @db_space r11d) (call r11)
    (inc ebx) (cmp 8 ebx) (mov @db_flag_one r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (ret)))

(fn db_pc () (declare (naked) (link-name "db_pc"))
  (asm
    (mov @regs eax) (movzx word[rax+24] eax) (shl 16 eax)
    (mov word[0x9e8420] ax) (ret)))

; run parameters hold the number of breakpoints, the remaining trace
; count and the return address for proceeding over a direct near call.
(fn db_run () (declare (naked) (link-name "db_run"))
  (asm
    (mov 0 dword[0x9e842c]) (mov 1 dword[0x9e8430]) (mov 0 dword[0x9e8434])
    (cmp 61 byte[rsi]) (mov @db_run_after r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @db_code_address r11d) (call r11) (mov @db_bad r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov ax word[0x9e8420]) (shr 16 eax) (mov @regs edi) (mov ax word[rdi+24])
    (mov @skip_spaces r11d) (call r11) (mov @db_run_after r11d) (jmp r11)))

(fn db_run_after () (declare (naked) (link-name "db_run_after"))
  (asm
    (cmp 71 byte[0x9e8400]) (mov @db_breakpoints r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi]) (mov @db_launch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_bad r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @db_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov eax dword[0x9e8430]) (mov @db_launch r11d) (jmp r11)))

(fn db_breakpoints () (declare (naked) (link-name "db_breakpoints"))
  (asm
    (cmp 0 byte[rsi]) (mov @db_launch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 dword[0x9e842c]) (mov @db_bad r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @db_code_address r11d) (call r11) (mov @db_bad r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[0x9e842c] ecx) (mov eax dword[rcx*4+0x9e8340])
    (inc dword[0x9e842c]) (mov @skip_spaces r11d) (call r11) (mov @db_breakpoints r11d) (jmp r11)))

(fn db_launch () (declare (naked) (link-name "db_launch"))
  (asm
    (mov @regs esi) (mov 0x9e8300 edi) (mov 30 ecx) (rep movsb)
    (mov word[0x9e8420] ax) (mov ax word[0x9e831a])
    (mov 0x610000 dword[@task_base]) (mov 0x600000 dword[@task_floor])
    (mov 65537 dword[@quota]) (mov @regs r15d)
    (mov 0 byte[@dos_pending])
    (mov 0x700000 r13d) (mov @db_pc r11d) (call r11) (mov @db_pointer r11d) (call r11)
    (mov eax r12d) (mov 1 byte[@db_active]) (mov @fetch r11d) (jmp r11)))

(fn db_capture () (declare (naked) (link-name "db_capture"))
  (asm
    (movzx word[r15+24] eax) (shl 4 eax)
    (mov r12d edx) (sub eax edx) (mov dx word[0x9e8420]) (ret)))

; the normal interpreter returns through fetch after one instruction.
; keep a separate first-fetch state so g can resume at a breakpoint.
(fn db_resume () (declare (naked) (link-name "db_resume"))
  (asm
    (mov @db_capture r11d) (call r11)
    (cmp 1 byte[@db_active]) (mov @db_begin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 71 byte[0x9e8400]) (mov @db_stop_test r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[0x9e8434]) (mov @db_trace r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_pc r11d) (call r11)
    (cmp dword[0x9e8434] eax) (mov @db_issue r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov 0 dword[0x9e8434]) (mov @db_trace r11d) (jmp r11)))

(fn db_begin () (declare (naked) (link-name "db_begin"))
  (asm
    (mov 2 byte[@db_active]) (mov @db_issue r11d) (jmp r11)))

(fn db_stop_test () (declare (naked) (link-name "db_stop_test"))
  (asm
    (mov dword[0x9e842c] ecx) (test ecx ecx) (mov @db_issue r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_pc r11d) (call r11)
    (mov 0x9e8340 edi) (repne scasd) (mov @db_break r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_issue r11d) (jmp r11)))

(fn db_trace () (declare (naked) (link-name "db_trace"))
  (asm
    (push r12) (push r13) (push r15)
    (mov @newline r11d) (call r11) (mov @db_show r11d) (call r11)
    (pop r15) (pop r13) (pop r12)
    (dec dword[0x9e8430]) (mov @db_paused r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_issue r11d) (jmp r11)))

(fn db_issue () (declare (naked) (link-name "db_issue"))
  (asm
    (cmp 80 byte[0x9e8400]) (mov @fetch_opcode r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[0x9e8434]) (mov @fetch_opcode r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x600000 r12d) (mov @db_invalid r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x700000 r12d) (mov @db_invalid r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 232 byte[r12]) (mov @fetch_opcode r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov @db_pc r11d) (call r11)
    (add 3 ax) (mov eax dword[0x9e8434]) (mov @fetch_opcode r11d) (jmp r11)))

(fn db_trap () (declare (naked) (link-name "db_trap"))
  (asm
    (dec r12d) (mov @db_break r11d) (jmp r11)))

(fn db_break () (declare (naked) (link-name "db_break"))
  (asm
    (mov @db_capture r11d) (call r11)
    (mov @newline r11d) (call r11) (mov @db_show r11d) (call r11) (mov @db_paused r11d) (jmp r11)))

(fn db_paused () (declare (naked) (link-name "db_paused"))
  (asm
    (mov 0 byte[@db_active]) (mov @db_loop r11d) (jmp r11)))

(fn db_invalid () (declare (naked) (link-name "db_invalid"))
  (asm
    (mov 0 byte[@db_active]) (mov @db_error esi) (mov @db_message r11d) (jmp r11)))

(fn db_interrupt () (declare (naked) (link-name "db_interrupt"))
  (asm
    (mov byte[r12] al) (inc r12d)
    (cmp 32 al) (mov @db_finished r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al) (mov @db_trap r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 33 al) (mov @db_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[r15+1] al)
    (cmp 2 al) (mov @db_out_char r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 9 al) (mov @db_out_string r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 al) (mov @db_int_exit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 76 al) (mov @db_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_int_exit r11d) (jmp r11)))

(fn db_out_char () (declare (naked) (link-name "db_out_char"))
  (asm
    (mov byte[r15+4] al) (mov al byte[r15]) (mov @putc r11d) (call r11) (mov @fetch r11d) (jmp r11)))

(fn db_out_string () (declare (naked) (link-name "db_out_string"))
  (asm
    (movzx word[r15+16] edx) (shl 16 edx) (mov word[r15+4] dx)
    (mov 65536 ecx) (mov 36 byte[r15]) (mov @db_out_next r11d) (jmp r11)))

(fn db_out_next () (declare (naked) (link-name "db_out_next"))
  (asm
    (mov edx eax) (mov @db_get r11d) (call r11)
    (cmp 36 al) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (inc dx) (dec ecx) (mov @db_out_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fetch r11d) (jmp r11)))

(fn db_int_exit () (declare (naked) (link-name "db_int_exit"))
  (asm
    (mov 0 byte[@db_active]) (cmp 0 dword[0x9e841c]) (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_finished r11d) (jmp r11)))

(fn db_finished () (declare (naked) (link-name "db_finished"))
  (asm
    (mov 0 byte[@db_active]) (mov 0x9e8300 esi) (mov @regs edi) (mov 30 ecx) (rep movsb)
    (mov word[0x9e831a] ax) (mov ax word[0x9e8420])
    (mov @db_normal esi) (mov @db_message r11d) (jmp r11)))
