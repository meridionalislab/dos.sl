; Copyright (c) 2026 David Lucius Severus

; use the guest stack for subroutine calls and register saves
; the interpreter keeps its own stack outside guest memory
(fn stack_word () (declare (naked) (link-name "stack_word"))
  (asm
    (movzx word[r15+22] eax) (shl 4 eax)
    (movzx word[r15+8] edx) (add edx eax) (and 0xfffff eax)
    (cmp 0xfffff eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 0x600000 eax) (ret)))

(fn stack_register () (declare (naked) (link-name "stack_register"))
  (asm
    (mov eax edx) (and 7 edx) (lea [r15+rdx*2] edi) (test 8 al)
    (mov @stack_action r11d) (jmp r11)))

(fn stack_segment () (declare (naked) (link-name "stack_segment"))
  (asm
    (cmp 15 al)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (shr 3 edx) (mov @segment_regs edi)
    (movzx byte[rdi+rdx] edi) (add r15d edi) (test 1 al)
    (mov @stack_action r11d) (jmp r11)))

(fn stack_action () (declare (naked) (link-name "stack_action"))
  (asm
    (mov @stack_pop r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (sub 2 word[r15+8])
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[rdi] dx) (mov dx word[rax])
    (mov @fetch r11d) (jmp r11)))

(fn stack_pop () (declare (naked) (link-name "stack_pop"))
  (asm
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[rax] dx) (add 2 word[r15+8]) (mov dx word[rdi])
    (mov @fetch r11d) (jmp r11)))

(fn call_near () (declare (naked) (link-name "call_near"))
  (asm
    (lea [r12+1] edx) (cmp r13d edx)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (sub 2 word[r15+8])
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r15+24] edx) (shl 4 edx) (lea [r12+2] ecx) (sub edx ecx)
    (movsx word[r12] edx) (mov cx word[rax]) (lea [r12+rdx+2] r12d)
    (mov @wrap_ip r11d) (jmp r11)))

; an initial zero return address enters the termination stub in the program prefix
(fn return_near () (declare (naked) (link-name "return_near"))
  (asm
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rax] edx) (add 2 word[r15+8])
    (movzx word[r15+24] eax) (shl 4 eax) (lea [rax+rdx+0x600000] r12d)
    (cmp dword[@task_base] r12d)
    (mov @exit_zero r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fetch r11d) (jmp r11)))

(fn loop_opcode () (declare (naked) (link-name "loop_opcode"))
  (asm
    (cmp 0xe3 al)
    (mov @zero_count r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec word[r15+2])
    (mov @loop_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xe2 al)
    (mov @branch_short r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r15+18] dl) (shr 6 dl) (xor dl al) (test 1 al)
    (mov @branch_short r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @loop_skip r11d) (jmp r11)))

(fn zero_count () (declare (naked) (link-name "zero_count"))
  (asm
    (cmp 0 word[r15+2])
    (mov @branch_short r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @loop_skip r11d) (jmp r11)))

(fn loop_skip () (declare (naked) (link-name "loop_skip"))
  (asm
    (inc r12d)
    (mov @fetch r11d) (jmp r11)))
