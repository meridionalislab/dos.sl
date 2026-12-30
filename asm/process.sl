; Copyright (c) 2026 David Lucius Severus

; each parent has a private register frame and a registered handle table
; descriptor cursors stay shared until the last close
(static exec_mode u8 (declare (section ".data") (mutable) (used) (link-name "exec_mode")))
(static exec_block u32 (declare (section ".data") (mutable) (used) (link-name "exec_block")))
(static exec_ip u16 (declare (section ".data") (mutable) (used) (link-name "exec_ip")))
(static task_base u32 (declare (section ".data") (mutable) (used) (link-name "task_base")))
(static task_depth u32 (declare (section ".data") (mutable) (used) (link-name "task_depth")))
(static task_stack u16 (declare (section ".data") (mutable) (used) (link-name "task_stack")))
(static task_floor u32 (declare (section ".data") (mutable) (used) (link-name "task_floor")))
(static task_result u16 (declare (section ".data") (mutable) (used) (link-name "task_result")))
(static arena_regs (Array u16 13) (declare (section ".data") (mutable) (used) (link-name "arena_regs")))

(fn child_status () (declare (naked) (link-name "child_status"))
  (asm
    (mov word[@task_result] ax) (mov ax word[r15])
    (mov 0 word[@task_result])
    (mov @fetch r11d) (jmp r11)))

(fn run_child () (declare (naked) (link-name "run_child"))
  (asm
    (mov dword[@task_depth] ebx) (cmp 8 ebx)
    (mov @too_many_children r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (shl 11 ebx) (add 0x4b0000 ebx)
    (mov r12d dword[rbx+32]) (mov r13d dword[rbx+36])
    (push r12) (push r13) (push r15)
    (mov @prepare_child r11d) (call r11)
    (pop r15) (pop r13) (pop r12)
    (test eax eax)
    (mov @service_status r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (cmp 3 byte[@exec_mode])
    (mov @dos_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @launch_image r11d) (jmp r11)))

(fn too_many_children () (declare (naked) (link-name "too_many_children"))
  (asm
    (mov -8 eax)
    (mov @service_status r11d) (jmp r11)))

; check all guest pointers before allocating either block
(fn prepare_child () (declare (naked) (link-name "prepare_child"))
  (asm
    (mov byte[r15] al) (mov al byte[@exec_mode])
    (cmp 3 al) (mov 0 ecx) (cmove ecx eax)
    (cmp 1 al)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @guest_path r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @append_child r11d) (call r11)
    (test eax eax)
    (mov @unknown_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi])
    (mov @bad_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x400000 dword[r14+28])
    (mov @bad_format r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10))
  (asm
    (mov 0xc00000 edi)
    (mov @read_file r11d) (call r11)
    (mov dword[r14+28] eax)
    (mov @inspect_image r11d) (call r11)
    (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (movzx word[r15+20] ebp) (shl 4 ebp)
    (movzx word[r15+6] eax) (add eax ebp) (and 0xfffff ebp) (add 0x600000 ebp)
    (cmp 3 byte[@exec_mode])
    (mov @overlay r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebp dword[@exec_block])
    (mov 0x6ffff2 eax) (mov 0x6fffea edx) (cmp 1 byte[@exec_mode]) (cmove edx eax)
    (cmp eax ebp)
    (mov @child_environment_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0x509000 edi) (mov 256 ecx) (xor eax eax) (rep stosb)
    (mov 13 byte[0x509081])
    (mov dword[rbp+2] eax) (test eax eax)
    (mov @child_first_fcb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @far_address r11d) (call r11)
    (cmp 0x6fff80 esi)
    (mov @child_environment_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[rsi] ecx) (cmp 126 ecx)
    (mov @child_environment_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (inc ecx) (mov 0x509080 edi) (rep movsb) (mov 13 byte[rdi])
    (mov @child_first_fcb r11d) (jmp r11)))

(fn child_first_fcb () (declare (naked) (link-name "child_first_fcb"))
  (asm
    (mov dword[rbp+6] eax) (test eax eax)
    (mov @child_second_fcb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @far_address r11d) (call r11)
    (cmp 0x6ffff0 esi)
    (mov @child_environment_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0x50905c edi) (mov 16 ecx) (rep movsb)
    (mov @child_second_fcb r11d) (jmp r11)))

(fn child_second_fcb () (declare (naked) (link-name "child_second_fcb"))
  (asm
    (mov dword[rbp+10] eax) (test eax eax)
    (mov @child_environment r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @far_address r11d) (call r11)
    (cmp 0x6ffff0 esi)
    (mov @child_environment_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0x50906c edi) (mov 16 ecx) (rep movsb)
    (mov @child_environment r11d) (jmp r11)))

(fn child_environment () (declare (naked) (link-name "child_environment"))
  (asm
    (mov dword[@task_base] edi) (movzx word[rdi+44] esi)
    (movzx word[rbp] eax) (test eax eax) (cmovne eax esi)
    (shl 4 esi) (add 0x600000 esi)
    (mov 0x500000 edi)
    (mov @copy_environment r11d) (jmp r11)))

(fn far_address () (declare (naked) (link-name "far_address"))
  (asm
    (movzx ax esi) (shr 16 eax) (shl 4 eax) (add eax esi)
    (and 0xfffff esi) (add 0x600000 esi) (ret)))

(fn child_full () (declare (naked) (link-name "child_full"))
  (asm (mov -8 eax) (ret)))
(fn child_environment_error () (declare (naked) (link-name "child_environment_error"))
  (asm (mov -10 eax) (ret)))

(fn copy_environment () (declare (naked) (link-name "copy_environment"))
  (asm
    (cmp 0x507ffe edi)
    (mov @child_environment_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0x6ffffe esi)
    (mov @child_environment_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0 word[rsi]) (movsb)
    (mov @copy_environment r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movsb)
    (mov @inherit_path r11d) (call r11)
    (mov edi eax) (sub 0x500000 eax) (add 16 eax) (shr 4 eax)
    (mov eax edx) (shl 4 edx) (add 0x500000 edx) (sub edi edx)
    (mov edx ecx) (mov eax ebx) (xor eax eax) (rep stosb) (mov ebx edi)
    (mov @arena_regs r15d) (mov 0x48 byte[r15+1]) (mov di word[r15+6])
    (mov @arena r11d) (call r11)
    (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov ax word[0x50902c]) (shl 4 eax) (lea [rax+0x600000] edi)
    (movzx word[r15+6] ecx) (shl 4 ecx)
    (mov 0x500000 esi) (rep movsb)
    (mov @child_block r11d) (jmp r11)))

; request the largest remaining block and leave room for the first stack word
(fn child_block () (declare (naked) (link-name "child_block"))
  (asm
    (mov 65535 word[r15+6])
    (mov @arena r11d) (call r11)
    (cmp -8 eax)
    (mov @release_env r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+6] ecx) (shl 4 ecx)
    (cmp dword[@file_need] ecx)
    (mov @release_env r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @arena r11d) (call r11)
    (test eax eax)
    (mov @release_env r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (movzx word[r15+6] ecx)
    (mov eax r14d) (shl 4 r14d) (add 0x600000 r14d)
    (mov ax word[r14-15])
    (movzx word[0x50902c] edx) (shl 4 edx) (add 0x600000 edx)
    (mov ax word[rdx-15])
    (mov eax r13d) (add ecx eax) (mov ax word[0x509002])
    (cmp 0xc00000 dword[@body_start])
    (mov @suspend_task r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (shl 4 ecx) (mov 65536 eax) (cmp eax ecx) (cmova eax ecx)
    (sub 2 ecx) (mov cx word[@task_stack]) (mov 0 word[r14+rcx])
    (mov @suspend_task r11d) (jmp r11)))

(fn release_env () (declare (naked) (link-name "release_env"))
  (asm
    (movzx word[0x50902c] eax) (shl 4 eax) (add 0x600000 eax)
    (mov 0 word[rax-15])
    (mov @child_full r11d) (jmp r11)))

; the first 13 words end at cs. save fs and gs together at offset 60,
; after the saved vectors. resume_task restores them from the same slot.
(fn suspend_task () (declare (naked) (link-name "suspend_task"))
  (asm
    (mov dword[@task_depth] ebx) (shl 11 ebx) (add 0x4b0000 ebx)
    (inc dword[@task_depth]) (mov 0 word[@task_result])
    (mov @regs esi) (mov ebx edi) (mov 26 ecx) (rep movsb)
    (mov dword[rsi] eax) (mov eax dword[rbx+60])
    (mov word[@psp] ax) (mov ax word[rbx+26])
    (mov dword[@dta] eax) (mov eax dword[rbx+28])
    (mov dword[@task_base] eax) (mov eax dword[rbx+40])
    (mov dword[@task_floor] eax) (mov eax dword[rbx+44])
    (mov qword[0x600088] rax) (mov rax qword[rbx+48])
    (mov dword[0x600090] eax) (mov eax dword[rbx+56]))
  (asm
    (movzx word[rbx+24] eax) (mov ax word[0x60008a]) (shl 4 eax)
    (mov dword[rbx+32] edx) (sub eax edx) (mov dx word[0x600088])
    (mov word[@psp] ax) (mov ax word[0x509016])
    (mov r13w word[@psp]) (shl 16 r13d) (or 128 r13d) (mov r13d dword[@dta])
    (mov r14d dword[@task_base]) (lea [r14+256] eax) (mov eax dword[@task_floor])
    (mov 0x509000 esi) (mov r14d edi) (mov 256 ecx) (rep movsb)
    (mov dword[@handle_shadow] esi) (lea [r14+24] edi)
    (mov @inherit_jobs r11d) (jmp r11)))

; exec and ah=55h share the same inheritance and reference counts.
(fn inherit_jobs () (declare (naked) (link-name "inherit_jobs"))
  (asm
    (mov 20 dword[@handle_limit]) (mov edi dword[@handle_map])
    (lea [rdi-0xf0000] eax) (mov eax dword[@handle_shadow])
    (xor edx edx)
    (mov @inherit_handle r11d) (jmp r11)))

(fn inherit_handle () (declare (naked) (link-name "inherit_handle"))
  (asm
    (movzx byte[rsi+rdx] eax) (cmp 255 eax)
    (mov @next_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax ebx) (shl 4 ebx) (add @descriptors ebx)
    (test 128 byte[rbx+9])
    (mov @exclude_handle r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc dword[rbx+12])
    (mov @next_handle r11d) (jmp r11)))

(fn exclude_handle () (declare (naked) (link-name "exclude_handle"))
  (asm
    (mov 255 al)
    (mov @next_handle r11d) (jmp r11)))

(fn next_handle () (declare (naked) (link-name "next_handle"))
  (asm
    (mov al byte[rdi-0xf0000]) (stosb) (inc edx) (cmp 20 edx)
    (mov @inherit_handle r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @record_jobs r11d) (call r11)
    (mov @fail r11d) (jmp r11)))

(fn end_task () (declare (naked) (link-name "end_task"))
  (asm
    (cmp 0 dword[@task_depth])
    (mov @end_primary r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx al eax) (mov ax word[@task_result])
    (mov dword[@task_base] eax) (sub 0x600000 eax) (shr 4 eax)
    (mov @select_psp r11d) (call r11)
    (xor r12d r12d)
    (mov @close_child r11d) (jmp r11)))

(fn end_primary () (declare (naked) (link-name "end_primary"))
  (asm
    (mov al byte[@errorlevel])
    (mov @resident_save r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

(fn close_child () (declare (naked) (link-name "close_child"))
  (asm
    (mov r12d eax)
    (mov @get_number r11d) (call r11)
    (cmp -1 eax)
    (mov @close_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @drop_handle r11d) (call r11)
    (mov @close_next r11d) (jmp r11)))

(fn close_next () (declare (naked) (link-name "close_next"))
  (asm
    (inc r12d) (cmp dword[@handle_limit] r12d)
    (mov @close_child r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[@task_base] ebx) (sub 0x600000 ebx) (shr 4 ebx)
    (mov 0 dword[rbx*4+0x5b0000])
    (mov 0x60fff0 edi)
    (mov @release_child r11d) (jmp r11)))

(fn release_child () (declare (naked) (link-name "release_child"))
  (asm
    (cmp dword[@arena_top] edi)
    (mov @resume_task r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mcb_next r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp bx word[rdi+1])
    (mov @release_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 word[rdi+1])
    (mov @release_next r11d) (jmp r11)))

(fn release_next () (declare (naked) (link-name "release_next"))
  (asm
    (mov eax edi)
    (mov @release_child r11d) (jmp r11)))

(fn resume_task () (declare (naked) (link-name "resume_task"))
  (asm
    (mov 1 byte[@dos_pending])
    (dec dword[@task_depth])
    (mov dword[@task_depth] ebx) (shl 11 ebx) (add 0x4b0000 ebx)
    (mov ebx esi) (mov @regs edi) (mov 26 ecx) (rep movsb)
    (mov dword[rbx+60] eax) (mov eax dword[rdi])
    (movzx word[rbx+26] eax) (mov @select_psp r11d) (call r11)
    (mov dword[rbx+28] eax) (mov eax dword[@dta])
    (mov dword[rbx+32] r12d) (mov dword[rbx+36] r13d)
    (mov dword[rbx+40] eax) (mov eax dword[@task_base])
    (mov dword[rbx+44] eax) (mov eax dword[@task_floor])
    (mov qword[rbx+48] rax) (mov rax qword[0x600088])
    (mov dword[rbx+56] eax) (mov eax dword[0x600090])
    (xor eax eax)
    (mov @dos_ok r11d) (jmp r11)))

; overlay validation shares the loader's header and relocation checks.
; no guest byte is published until the relocation list is known to fit.
(fn overlay () (declare (naked) (link-name "overlay"))
  (asm
    (cmp 0x6ffffc ebp) (mov @child_environment_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rbp] edi) (shl 4 edi) (add 0x600000 edi)
    (mov dword[@body_size] ecx) (lea [rdi+rcx] eax)
    (cmp 0x700000 eax) (mov @bad_format r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[@body_start] esi) (movzx word[rbp+2] ebx)
    (mov dword[@fixup_count] ecx) (mov dword[@fixup_start] edx)
    (mov @overlay_fix r11d) (jmp r11)))

(fn overlay_fix () (declare (naked) (link-name "overlay_fix"))
  (asm
    (test ecx ecx) (mov @overlay_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rdx+2] eax) (shl 4 eax) (movzx word[rdx] ebp)
    ; use the relocation factor for the fixup address as well as the
    ; word. translate the result back to an offset in the staged image.
    (add ebp eax) (mov ebx r8d) (shl 4 r8d) (add r8d eax)
    (sub edi eax) (and 0xfffff eax) (lea [rax+1] r8d)
    (cmp dword[@body_size] r8d) (mov @bad_format r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (add bx word[rsi+rax]) (add 4 edx) (dec ecx)
    (mov @overlay_fix r11d) (jmp r11)))

(fn overlay_copy () (declare (naked) (link-name "overlay_copy"))
  (asm
    (mov dword[@body_size] ecx) (rep movsb) (xor eax eax) (ret)))

; load-only returns to the parent with the new psp still selected.
; populating the parameter block must not damage the saved parent frame.
(fn loaded_child () (declare (naked) (link-name "loaded_child"))
  (asm
    (mov 1 byte[@dos_pending])
    (sub 2 word[r15+8]) (mov @stack_word r11d) (call r11)
    (test eax eax) (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[r15] dx) (mov dx word[rax])
    (mov dword[@exec_block] edi) (mov word[r15+8] ax) (mov ax word[rdi+14])
    (mov word[r15+22] ax) (mov ax word[rdi+16])
    (movzx word[r15+24] eax) (mov ax word[rdi+20]) (shl 4 eax)
    (sub eax r12d) (mov r12w word[rdi+18]) (mov r12w word[@exec_ip])
    (mov dword[@task_depth] ebx) (dec ebx) (shl 11 ebx) (add 0x4b0000 ebx)
    (mov ebx esi) (mov r15d edi) (mov 26 ecx) (rep movsb)
    (mov dword[rbx+60] eax) (mov eax dword[rdi])
    (mov dword[rbx+32] r12d) (mov dword[rbx+36] r13d)
    (mov dword[rbx+44] eax) (cmp dword[@task_floor] eax)
    (mov dword[@task_floor] edx) (cmovb eax edx) (mov edx dword[@task_floor])
    (movzx word[@exec_ip] eax) (mov @dos_ok r11d) (jmp r11)))
