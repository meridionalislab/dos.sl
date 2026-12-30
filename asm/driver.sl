; Copyright (c) 2026 David Lucius Severus

; dos 4.00 external block driver. the selected storage slot and logical
; disk have different lifetimes. only geometry and the media are shared.
(static drv_loaded (Str 48) (declare (used) (link-name "drv_loaded")) "Loaded External Disk Driver for Drive ")
(static drv_none (Str 24) (declare (used) (link-name "drv_none")) "No drive specified")
(static drv_extra (Str 24) (declare (used) (link-name "drv_extra")) "Too many parameters")
(static drv_bad (Str 16) (declare (used) (link-name "drv_bad")) "Invalid switch")
(static drv_number (Str 32) (declare (used) (link-name "drv_number")) "Required parameter missing")
(static drv_format (Str 16) (declare (used) (link-name "drv_format")) "Parse Error 9")
(static drv_limit (Str 40) (declare (used) (link-name "drv_limit")) "Parameter value not in allowed range")
(static drv_choice (Str 32) (declare (used) (link-name "drv_choice")) "Parameter value not allowed")
(static drv_line (Str 32) (declare (used) (link-name "drv_line")) "\r\nError in CONFIG.SYS line ")
(static drv_full (Str 40) (declare (used) (link-name "drv_full")) "Too many block devices\r\n")
(static drv_keys (Str 8) (declare (used) (link-name "drv_keys")) "dfthsc")
(static drv_limits (Array u32 5) (declare (used) (link-name "drv_limits")) (arr (127 7 999 99 99)))

(fn next_block () (declare (naked) (link-name "next_block"))
  (asm
    (mov dword[@physical_count] eax) (mov 2 edx) (cmp edx eax) (cmovb edx eax)
    (inc eax) (ret)))

; geometry slot 1/2 is a physical image, 3/4 is a ram drive.
(fn volume_slot () (declare (naked) (link-name "volume_slot"))
  (asm
    (cmp 2 eax) (mov @return r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (movzx byte[rax+0x9e53c0] eax) (ret)))

(fn drv_name () (declare (naked) (link-name "drv_name"))
  (asm
    (mov dword[rdi] eax) (or 0x20202020 eax) (cmp 0x76697264 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdi+4] eax) (or 0x20202020 eax) (cmp 0x732e7265 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rdi+8] eax) (or 0x2020 eax) (cmp 0x7379 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x9e5380 ebp) (mov ebp edi) (mov 6 ecx) (xor eax eax) (rep stosd)
    (mov @drv_scan r11d) (jmp r11)))

(fn drv_scan () (declare (naked) (link-name "drv_scan"))
  (asm
    (mov @skip_spaces r11d) (call r11) (movzx byte[rsi] eax)
    (cmp 44 al) (mov @drv_comma r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al) (mov @drv_finish r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 47 al) (mov @drv_positional r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (lodsb) (or 32 al) (mov @drv_keys edi) (mov 6 ecx) (repne scasb)
    (mov @drv_switch_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 5 ebx) (sub ecx ebx)
    (cmp 0 dword[rbp+rbx*4]) (mov @drv_switch_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 58 byte[rsi]) (mov @drv_numeric r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @drv_boundary r11d) (call r11) (mov @drv_switch_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 5 ebx) (mov @drv_required r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 dword[rbp+20]) (mov @drv_scan r11d) (jmp r11)))

(fn drv_comma () (declare (naked) (link-name "drv_comma"))
  (asm
    (inc esi) (mov @drv_scan r11d) (jmp r11)))

(fn drv_boundary () (declare (naked) (link-name "drv_boundary"))
  (asm
    (movzx byte[rsi] eax) (cmp 32 al) (mov @drv_end r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 44 al) (mov @drv_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al) (ret)))

(fn drv_end () (declare (naked) (link-name "drv_end"))
  (asm
    (xor eax eax) (ret)))

(fn drv_numeric () (declare (naked) (link-name "drv_numeric"))
  (asm
    (inc esi) (cmp 5 ebx) (mov @drv_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor edx edx) (mov @drv_digit r11d) (jmp r11)))

(fn drv_digit () (declare (naked) (link-name "drv_digit"))
  (asm
    (lodsb) (sub 48 al) (cmp 9 al) (mov @drv_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx al eax) (imul 10 edx edx) (add eax edx)
    (cmp 1000 edx) (mov 1000 eax) (cmova eax edx)
    (mov @drv_boundary r11d) (call r11) (mov @drv_digit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 1 ebx) (mov @drv_form r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @drv_limits edi) (cmp dword[rdi+rbx*4] edx) (mov @drv_range_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test ebx ebx) (mov @drv_bias r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test edx edx) (mov @drv_range_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @drv_store r11d) (jmp r11)))

(fn drv_form () (declare (naked) (link-name "drv_form"))
  (asm
    (cmp 2 edx) (mov @drv_bias r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 7 edx) (mov @drv_not_allowed r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @drv_bias r11d) (jmp r11)))

(fn drv_bias () (declare (naked) (link-name "drv_bias"))
  (asm
    (inc edx) (mov @drv_store r11d) (jmp r11)))

(fn drv_store () (declare (naked) (link-name "drv_store"))
  (asm
    (mov edx dword[rbp+rbx*4]) (mov @drv_scan r11d) (jmp r11)))

(fn drv_switch_error () (declare (naked) (link-name "drv_switch_error"))
  (asm
    (mov @drv_bad esi) (mov @drv_error r11d) (jmp r11)))

(fn drv_required () (declare (naked) (link-name "drv_required"))
  (asm
    (mov @drv_number esi) (mov @drv_error r11d) (jmp r11)))

(fn drv_syntax () (declare (naked) (link-name "drv_syntax"))
  (asm
    (mov @drv_format esi) (mov @drv_error r11d) (jmp r11)))

(fn drv_range_error () (declare (naked) (link-name "drv_range_error"))
  (asm
    (mov @drv_limit esi) (mov @drv_error r11d) (jmp r11)))

(fn drv_not_allowed () (declare (naked) (link-name "drv_not_allowed"))
  (asm
    (mov @drv_choice esi) (mov @drv_error r11d) (jmp r11)))

(fn drv_positional () (declare (naked) (link-name "drv_positional"))
  (asm
    (mov @drv_extra esi) (cmp 0 dword[rbp]) (mov @drv_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @drv_missing r11d) (jmp r11)))

(fn drv_missing () (declare (naked) (link-name "drv_missing"))
  (asm
    (mov @drv_none esi) (mov @drv_error r11d) (jmp r11)))

(fn drv_error () (declare (naked) (link-name "drv_error"))
  (asm
    (mov @write r11d) (call r11) (mov @drv_line esi) (mov @write r11d) (call r11) (mov dword[0x9e530c] eax) (mov @decimal r11d) (call r11) (mov @newline r11d) (jmp r11)))

(fn drv_finish () (declare (naked) (link-name "drv_finish"))
  (asm
    (cmp 0 dword[rbp]) (mov @drv_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @next_block r11d) (call r11) (mov @drv_full esi) (cmp 26 eax) (mov @write r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax r12d) (shl 5 eax) (lea [rax+0x9e5400] edi)
    (mov edi ebx) (mov 8 ecx) (xor eax eax) (rep stosd)
    (mov dword[rbp+4] edx) (dec edx) (mov 2 eax) (cmovs eax edx) (mov dl byte[rbx+1])
    (mov 80 ecx) (mov 40 eax) (test edx edx) (cmove eax ecx)
    (cmp 0 dword[rbp+8]) (cmovne dword[rbp+8] ecx) (mov cx word[rbx+4])
    (mov 2 eax) (cmp 0 dword[rbp+12]) (cmovne dword[rbp+12] eax)
    (mov ax word[rbx+22]) (imul eax ecx)
    (mov 9 eax) (mov 15 edi) (cmp 1 edx) (cmove edi eax)
    (cmp 0 dword[rbp+16]) (cmovne dword[rbp+16] eax) (mov ax word[rbx+20])
    (imul eax ecx) (mov cx word[rbx+15]) (mov 512 word[rbx+7])
    (mov 1 byte[rbx+9]) (mov 1 word[rbx+10]) (mov 2 byte[rbx+12])
    (mov 112 word[rbx+13]) (mov 240 byte[rbx+17]) (mov @drv_geometry r11d) (jmp r11)))

(fn drv_geometry () (declare (naked) (link-name "drv_geometry"))
  (asm
    (test edx edx) (mov @drv_360 r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 edx) (mov @drv_1200 r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 edx) (mov @drv_high r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 3 word[rbx+18]) (cmp 2 word[rbx+22]) (mov @drv_install r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 byte[rbx+9]) (mov 249 byte[rbx+17]) (mov @drv_install r11d) (jmp r11)))

(fn drv_360 () (declare (naked) (link-name "drv_360"))
  (asm
    (mov 2 word[rbx+18]) (mov 252 edx) (mov 254 ecx) (cmp 8 eax) (cmove ecx edx)
    (cmp 2 word[rbx+22]) (sete al) (add al byte[rbx+9]) (add al dl)
    (mov dl byte[rbx+17]) (mov @drv_install r11d) (jmp r11)))

(fn drv_1200 () (declare (naked) (link-name "drv_1200"))
  (asm
    (mov 224 word[rbx+13]) (mov 7 word[rbx+18])
    (cmp 2 word[rbx+22]) (mov @drv_install r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 249 byte[rbx+17]) (mov @drv_install r11d) (jmp r11)))

(fn drv_high () (declare (naked) (link-name "drv_high"))
  (asm
    (mov 224 word[rbx+13]) (dec cx) (movzx cx ecx) (imul 3 ecx ecx)
    (shr 10 ecx) (inc ecx) (mov cx word[rbx+18])
    (cmp 2 word[rbx+22]) (mov @drv_install r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 249 byte[rbx+17]) (mov @drv_install r11d) (jmp r11)))

(fn drv_install () (declare (naked) (link-name "drv_install"))
  (asm
    (mov dword[rbp] eax) (mov 255 edx) (cmp 2 eax) (cmova edx eax)
    (mov al byte[r12+0x9e53c0]) (mov r12d dword[@physical_count])
    (movzx byte[@last_drive] eax) (cmp eax r12d) (cmova r12d eax)
    (mov al byte[@last_drive]) (mov @drv_loaded esi) (mov @write r11d) (call r11)
    (lea [r12+64] eax) (mov @putc r11d) (call r11) (mov @newline r11d) (jmp r11)))

; four dpbs fit before sysvars. others live below the guest shell psp.
(fn drv_dpb () (declare (naked) (link-name "drv_dpb"))
  (asm
    (dec eax) (shl 18 eax)
    (cmp 0x100000 eax) (mov @drv_extra_dpb r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (add 0x00800000 eax) (ret)))

(fn drv_extra_dpb () (declare (naked) (link-name "drv_extra_dpb"))
  (asm
    (add 0x0cf00000 eax) (ret)))

(fn drv_next_dpb () (declare (naked) (link-name "drv_next_dpb"))
  (asm
    (inc eax) (cmp dword[@physical_count] eax) (mov @drv_final_dpb r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @volume_valid r11d) (call r11) (mov @drv_next_dpb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @drv_dpb r11d) (jmp r11)))

(fn drv_final_dpb () (declare (naked) (link-name "drv_final_dpb"))
  (asm
    (mov -1 eax) (mov 65535 edx) (cmp 2 dword[@physical_count]) (cmova edx eax) (ret)))

(fn drv_owner () (declare (naked) (link-name "drv_owner"))
  (asm
    (mov byte[r15+6] dl) (mov @drive_present r11d) (call r11) (mov @bad_drive r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[r15+6] eax) (mov @volume_drive r11d) (call r11)
    (mov dword[@volume_id] eax) (mov @volume_slot r11d) (call r11)
    (mov 3 edx) (mov @drv_match_owner r11d) (jmp r11)))

(fn drv_match_owner () (declare (naked) (link-name "drv_match_owner"))
  (asm
    (cmp dword[@physical_count] edx) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp byte[rdx+0x9e53c0] al) (mov @drv_other r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx ecx) (shl 5 ecx)
    (cmp 0 byte[rcx+0x9e5408]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @drv_other r11d) (jmp r11)))

(fn drv_other () (declare (naked) (link-name "drv_other"))
  (asm
    (inc edx) (mov @drv_match_owner r11d) (jmp r11)))

; category 08h function 60h selects a recommended or current bpb.
; ioscnt overlaps the caller's packet offset. on success ah copies dl.
(fn drv_parameters () (declare (naked) (link-name "drv_parameters"))
  (asm
    (mov byte[r15+6] dl) (mov @drive_present r11d) (call r11) (mov @bad_drive r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[r15+6] eax) (mov @volume_drive r11d) (call r11)
    (mov dword[@volume_id] ebx) (shl 5 ebx) (add 0x9e5400 ebx)
    (cmp 0 byte[rbx+8]) (mov @write_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @data_pointer r11d) (call r11) (cmp 32 eax) (mov @write_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov esi ebp) (lea [rsi+1] edi) (lea [rbx+1] esi)
    (mov 31 ecx) (rep movsb)
    (test 1 byte[rbp]) (mov @drv_param_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rbp+7] edi) (mov dword[@volume_base] esi) (add 11 esi)
    (mov 25 ecx) (rep movsb) (mov @drv_param_done r11d) (jmp r11)))

(fn drv_param_done () (declare (naked) (link-name "drv_param_done"))
  (asm
    (movzx byte[r15+4] eax) (shl 8 eax) (ret)))
