; Copyright (c) 2026 David Lucius Severus

; compact exchanges, sign extension and flag operations need no modr/m byte
(fn accumulator_opcode () (declare (naked) (link-name "accumulator_opcode"))
  (asm
    (cmp 0x98 al)
    (mov @exchange_ax r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @extend_al r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x99 al)
    (mov @extend_ax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x9a al)
    (mov @direct_far r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    ; wait has no pending coprocessor operation
    (cmp 0x9b al)
    (mov @fetch r11d) (mov @guest_flags r10d) (cmove r11d r10d) (jmp r10)))

(fn exchange_ax () (declare (naked) (link-name "exchange_ax"))
  (asm
    (and 7 eax) (lea [r15+rax*2] edi) (mov r15d esi) (mov 1 ebx)
    (mov @exchange_pair r11d) (jmp r11)))

(fn extend_al () (declare (naked) (link-name "extend_al"))
  (asm
    (movsx byte[r15] eax) (mov ax word[r15])
    (mov @fetch r11d) (jmp r11)))

(fn extend_ax () (declare (naked) (link-name "extend_ax"))
  (asm
    (movsx word[r15] eax) (shr 16 eax) (mov ax word[r15+4])
    (mov @fetch r11d) (jmp r11)))

(fn carry_byte () (declare (naked) (link-name "carry_byte"))
  (asm
    (movzx byte[r15+18] eax) (and 1 eax) (neg eax) (mov al byte[r15])
    (mov @fetch r11d) (jmp r11)))

; edi holds the checked operand, bl the opcode and r8d the group index
(fn integer_operand () (declare (naked) (link-name "integer_operand"))
  (asm
    (cmp 0x8f bl)
    (mov @pop_operand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xfe bl)
    (mov @count_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xf6 bl)
    (mov @unary_operand r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov ebx eax) (and 0xfe eax) (cmp 0xc6 al)
    (mov @immediate_move r11d) (mov @shift_count r10d) (cmove r11d r10d) (jmp r10)))

(fn pop_operand () (declare (naked) (link-name "pop_operand"))
  (asm
    (test r8d r8d)
    (mov @format_error r11d) (mov @stack_pop r10d) (cmovne r11d r10d) (jmp r10)))

(fn count_byte () (declare (naked) (link-name "count_byte"))
  (asm
    (cmp 1 r8d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @decrease_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r15+18] eax) (shr 1 eax) (inc byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn decrease_byte () (declare (naked) (link-name "decrease_byte"))
  (asm
    (movzx byte[r15+18] eax) (shr 1 eax) (dec byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn unary_operand () (declare (naked) (link-name "unary_operand"))
  (asm
    (cmp 4 r8d)
    (mov @product_operand r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 1 r8d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @test_operand r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (test 1 bl)
    (mov @unary_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 r8d)
    (mov @negate_word r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (not word[rdi])
    (mov @fetch r11d) (jmp r11)))

(fn test_operand () (declare (naked) (link-name "test_operand"))
  (asm
    (mov 8 r8d)
    (mov @operand_immediate r11d) (jmp r11)))

(fn unary_byte () (declare (naked) (link-name "unary_byte"))
  (asm
    (cmp 3 r8d)
    (mov @negate_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (not byte[rdi])
    (mov @fetch r11d) (jmp r11)))

(fn negate_byte () (declare (naked) (link-name "negate_byte"))
  (asm
    (neg byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn negate_word () (declare (naked) (link-name "negate_word"))
  (asm
    (neg word[rdi])
    (mov @save_flags r11d) (jmp r11)))

; the full product goes to ax or dx:ax, with only cf and of defined
(fn product_operand () (declare (naked) (link-name "product_operand"))
  (asm
    (cmp 6 r8d)
    (mov @divide_operand r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov word[r15] ax) (test 1 bl)
    (mov @multiply_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 r8d)
    (mov @signed_product_word r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mul word[rdi]) (mov dx word[r15+4])
    (mov @product_result r11d) (jmp r11)))

(fn signed_product_word () (declare (naked) (link-name "signed_product_word"))
  (asm
    (imul word[rdi]) (mov dx word[r15+4])
    (mov @product_result r11d) (jmp r11)))

(fn multiply_byte () (declare (naked) (link-name "multiply_byte"))
  (asm
    (cmp 5 r8d)
    (mov @signed_product_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mul byte[rdi])
    (mov @product_result r11d) (jmp r11)))

(fn signed_product_byte () (declare (naked) (link-name "signed_product_byte"))
  (asm
    (imul byte[rdi])
    (mov @product_result r11d) (jmp r11)))

(fn product_result () (declare (naked) (link-name "product_result"))
  (asm
    (mov ax word[r15])
    (mov @product_flags r11d) (jmp r11)))

(fn product_flags () (declare (naked) (link-name "product_flags"))
  (asm
    (pushfq) (pop rax)
    (and 0x801 eax) (and 0xf7fe word[r15+18]) (or ax word[r15+18])
    (mov @fetch r11d) (jmp r11)))

; signed host division on widened inputs covers both guest modes
; even -2147483648 / -1 fits, and neither destination changes on an error
(fn divide_operand () (declare (naked) (link-name "divide_operand"))
  (asm
    (test 1 bl)
    (mov @divide_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r15+4] eax)
    (movzx word[rdi] ecx) (movsx word[rdi] r9)
    (xor esi esi) (mov 32768 edx)
    (cmp 7 r8d) (cmove r9 rcx) (cmove edx esi)
    (movsx word[r15+4] rdx) (cmove rdx rax)
    (shl 16 rax) (mov word[r15] ax) (mov 65535 edi)
    (mov @divide_wide r11d) (jmp r11)))

(fn divide_byte () (declare (naked) (link-name "divide_byte"))
  (asm
    (movzx word[r15] eax) (movsx word[r15] rdx)
    (movzx byte[rdi] ecx) (movsx byte[rdi] r9)
    (xor esi esi) (mov 128 edi)
    (cmp 7 r8d) (cmove r9 rcx) (cmove rdx rax) (cmove edi esi)
    (mov 255 edi)
    (mov @divide_wide r11d) (jmp r11)))

(fn divide_wide () (declare (naked) (link-name "divide_wide"))
  (asm
    (test rcx rcx)
    (mov @divide_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cqo) (idiv rcx)
    (add rax rsi) (cmp rdi rsi)
    (mov @divide_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test 1 bl)
    (mov @quotient_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ax word[r15]) (mov dx word[r15+4])
    (mov @fetch r11d) (jmp r11)))

(fn quotient_byte () (declare (naked) (link-name "quotient_byte"))
  (asm
    (mov al byte[r15]) (mov dl byte[r15+1])
    (mov @fetch r11d) (jmp r11)))
