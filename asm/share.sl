; Copyright (c) 2026 David Lucius Severus

; file sharing and byte-range ownership follow open descriptors.
(static share_limit u32 (declare (section ".data") (mutable) (used) (link-name "share_limit")))
(static share_quiet u8 (declare (section ".data") (mutable) (used) (link-name "share_quiet")))
(static share_duplicate (Str 32) (declare (used) (link-name "share_duplicate")) "SHARE already installed")
(static share_memory (Str 24) (declare (used) (link-name "share_memory")) "Insufficient memory")

(fn share_query () (declare (naked) (link-name "share_query"))
  (asm
    (cmp 0 dword[@share_limit]) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r15] al) (cmp 64 al) (mov @share_present r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 129 al) (mov @share_disable r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 128 al) (mov @share_enable r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test al al) (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[@share_quiet]) (mov @share_present r11d) (jmp r11)))

(fn share_enable () (declare (naked) (link-name "share_enable"))
  (asm
    (cmp 0 byte[@share_quiet]) (mov @share_present r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[@share_quiet]) (mov @share_toggled r11d) (jmp r11)))

(fn share_disable () (declare (naked) (link-name "share_disable"))
  (asm
    (mov 1 byte[@share_quiet]) (mov @share_toggled r11d) (jmp r11)))

(fn share_toggled () (declare (naked) (link-name "share_toggled"))
  (asm
    (mov 240 byte[r15]) (mov @fetch r11d) (jmp r11)))

(fn share_present () (declare (naked) (link-name "share_present"))
  (asm
    (mov 255 byte[r15]) (mov @fetch r11d) (jmp r11)))

; check both deny masks before a registered open or replacement.
(fn share_open () (declare (naked) (link-name "share_open"))
  (asm
    (cmp 0 dword[@share_limit]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@share_quiet]) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[@open_flags] ecx) (mov ecx edi) (and 3 edi) (inc edi)
    (shr 4 ecx) (and 7 ecx)
    (mov @descriptors esi) (mov @share_compare r11d) (jmp r11)))

(fn share_compare () (declare (naked) (link-name "share_compare"))
  (asm
    (cmp 0 dword[rsi+12]) (mov @share_advance r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r14d dword[rsi]) (mov @share_advance r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[rsi+9] edx) (shr 4 edx) (and 7 edx)
    (test ecx ecx) (mov @share_compat r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov -32 eax) (test edx edx) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 4 r8d) (sub edx r8d) (test edi r8d) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[rsi+8] r8d) (inc r8d)
    (mov 4 edx) (sub ecx edx) (test r8d edx) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @share_advance r11d) (jmp r11)))

; TODO: let the guest int 24h handler decide whether to retry a
; compatibility conflict. error 83 assumes the handler chose fail.
(fn share_compat () (declare (naked) (link-name "share_compat"))
  (asm
    (mov -83 eax) (test edx edx) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @share_advance r11d) (jmp r11)))

(fn share_advance () (declare (naked) (link-name "share_advance"))
  (asm
    (add 16 esi) (mov @descriptors eax) (add 4080 eax)
    (cmp eax esi) (mov @share_compare r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @fail r11d) (jmp r11)))

; each slot at 9b0000h holds the descriptor, directory entry, start
; and length. duplicates retain ownership until the last close.
(fn share_reset () (declare (naked) (link-name "share_reset"))
  (asm
    (mov dword[@share_limit] ecx) (shl 2 ecx) (mov 0x9b0000 edi)
    (xor eax eax) (rep stosd) (mov @mft_reset r11d) (jmp r11)))

(fn share_drop () (declare (naked) (link-name "share_drop"))
  (asm
    (mov dword[@share_limit] ecx) (test ecx ecx) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mft_drop r11d) (call r11) (mov dword[@share_limit] ecx)
    (mov 0x9b0000 edi) (mov @share_drop_next r11d) (jmp r11)))

(fn share_drop_next () (declare (naked) (link-name "share_drop_next"))
  (asm
    (cmp ebx dword[rdi]) (mov @share_drop_skip r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 dword[rdi]) (mov @share_drop_skip r11d) (jmp r11)))

(fn share_drop_skip () (declare (naked) (link-name "share_drop_skip"))
  (asm
    (add 16 edi) (dec ecx) (mov @share_drop_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

(fn share_range () (declare (naked) (link-name "share_range"))
  (asm
    (mov @get_handle r11d) (call r11)
    (cmp -1 eax) (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov -1 eax) (cmp 1 byte[r15]) (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0 byte[rbx+10]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@share_limit] ecx) (test ecx ecx) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r15+2] edx) (shl 16 edx) (mov word[r15+4] dx)
    (movzx word[r15+12] esi) (shl 16 esi) (mov word[r15+14] si)
    (test esi esi) (mov @share_violation r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9b0000 edi) (xor r8d r8d)
    (cmp 1 byte[r15]) (mov @share_unlock r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @share_scan r11d) (jmp r11)))

(fn share_unlock () (declare (naked) (link-name "share_unlock"))
  (asm
    (cmp ebx dword[rdi]) (mov @share_unlock_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp edx dword[rdi+8]) (mov @share_unlock_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp esi dword[rdi+12]) (mov @share_unlock_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 dword[rdi]) (mov @fail r11d) (jmp r11)))

(fn share_unlock_next () (declare (naked) (link-name "share_unlock_next"))
  (asm
    (add 16 edi) (dec ecx) (mov @share_unlock r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @share_violation r11d) (jmp r11)))

; a transfer may overlap a range held by its own open instance.
; r8d = -1 chooses this mode. a lock request records a free slot.
(fn share_busy () (declare (naked) (link-name "share_busy"))
  (asm
    (mov dword[@share_limit] ecx) (test ecx ecx) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r15+2] esi) (test esi esi) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[rbx+4] edx) (mov -1 r8d) (mov 0x9b0000 edi)
    (mov @share_scan r11d) (jmp r11)))

(fn share_scan () (declare (naked) (link-name "share_scan"))
  (asm
    (cmp 0 dword[rdi]) (mov @share_free r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r14d dword[rdi+4]) (mov @share_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp -1 r8d) (mov @share_overlap r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp ebx dword[rdi]) (mov @share_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @share_overlap r11d) (jmp r11)))

(fn share_overlap () (declare (naked) (link-name "share_overlap"))
  (asm
    (mov dword[rdi+8] eax) (lea [rdx+rsi] r9)
    (cmp r9 rax) (mov @share_next r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[rdi+12] r9d) (add r9 rax)
    (cmp rdx rax) (mov @share_next r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp -1 r8d) (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @share_violation r11d) (jmp r11)))

(fn share_free () (declare (naked) (link-name "share_free"))
  (asm
    (cmp -1 r8d) (cmovne edi r8d) (mov @share_next r11d) (jmp r11)))

(fn share_next () (declare (naked) (link-name "share_next"))
  (asm
    (add 16 edi) (dec ecx) (mov @share_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp -1 r8d) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r8d r8d) (mov @share_violation r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx dword[r8]) (mov r14d dword[r8+4])
    (mov edx dword[r8+8]) (mov esi dword[r8+12]) (mov @fail r11d) (jmp r11)))

(fn share_violation () (declare (naked) (link-name "share_violation"))
  (asm
    (mov -33 eax) (ret)))

; parse the shared command tail before changing the resident state.
(fn share_command () (declare (naked) (link-name "share_command"))
  (asm
    (mov dword[@cmd_start] esi) (add 5 esi)
    (mov 2048 r12d) (mov 20 r13d) (xor r14d r14d)
    (mov @share_arg r11d) (jmp r11)))

(fn share_arg () (declare (naked) (link-name "share_arg"))
  (asm
    (mov esi r8d) (mov @parser_skip r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @share_install r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rsi+1] ebp) (mov @share_find_end r11d) (jmp r11)))

(fn share_find_end () (declare (naked) (link-name "share_find_end"))
  (asm
    (mov byte[rbp] al) (cmp 32 al) (mov @share_token r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 al) (mov @share_token r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al) (mov @share_token r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc ebp) (mov @share_find_end r11d) (jmp r11)))

(fn share_token () (declare (naked) (link-name "share_token"))
  (asm
    (mov @file_format r9d) (lodsb) (cmp 47 al) (mov @share_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_switch r9d) (cmp ebp esi) (mov @share_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (or 32 al) (mov al bl)
    (cmp 102 al) (mov @share_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 108 al) (mov @share_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 110 al) (mov @share_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp ebp esi) (mov @share_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (or 32 al) (cmp 99 al) (mov @share_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 r14d) (mov @share_suffix r11d) (jmp r11)))

(fn share_suffix () (declare (naked) (link-name "share_suffix"))
  (asm
    (cmp ebp esi) (mov @share_after r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (cmp 58 al) (mov @share_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_format r9d) (cmp ebp esi) (mov @share_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ecx ecx) (mov @share_digit r11d) (jmp r11)))

(fn share_digit () (declare (naked) (link-name "share_digit"))
  (asm
    (movzx byte[rsi] eax) (sub 48 eax) (cmp 9 eax) (mov @share_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (imul 10 rcx rcx) (add rax rcx) (mov ecx eax)
    (cmp rax rcx) (mov @share_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (cmp ebp esi) (mov @share_digit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @chcp_range r9d) (lea [rcx-1] eax) (cmp 65534 eax) (mov @share_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 102 bl) (mov @share_files r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 108 bl) (mov @share_after r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp r13d ecx) (cmova ecx r13d) (mov @share_after r11d) (jmp r11)))

(fn share_files () (declare (naked) (link-name "share_files"))
  (asm
    (cmp r12d ecx) (cmova ecx r12d) (mov @share_after r11d) (jmp r11)))

(fn share_after () (declare (naked) (link-name "share_after"))
  (asm
    (xor edx edx) (mov @file_after r11d) (call r11)
    (mov @share_arg r11d) (jmp r11)))

(fn share_error () (declare (naked) (link-name "share_error"))
  (asm
    (mov 255 edx) (mov @assign_error r11d) (jmp r11)))

(fn share_install () (declare (naked) (link-name "share_install"))
  (asm
    (mov esi r8d) (mov esi ebp)
    (cmp 0 dword[@share_limit]) (mov @share_size r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r14d r14d) (mov @share_apply r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @share_duplicate r9d) (cmp 0 byte[@share_quiet]) (mov @share_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @share_apply r11d) (jmp r11)))

(fn share_size () (declare (naked) (link-name "share_size"))
  (asm
    (imul 18 r13d eax) (add r12d eax)
    (mov @share_memory r9d) (cmp 62860 eax) (mov @share_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0x9c0000 eax) (sub r12d eax) (mov eax dword[@mft_base])
    (mov r13d dword[@share_limit]) (mov @share_reset r11d) (call r11)
    (mov @share_apply r11d) (jmp r11)))

(fn share_apply () (declare (naked) (link-name "share_apply"))
  (asm
    (mov r14b byte[@share_quiet]) (mov 0 byte[@errorlevel])
    (mov @prompt r11d) (jmp r11)))
