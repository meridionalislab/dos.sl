; Copyright (c) 2026 David Lucius Severus

; resolve the operand before pushing the return address since it may alias the stack
(fn pointer_operand () (declare (naked) (link-name "pointer_operand"))
  (asm
    (mov eax esi) (mov 1 ebx)
    (movzx byte[r12] ecx) (inc r12d)
    (mov @operand_address r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ecx ebx) (shr 3 ebx) (and 7 ebx)
    (movzx word[rax] edi)
    (cmp 0xff esi)
    (mov @read_far r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2 ebx)
    (mov @indirect_count r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 6 ebx)
    (mov @push_operand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @format_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test 1 bl)
    (mov @read_far r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+24] esi) (cmp 2 ebx)
    (mov @push_ip r11d) (mov @transfer r10d) (cmove r11d r10d) (jmp r10)))

(fn indirect_count () (declare (naked) (link-name "indirect_count"))
  (asm
    (test ebx ebx)
    (mov @indirect_dec r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+18] edx) (shr 1 edx) (inc word[rax])
    (mov @save_flags r11d) (jmp r11)))

(fn indirect_dec () (declare (naked) (link-name "indirect_dec"))
  (asm
    (movzx word[r15+18] edx) (shr 1 edx) (dec word[rax])
    (mov @save_flags r11d) (jmp r11)))

; both encodings of push sp use the decremented value on the original processor
(fn push_operand () (declare (naked) (link-name "push_operand"))
  (asm
    (lea [rdi-2] eax) (cmp 0xf4 ecx) (cmove eax edi)
    (mov @indirect_push r11d) (jmp r11)))

(fn indirect_push () (declare (naked) (link-name "indirect_push"))
  (asm
    (sub 2 word[r15+8])
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov di word[rax])
    (mov @fetch r11d) (jmp r11)))

; far operands occupy four bytes and require a memory addressing mode
(fn read_far () (declare (naked) (link-name "read_far"))
  (asm
    (cmp 0xc0 ecx)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0x6ffffc eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rax+2] edx) (cmp 0xff esi)
    (mov @load_pointer r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx esi) (cmp 3 ebx)
    (mov @push_cs r11d) (mov @transfer r10d) (cmove r11d r10d) (jmp r10)))

(fn load_pointer () (declare (naked) (link-name "load_pointer"))
  (asm
    (mov di word[r15+rbx*2])
    (cmp 0xc5 esi) (mov 16 ebx) (mov 20 ecx) (cmovne ecx ebx)
    (mov dx word[r15+rbx])
    (mov @fetch r11d) (jmp r11)))

(fn direct_far () (declare (naked) (link-name "direct_far"))
  (asm
    (lea [r12+3] edx) (cmp r13d edx)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx word[r12] edi) (movzx word[r12+2] esi) (add 4 r12d)
    (cmp 0x9a al)
    (mov @push_cs r11d) (mov @transfer r10d) (cmove r11d r10d) (jmp r10)))

(fn push_cs () (declare (naked) (link-name "push_cs"))
  (asm
    (sub 2 word[r15+8])
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[r15+24] dx) (mov dx word[rax])
    (mov @push_ip r11d) (jmp r11)))

(fn push_ip () (declare (naked) (link-name "push_ip"))
  (asm
    (sub 2 word[r15+8])
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r15+24] edx) (shl 4 edx) (sub edx r12d) (mov r12w word[rax])
    (mov @transfer r11d) (jmp r11)))

(fn transfer () (declare (naked) (link-name "transfer"))
  (asm
    (mov si word[r15+24]) (shl 4 esi) (add edi esi) (and 0xfffff esi)
    (lea [rsi+0x600000] r12d)
    (mov @fetch r11d) (jmp r11)))

(fn return_adjust () (declare (naked) (link-name "return_adjust"))
  (asm
    (lea [r12+1] edx) (cmp r13d edx)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx word[r12] ebx)
    (mov @pop_ip r11d) (jmp r11)))

(fn return_far () (declare (naked) (link-name "return_far"))
  (asm
    (xor ebx ebx)
    (mov @pop_ip r11d) (jmp r11)))

(fn pop_ip () (declare (naked) (link-name "pop_ip"))
  (asm
    (mov eax ecx)
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rax] edi) (add 2 word[r15+8]) (movzx word[r15+24] esi)
    (test 8 cl)
    (mov @pop_adjust r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rax] esi) (add 2 word[r15+8])
    (cmp 0xcf cl)
    (mov @interrupt_flags r11d) (mov @pop_adjust r10d) (cmove r11d r10d) (jmp r10)))

; iret restores the saved flags after the far return address
(fn interrupt_flags () (declare (naked) (link-name "interrupt_flags"))
  (asm
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[rax] dx) (and 0xfd5 dx) (or 2 dx) (mov dx word[r15+18])
    (add 2 word[r15+8])
    (lea [r12-0x605100] eax) (cmp 256 eax) (mov @chained_interrupt r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @transfer r11d) (jmp r11)))

(fn chained_interrupt () (declare (naked) (link-name "chained_interrupt"))
  (asm
    (mov si word[r15+24]) (shl 4 esi) (add edi esi) (and 0xfffff esi)
    (lea [rsi+0x600000] r12d) (mov @builtin_interrupt r11d) (jmp r11)))

; a return to the program prefix invokes its termination stub
(fn pop_adjust () (declare (naked) (link-name "pop_adjust"))
  (asm
    (add bx word[r15+8]) (mov esi eax) (shl 4 eax)
    (lea [rax+rdi+0x600000] eax) (cmp dword[@task_base] eax)
    (mov @exit_zero r11d) (mov @transfer r10d) (cmove r11d r10d) (jmp r10)))

; a zero vector leaves software interrupts to the built-in dos dispatcher
(fn software_interrupt () (declare (naked) (link-name "software_interrupt"))
  (asm
    (cmp 0 byte[@db_active])
    (mov @db_interrupt r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[r12] eax)
    (mov r12d edx) (and -5 edx) (cmp 0x6050e1 edx)
    (mov @software_vector r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x67 al)
    (mov @ems_interrupt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @software_vector r11d) (jmp r11)))

(fn software_vector () (declare (naked) (link-name "software_vector"))
  (asm
    (lea [rax+0x05000100] edx) (cmp edx dword[rax*4+0x600000]) (mov @interrupt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[rax*4+0x600000])
    (mov @interrupt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r12d)
    (mov @vector_call r11d) (jmp r11)))

(fn breakpoint () (declare (naked) (link-name "breakpoint"))
  (asm
    (cmp 0 byte[@db_active])
    (mov @db_trap r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 3 eax)
    (mov @vector_call r11d) (jmp r11)))

(fn overflow_interrupt () (declare (naked) (link-name "overflow_interrupt"))
  (asm
    (test 0x800 word[r15+18]) (mov 4 eax)
    (mov @fetch r11d) (mov @vector_call r10d) (cmove r11d r10d) (jmp r10)))

; the 8086 pushes the instruction following the failed division
(fn divide_error () (declare (naked) (link-name "divide_error"))
  (asm
    (xor eax eax)
    (mov @vector_call r11d) (jmp r11)))

(fn vector_call () (declare (naked) (link-name "vector_call"))
  (asm
    (movzx word[rax*4+0x600000] edi) (movzx word[rax*4+0x600002] esi)
    (mov edi eax) (or esi eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 2 word[r15+8])
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[r15+18] dx) (or 0xf002 dx) (mov dx word[rax])
    (and 0xfcff word[r15+18])
    (mov @push_cs r11d) (jmp r11)))
