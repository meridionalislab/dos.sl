; Copyright (c) 2026 David Lucius Severus

; mapped transfer targets run through the guest interpreter. admit
; a page above the com or mz image only while it has a live mapping.
(fn ems_fetch () (declare (naked) (link-name "ems_fetch"))
  (asm
    (cmp 0x640000 r12d) (mov @format_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x6f0000 r12d) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (push rbp) (mov 0x3810000 ebp)
    (mov r12d eax) (shr 4 eax) (and 0xfc00 eax) (mov @ems_physical r11d) (call r11)
    (pop rbp) (cmp 65535 edi) (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 65535 word[rdi*2+0x3810280]) (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r12d r13d) (or 16383 r13d) (inc r13d) (mov @fetch_byte r11d) (jmp r11)))

; read and write ss:sp+cx through the same guest bus as the map apis.
(fn ems_stack_read () (declare (naked) (link-name "ems_stack_read"))
  (asm
    (push rsi) (push rdi)
    (movzx word[r15+22] esi) (shl 4 esi) (movzx word[r15+8] edi)
    (mov @ems_read_word r11d) (jmp r11)))

(fn ems_stack_write () (declare (naked) (link-name "ems_stack_write"))
  (asm
    (push rsi) (push rdi)
    (movzx word[r15+22] esi) (shl 4 esi) (movzx word[r15+8] edi)
    (mov @ems_write_word r11d) (jmp r11)))

; function 55h jumps. function 56h also builds a far return frame.
(fn ems_branch () (declare (naked) (link-name "ems_branch"))
  (asm
    (cmp 0x56 al) (mov @ems_branch_check r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2 byte[r15]) (mov @ems_branch_check r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ems_context_bytes r11d) (call r11) (movzx word[rbp+10] ebx)
    (lea [rax+rbx*4+17] eax) (mov ax word[r15+6]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_branch_check () (declare (naked) (link-name "ems_branch_check"))
  (asm
    (cmp 1 byte[r15]) (mov @ems_sub r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (xor ecx ecx) (mov @ems_branch_desc r11d) (jmp r11)))

(fn ems_branch_desc () (declare (naked) (link-name "ems_branch_desc"))
  (asm
    (mov @ems_in r11d) (call r11) (mov ax word[rcx+0x3810c80]) (add 2 ecx) (cmp 14 ecx) (mov @ems_branch_desc r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx byte[0x3810c84] r13d) (mov 6 ebx)
    (cmp 0x55 byte[r15+1]) (mov @ems_branch_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[0x3810c89] ebx)
    (cmp word[rbp+10] bx) (mov @ems_phys_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp word[rbp+10] r13w) (mov @ems_phys_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @ems_branch_handle r11d) (jmp r11)))

(fn ems_branch_handle () (declare (naked) (link-name "ems_branch_handle"))
  (asm
    (cmp 255 edx) (mov @ems_handle_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (imul 4224 edx r14d) (add 0x3820000 r14d)
    (cmp 0 byte[r14]) (mov @ems_handle_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x55 byte[r15+1]) (mov @ems_branch_list r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_context_bytes r11d) (call r11) (mov eax r8d)
    (lea [rax+rbx*4+11] ebx) (neg ebx) (mov ebx ecx)
    (mov 0xe4 eax) (mov @ems_stack_write r11d) (call r11) (add 2 ecx)
    (mov 0x500 eax) (mov @ems_stack_write r11d) (call r11) (add 2 ecx) (mov @ems_stack_write r11d) (call r11) (add 2 ecx)
    (mov edx eax) (mov @ems_stack_write r11d) (call r11) (add 2 ecx)
    (movzx byte[r15] eax) (mov @ems_stack_write r11d) (call r11) (add 2 ecx)
    (xor edx edx) (mov @ems_branch_context r11d) (jmp r11)))

(fn ems_branch_context () (declare (naked) (link-name "ems_branch_context"))
  (asm
    (movzx word[rdx+0x3810200] eax) (mov @ems_stack_write r11d) (call r11)
    (add 2 ecx) (add 2 edx) (cmp r8d edx) (mov @ems_branch_context r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
; write just the count byte. a word would cover the return ip if
; the caller supplied an empty old map.
    (movzx word[r15+22] esi) (shl 4 esi) (movzx word[r15+8] edi)
    (add cx di) (add edi esi) (and 0xfffff esi)
    (movzx byte[0x3810c89] r8d) (mov r8b byte[rsi+0x600000])
    (test r8d r8d) (mov @ems_branch_list r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shl 2 r8d) (inc ecx) (mov ecx r9d) (xor ecx ecx)
    (mov @ems_branch_old r11d) (jmp r11)))

(fn ems_branch_old () (declare (naked) (link-name "ems_branch_old"))
  (asm
    (mov @ems_old_word r11d) (call r11) (add r9d ecx) (mov @ems_stack_write r11d) (call r11) (sub r9d ecx)
    (add 2 ecx) (cmp r8d ecx) (mov @ems_branch_old r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @ems_branch_list r11d) (jmp r11)))

(fn ems_old_word () (declare (naked) (link-name "ems_old_word"))
  (asm
    (push rsi) (push rdi)
    (movzx word[0x3810c8c] esi) (shl 4 esi) (movzx word[0x3810c8a] edi)
    (mov @ems_read_word r11d) (jmp r11)))

; reuse function 50h with the supplied far pointer. preserve ds:si.
(fn ems_far_list () (declare (naked) (link-name "ems_far_list"))
  (asm
    (movzx word[r15+16] eax) (push rax) (movzx word[r15+12] eax) (push rax)
    (mov si word[r15+16]) (mov di word[r15+12])
    (xor ecx ecx) (mov @ems_map_item r11d) (call r11)
    (pop rdx) (mov dx word[r15+12]) (pop rdx) (mov dx word[r15+16]) (ret)))

(fn ems_branch_list () (declare (naked) (link-name "ems_branch_list"))
  (asm
    (movzx word[0x3810c87] esi) (movzx word[0x3810c85] edi)
    (mov @ems_far_list r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
; the resident iret loads the target from this temporary frame.
    (sub 6 ebx) (add bx word[r15+8]) (xor ecx ecx)
    (movzx word[0x3810c80] eax) (mov @ems_stack_write r11d) (call r11) (add 2 ecx)
    (movzx word[0x3810c82] eax) (mov @ems_stack_write r11d) (call r11) (add 2 ecx)
    (movzx word[r15+18] eax) (and 0xfd4 eax) (mov @ems_stack_write r11d) (call r11) (mov @ems_ok r11d) (jmp r11)))

; retf reached the second emmxxxx0 stub. check all guest-provided
; indices before indexing a handle or installing a physical page.
(fn ems_resume () (declare (naked) (link-name "ems_resume"))
  (asm
    (mov @ems_context_bytes r11d) (call r11) (lea [rax+6] ebx) (mov ebx ecx)
    (mov @ems_stack_read r11d) (call r11) (movzx al r13d)
    (cmp word[rbp+10] r13w) (mov @ems_return_bad r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 2 ecx) (mov @ems_stack_read r11d) (call r11) (cmp 255 eax) (mov @ems_return_bad r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (imul 4224 eax r14d) (add 0x3820000 r14d)
    (cmp 0 byte[r14]) (mov @ems_return_bad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 4 ecx) (mov @ems_stack_read r11d) (call r11) (cmp 1 eax) (mov @ems_return_bad r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax r8d)
    (movzx word[rbp+10] edx) (lea [rdx*2+6] edx)
    (mov 6 ecx) (mov @ems_resume_context r11d) (jmp r11)))

; the saved context describes the logical map. only entries in the
; return list change the active hardware bindings.
(fn ems_resume_context () (declare (naked) (link-name "ems_resume_context"))
  (asm
    (mov @ems_stack_read r11d) (call r11) (cmp 65535 eax) (mov @ems_resume_entry r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp word[rbp+6] ax) (mov @ems_return_bad r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @ems_resume_entry r11d) (jmp r11)))

(fn ems_resume_entry () (declare (naked) (link-name "ems_resume_entry"))
  (asm
    (mov ax word[rcx+0x38101fa])
    (add 2 ecx) (cmp edx ecx) (mov @ems_resume_context r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx word[r15+22] esi) (movzx word[r15+8] edi)
    (inc ebx) (add bx di) (lea [rdi+r13*4] eax) (mov ax word[r15+8])
    (movzx byte[r15] eax) (push rax) (mov r8b byte[r15])
    (mov @ems_far_list r11d) (call r11) (pop rax) (mov al byte[r15]) (mov @ems_ok r11d) (jmp r11)))

(fn ems_return_bad () (declare (naked) (link-name "ems_return_bad"))
  (asm
    (lea [rbx+r13*4+1] eax) (add ax word[r15+8]) (mov @ems_corrupt r11d) (jmp r11)))
