; Copyright (c) 2026 David Lucius Severus

; validate the file in staging memory before replacing any guest state
; the same image description serves command loads and the exec interrupt
(static body_start u32 (declare (section ".data") (mutable) (used) (link-name "body_start")))
(static body_size u32 (declare (section ".data") (mutable) (used) (link-name "body_size")))
(static file_limit u32 (declare (section ".data") (mutable) (used) (link-name "file_limit")))
(static file_need u32 (declare (section ".data") (mutable) (used) (link-name "file_need")))
(static entry_offset u32 (declare (section ".data") (mutable) (used) (link-name "entry_offset")))
(static fixup_start u32 (declare (section ".data") (mutable) (used) (link-name "fixup_start")))
(static fixup_count u32 (declare (section ".data") (mutable) (used) (link-name "fixup_count")))
(static high_span u32 (declare (section ".data") (mutable) (used) (link-name "high_span")))
(static code_delta u16 (declare (section ".data") (mutable) (used) (link-name "code_delta")))
(static stack_delta u16 (declare (section ".data") (mutable) (used) (link-name "stack_delta")))

(fn inspect_image () (declare (naked) (link-name "inspect_image"))
  (asm
    (mov 0xc00000 esi)
    (test eax eax)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x400000 eax)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 2 eax)
    (mov @inspect_com r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x5a4d word[rsi])
    (mov @inspect_mz r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4d5a word[rsi])
    (mov @inspect_mz r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @inspect_com r11d) (jmp r11)))

(fn bad_format () (declare (naked) (link-name "bad_format"))
  (asm (mov -11 eax) (ret)))

(fn inspect_com () (declare (naked) (link-name "inspect_com"))
  (asm
    (cmp 3 byte[@exec_mode]) (mov @inspect_flat_overlay r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 65278 edx)
    (cmp edx eax)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @valid_com r11d) (jmp r11)))

; a full ffffh read fails the short-read check in dos/exec.
(fn inspect_flat_overlay () (declare (naked) (link-name "inspect_flat_overlay"))
  (asm
    (cmp 65535 eax) (mov @child_full r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @valid_com r11d) (jmp r11)))

(fn valid_com () (declare (naked) (link-name "valid_com"))
  (asm
    (mov esi dword[@body_start]) (mov eax dword[@body_size])
    (mov 65535 dword[@file_limit])
    (mov 0 dword[@high_span]) (mov 0 dword[@fixup_count]) (mov 0 dword[@entry_offset])
    (mov 0 word[@code_delta]) (mov 0 word[@stack_delta])
    (add 258 eax) (mov eax dword[@file_need])
    (ret)))

; count whole pages for the allocation and actual bytes for copying
(fn inspect_mz () (declare (naked) (link-name "inspect_mz"))
  (asm
    (mov eax r8d) (cmp 28 eax)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx word[rsi+4] eax) (shl 9 eax)
    (movzx word[rsi+2] edx) (cmp 511 edx)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rax-512] ecx) (cmp ecx r8d)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp eax r8d) (cmova eax r8d)
    (movzx word[rsi+8] ebx) (shl 4 ebx)
    (cmp 28 ebx)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp r8d ebx)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (sub ebx eax) (movzx word[rsi+10] edx) (shl 4 edx)
    (xor ecx ecx) (xor edi edi) (cmp 0 word[rsi+12])
    (cmove eax ecx) (cmove edi edx) (mov ecx dword[@high_span])
    (movzx word[rsi+12] edi) (mov 65535 ecx)
    (test edi edi) (cmove ecx edi) (shl 4 edi)
    (cmp edx edi) (cmovb edx edi) (lea [rax+rdi+256] ecx)
    (shr 4 ecx) (mov ecx dword[@file_limit])
    (lea [rax+rdx+256] eax) (mov eax dword[@file_need])
    (lea [rsi+rbx] eax) (mov eax dword[@body_start])
    (sub ebx r8d) (mov r8d dword[@body_size]))
  (asm
    (movzx word[rsi+22] eax) (lea [rax+16] edx) (mov dx word[@code_delta])
    (shl 4 eax) (movzx word[rsi+20] edx) (add edx eax)
    (cmp 3 byte[@exec_mode]) (mov 0 ecx) (cmove ecx eax)
    (cmp r8d eax)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov eax dword[@entry_offset])
    (mov word[rsi+14] ax) (add 16 ax) (mov ax word[@stack_delta])
    (mov word[rsi+16] ax) (mov ax word[@task_stack])
    (movzx word[rsi+6] ecx) (mov ecx dword[@fixup_count])
    (test ecx ecx)
    (mov @valid_image r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rsi+24] edx)
    (cmp 28 edx)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (lea [rdx+rcx*4] eax) (cmp ebx eax)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (add esi edx) (mov edx dword[@fixup_start])
    ; validate overlay targets once the caller's factor is available.
    (cmp 3 byte[@exec_mode]) (mov @valid_image r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @inspect_fixup r11d) (jmp r11)))

(fn inspect_fixup () (declare (naked) (link-name "inspect_fixup"))
  (asm
    (movzx word[rdx+2] eax) (shl 4 eax) (movzx word[rdx] ebx)
    (lea [rax+rbx+1] eax) (cmp r8d eax)
    (mov @bad_format r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (add 4 edx) (dec ecx)
    (mov @inspect_fixup r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @valid_image r11d) (jmp r11)))

(fn valid_image () (declare (naked) (link-name "valid_image"))
  (asm (mov dword[@file_need] eax) (ret)))

; a zero maximum allocation places the image against the paragraph ceiling
(fn launch_image () (declare (naked) (link-name "launch_image"))
  (asm
    (mov dword[@task_base] edi) (movzx word[rdi-13] ecx)
    (mov dword[@file_limit] eax) (cmp ecx eax)
    (mov @limit_image r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[@high_span] ecx) (test ecx ecx)
    (mov @copy_image r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@task_base] edi) (movzx word[rdi+2] eax) (shl 4 eax)
    (add 0x600000 eax) (sub ecx eax)
    (sub dword[@task_floor] eax) (add eax dword[@task_floor])
    (shr 4 eax) (add ax word[@code_delta]) (add ax word[@stack_delta])
    (mov @copy_image r11d) (jmp r11)))

(fn copy_image () (declare (naked) (link-name "copy_image"))
  (asm
    ; the final mz grant determines the call 5 operand.
    (mov dword[@task_base] edi) (mov word[@psp] ax) (mov word[rdi+2] dx)
    (mov @prefix_header r11d) (call r11)
    (mov dword[@task_floor] edi) (mov edi r12d) (add dword[@entry_offset] r12d)
    (mov dword[@body_start] esi) (mov dword[@body_size] ecx) (rep movsb)
    (mov dword[@fixup_count] ecx) (mov dword[@fixup_start] edx)
    (mov dword[@task_floor] ebx) (shr 4 ebx)
    (mov @relocate r11d) (jmp r11)))

(fn relocate () (declare (naked) (link-name "relocate"))
  (asm
    (test ecx ecx)
    (mov @guest_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rdx+2] eax) (shl 4 eax) (movzx word[rdx] esi)
    (add dword[@task_floor] eax) (add bx word[rax+rsi])
    (add 4 edx) (dec ecx)
    (mov @relocate r11d) (jmp r11)))

; return surplus paragraphs using the same split as an explicit resize
; the reserved block is fresh so its size is already known to fit the image
(fn limit_image () (declare (naked) (link-name "limit_image"))
  (asm
    (mov eax ebx) (shl 4 ebx) (shl 4 ecx)
    (mov edi edx) (lea [rdi+rcx] eax) (sub 16 edi)
    (mov @arena_split r11d) (call r11)
    (add dword[@file_limit] eax)
    (mov dword[@task_base] edi) (mov ax word[rdi+2])
    (mov @copy_image r11d) (jmp r11)))
