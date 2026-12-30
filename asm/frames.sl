; Copyright (c) 2026 David Lucius Severus

; 80186 real-mode stack and immediate operand instructions
(fn frame_opcode () (declare (naked) (link-name "frame_opcode"))
  (asm
    (xor ebx ebx) (movzx word[r15+8] r8d)
    (cmp 0x60 al)
    (mov @push_all r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x61 al)
    (mov @pop_all r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax ebx) (and 0xfc eax) (cmp 0x68 al)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp r13d r12d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (test 1 bl)
    (mov @frame_immediate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r12] ecx) (inc r12d)
    (mov @operand_address r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rax] ebp) (shr 3 ecx) (and 7 ecx)
    (mov @frame_immediate r11d) (jmp r11)))

; push and imul share the same sign-extended immediate forms
(fn frame_immediate () (declare (naked) (link-name "frame_immediate"))
  (asm
    (cmp r13d r12d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movsx byte[r12] edi) (inc r12d) (test 2 bl)
    (mov @frame_apply r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp r13d r12d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov word[r12-1] di) (inc r12d)
    (mov @frame_apply r11d) (jmp r11)))

(fn frame_apply () (declare (naked) (link-name "frame_apply"))
  (asm
    (test 1 bl)
    (mov @indirect_push r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (imul di bp) (mov bp word[r15+rcx*2])
    (mov @product_flags r11d) (jmp r11)))

; pusha saves the original sp. popa consumes that slot without restoring sp.
(fn push_all () (declare (naked) (link-name "push_all"))
  (asm
    (sub 2 word[r15+8])
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r15+rbx*2] edx) (cmp 4 ebx) (cmove r8d edx) (mov dx word[rax])
    (inc ebx) (cmp 8 ebx)
    (mov @push_all r11d) (mov @fetch r10d) (cmovb r11d r10d) (jmp r10)))

(fn pop_all () (declare (naked) (link-name "pop_all"))
  (asm
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 7 ecx) (sub ebx ecx)
    (movzx word[rax] edx) (movzx word[r15+8] eax) (cmp 4 ecx) (cmove eax edx)
    (mov dx word[r15+rcx*2]) (add 2 word[r15+8])
    (inc ebx) (cmp 8 ebx)
    (mov @pop_all r11d) (mov @fetch r10d) (cmovb r11d r10d) (jmp r10)))

(fn leave_frame () (declare (naked) (link-name "leave_frame"))
  (asm
    (mov word[r15+10] ax) (mov ax word[r15+8]) (lea [r15+10] edi)
    (mov @stack_pop r11d) (jmp r11)))

; enter saves bp, copies the lexical display and installs the new frame
(fn enter_frame () (declare (naked) (link-name "enter_frame"))
  (asm
    (lea [r12+2] edx) (cmp r13d edx)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx word[r12] ebx) (movzx byte[r12+2] ecx) (and 31 ecx) (add 3 r12d)
    (movzx word[r15+10] ebp)
    (sub 2 word[r15+8]) (movzx word[r15+8] r8d)
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov bp word[rax]) (test ecx ecx)
    (mov @install_frame r11d) (mov @copy_frame r10d) (cmove r11d r10d) (jmp r10)))

(fn copy_frame () (declare (naked) (link-name "copy_frame"))
  (asm
    (mov r8d edi) (dec ecx)
    (mov @push_frame r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 2 bp) (movzx word[r15+22] eax) (shl 4 eax) (add ebp eax) (and 0xfffff eax)
    (lea [rax+1] edx) (and 0xfffff edx)
    (movzx byte[rdx+0x600000] edi) (shl 8 edi) (mov byte[rax+0x600000] dil)
    (mov @push_frame r11d) (jmp r11)))

(fn push_frame () (declare (naked) (link-name "push_frame"))
  (asm
    (sub 2 word[r15+8])
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov di word[rax]) (test ecx ecx)
    (mov @install_frame r11d) (mov @copy_frame r10d) (cmove r11d r10d) (jmp r10)))

(fn install_frame () (declare (naked) (link-name "install_frame"))
  (asm
    (mov r8w word[r15+10]) (sub bx word[r15+8])
    (mov @fetch r11d) (jmp r11)))
