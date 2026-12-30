; Copyright (c) 2026 David Lucius Severus

; resident append list at 0320:0000 is independent of the drive map.
(static append_installed u8 (declare (section ".data") (mutable) (used) (link-name "append_installed")))
(static append_state u16 (declare (section ".data") (mutable) (used) (link-name "append_state")))
(static append_key (Str 8) (declare (used) (link-name "append_key")) "APPEND=")
(static append_already (Str 32) (declare (used) (link-name "append_already")) "APPEND already installed")
(static append_none (Str 16) (declare (used) (link-name "append_none")) "No Append")
(static append_blank (Str 4) (declare (used) (link-name "append_blank")) " ")
(static append_path (Array u8 130) (declare (section ".data") (mutable) (used) (link-name "append_path")))

; dispatch ah=b7h before consulting other resident handlers.
(fn resident_query () (declare (naked) (link-name "resident_query"))
  (asm
    (cmp 0x1100 word[r15]) (mov @ifs_query r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xad byte[r15+1]) (mov @kb_query r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 0x10 byte[r15+1]) (mov @share_query r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x122a word[r15]) (mov @fast_query r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x1400 word[r15]) (mov @country_query r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xb7 byte[r15+1]) (mov @graft_query r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@append_installed]) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r15] al) (test al al) (mov @append_present r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 al) (mov @append_version r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 al) (mov @append_pointer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 al) (mov @append_get r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 al) (mov @append_set r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 16 al) (mov @append_dos r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 17 al) (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @append_flag r11d) (call r11)
    (or 1 byte[rax]) (mov @fetch r11d) (jmp r11)))

(fn append_flag () (declare (naked) (link-name "append_flag"))
  (asm
    (movzx word[@psp] eax) (shl 4 eax) (add 0x3d eax)
    (and 0xfffff eax) (add 0x600000 eax) (ret)))

(fn append_present () (declare (naked) (link-name "append_present"))
  (asm
    (mov 255 byte[r15]) (mov @fetch r11d) (jmp r11)))

(fn append_version () (declare (naked) (link-name "append_version"))
  (asm
    (mov 65535 word[r15]) (mov @fetch r11d) (jmp r11)))

(fn append_pointer () (declare (naked) (link-name "append_pointer"))
  (asm
    (mov 0x320 word[r15+20]) (mov 0 word[r15+14]) (mov @fetch r11d) (jmp r11)))

(fn append_get () (declare (naked) (link-name "append_get"))
  (asm
    (mov word[@append_state] ax) (mov ax word[r15+6]) (mov @fetch r11d) (jmp r11)))

(fn append_set () (declare (naked) (link-name "append_set"))
  (asm
    (mov word[r15+6] ax) (mov ax word[@append_state]) (mov @fetch r11d) (jmp r11)))

(fn append_dos () (declare (naked) (link-name "append_dos"))
  (asm
    (mov word[@append_state] ax) (mov ax word[r15])
    (mov 0 word[r15+6]) (mov 0 word[r15+2]) (mov 4 word[r15+4]) (mov @fetch r11d) (jmp r11)))

; return the search list in eax. environment changes do not replace b704h.
(fn append_list () (declare (naked) (link-name "append_list"))
  (asm
    (mov 0x603200 eax) (test 0x4000 word[@append_state]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @append_key esi) (mov 6 ecx) (mov @env_find r11d) (jmp r11)))

; r12 is mode_flags, r13 records switches and r14 records a directory list.
(fn append_command () (declare (naked) (link-name "append_command"))
  (asm
    (mov dword[@cmd_start] esi) (add 6 esi)
    (xor r14d r14d) (xor r13d r13d)
    (movzx word[@append_state] r12d)
    (cmp 0 byte[@append_installed]) (mov @append_repeat r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[@errorlevel]) (mov 59 word[0x603200]) (mov 0x3001 r12d) (mov @append_next r11d) (jmp r11)))

(fn append_repeat () (declare (naked) (link-name "append_repeat"))
  (asm
    (cmp 47 byte[rsi])
    (mov @append_reload r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x4000 r13d) (mov @parser_skip r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @append_status r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@cmd_start] esi) (add 6 esi) (mov @append_next r11d) (jmp r11)))

(fn append_next () (declare (naked) (link-name "append_next"))
  (asm
    (mov esi r8d) (mov @parser_skip r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @append_commit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi ebx) (inc esi) (mov @append_scan r11d) (jmp r11)))

(fn append_scan () (declare (naked) (link-name "append_scan"))
  (asm
    (cmp 0x4081 word[rsi]) (mov @append_token r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rsi] al) (cmp 32 al) (mov @append_token r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 al) (mov @append_token r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al) (mov @append_token r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @append_scan r11d) (jmp r11)))

(fn append_token () (declare (naked) (link-name "append_token"))
  (asm
    (mov esi ebp) (sub ebx ebp)
    (cmp 47 byte[rbx]) (mov @append_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx edi) (mov ebp ecx) (mov 61 al) (repne scasb)
    (mov @file_keyword r9d) (mov @append_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_extra r9d) (test r14d r14d) (mov @append_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 1 r13d)
    (mov @append_after r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 r14d) (mov 0x603200 edi) (mov @append_copy r11d) (jmp r11)))

(fn append_copy () (declare (naked) (link-name "append_copy"))
  (asm
    (mov byte[rbx] al) (mov @uppercase r11d) (call r11)
    (stosb) (inc ebx) (cmp esi ebx) (mov @append_copied r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0x60327f edi) (mov @append_copy r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @append_copied r11d) (jmp r11)))

(fn append_copied () (declare (naked) (link-name "append_copied"))
  (asm
    (mov 0 byte[rdi]) (mov @append_after r11d) (jmp r11)))

(fn append_after () (declare (naked) (link-name "append_after"))
  (asm
    (cmp 44 byte[rsi]) (lea [rsi+1] eax) (cmove eax esi) (mov @append_next r11d) (jmp r11)))

(fn append_option () (declare (naked) (link-name "append_option"))
  (asm
    (mov @file_switch r9d) (movzx byte[rbx+1] eax) (or 32 al)
    (mov 0x8000 edx) (cmp 120 al) (mov @append_short r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x4000 edx) (cmp 101 al) (mov @append_short r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 ebp) (mov @append_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[rbx+1] eax) (or 0x20202020 eax) (cmp 0x68746170 eax) (mov @append_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x2000 edx) (add 3 ebx) (mov @append_short r11d) (jmp r11)))

(fn append_short () (declare (naked) (link-name "append_short"))
  (asm
    (test edx r13d) (mov @append_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 2 ebx) (cmp esi ebx) (mov @append_bare r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rbx]) (mov @append_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_format r9d) (cmp 0x4000 edx) (mov @append_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc ebx) (cmp esi ebx) (mov @append_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_value r9d) (mov esi ecx) (sub ebx ecx)
    (movzx word[rbx] eax) (or 0x2020 eax)
    (cmp 2 ecx) (mov @append_on r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 ecx) (mov @append_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x666f eax) (mov @append_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rbx+2] al) (or 32 al) (cmp 102 al) (mov @append_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or edx r13d) (not edx) (and edx r12d) (mov @append_after r11d) (jmp r11)))

(fn append_on () (declare (naked) (link-name "append_on"))
  (asm
    (cmp 0x6e6f eax) (mov @append_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or edx r13d) (or edx r12d) (mov @append_after r11d) (jmp r11)))

(fn append_bare () (declare (naked) (link-name "append_bare"))
  (asm
    (mov @assign_missing r9d) (cmp 0x2000 edx) (mov @append_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or edx r12d) (and 0x4000 edx) (mov 1 eax) (cmove eax edx) (or edx r13d) (mov @append_after r11d) (jmp r11)))

(fn append_commit () (declare (naked) (link-name "append_commit"))
  (asm
    (mov r12w word[@append_state])
    (cmp 0 byte[@append_installed]) (mov @append_install r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r14d r14d) (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 0x4000 r12d) (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x603200 esi) (mov @append_blank eax) (cmp 59 byte[rsi]) (cmove eax esi)
    (mov @append_key edx) (mov 7 ecx) (mov @assign_key r11d) (jmp r11)))

(fn append_install () (declare (naked) (link-name "append_install"))
  (asm
    (mov 1 byte[@append_installed]) (mov @prompt r11d) (jmp r11)))

(fn append_error () (declare (naked) (link-name "append_error"))
  (asm
    (xor edx edx) (cmp 0 byte[@append_installed]) (mov @append_first_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[@errorlevel] edx) (mov r12w word[@append_state]) (mov @append_error_end r11d) (jmp r11)))

(fn append_first_error () (declare (naked) (link-name "append_first_error"))
  (asm
    (inc edx) (mov @append_error_end r11d) (jmp r11)))

(fn append_error_end () (declare (naked) (link-name "append_error_end"))
  (asm
    (mov esi ebp) (cmp 32 byte[rbp]) (mov @assign_error r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (inc esi) (mov @append_error_end r11d) (jmp r11)))

(fn append_status () (declare (naked) (link-name "append_status"))
  (asm
    (mov @append_list r11d) (call r11)
    (test eax eax) (mov @append_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rax]) (mov @append_empty r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 59 byte[rax]) (mov @append_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax ebx) (mov @append_key esi) (mov @write r11d) (call r11)
    (mov ebx esi) (lea [rbx+127] ebp) (mov @append_print r11d) (jmp r11)))

(fn append_print () (declare (naked) (link-name "append_print"))
  (asm
    (lodsb) (test al al) (mov @blank r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (cmp ebp esi) (mov @append_print r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @blank r11d) (jmp r11)))

(fn append_empty () (declare (naked) (link-name "append_empty"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @append_none esi) (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

; a successful callback leaves the chosen directory in parent_dir,
; r14 at its entry and the spelling in append_path.
(fn append_walk () (declare (naked) (link-name "append_walk"))
  (asm
    (test 1 word[@append_state]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@append_installed]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rsi+1]) (mov @append_scan_leaf r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 0x1000 word[@append_state]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @append_scan_leaf r11d) (jmp r11)))

(fn append_scan_leaf () (declare (naked) (link-name "append_scan_leaf"))
  (asm
    (mov esi edi) (mov esi ebx) (mov 128 ecx) (mov @append_leaf_byte r11d) (jmp r11)))

(fn append_leaf_byte () (declare (naked) (link-name "append_leaf_byte"))
  (asm
    (lodsb) (cmp 32 al) (mov @append_leaf_end r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 58 al) (cmove esi edi)
    (cmp 92 al) (cmove esi edi)
    (cmp 47 al) (cmove esi edi)
    (dec ecx) (mov @append_leaf_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fail r11d) (jmp r11)))

(fn append_leaf_end () (declare (naked) (link-name "append_leaf_end"))
  (asm
    (cmp ebx edi) (mov @append_leaf_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 0x2000 word[@append_state]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @append_leaf_ok r11d) (jmp r11)))

(fn append_leaf_ok () (declare (naked) (link-name "append_leaf_ok"))
  (asm
    (lea [rsi-1] ebx) (sub edi ebx) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rdi) (mov @append_list r11d) (call r11) (pop rdi)
    (test eax eax) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 byte[rax]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rax]) (mov @fail r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov edi r8d) (mov eax esi) (lea [rax+127] edx) (mov @append_directory r11d) (jmp r11)))

(fn append_directory () (declare (naked) (link-name "append_directory"))
  (asm
    (mov @append_path edi) (mov @append_part r11d) (jmp r11)))

(fn append_part () (declare (naked) (link-name "append_part"))
  (asm
    (cmp edx esi) (mov @append_join r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (test al al) (mov @append_last r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al) (mov @append_join r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (mov @append_part r11d) (jmp r11)))

(fn append_last () (declare (naked) (link-name "append_last"))
  (asm
    (mov esi edx) (mov @append_join r11d) (jmp r11)))

(fn append_join () (declare (naked) (link-name "append_join"))
  (asm
    (cmp @append_path edi) (mov @append_continue r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rdi-1] al) (cmp 58 al) (mov @append_leaf_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al) (mov @append_leaf_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al) (mov @append_leaf_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 al) (stosb) (mov @append_leaf_copy r11d) (jmp r11)))

(fn append_leaf_copy () (declare (naked) (link-name "append_leaf_copy"))
  (asm
    (lea [rdi+rbx] eax) (sub @append_path eax)
    (cmp 127 eax) (mov @append_continue r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (push rsi) (push rdx) (push rbx) (push r8) (push r9) (push rbp)
    (mov r8d esi) (mov ebx ecx) (rep movsb) (mov 0 byte[rdi])
    (mov @append_path esi) (call r9)
    (pop rbp) (pop r9) (pop r8) (pop rbx) (pop rdx) (pop rsi)
    (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @append_continue r11d) (jmp r11)))

(fn append_continue () (declare (naked) (link-name "append_continue"))
  (asm
    (cmp edx esi) (mov @append_directory r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @fail r11d) (jmp r11)))

; a create or replace must never redirect a write to an appended path.
(fn append_lookup () (declare (naked) (link-name "append_lookup"))
  (asm
    (mov @single_name r11d) (call r11)
    (test eax eax) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fast_lookup r11d) (jmp r11)))

(fn append_disk () (declare (naked) (link-name "append_disk"))
  (asm
    (cmp 1 byte[@open_request]) (mov @open_local r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (push rsi) (mov @single_name r11d) (call r11) (pop rsi)
    (test eax eax) (mov @append_bad_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rsi) (mov @fast_lookup r11d) (call r11) (pop rsi)
    (test eax eax) (mov @open_existing r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov -2 eax) (mov @append_retry r11d) (jmp r11)))

(fn append_bad_name () (declare (naked) (link-name "append_bad_name"))
  (asm
    (mov -3 eax) (mov @append_retry r11d) (jmp r11)))

(fn append_retry () (declare (naked) (link-name "append_retry"))
  (asm
    (push rax) (push rsi) (mov @append_lookup r9d) (mov @append_walk r11d) (call r11)
    (pop rdi) (pop rdx)
    (test eax eax) (mov @append_miss r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @append_flag r11d) (call r11)
    (test 1 byte[rax]) (mov @open_existing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 0xfe byte[rax])
    (cmp 0x6fff80 edi) (mov @open_existing r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @append_path esi) (mov @append_true r11d) (jmp r11)))

(fn append_true () (declare (naked) (link-name "append_true"))
  (asm
    (lodsb) (stosb) (test al al) (mov @append_true r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @open_existing r11d) (jmp r11)))

(fn append_miss () (declare (naked) (link-name "append_miss"))
  (asm
    (mov edx eax) (ret)))

(fn append_source () (declare (naked) (link-name "append_source"))
  (asm
    (push rsi) (mov @source_file r11d) (call r11) (pop rdx)
    (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx esi) (mov @source_file r9d) (mov @append_walk r11d) (call r11)
    (mov @append_path esi)
    (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @append_source_end r11d) (jmp r11)))

(fn append_source_end () (declare (naked) (link-name "append_source_end"))
  (asm
    (cmp 0 byte[rsi]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @append_source_end r11d) (jmp r11)))

(fn append_child () (declare (naked) (link-name "append_child"))
  (asm
    (test 0x8000 word[@append_state]) (mov @append_source r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @source_file r11d) (jmp r11)))

(fn append_find () (declare (naked) (link-name "append_find"))
  (asm
    (push rsi) (mov @dos_find_pattern r11d) (call r11) (pop rsi)
    (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 0x8000 word[@append_state]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rax) (mov @append_find_one r9d) (mov @append_walk r11d) (call r11) (pop rdx)
    (test eax eax) (mov @append_miss r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fail r11d) (jmp r11)))

(fn append_find_one () (declare (naked) (link-name "append_find_one"))
  (asm
    (mov @dos_find_pattern r11d) (call r11)
    (test eax eax) (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fail r11d) (jmp r11)))

; fcbs carry their own padded pattern. traverse just the directory part
; of each list item before restoring the pattern for the normal scanner.
(fn append_fcb () (declare (naked) (link-name "append_fcb"))
  (asm
    (mov @lookup r11d) (call r11)
    (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 1 word[@append_state]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r15+1] al) (cmp 0x0f al) (mov @append_fcb_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x23 al) (mov @append_fcb_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x11 al) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 0x8000 word[@append_state]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @append_fcb_start r11d) (jmp r11)))

(fn append_fcb_start () (declare (naked) (link-name "append_fcb_start"))
  (asm
    (mov @append_list r11d) (call r11)
    (test eax eax) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 byte[rax]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rax]) (mov @fail r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @append_fcb_one r9d) (mov eax esi) (lea [rax+127] edx)
    (mov @name r8d) (xor ebx ebx) (mov @append_directory r11d) (jmp r11)))

(fn append_fcb_one () (declare (naked) (link-name "append_fcb_one"))
  (asm
    (mov 2 r12d) (mov @parse_name r11d) (call r11)
    (test eax eax) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi]) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@parent_dir] eax) (mov eax dword[@fcb_dir])
    (mov @fcb_pattern r11d) (call r11)
    (test eax eax) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (jmp r11)))

; the command processor only intercepts the separate command token.
(fn append_reload () (declare (naked) (link-name "append_reload"))
  (asm
    (mov 252 edx) (mov @append_already r9d) (mov esi r8d) (mov esi ebp)
    (mov @assign_error r11d) (jmp r11)))
