; Copyright (c) 2026 David Lucius Severus

; dos/proc keeps at least six paragraphs. int 27h passes a byte count.
; the private 1d00000h snapshot is outside the assembly guest and ata
; shadow. keep mcbs only for owners registered through a resident exit.
(static resident_active u8 (declare (section ".data") (mutable) (used) (link-name "resident_active")))
(static transient_base u32 (declare (section ".data") (mutable) (used) (link-name "transient_base")) 0x610000)
(static transient_end u32 (declare (section ".data") (mutable) (used) (link-name "transient_end")) 0x6a0000)
(fn legacy_keep () (declare (naked) (link-name "legacy_keep"))
  (asm
    (movzx word[r15+4] eax) (add 15 eax) (shr 4 eax)
    (mov ax word[r15+4]) (mov 0 byte[r15]) (mov @keep_process r11d) (jmp r11)))

(fn keep_process () (declare (naked) (link-name "keep_process"))
  (asm
    (movzx word[@psp] eax) (cmp 0x1000 eax) (mov @keep_exit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0xa000 eax) (mov @keep_exit r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov ax word[r15+20]) (mov 0x4a byte[r15+1])
    (movzx word[r15+4] ebx) (mov 6 ecx) (cmp ecx ebx) (cmovb ecx ebx)
    (mov bx word[r15+6]) (mov @arena r11d) (call r11)
    (test eax eax) (mov @keep_register r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (movzx word[@psp] ecx) (mov ecx eax) (shl 4 eax) (add word[r15+6] cx)
    (mov cx word[rax+0x600002]) (mov @keep_register r11d) (jmp r11)))

(fn keep_register () (declare (naked) (link-name "keep_register"))
  (asm
    (cmp 0 byte[@resident_active]) (mov @keep_vectors r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x5f1000 edi) (mov 0xa000 ecx) (xor eax eax) (rep stosb)
    (mov @keep_vectors r11d) (jmp r11)))

(fn keep_vectors () (declare (naked) (link-name "keep_vectors"))
  (asm
    (mov 1 byte[@resident_active]) (movzx word[@psp] eax) (mov 1 byte[rax+0x5f1000])
    (mov @keep_exit r11d) (jmp r11)))

(fn keep_exit () (declare (naked) (link-name "keep_exit"))
  (asm
    (movzx byte[r15] eax) (or 0x300 eax) (mov ax word[@task_result])
    (cmp 0 dword[@task_depth]) (mov @resume_task r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @end_primary r11d) (jmp r11)))

; validate every link before replacing the previous snapshot.
(fn resident_save () (declare (naked) (link-name "resident_save"))
  (asm
    (cmp 0 byte[@resident_active]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x60fff0 edi) (mov @resident_validate r11d) (jmp r11)))

(fn resident_validate () (declare (naked) (link-name "resident_validate"))
  (asm
    (cmp dword[@arena_top] edi) (mov @resident_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mcb_next r11d) (call r11)
    (mov eax edi) (test eax eax) (mov @resident_validate r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

(fn resident_start () (declare (naked) (link-name "resident_start"))
  (asm
    (mov 0x600000 esi) (mov 0x1d00000 edi) (mov 256 ecx) (rep movsd)
    (xor eax eax) (mov rax qword[0x1d00088]) (mov eax dword[0x1d00090])
    (mov 0x1d0fff0 edi) (mov 0x90010 ecx) (xor eax eax) (rep stosb)
    (mov 0x610000 dword[@transient_base]) (mov 0x610000 dword[@transient_end])
    (mov 0x60fff0 edi) (mov edi ebp) (mov @resident_next r11d) (jmp r11)))

(fn resident_next () (declare (naked) (link-name "resident_next"))
  (asm
    (cmp dword[@arena_top] edi) (mov @resident_gap r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mcb_next r11d) (call r11)
    (movzx word[rdi+1] edx) (cmp 0xa000 edx) (mov @resident_skip r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 byte[rdx+0x5f1000]) (mov @resident_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @resident_gap r11d) (call r11)
    (mov eax ebp) (mov edi esi) (mov eax ecx) (sub edi ecx)
    (add 0x1700000 edi) (rep movsb) (mov @resident_skip r11d) (jmp r11)))

(fn resident_skip () (declare (naked) (link-name "resident_skip"))
  (asm
    (mov eax edi) (mov @resident_next r11d) (jmp r11)))

; ebp through edi is a hole. rebuild a single free mcb and remember
; the largest hole for the next command. eax holds the following link.
(fn resident_gap () (declare (naked) (link-name "resident_gap"))
  (asm
    (cmp edi ebp) (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 77 ecx) (mov 90 edx) (cmp dword[@arena_top] edi) (cmove edx ecx)
    (mov cl byte[rbp+0x1700000])
    (lea [rbp+16] edx) (mov edi ecx) (sub edx ecx)
    (mov dword[@transient_end] esi) (sub dword[@transient_base] esi)
    (cmp esi ecx) (mov dword[@transient_base] esi) (cmova edx esi)
    (mov esi dword[@transient_base]) (mov dword[@transient_end] esi) (cmova edi esi)
    (mov esi dword[@transient_end]) (shr 4 ecx) (mov cx word[rbp+0x1700003]) (ret)))

(fn resident_restore () (declare (naked) (link-name "resident_restore"))
  (asm
    (cmp 0 byte[@resident_active]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x1d0fff0 esi) (mov 0x60fff0 edi) (mov dword[@arena_top] ecx)
    (sub edi ecx) (rep movsb)
    (mov 0x1d00000 esi) (mov 0x600000 edi) (mov @resident_vector r11d) (jmp r11)))

(fn resident_vector () (declare (naked) (link-name "resident_vector"))
  (asm
    (lodsd) (test eax eax) (cmove dword[rdi] eax) (stosd)
    (cmp 0x600400 edi) (mov @resident_vector r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (ret)))

; a resident handler may run below a new psp, or in a higher block
; after a suspended parent. bound fetches to the specific retained mcb.
(fn resident_code () (declare (naked) (link-name "resident_code"))
  (asm
    (cmp 0 byte[@resident_active]) (mov @fetch_mapped r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x610000 r12d) (mov @fetch_mapped r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[@arena_top] r12d) (mov @fetch_mapped r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 0x60fff0 edi) (mov @resident_find r11d) (jmp r11)))

(fn resident_find () (declare (naked) (link-name "resident_find"))
  (asm
    (mov @mcb_next r11d) (call r11)
    (test eax eax) (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp eax r12d) (mov @resident_found r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov eax edi) (mov @resident_find r11d) (jmp r11)))

(fn resident_found () (declare (naked) (link-name "resident_found"))
  (asm
    (movzx word[rdi+1] ecx) (cmp 0xa000 ecx) (mov @fetch_mapped r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 byte[rcx+0x5f1000]) (mov @fetch_mapped r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax r13d) (mov @fetch_byte r11d) (jmp r11)))

; recount resident job references before starting a new top-level
; guest. use private records and shadows only. preserve descriptor
; positions and share locks until the last reference disappears.
(fn retain_jobs () (declare (naked) (link-name "retain_jobs"))
  (asm
    (mov 0x5f0400 edi) (mov 256 ecx) (xor eax eax) (rep stosd)
    (xor r8d r8d) (mov @retain_prefix r11d) (jmp r11)))

(fn retain_prefix () (declare (naked) (link-name "retain_prefix"))
  (asm
    (lea [r8*4+0x5b0000] edi)
    (cmp 0 word[rdi]) (mov @retain_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x1000 r8d) (mov @release_prefix r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0xa000 r8d) (mov @release_prefix r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 byte[r8+0x5f1000]) (mov @release_prefix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @prefix_jobs r11d) (call r11) (mov @retain_slots r11d) (jmp r11)))

(fn retain_slots () (declare (naked) (link-name "retain_slots"))
  (asm
    (movzx byte[rsi] eax) (inc esi) (inc dword[rax*4+0x5f0400])
    (dec ecx) (mov @retain_slots r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @retain_next r11d) (jmp r11)))

(fn release_prefix () (declare (naked) (link-name "release_prefix"))
  (asm
    (mov 0 dword[rdi]) (mov @retain_next r11d) (jmp r11)))

(fn retain_next () (declare (naked) (link-name "retain_next"))
  (asm
    (inc r8d) (cmp 65536 r8d) (mov @retain_prefix r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (xor r8d r8d) (mov @retain_row r11d) (jmp r11)))

(fn retain_row () (declare (naked) (link-name "retain_row"))
  (asm
    (mov r8d ebx) (shl 4 ebx) (add @descriptors ebx)
    (cmp 0 dword[rbx+12]) (mov @clear_row r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r8*4+0x5f0400] eax) (mov eax dword[rbx+12]) (test eax eax) (mov @retain_advance r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (push r8) (push rbx) (mov @share_drop r11d) (call r11) (pop rbx) (pop r8) (mov @clear_row r11d) (jmp r11)))

(fn clear_row () (declare (naked) (link-name "clear_row"))
  (asm
    (xor eax eax) (mov rax qword[rbx]) (mov rax qword[rbx+8]) (mov @retain_advance r11d) (jmp r11)))

(fn retain_advance () (declare (naked) (link-name "retain_advance"))
  (asm
    (inc r8d) (cmp 255 r8d) (mov @retain_row r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @standard_jobs r11d) (jmp r11)))
