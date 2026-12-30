; Copyright (c) 2026 David Lucius Severus

; string prefixes apply to one guest instruction including all its iterations
(static repeat_prefix u8 (declare (section ".data") (mutable) (used) (link-name "repeat_prefix")))

(fn extended_opcode () (declare (naked) (link-name "extended_opcode"))
  (asm
    (cmp 0xaf al)
    (mov @string_opcode r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 0xd7 al)
    (mov @translate_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xcb al)
    (mov @return_far r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (and 0xfe edx)
    (cmp 0xf2 dl)
    (mov @repeat_string r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xf5 al)
    (mov @invert_carry r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xfa dl)
    (mov @set_interrupt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xf8 dl)
    (mov @set_carry r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xfc dl)
    (mov @set_direction r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r13d r12d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10))
  (asm
    (cmp 0xc4 dl)
    (mov @pointer_operand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xff al)
    (mov @pointer_operand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xea al)
    (mov @direct_far r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xca al)
    (mov @return_adjust r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xc2 al)
    (mov @return_adjust r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fetch_operands r11d) (jmp r11)))

; save only condition codes from the host and preserve the guest direction bit
(fn merge_flags () (declare (naked) (link-name "merge_flags"))
  (asm
    (and 0x8d5 eax) (and 0xf72a word[r15+18]) (or ax word[r15+18]) (ret)))

(fn set_carry () (declare (naked) (link-name "set_carry"))
  (asm
    (and 1 al) (and 0xfe byte[r15+18]) (or al byte[r15+18])
    (mov @fetch r11d) (jmp r11)))

(fn set_direction () (declare (naked) (link-name "set_direction"))
  (asm
    (and 1 al) (shl 2 al) (and 0xfb byte[r15+19]) (or al byte[r15+19])
    (mov @fetch r11d) (jmp r11)))

(fn repeat_string () (declare (naked) (link-name "repeat_string"))
  (asm
    (mov al byte[@repeat_prefix])
    (mov @fetch_opcode r11d) (jmp r11)))

; the segment override selects the source only
(fn source_base () (declare (naked) (link-name "source_base"))
  (asm
    (mov dword[@segment_override] eax) (test eax eax)
    (mov 16 edx) (cmove edx eax)
    (movzx word[r15+rax] eax) (shl 4 eax) (ret)))

(fn translate_byte () (declare (naked) (link-name "translate_byte"))
  (asm
    (mov @source_base r11d) (call r11)
    (movzx byte[r15] edx) (add word[r15+6] dx) (add edx eax)
    (and 0xfffff eax) (mov byte[rax+0x600000] dl) (mov dl byte[r15])
    (mov @fetch r11d) (jmp r11)))

(fn string_opcode () (declare (naked) (link-name "string_opcode"))
  (asm
    (mov eax ebx) (and 0xfe eax)
    (cmp 0xa8 al)
    (mov @test_accumulator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx ebp) (and 1 ebp) (inc ebp)
    (mov ebp eax) (neg eax) (test 4 byte[r15+19]) (cmovne eax ebp)
    (cmp 0 byte[@repeat_prefix])
    (mov @string_step r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 word[r15+2])
    (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @string_step r11d) (jmp r11)))

(fn test_accumulator () (declare (naked) (link-name "test_accumulator"))
  (asm
    (mov r15d edi) (mov 8 r8d)
    (mov @operand_immediate r11d) (jmp r11)))

; separate the addresses of both bytes to wrap words at the end of guest memory
(fn string_step () (declare (naked) (link-name "string_step"))
  (asm
    (mov @source_base r11d) (call r11)
    (movzx word[r15+12] esi) (add eax esi) (and 0xfffff esi)
    (lea [rsi+1] r8d) (and 0xfffff r8d)
    (movzx word[r15+20] edi) (shl 4 edi)
    (movzx word[r15+14] eax) (add eax edi) (and 0xfffff edi)
    (lea [rdi+1] r9d) (and 0xfffff r9d)
    (mov ebx ecx) (and 0xfe ecx)
    (movzx word[r15] edx)
    (cmp 0xaa ecx)
    (mov @string_store r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xae ecx)
    (mov @string_compare r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r8+0x600000] edx) (shl 8 edx) (mov byte[rsi+0x600000] dl)
    (add bp word[r15+12])
    (cmp 0xac ecx)
    (mov @string_load r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xa6 ecx)
    (mov @string_compare r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @string_store r11d) (jmp r11)))

(fn string_load () (declare (naked) (link-name "string_load"))
  (asm
    (mov dl byte[r15]) (test 1 bl)
    (mov @string_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dx word[r15])
    (mov @string_next r11d) (jmp r11)))

(fn string_store () (declare (naked) (link-name "string_store"))
  (asm
    (add bp word[r15+14]) (mov dl byte[rdi+0x600000]) (test 1 bl)
    (mov @string_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shr 8 edx) (mov dl byte[r9+0x600000])
    (mov @string_next r11d) (jmp r11)))

(fn string_compare () (declare (naked) (link-name "string_compare"))
  (asm
    (add bp word[r15+14])
    (movzx byte[r9+0x600000] eax) (shl 8 eax) (mov byte[rdi+0x600000] al)
    (test 1 bl)
    (mov @compare_bytes r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp ax dx)
    (mov @comparison_flags r11d) (jmp r11)))

(fn compare_bytes () (declare (naked) (link-name "compare_bytes"))
  (asm
    (cmp al dl)
    (mov @comparison_flags r11d) (jmp r11)))

(fn comparison_flags () (declare (naked) (link-name "comparison_flags"))
  (asm
    (pushfq) (pop rax)
    (mov @merge_flags r11d) (call r11)
    (mov @string_next r11d) (jmp r11)))

; repeat while equal and repeat while unequal inspect the last comparison
(fn string_next () (declare (naked) (link-name "string_next"))
  (asm
    (mov byte[@repeat_prefix] al) (test al al)
    (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec word[r15+2])
    (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 7 ecx) (cmp 6 ecx)
    (mov @string_continue r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[r15+18] dl) (shr 6 dl) (xor dl al) (test 1 al)
    (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @string_continue r11d) (jmp r11)))

; charge the guest quota every sixteen iterations including backward copies
(fn string_continue () (declare (naked) (link-name "string_continue"))
  (asm
    (test 15 byte[r15+2])
    (mov @string_step r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec dword[@quota])
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @string_step r11d) (jmp r11)))

(fn invert_carry () (declare (naked) (link-name "invert_carry"))
  (asm
    (xor 1 byte[r15+18])
    (mov @fetch r11d) (jmp r11)))

(fn set_interrupt () (declare (naked) (link-name "set_interrupt"))
  (asm
    (and 1 al) (shl 1 al) (and 0xfd byte[r15+19]) (or al byte[r15+19])
    (mov @fetch r11d) (jmp r11)))

; the reserved high flag bits read as ones on the original processor
(fn guest_flags () (declare (naked) (link-name "guest_flags"))
  (asm
    (cmp 0x9c al)
    (mov @push_flags r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x9d al)
    (mov @pop_flags r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x9e al)
    (mov @restore_status r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r15+18] dl) (mov dl byte[r15+1])
    (mov @fetch r11d) (jmp r11)))

(fn restore_status () (declare (naked) (link-name "restore_status"))
  (asm
    (mov byte[r15+1] dl) (and 0xd5 dl) (or 2 dl) (mov dl byte[r15+18])
    (mov @fetch r11d) (jmp r11)))

(fn push_flags () (declare (naked) (link-name "push_flags"))
  (asm
    (movzx word[r15+18] edi) (or 0xf002 edi)
    (mov @indirect_push r11d) (jmp r11)))

(fn pop_flags () (declare (naked) (link-name "pop_flags"))
  (asm
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[rax] dx) (and 0xfd5 dx) (or 2 dx) (mov dx word[r15+18])
    (add 2 word[r15+8])
    (mov @fetch r11d) (jmp r11)))
