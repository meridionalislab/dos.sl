; Copyright (c) 2026 David Lucius Severus

; two-byte real-mode opcodes. esi retains the second opcode, edi
; the checked r/m address and r8d the modr/m register number.
(fn extended_map () (declare (naked) (link-name "extended_map"))
  (asm
    (cmp r13d r12d) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx byte[r12] eax) (inc r12d)
    (cmp 0x80 eax) (mov @format_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x90 eax) (mov @extended_branch r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov eax esi) (and 0xf6 eax) (cmp 0xa0 eax) (mov @extended_stack r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r13d r12d) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx byte[r12] ecx) (inc r12d) (xor ebx ebx)
    (cmp 0xa0 esi) (setae bl)
    (cmp 0xb6 esi) (mov 0 edx) (cmove edx ebx)
    (cmp 0xbe esi) (cmove edx ebx)
    (mov @operand_address r11d) (call r11)
    (test eax eax) (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edi) (mov ecx r8d) (shr 3 r8d) (and 7 r8d)
    (cmp 0xa0 esi) (mov @extended_set r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0xb6 esi) (mov @extend_zero r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xbe esi) (mov @extend_sign r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xaf esi) (mov @extended_product r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xbc esi) (mov @bit_scan r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xbd esi) (mov @bit_scan r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xb2 esi) (mov @extended_pointer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xb4 esi) (mov @extended_pointer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xb5 esi) (mov @extended_pointer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi eax) (and 0xf6 eax) (cmp 0xa4 eax) (mov @double_shift r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi eax) (and 0xe7 eax) (cmp 0xa3 eax) (mov @bit_register r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xba esi) (mov @bit_immediate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @format_error r11d) (jmp r11)))

(fn extended_branch () (declare (naked) (link-name "extended_branch"))
  (asm
    (lea [r12+1] edx) (cmp r13d edx) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @condition_value r11d) (call r11)
    (mov @branch_near r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 2 r12d) (mov @fetch r11d) (jmp r11)))

(fn extended_set () (declare (naked) (link-name "extended_set"))
  (asm
    (mov esi eax) (mov @condition_value r11d) (call r11)
    (setne byte[rdi]) (mov @fetch r11d) (jmp r11)))

(fn extend_zero () (declare (naked) (link-name "extend_zero"))
  (asm
    (movzx byte[rdi] eax) (mov ax word[r15+r8*2]) (mov @fetch r11d) (jmp r11)))

(fn extend_sign () (declare (naked) (link-name "extend_sign"))
  (asm
    (movsx byte[rdi] eax) (mov ax word[r15+r8*2]) (mov @fetch r11d) (jmp r11)))

(fn extended_product () (declare (naked) (link-name "extended_product"))
  (asm
    (mov word[rdi] ax) (imul word[r15+r8*2] ax) (mov ax word[r15+r8*2]) (mov @product_flags r11d) (jmp r11)))

(fn bit_scan () (declare (naked) (link-name "bit_scan"))
  (asm
    (movzx word[rdi] eax) (or 64 word[r15+18]) (test eax eax) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 0xffbf word[r15+18]) (bsf eax ecx) (bsr eax edx)
    (test 1 sil) (cmovne edx ecx) (mov cx word[r15+r8*2]) (mov @fetch r11d) (jmp r11)))

; lss, lfs and lgs require a memory operand.
(fn extended_pointer () (declare (naked) (link-name "extended_pointer"))
  (asm
    (cmp 0xc0 ecx) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov word[rdi] dx) (mov dx word[r15+r8*2])
    (sub 0x600000 edi) (lea [rdi+2] eax) (and 0xfffff eax)
    (mov byte[rax+0x600000] dl) (inc eax) (and 0xfffff eax)
    (mov byte[rax+0x600000] dh)
    (mov 22 ecx) (mov 26 eax) (cmp 0xb4 esi) (cmove eax ecx)
    (mov 28 eax) (cmp 0xb5 esi) (cmove eax ecx) (mov dx word[r15+rcx]) (mov @fetch r11d) (jmp r11)))

(fn extended_stack () (declare (naked) (link-name "extended_stack"))
  (asm
    (lea [r15+26] edi) (lea [r15+28] edx) (test 8 sil) (cmovne edx edi)
    (test 1 sil) (mov @stack_action r11d) (jmp r11)))

(fn extended_segment () (declare (naked) (link-name "extended_segment"))
  (asm
    (and 1 eax) (lea [rax*2+26] eax) (mov eax dword[@segment_override]) (mov @fetch_opcode r11d) (jmp r11)))

; signed bit indices into memory advance the word offset before
; translation. immediate indices select a bit in the original word.
(fn bit_register () (declare (naked) (link-name "bit_register"))
  (asm
    (movsx word[r15+r8*2] edx) (shr 3 esi) (and 3 esi)
    (cmp 0xc0 ecx) (mov @bit_change r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov edx eax) (sar 4 eax) (lea [rbp+rax*2] eax) (and 65535 eax)
    (lea [r9+rax] edi) (and 0xfffff edi) (add 0x600000 edi)
    (cmp 0x6fffff edi) (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bit_change r11d) (jmp r11)))

(fn bit_immediate () (declare (naked) (link-name "bit_immediate"))
  (asm
    (cmp 4 r8d) (mov @format_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp r13d r12d) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx byte[r12] edx) (inc r12d) (lea [r8-4] esi) (mov @bit_change r11d) (jmp r11)))

(fn bit_change () (declare (naked) (link-name "bit_change"))
  (asm
    (mov edx ecx) (and 15 ecx) (mov 1 eax) (shl cl eax)
    (test ax word[rdi]) (setne dl) (and 254 byte[r15+18]) (or dl byte[r15+18])
    (cmp 1 esi) (mov @fetch r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @bit_set r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 esi) (mov @bit_clear r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ax word[rdi]) (mov @fetch r11d) (jmp r11)))

(fn bit_set () (declare (naked) (link-name "bit_set"))
  (asm
    (or ax word[rdi]) (mov @fetch r11d) (jmp r11)))

(fn bit_clear () (declare (naked) (link-name "bit_clear"))
  (asm
    (not ax) (and ax word[rdi]) (mov @fetch r11d) (jmp r11)))

; rotate the concatenated words to make counts from 17 through 31
; deterministic. a count of zero leaves every flag untouched.
(fn double_shift () (declare (naked) (link-name "double_shift"))
  (asm
    (movzx byte[r15+2] ecx) (test 1 sil) (mov @double_count r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp r13d r12d) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx byte[r12] ecx) (inc r12d) (mov @double_count r11d) (jmp r11)))

(fn double_count () (declare (naked) (link-name "double_count"))
  (asm
    (and 31 ecx) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rdi] edx) (movzx word[r15+r8*2] eax)
    (test 8 sil) (mov @double_right r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov eax ebx) (mov edx eax) (shl 16 eax) (or ebx eax)
    (rol cl eax) (setc bl) (shr 16 eax) (mov @double_flags r11d) (jmp r11)))

(fn double_right () (declare (naked) (link-name "double_right"))
  (asm
    (shl 16 eax) (or edx eax) (ror cl eax) (setc bl) (mov @double_flags r11d) (jmp r11)))

(fn double_flags () (declare (naked) (link-name "double_flags"))
  (asm
    (mov ax word[rdi]) (xor eax edx) (shr 4 edx) (and 0x800 edx)
    (movzx bl ebx) (or ebx edx) (test ax ax) (pushfq) (pop rax)
    (and 0xc4 eax) (or edx eax) (and 0xf73a word[r15+18]) (or ax word[r15+18]) (mov @fetch r11d) (jmp r11)))

; bound faults restart at the beginning of the instruction.
(fn bounds_check () (declare (naked) (link-name "bounds_check"))
  (asm
    (cmp r13d r12d) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx byte[r12] ecx) (inc r12d) (cmp 0xc0 ecx) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 1 ebx) (mov @operand_address r11d) (call r11)
    (test eax eax) (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x6ffffc eax) (mov @format_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (shr 3 ecx) (and 7 ecx) (mov word[r15+rcx*2] dx)
    (cmp word[rax] dx) (mov @bounds_fault r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (cmp word[rax+2] dx) (mov @fetch r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov @bounds_fault r11d) (jmp r11)))

(fn bounds_fault () (declare (naked) (link-name "bounds_fault"))
  (asm
    (mov dword[@instruction_start] r12d) (mov 5 eax) (mov @vector_call r11d) (jmp r11)))
