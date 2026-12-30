; Copyright (c) 2026 David Lucius Severus

; lim 4.0 manager for the private 8086 bus. the native wrapper only
; installs four checked ptes and reloads cr3. all names, handles and
; translation state belong to this unit.
(fn ems_frame_call () (declare (naked) (link-name "ems_frame_call"))
  (asm
    (push rdi) (push rsi) (push rcx) (push rdx) (push r8) (push r9)
    (push rbp) (mov rsp rbp) (and -16 rsp)
    (mov dword[0x4fffe8] r11d) (call r11) (mov rbp rsp) (pop rbp)
    (pop r9) (pop r8) (pop rdx) (pop rcx) (pop rsi) (pop rdi) (ret)))

; suspend nonidentity mappings while the loader clears conventional ram.
(fn ems_detach () (declare (naked) (link-name "ems_detach"))
  (asm
    (cmp 0 dword[0x9e53b0]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor edx edx) (xor ecx ecx) (mov @ems_rebind r11d) (jmp r11)))

(fn ems_attach () (declare (naked) (link-name "ems_attach"))
  (asm
    (cmp 0 dword[0x9e53b0]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x050000e0 dword[0x60019c]) (mov -1 eax) (mov @ems_header r11d) (call r11)
    (mov 0x00cf67cd dword[0x6050e0]) (mov 0x00cf67cd dword[0x6050e4]) (mov 1 edx) (xor ecx ecx) (mov @ems_rebind r11d) (jmp r11)))

(fn ems_rebind () (declare (naked) (link-name "ems_rebind"))
  (asm
    (movzx word[rcx*2+0x3810280] esi) (cmp 65535 esi) (mov @ems_rebind_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rcx*2+0x3810100] edi)
    (mov esi eax) (shl 10 eax) (add 0x4000 eax) (cmp edi eax) (mov @ems_rebind_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 65535 eax) (test edx edx) (cmove eax esi)
    (mov @ems_frame_call r11d) (call r11) (mov @ems_rebind_next r11d) (jmp r11)))

(fn ems_rebind_next () (declare (naked) (link-name "ems_rebind_next"))
  (asm
    (inc ecx) (cmp word[0x381000a] cx) (mov @ems_rebind r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (ret)))

; a real guest vector may be intercepted and chained. dispatch only
; from the inner int 67h at the resident entry point.
(fn ems_interrupt () (declare (naked) (link-name "ems_interrupt"))
  (asm
    (cmp 0 dword[0x9e53b0]) (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r12d) (push r12) (push r13) (push r14) (push rbp)
    (mov 0x3810000 ebp) (movzx byte[r15+1] eax)
    (movzx word[r15+6] ebx) (movzx word[r15+4] edx)
    (cmp 0x6050e6 r12d)
    (mov @ems_dispatch r11d) (mov @ems_resume r10d) (cmove r10d r11d)
    (call r11) (mov al byte[r15+1])
    (pop rbp) (pop r14) (pop r13) (pop r12) (mov @fetch r11d) (jmp r11)))

(fn ems_dispatch () (declare (naked) (link-name "ems_dispatch"))
  (asm
    (cmp 0x40 al) (mov @ems_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x41 al) (mov @ems_address r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x42 al) (mov @ems_count r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x43 al) (mov @ems_allocate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x46 al) (mov @ems_version r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4b al) (mov @ems_count_handles r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4d al) (mov @ems_page_dir r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4e al) (mov @ems_context r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4f al) (mov @ems_partial r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_dispatch40 r11d) (jmp r11)))

(fn ems_dispatch40 () (declare (naked) (link-name "ems_dispatch40"))
  (asm
    (cmp 0x52 al) (mov @ems_attributes r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x54 al) (mov @ems_directory r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x55 al) (mov @ems_branch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x56 al) (mov @ems_branch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x57 al) (mov @ems_move r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x58 al) (mov @ems_physical_table r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x59 al) (mov @ems_hardware r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5a al) (mov @ems_allocate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5b al) (mov @ems_alternate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5c al) (mov @ems_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5d al) (mov @ems_control r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x50 al) (mov @ems_validate_sub r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x53 al) (mov @ems_validate_sub r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_dispatch_handle r11d) (jmp r11)))

(fn ems_dispatch_handle () (declare (naked) (link-name "ems_dispatch_handle"))
  (asm
    (cmp 0x44 al) (mov @ems_validate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x45 al) (mov @ems_validate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x47 al) (mov @ems_validate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x48 al) (mov @ems_validate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4c al) (mov @ems_validate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x51 al) (mov @ems_validate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x84 eax) (ret)))

(fn ems_validate_sub () (declare (naked) (link-name "ems_validate_sub"))
  (asm
    (cmp 1 byte[r15]) (mov @ems_sub r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @ems_validate r11d) (jmp r11)))

(fn ems_validate () (declare (naked) (link-name "ems_validate"))
  (asm
    (cmp 255 edx) (mov @ems_handle_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (imul 4224 edx r14d) (add 0x3820000 r14d)
    (cmp 0 byte[r14]) (mov @ems_handle_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x44 al) (mov @ems_single r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x45 al) (mov @ems_release r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x47 al) (mov @ems_save r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x48 al) (mov @ems_restore r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4c al) (mov @ems_pages r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x50 al) (mov @ems_map_list r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x51 al) (mov @ems_resize r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x53 al) (mov @ems_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_ok r11d) (jmp r11)))

(fn ems_ok () (declare (naked) (link-name "ems_ok"))
  (asm
    (xor eax eax) (ret)))

(fn ems_sub () (declare (naked) (link-name "ems_sub"))
  (asm
    (mov 0x8f eax) (ret)))

(fn ems_handle_error () (declare (naked) (link-name "ems_handle_error"))
  (asm
    (mov 0x83 eax) (ret)))

(fn ems_denied () (declare (naked) (link-name "ems_denied"))
  (asm
    (mov 0xa4 eax) (ret)))

(fn ems_corrupt () (declare (naked) (link-name "ems_corrupt"))
  (asm
    (mov 0xa3 eax) (ret)))

(fn ems_address () (declare (naked) (link-name "ems_address"))
  (asm
    (mov word[rbp+2] ax) (mov ax word[r15+6]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_count () (declare (naked) (link-name "ems_count"))
  (asm
    (mov word[rbp+4] ax) (mov ax word[r15+6])
    (mov word[rbp+6] ax) (mov ax word[r15+4]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_version () (declare (naked) (link-name "ems_version"))
  (asm
    (mov 0x40 byte[r15]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_count_handles () (declare (naked) (link-name "ems_count_handles"))
  (asm
    (mov word[rbp+8] ax) (mov ax word[r15+6]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_pages () (declare (naked) (link-name "ems_pages"))
  (asm
    (mov word[r14+2] ax) (mov ax word[r15+6]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_allocate () (declare (naked) (link-name "ems_allocate"))
  (asm
    (cmp 255 word[rbp+8]) (mov @ems_no_handles r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0x43 al) (mov @ems_find r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test ebx ebx) (mov @ems_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_find r11d) (jmp r11)))

(fn ems_find () (declare (naked) (link-name "ems_find"))
  (asm
    (mov 1 r13d) (mov 0x3821080 r14d) (mov @ems_find_free r11d) (jmp r11)))

(fn ems_find_free () (declare (naked) (link-name "ems_find_free"))
  (asm
    (cmp 0 byte[r14]) (mov @ems_reserve r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 4224 r14d) (inc r13d) (cmp 255 r13d) (mov @ems_find_free r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @ems_no_handles r11d) (jmp r11)))

(fn ems_reserve () (declare (naked) (link-name "ems_reserve"))
  (asm
    (mov @ems_resize r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[r14]) (inc word[rbp+8]) (mov r13w word[r15+4]) (ret)))

(fn ems_release () (declare (naked) (link-name "ems_release"))
  (asm
    (xor ebx ebx) (test edx edx) (mov @ems_resize r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[r14+1]) (mov @ems_in_use r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ems_resize r11d) (call r11) (mov r14d edi) (mov 5 ecx) (xor eax eax) (rep stosd)
    (dec word[rbp+8]) (ret)))

; bx is the requested size. pop in order and push a released range as
; one block so that later mappings see the same page identifiers as dos.
(fn ems_resize () (declare (naked) (link-name "ems_resize"))
  (asm
    (movzx word[rbp+6] edx) (cmp edx ebx) (mov @ems_too_many r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[r14+2] eax) (mov ebx ecx) (sub eax ecx) (mov @ems_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rbp+4] r8d) (cmp r8d ecx) (mov @ems_short r11d) (lea [rip+7] r10) (cmovg r11d r10d) (jmp r10)
    (sub r8d edx) (sub cx word[rbp+4]) (mov bx word[r14+2])
    (test ecx ecx) (mov @ems_shrink r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (lea [rdx*2+0x3811000] esi) (lea [r14+rax*2+32] edi)
    (rep movsw) (mov @ems_ok r11d) (jmp r11)))

(fn ems_shrink () (declare (naked) (link-name "ems_shrink"))
  (asm
    (add ecx edx) (neg ecx)
    (lea [rdx*2+0x3811000] edi) (lea [r14+rbx*2+32] esi)
    (rep movsw) (mov @ems_ok r11d) (jmp r11)))

(fn ems_no_handles () (declare (naked) (link-name "ems_no_handles"))
  (asm
    (mov 0x85 eax) (ret)))

(fn ems_in_use () (declare (naked) (link-name "ems_in_use"))
  (asm
    (mov 0x86 eax) (ret)))

(fn ems_too_many () (declare (naked) (link-name "ems_too_many"))
  (asm
    (mov 0x87 eax) (ret)))

(fn ems_short () (declare (naked) (link-name "ems_short"))
  (asm
    (mov 0x88 eax) (ret)))

(fn ems_empty () (declare (naked) (link-name "ems_empty"))
  (asm
    (mov 0x89 eax) (ret)))

(fn ems_log_error () (declare (naked) (link-name "ems_log_error"))
  (asm
    (mov 0x8a eax) (ret)))

(fn ems_phys_error () (declare (naked) (link-name "ems_phys_error"))
  (asm
    (mov 0x8b eax) (ret)))

(fn ems_single () (declare (naked) (link-name "ems_single"))
  (asm
    (movzx byte[r15] edi) (mov ebx esi) (mov @ems_map r11d) (jmp r11)))

; edi selects the physical slot. esi is a logical page until resolved.
(fn ems_map () (declare (naked) (link-name "ems_map"))
  (asm
    (cmp word[rbp+10] di) (mov @ems_phys_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 65535 esi) (mov @ems_bind r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp word[r14+2] si) (mov @ems_log_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx word[r14+rsi*2+32] esi) (mov @ems_bind r11d) (jmp r11)))

(fn ems_raw () (declare (naked) (link-name "ems_raw"))
  (asm
    (cmp word[rbp+10] di) (mov @ems_corrupt r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 65535 esi) (mov @ems_bind r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp word[rbp+6] si) (mov @ems_corrupt r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @ems_bind r11d) (jmp r11)))

(fn ems_bind () (declare (naked) (link-name "ems_bind"))
  (asm
    (push rdi) (movzx word[rdi*2+0x3810100] edi)
    (mov @ems_frame_call r11d) (call r11) (pop rdi) (test eax eax) (mov @ems_corrupt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov si word[rdi*2+0x3810280]) (mov si word[rdi*2+0x3810200]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_save () (declare (naked) (link-name "ems_save"))
  (asm
    (cmp 0 byte[r14+1]) (mov @ems_saved r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[r14+1]) (mov qword[0x3810200] rax) (mov rax qword[r14+12]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_saved () (declare (naked) (link-name "ems_saved"))
  (asm
    (mov 0x8d eax) (ret)))

(fn ems_restore () (declare (naked) (link-name "ems_restore"))
  (asm
    (cmp 0 byte[r14+1]) (mov @ems_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[r14+1]) (xor edi edi) (mov @ems_restore_slot r11d) (jmp r11)))

(fn ems_restore_slot () (declare (naked) (link-name "ems_restore_slot"))
  (asm
    (movzx word[r14+rdi*2+12] esi) (mov @ems_bind r11d) (call r11)
    (inc edi) (cmp 4 edi) (mov @ems_restore_slot r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @ems_ok r11d) (jmp r11)))

(fn ems_missing () (declare (naked) (link-name "ems_missing"))
  (asm
    (mov 0x8e eax) (ret)))

; read ds:si+cx and write es:di+cx with 8086 offset and bus wrap.
(fn ems_in () (declare (naked) (link-name "ems_in"))
  (asm
    (push rsi) (push rdi)
    (movzx word[r15+16] esi) (shl 4 esi) (movzx word[r15+12] edi)
    (mov @ems_read_word r11d) (jmp r11)))

(fn ems_user_word () (declare (naked) (link-name "ems_user_word"))
  (asm
    (push rsi) (push rdi)
    (movzx word[r15+20] esi) (shl 4 esi) (movzx word[r15+14] edi)
    (mov @ems_read_word r11d) (jmp r11)))

(fn ems_read_word () (declare (naked) (link-name "ems_read_word"))
  (asm
    (add cx di) (add edi esi) (and 0xfffff esi)
    (movzx byte[rsi+0x600000] eax) (inc esi) (and 0xfffff esi)
    (mov byte[rsi+0x600000] ah) (pop rdi) (pop rsi) (ret)))

(fn ems_out () (declare (naked) (link-name "ems_out"))
  (asm
    (push rsi) (push rdi)
    (movzx word[r15+20] esi) (shl 4 esi) (movzx word[r15+14] edi)
    (mov @ems_write_word r11d) (jmp r11)))

(fn ems_write_word () (declare (naked) (link-name "ems_write_word"))
  (asm
    (add cx di) (add edi esi) (and 0xfffff esi)
    (mov al byte[rsi+0x600000]) (inc esi) (and 0xfffff esi)
    (mov ah byte[rsi+0x600000]) (pop rdi) (pop rsi) (ret)))

; look up the exact segment in ax. return ffffh for an absent window.
(fn ems_physical () (declare (naked) (link-name "ems_physical"))
  (asm
    (xor edi edi) (mov @ems_segment r11d) (jmp r11)))

(fn ems_segment () (declare (naked) (link-name "ems_segment"))
  (asm
    (cmp word[rdi*2+0x3810100] ax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc edi) (cmp word[rbp+10] di) (mov @ems_segment r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 65535 edi) (ret)))

(fn ems_map_list () (declare (naked) (link-name "ems_map_list"))
  (asm
    (movzx word[r15+2] r13d) (xor ecx ecx) (mov @ems_map_item r11d) (jmp r11)))

(fn ems_map_item () (declare (naked) (link-name "ems_map_item"))
  (asm
    (test r13d r13d) (mov @ems_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_in r11d) (call r11) (mov eax esi) (add 2 ecx) (mov @ems_in r11d) (call r11) (add 2 ecx)
    (mov eax edi) (cmp 0 byte[r15]) (mov @ems_map_apply r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_physical r11d) (call r11) (mov @ems_map_apply r11d) (jmp r11)))

(fn ems_map_apply () (declare (naked) (link-name "ems_map_apply"))
  (asm
    (mov @ems_map r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec r13d) (mov @ems_map_item r11d) (jmp r11)))

(fn ems_context_size () (declare (naked) (link-name "ems_context_size"))
  (asm
    (movzx word[rbp+10] eax) (inc eax) (and -2 eax) (ret)))

(fn ems_context_bytes () (declare (naked) (link-name "ems_context_bytes"))
  (asm
    (mov @ems_context_size r11d) (call r11) (lea [rax*2+2] eax) (ret)))

(fn ems_context () (declare (naked) (link-name "ems_context"))
  (asm
    (mov byte[r15] al) (cmp 3 al) (mov @ems_sub r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 3 al) (mov @ems_context_length r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 al) (mov @ems_set_map r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_context_size r11d) (call r11) (xor ecx ecx) (mov @ems_out r11d) (call r11) (mov eax edx) (shl 1 edx) (mov @ems_get_entry r11d) (jmp r11)))

(fn ems_get_entry () (declare (naked) (link-name "ems_get_entry"))
  (asm
    (movzx word[rcx+0x3810200] eax) (add 2 ecx) (mov @ems_out r11d) (call r11)
    (cmp edx ecx) (mov @ems_get_entry r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 2 byte[r15]) (mov @ems_ok r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ems_set_map r11d) (jmp r11)))

(fn ems_set_map () (declare (naked) (link-name "ems_set_map"))
  (asm
    (mov @ems_context_size r11d) (call r11) (mov eax edx) (xor ecx ecx) (mov @ems_in r11d) (call r11)
    (cmp edx eax) (mov @ems_corrupt r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rbp+10] edx) (shl 1 edx) (mov @ems_snapshot r11d) (jmp r11)))

(fn ems_snapshot () (declare (naked) (link-name "ems_snapshot"))
  (asm
    (add 2 ecx) (mov @ems_in r11d) (call r11) (mov ax word[rcx+0x38102fe])
    (cmp edx ecx) (mov @ems_snapshot r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (xor edi edi) (mov @ems_restore_map r11d) (jmp r11)))

(fn ems_restore_map () (declare (naked) (link-name "ems_restore_map"))
  (asm
    (movzx word[rdi*2+0x3810300] esi) (mov @ems_raw r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc edi) (cmp word[rbp+10] di) (mov @ems_restore_map r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @ems_ok r11d) (jmp r11)))

(fn ems_context_length () (declare (naked) (link-name "ems_context_length"))
  (asm
    (mov @ems_context_bytes r11d) (call r11) (mov al byte[r15]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_partial () (declare (naked) (link-name "ems_partial"))
  (asm
    (cmp 2 byte[r15]) (mov @ems_sub r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 2 byte[r15]) (mov @ems_partial_size r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ecx ecx) (mov @ems_in r11d) (call r11) (mov eax edx)
    (cmp 1 byte[r15]) (mov @ems_set_partial r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_out r11d) (call r11) (cmp word[rbp+10] dx) (mov @ems_phys_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (xor r13d r13d) (mov @ems_partial_entry r11d) (jmp r11)))

(fn ems_partial_entry () (declare (naked) (link-name "ems_partial_entry"))
  (asm
    (cmp edx r13d) (mov @ems_ok r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lea [r13*2+2] ecx) (mov @ems_in r11d) (call r11) (mov @ems_physical r11d) (call r11) (cmp 65535 edi) (mov @ems_phys_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [r13*4+2] ecx) (mov edi eax) (mov @ems_out r11d) (call r11) (add 2 ecx)
    (movzx word[rdi*2+0x3810200] eax) (mov @ems_out r11d) (call r11) (inc r13d) (mov @ems_partial_entry r11d) (jmp r11)))

(fn ems_set_partial () (declare (naked) (link-name "ems_set_partial"))
  (asm
    (cmp word[rbp+10] dx) (mov @ems_corrupt r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test edx edx) (mov @ems_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_partial_apply r11d) (jmp r11)))

(fn ems_partial_apply () (declare (naked) (link-name "ems_partial_apply"))
  (asm
    (add 2 ecx) (mov @ems_in r11d) (call r11) (mov eax edi)
    (add 2 ecx) (mov @ems_in r11d) (call r11) (mov eax esi) (mov @ems_raw r11d) (call r11)
    (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edx) (mov @ems_partial_apply r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ems_ok r11d) (jmp r11)))

(fn ems_partial_size () (declare (naked) (link-name "ems_partial_size"))
  (asm
    (cmp word[rbp+10] bx) (mov @ems_phys_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rbx*4+2] eax) (mov al byte[r15]) (mov @ems_ok r11d) (jmp r11)))

; function 5bh. bl selects a fast register set. each allocated row
; holds a copy of the active raw page vector at the last switch.
(fn ems_alternate () (declare (naked) (link-name "ems_alternate"))
  (asm
    (cmp 2 byte[0x3810510]) (mov @ems_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r15] eax) (movzx bl ebx)
    (movzx byte[0x3810500] r12d)
    (test al al) (mov @ems_bank_get r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 al) (mov @ems_bank_size r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al) (mov @ems_bank_new r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al) (mov @ems_sub r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 4 al) (mov @ems_bank_dma r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 16 ebx) (mov @ems_bank_missing r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (imul 96 ebx r13d) (add 0x3810600 r13d)
    (cmp 0 byte[r13]) (mov @ems_bank_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 al) (mov @ems_bank_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ebx ebx) (mov @ems_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r12d ebx) (mov @ems_bank_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[r13]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_bank_size () (declare (naked) (link-name "ems_bank_size"))
  (asm
    (mov @ems_context_bytes r11d) (call r11) (mov ax word[r15+4]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_bank_get () (declare (naked) (link-name "ems_bank_get"))
  (asm
    (mov r12b byte[r15+6]) (test r12d r12d) (mov @ems_ok r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov word[0x3810504] ax) (mov ax word[r15+14])
    (mov word[0x3810506] ax) (mov ax word[r15+20])
    (cmp 0 dword[0x3810504]) (mov @ems_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_context r11d) (jmp r11)))

(fn ems_bank_new () (declare (naked) (link-name "ems_bank_new"))
  (asm
    (mov 1 ebx) (mov 0x3810660 edi) (mov @ems_bank_search r11d) (jmp r11)))

(fn ems_bank_search () (declare (naked) (link-name "ems_bank_search"))
  (asm
    (cmp 0 byte[rdi]) (mov @ems_bank_create r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 96 edi) (inc ebx) (cmp 16 ebx) (mov @ems_bank_search r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 0x9b eax) (ret)))

(fn ems_bank_create () (declare (naked) (link-name "ems_bank_create"))
  (asm
    (mov 1 byte[rdi]) (mov bl byte[r15+6]) (mov @ems_bank_save r11d) (jmp r11)))

(fn ems_bank_save () (declare (naked) (link-name "ems_bank_save"))
  (asm
    (add 4 edi) (mov 0x3810200 esi) (mov 20 ecx) (rep movsd) (mov @ems_ok r11d) (jmp r11)))

(fn ems_bank_switch () (declare (naked) (link-name "ems_bank_switch"))
  (asm
    (test ebx ebx) (mov @ems_bank_load r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r12d ebx) (mov @ems_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_bank_load r11d) (jmp r11)))

(fn ems_bank_load () (declare (naked) (link-name "ems_bank_load"))
  (asm
    (imul 96 r12d edi) (add 0x3810600 edi) (mov @ems_bank_save r11d) (call r11)
    (mov bl byte[0x3810500])
    (lea [r13+4] rsi) (mov 0x3810300 edi) (mov 20 ecx) (rep movsd)
    (test ebx ebx) (mov @ems_bank_apply r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov word[r15+14] ax) (mov ax word[0x3810504])
    (mov word[r15+20] ax) (mov ax word[0x3810506])
    (cmp 0 dword[0x3810504]) (mov @ems_bank_apply r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_context_size r11d) (call r11) (mov eax edx) (xor ecx ecx) (mov @ems_user_word r11d) (call r11)
    (cmp edx eax) (mov @ems_bank_apply r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (shl 1 edx) (mov @ems_bank_input r11d) (jmp r11)))

(fn ems_bank_input () (declare (naked) (link-name "ems_bank_input"))
  (asm
    (add 2 ecx) (mov @ems_user_word r11d) (call r11) (mov ax word[rcx+0x38102fe])
    (cmp edx ecx) (mov @ems_bank_input r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @ems_bank_apply r11d) (jmp r11)))

(fn ems_bank_apply () (declare (naked) (link-name "ems_bank_apply"))
  (asm
    (xor edi edi) (mov @ems_restore_map r11d) (jmp r11)))

(fn ems_bank_missing () (declare (naked) (link-name "ems_bank_missing"))
  (asm
    (mov 0x9d eax) (ret)))

(fn ems_bank_dma () (declare (naked) (link-name "ems_bank_dma"))
  (asm
    (mov 0x9e eax) (ret)))

(fn ems_attributes () (declare (naked) (link-name "ems_attributes"))
  (asm
    (cmp 0 byte[r15]) (mov @ems_validate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 byte[r15]) (mov @ems_attribute_value r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 byte[r15]) (mov @ems_sub r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x91 eax) (ret)))

(fn ems_attribute_value () (declare (naked) (link-name "ems_attribute_value"))
  (asm
    (mov 0 byte[r15]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_name () (declare (naked) (link-name "ems_name"))
  (asm
    (xor ecx ecx) (cmp 0 byte[r15]) (mov @ems_name_out r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_lookup r11d) (call r11) (cmp 0xa0 al) (mov @ems_copy_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp word[r15+4] dx) (mov @ems_duplicate r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ems_ok r11d) (jmp r11)))

(fn ems_copy_name () (declare (naked) (link-name "ems_copy_name"))
  (asm
    (xor ecx ecx) (mov @ems_name_in r11d) (jmp r11)))

(fn ems_name_in () (declare (naked) (link-name "ems_name_in"))
  (asm
    (mov @ems_in r11d) (call r11) (mov ax word[r14+rcx+4]) (add 2 ecx) (cmp 8 ecx) (mov @ems_name_in r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @ems_ok r11d) (jmp r11)))

(fn ems_name_out () (declare (naked) (link-name "ems_name_out"))
  (asm
    (xor edi edi) (mov @ems_name_word r11d) (jmp r11)))

(fn ems_name_word () (declare (naked) (link-name "ems_name_word"))
  (asm
    (movzx word[r14+rdi+4] eax) (mov @ems_out r11d) (call r11) (add 2 ecx)
    (add 2 edi) (cmp 8 edi) (mov @ems_name_word r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @ems_ok r11d) (jmp r11)))

(fn ems_directory () (declare (naked) (link-name "ems_directory"))
  (asm
    (cmp 0 byte[r15]) (mov @ems_page_dir r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 byte[r15]) (mov @ems_search r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 byte[r15]) (mov @ems_sub r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 255 word[r15+6]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_page_dir () (declare (naked) (link-name "ems_page_dir"))
  (asm
    (xor edx edx) (xor ecx ecx) (mov 0x3820000 r14d) (mov @ems_dir_row r11d) (jmp r11)))

(fn ems_dir_row () (declare (naked) (link-name "ems_dir_row"))
  (asm
    (cmp 0 byte[r14]) (mov @ems_dir_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edx eax) (mov @ems_out r11d) (call r11) (add 2 ecx) (cmp 0x54 byte[r15+1]) (mov @ems_dir_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+2] eax) (mov @ems_out r11d) (call r11) (add 2 ecx) (mov @ems_dir_next r11d) (jmp r11)))

(fn ems_dir_name () (declare (naked) (link-name "ems_dir_name"))
  (asm
    (mov @ems_name_out r11d) (call r11) (mov @ems_dir_next r11d) (jmp r11)))

(fn ems_dir_next () (declare (naked) (link-name "ems_dir_next"))
  (asm
    (add 4224 r14d) (inc edx) (cmp 255 edx) (mov @ems_dir_row r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x54 byte[r15+1]) (mov @ems_count_handles r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rbp+8] al) (mov al byte[r15]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_search () (declare (naked) (link-name "ems_search"))
  (asm
    (mov @ems_lookup r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dx word[r15+4]) (ret)))

(fn ems_lookup () (declare (naked) (link-name "ems_lookup"))
  (asm
    (mov -1 edx) (xor ebx ebx) (mov 0x3820000 edi) (mov @ems_lookup_row r11d) (jmp r11)))

(fn ems_lookup_row () (declare (naked) (link-name "ems_lookup_row"))
  (asm
    (cmp 0 byte[rdi]) (mov @ems_lookup_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ecx ecx) (mov @ems_compare r11d) (jmp r11)))

(fn ems_compare () (declare (naked) (link-name "ems_compare"))
  (asm
    (mov @ems_in r11d) (call r11) (cmp word[rdi+rcx+4] ax) (mov @ems_lookup_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 2 ecx) (cmp 8 ecx) (mov @ems_compare r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp -1 edx) (mov @ems_duplicate r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ebx edx) (mov @ems_lookup_next r11d) (jmp r11)))

(fn ems_lookup_next () (declare (naked) (link-name "ems_lookup_next"))
  (asm
    (add 4224 edi) (inc ebx) (cmp 255 ebx) (mov @ems_lookup_row r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp -1 edx) (mov @ems_ok r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0xa0 eax) (ret)))

(fn ems_duplicate () (declare (naked) (link-name "ems_duplicate"))
  (asm
    (mov 0xa1 eax) (ret)))

(fn ems_physical_table () (declare (naked) (link-name "ems_physical_table"))
  (asm
    (cmp 1 byte[r15]) (mov @ems_sub r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 1 byte[r15]) (mov @ems_window_count r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x4000 edx) (xor ecx ecx) (mov @ems_physical_row r11d) (jmp r11)))

(fn ems_physical_row () (declare (naked) (link-name "ems_physical_row"))
  (asm
    (mov edx eax) (mov @ems_physical r11d) (call r11) (cmp 65535 edi) (mov @ems_physical_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_out r11d) (call r11) (add 2 ecx) (mov edi eax) (mov @ems_out r11d) (call r11) (add 2 ecx)
    (mov @ems_physical_next r11d) (jmp r11)))

(fn ems_physical_next () (declare (naked) (link-name "ems_physical_next"))
  (asm
    (add 1024 edx) (cmp 0xf000 edx) (mov @ems_physical_row r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @ems_window_count r11d) (jmp r11)))

(fn ems_window_count () (declare (naked) (link-name "ems_window_count"))
  (asm
    (mov word[rbp+10] ax) (mov ax word[r15+2]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_hardware () (declare (naked) (link-name "ems_hardware"))
  (asm
    (cmp 2 byte[0x3810510]) (mov @ems_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 byte[r15]) (mov @ems_sub r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 1 byte[r15]) (mov @ems_count r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ecx ecx) (mov 1024 eax) (mov @ems_out r11d) (call r11)
    (mov 2 ecx) (mov 15 eax) (mov @ems_out r11d) (call r11)
    (mov 4 ecx) (mov @ems_context_bytes r11d) (call r11) (mov @ems_out r11d) (call r11)
    (mov 6 ecx) (xor eax eax) (mov @ems_out r11d) (call r11) (mov 8 ecx) (mov @ems_out r11d) (call r11) (ret)))

; function 5dh controls the availability of 59h and 5bh. the first
; request samples channel zero of the system timer twice.
(fn ems_control () (declare (naked) (link-name "ems_control"))
  (asm
    (cmp 2 byte[r15]) (mov @ems_sub r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0 byte[0x3810510]) (mov @ems_first_control r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[r15+6] ax) (cmp word[0x3810514] ax) (mov @ems_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov word[r15+2] ax) (cmp word[0x3810516] ax) (mov @ems_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2 byte[r15]) (mov @ems_enable r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[0x3810510]) (mov 0 dword[0x3810514]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_first_control () (declare (naked) (link-name "ems_first_control"))
  (asm
    (cmp 2 byte[r15]) (mov @ems_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_clock r11d) (call r11) (mov eax ebx) (mov @ems_clock r11d) (call r11) (imul ebx eax)
    (mov eax dword[0x3810514]) (mov ax word[r15+6]) (shr 16 eax) (mov ax word[r15+2])
    (mov @ems_enable r11d) (jmp r11)))

(fn ems_clock () (declare (naked) (link-name "ems_clock"))
  (asm
    (xor eax eax) (out al 0x43) (in 0x40 al) (mov al dl) (in 0x40 al)
    (shl 8 eax) (mov dl al) (ret)))

(fn ems_enable () (declare (naked) (link-name "ems_enable"))
  (asm
    (mov byte[r15] al) (inc al) (mov al byte[0x3810510]) (mov @ems_ok r11d) (jmp r11)))

; nul links to resident character drivers in reverse installation order.
(fn resident_header () (declare (naked) (link-name "resident_header"))
  (asm
    (cmp 0 dword[0x9e53b0]) (mov @smart_header r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[0x3810518]) (mov @ems_first_header r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ems_header r11d) (call r11) (mov @smart_header r11d) (jmp r11)))

(fn ems_first_header () (declare (naked) (link-name "ems_first_header"))
  (asm
    (mov @smart_header r11d) (call r11) (mov @ems_header r11d) (jmp r11)))

(fn ems_header () (declare (naked) (link-name "ems_header"))
  (asm
    (mov eax dword[0x605000]) (mov 0xc000 word[0x605004]) (mov 0 dword[0x605006])
    (mov 0x584d4d45 dword[0x60500a]) (mov 0x30585858 dword[0x60500e])
    (mov 0x05000000 eax) (ret)))

(fn ems_open () (declare (naked) (link-name "ems_open"))
  (asm
    (cmp 0 dword[0x9e53b0]) (mov @smart_open r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x6ffff7 esi) (mov @append_disk r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[rsi] eax) (or 0x20202020 eax) (cmp 0x786d6d65 eax) (mov @smart_open r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rsi+4] eax) (or 0x20202020 eax) (cmp 0x30787878 eax) (mov @smart_open r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 10 dl) (cmp 0 byte[rsi+8]) (mov @open_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @append_disk r11d) (jmp r11)))

(fn ems_ioctl () (declare (naked) (link-name "ems_ioctl"))
  (asm
    (cmp 2 cl) (mov @write_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 cl) (mov @write_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 255 eax) (cmp 6 cl) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 511 eax) (cmp 7 cl) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @write_denied r11d) (jmp r11)))
