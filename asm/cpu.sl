; Copyright (c) 2026 David Lucius Severus

; r15 points to eight general registers followed by ds, flags, es, ss,
; cs, fs and gs. r12 tracks the guest instruction and r13 the fetch limit.
(static instruction_start u32 (declare (section ".data") (mutable) (used) (link-name "instruction_start")))
(static regs (Array u16 15) (declare (section ".data") (mutable) (used) (link-name "regs")))
(static segment_override u32 (declare (section ".data") (mutable) (used) (link-name "segment_override")))
(static task_limits (Array u32 9) (declare (section ".data") (mutable) (used) (link-name "task_limits")))
(static task_ceilings (Array u32 9) (declare (section ".data") (mutable) (used) (link-name "task_ceilings")))
(static quota u32 (declare (section ".data") (mutable) (used) (link-name "quota")))
(static errorlevel u8 (declare (section ".data") (mutable) (used) (link-name "errorlevel")))

(fn guest_start () (declare (naked) (link-name "guest_start"))
  (asm
    (mov 0 byte[@dos_pending])
    ; packed mz programs expand into the extra paragraphs granted at load.
    ; keep the com end at the last input byte to detect truncated operands.
    (mov dword[@task_base] eax) (movzx word[rax-13] edx)
    (shl 4 edx) (add eax edx)
    ; preserve the initial allocation separately from the input end.
    (mov dword[@task_depth] eax) (mov @task_ceilings ecx) (mov edx dword[rcx+rax*4])
    (cmp 0xc00000 dword[@body_start]) (cmove edi edx) (mov edx r13d)
    ; save the original image limit for each guest nesting level.
    (mov @task_limits ecx) (mov r13d dword[rcx+rax*4])
    (mov @regs r15d) (mov r15d edi)
    (xor eax eax) (mov 30 ecx) (rep stosb)
    (mov 0x202 word[r15+18])
    (mov word[@psp] ax)
    (mov ax word[r15+20]) (mov ax word[r15+16])
    (mov ax dx) (add word[@code_delta] dx) (mov dx word[r15+24])
    (add word[@stack_delta] ax) (mov ax word[r15+22])
    (mov word[@task_stack] ax) (mov ax word[r15+8])
    (cmp 0 dword[@task_depth])
    (mov @child_registers r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 200001 dword[@quota])
    (mov @reset_handles r11d) (call r11)
    (mov @fetch r11d) (jmp r11)))

(fn fetch () (declare (naked) (link-name "fetch"))
  (asm
    (cmp 0 byte[@dos_pending]) (mov @dos_leave r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r12d dword[@instruction_start])
    (mov 0 dword[@segment_override]) (mov 0 byte[@repeat_prefix])
    (cmp 0 byte[@db_active])
    (mov @db_resume r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fetch_opcode r11d) (jmp r11)))

(fn fetch_opcode () (declare (naked) (link-name "fetch_opcode"))
  (asm
    ; at most fourteen prefixes may precede the opcode.
    (mov r12d eax) (sub dword[@instruction_start] eax) (cmp 15 eax) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (dec dword[@quota])
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@task_floor] r12d)
    (mov @resident_fetch r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @checked_fetch r11d) (jmp r11)))

; the country record points to a resident twelve byte case mapper
(fn resident_fetch () (declare (naked) (link-name "resident_fetch"))
  (asm
    ; a chained vector consumes the saved flags, cs and ip just like iret.
    (lea [r12-0x605100] edx) (cmp 256 edx) (mov 0xcf eax) (mov @return_far r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x6000c0 r12d)
    (mov @call_five r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [r12-5] eax) (cmp dword[@task_base] eax)
    (mov @checked_fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    ; dos supplies termination and system call stubs in the program prefix
    (mov r12d eax) (sub dword[@task_base] eax) (cmp 2 eax)
    (mov @checked_fetch r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (sub 80 eax) (cmp 3 eax)
    (mov @checked_fetch r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    ; the service and mapped-call return entries both end in iret.
    (lea [r12-0x6050e0] eax) (and -5 eax) (cmp 3 eax)
    (mov @resident_ems r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (lea [r12-0x601020] eax) (cmp 12 eax)
    (mov @resident_code r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @checked_fetch r11d) (jmp r11)))

(fn resident_ems () (declare (naked) (link-name "resident_ems"))
  (asm
    (cmp 0 dword[0x9e53b0])
    (mov @format_error r11d) (mov @checked_fetch r10d) (cmove r11d r10d) (jmp r10)))

(fn checked_fetch () (declare (naked) (link-name "checked_fetch"))
  (asm
    (cmp 0 byte[@db_active]) (mov @fetch_limit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@task_depth] eax) (mov @task_limits ecx) (mov dword[rcx+rax*4] r13d)
    (cmp r13d r12d) (mov @fetch_byte r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @task_ceilings ecx) (mov dword[rcx+rax*4] edx)
    (cmp edx r12d) (mov @resident_code r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @fetch_moved r11d) (jmp r11)))

; a com program can copy its transient code into a higher segment.
; only a distinct segment beyond the loaded image can use that area.
; restore the original limit on return so truncated operands fail.
(fn fetch_moved () (declare (naked) (link-name "fetch_moved"))
  (asm
    (movzx word[r15+24] eax) (shl 4 eax) (add 0x600000 eax)
    (cmp r13d eax) (mov @fetch_mapped r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp eax r12d) (mov @fetch_mapped r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov edx r13d) (mov @fetch_byte r11d) (jmp r11)))

(fn fetch_mapped () (declare (naked) (link-name "fetch_mapped"))
  (asm
    (cmp 0 dword[0x9e53b0]) (mov @ems_fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @format_error r11d) (jmp r11)))

(fn fetch_limit () (declare (naked) (link-name "fetch_limit"))
  (asm
    (cmp r13d r12d) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @fetch_byte r11d) (jmp r11)))

(fn fetch_byte () (declare (naked) (link-name "fetch_byte"))
  (asm
    (movzx byte[r12] eax) (inc r12d)
    (cmp 0x0f al) (mov @extended_map r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x64 al) (mov @extended_segment r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x65 al) (mov @extended_segment r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x62 al) (mov @bounds_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (and 0xfc edx) (cmp 0x6c edx) (mov @port_string r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (and 0xe7 edx) (cmp 0x26 dl)
    (mov @select_segment r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x27 dl)
    (mov @decimal_adjust r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 0xfe dl) (cmp 6 dl)
    (mov @stack_segment r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (and 0xf0 edx) (cmp 0x50 dl)
    (mov @stack_register r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x40 dl)
    (mov @count_register r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xc3 al)
    (mov @return_near r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x60 dl)
    (mov @frame_opcode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x90 dl)
    (mov @accumulator_opcode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    ; a guest instruction runs atomically on the private bus
    (cmp 0xf0 al)
    (mov @fetch_opcode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xc9 al)
    (mov @leave_frame r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xc8 al)
    (mov @enter_frame r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xcf al)
    (mov @return_far r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xcc al)
    (mov @breakpoint r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xce al)
    (mov @overflow_interrupt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xd6 al)
    (mov @carry_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xa4 al)
    (mov @extended_opcode r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @need_operand r11d) (jmp r11)))

(fn need_operand () (declare (naked) (link-name "need_operand"))
  (asm
    (cmp r13d r12d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @fetch_operands r11d) (jmp r11)))

(fn fetch_operands () (declare (naked) (link-name "fetch_operands"))
  (asm
    (cmp 0xcd al)
    (mov @software_interrupt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xeb al)
    (mov @branch_short r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (and 0xf0 edx) (cmp 0xb0 dl)
    (mov @move_immediate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 0x70 dl)
    (mov @conditional r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @decode r11d) (jmp r11)))

; byte register numbers select low bytes then high bytes
(fn byte_index () (declare (naked) (link-name "byte_index"))
  (asm
    (mov eax edx) (and 3 eax) (shr 2 edx)
    (lea [rdx+rax*2] eax) (ret)))

(fn move_immediate () (declare (naked) (link-name "move_immediate"))
  (asm
    (mov eax ecx) (and 7 eax)
    (test 8 cl)
    (mov @move_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [r12+1] edx) (cmp r13d edx)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov word[r12] cx) (add 2 r12d) (mov cx word[r15+rax*2])
    (mov @fetch r11d) (jmp r11)))

(fn move_byte () (declare (naked) (link-name "move_byte"))
  (asm
    (mov @byte_index r11d) (call r11)
    (mov byte[r12] cl) (inc r12d) (mov cl byte[r15+rax])
    (mov @fetch r11d) (jmp r11)))

; increment and decrement preserve carry
(fn count_register () (declare (naked) (link-name "count_register"))
  (asm
    (mov eax edx) (and 7 edx)
    (test 8 al)
    (mov @decrease r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+18] eax) (shr 1 eax)
    (inc word[r15+rdx*2])
    (mov @save_flags r11d) (jmp r11)))

(fn decrease () (declare (naked) (link-name "decrease"))
  (asm
    (movzx word[r15+18] eax) (shr 1 eax)
    (dec word[r15+rdx*2])
    (mov @save_flags r11d) (jmp r11)))

(fn decode () (declare (naked) (link-name "decode"))
  (asm
    (cmp 0x3d al)
    (mov @alu_short r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 0x80 al)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x8f al)
    (mov @with_operand r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 0xfe al)
    (mov @with_operand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (and 0xfe edx)
    (cmp 0xf6 dl)
    (mov @with_operand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xd4 dl)
    (mov @ascii_base r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xc0 dl)
    (mov @with_operand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xc6 dl)
    (mov @with_operand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (and 0xfc edx) (cmp 0xd0 dl)
    (mov @with_operand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (and 0xfc edx) (cmp 0xa0 edx)
    (mov @direct_offset r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xe0 edx)
    (mov @loop_opcode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 0xf7 edx) (cmp 0xe4 edx)
    (mov @port_io r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xe8 al)
    (mov @call_near r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xe9 al)
    (mov @branch_near r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @format_error r11d) (jmp r11)))

(fn branch_near () (declare (naked) (link-name "branch_near"))
  (asm
    (lea [r12+1] edx) (cmp r13d edx)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movsx word[r12] eax) (lea [r12+rax+2] r12d)
    (mov @wrap_ip r11d) (jmp r11)))

; relative transfers wrap the offset before adding the current code segment
(fn wrap_ip () (declare (naked) (link-name "wrap_ip"))
  (asm
    (movzx word[r15+24] eax) (shl 4 eax)
    (sub eax r12d) (and 65535 r12d) (add eax r12d) (add 0x600000 r12d)
    (mov @fetch r11d) (jmp r11)))

; the regular arithmetic families share the same operation field
(fn alu_short () (declare (naked) (link-name "alu_short"))
  (asm
    (mov eax ebx) (mov eax edx) (and 7 edx)
    (cmp 3 edx)
    (mov @with_operand r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 5 edx)
    (mov @format_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (shr 3 eax) (mov eax r8d) (mov r15d edi)
    (mov @operand_immediate r11d) (jmp r11)))

(fn with_operand () (declare (naked) (link-name "with_operand"))
  (asm
    (mov eax ebx) (movzx byte[r12] ecx) (inc r12d)
    (cmp 0x8c ebx)
    (mov @segment_operand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x8e ebx)
    (mov @segment_operand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @operand_address r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edi)
    (mov ecx r8d) (shr 3 r8d) (and 7 r8d)
    (cmp 0x8f ebx)
    (mov @integer_operand r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0x80 ebx)
    (mov @alu_pair r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x83 ebx)
    (mov @operand_immediate r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 0x8d ebx)
    (mov @effective_address r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @alu_pair r11d) (jmp r11)))

(fn effective_address () (declare (naked) (link-name "effective_address"))
  (asm
    (cmp 0xc0 ecx)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov bp word[r15+r8*2])
    (mov @fetch r11d) (jmp r11)))

(fn segment_operand () (declare (naked) (link-name "segment_operand"))
  (asm
    (or 1 ebx)
    (mov @operand_address r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ecx edx) (shr 3 edx) (and 7 edx)
    (cmp 5 edx)
    (mov @format_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @segment_regs edi) (movzx byte[rdi+rdx] edi) (add r15d edi)
    (cmp 0x8d ebx)
    (mov @read_segment r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 edx)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[rax] dx) (mov dx word[rdi])
    (mov @fetch r11d) (jmp r11)))

(fn read_segment () (declare (naked) (link-name "read_segment"))
  (asm
    (mov word[rdi] dx) (mov dx word[rax])
    (mov @fetch r11d) (jmp r11)))

; translate a modrm address into a checked guest pointer
; bp holds the unsegmented offset for lea
(static byte_regs (Array u8 8) (declare (used) (link-name "byte_regs"))
  (arr (0 2 4 6 1 3 5 7)))
(static segment_regs (Array u8 6) (declare (used) (link-name "segment_regs"))
  (arr (20 24 22 16 26 28)))
(static base_regs (Array u8 8) (declare (used) (link-name "base_regs"))
  (arr (6 6 10 10 12 14 10 6)))

(fn register_address () (declare (naked) (link-name "register_address"))
  (asm
    (test 1 bl)
    (mov @byte_address r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [r15+rax*2] eax) (ret)))

(fn byte_address () (declare (naked) (link-name "byte_address"))
  (asm
    (mov @byte_regs edx) (movzx byte[rdx+rax] eax) (add r15d eax) (ret)))

(fn operand_address () (declare (naked) (link-name "operand_address"))
  (asm
    (mov ecx eax) (and 7 eax)
    (cmp 0xc0 ecx)
    (mov @register_address r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx word[r15+16] r9d)
    (mov ecx edx) (and 0xc7 edx)
    (xor ebp ebp) (cmp 6 edx)
    (mov @displacement_word r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @base_regs edx) (movzx byte[rdx+rax] edx)
    (movzx word[r15+rdx] ebp)
    (cmp 10 edx)
    (movzx word[r15+22] edx) (cmove edx r9d)
    (cmp 4 eax)
    (mov @displacement r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (and 1 eax) (movzx word[r15+rax*2+12] edx) (add edx ebp)
    (mov @displacement r11d) (jmp r11)))

(fn displacement () (declare (naked) (link-name "displacement"))
  (asm
    (cmp 0x40 ecx)
    (mov @linear_address r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x80 ecx)
    (mov @displacement_word r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp r13d r12d)
    (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movsx byte[r12] edx) (inc r12d) (add edx ebp)
    (mov @linear_address r11d) (jmp r11)))

(fn displacement_word () (declare (naked) (link-name "displacement_word"))
  (asm
    (lea [r12+1] edx) (cmp r13d edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx word[r12] edx) (add 2 r12d) (add edx ebp)
    (mov @linear_address r11d) (jmp r11)))

(fn linear_address () (declare (naked) (link-name "linear_address"))
  (asm
    (mov dword[@segment_override] eax) (test eax eax)
    (movzx word[r15+rax] eax) (cmovne eax r9d)
    (and 65535 ebp) (shl 4 r9d)
    (lea [r9+rbp] eax) (and 0xfffff eax) (add 0x600000 eax)
    (cmp 0x6fffff eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 1 bl)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

; a direct offset uses the accumulator and the opposite direction bit from modrm
(fn direct_offset () (declare (naked) (link-name "direct_offset"))
  (asm
    (mov eax ebx) (xor 2 ebx)
    (mov 6 ecx)
    (mov @operand_address r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edi) (mov r15d esi) (mov 9 r8d)
    (mov @check_direction r11d) (jmp r11)))

(fn select_segment () (declare (naked) (link-name "select_segment"))
  (asm
    (shr 3 eax) (and 3 eax)
    (mov @segment_regs edx) (movzx byte[rdx+rax] eax)
    (mov eax dword[@segment_override])
    (mov @fetch_opcode r11d) (jmp r11)))

(fn immediate_move () (declare (naked) (link-name "immediate_move"))
  (asm
    (test r8d r8d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 9 r8d)
    (mov @operand_immediate r11d) (jmp r11)))

(fn operand_immediate () (declare (naked) (link-name "operand_immediate"))
  (asm
    (cmp r13d r12d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movsx byte[r12] edx) (inc r12d)
    (test 1 bl)
    (mov @alu r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x83 bl)
    (mov @alu r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r13d r12d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov word[r12-1] dx) (inc r12d)
    (mov @alu r11d) (jmp r11)))

(fn alu_pair () (declare (naked) (link-name "alu_pair"))
  (asm
    (mov r8d eax)
    (mov @register_address r11d) (call r11)
    (mov eax esi)
    (cmp 0x84 ebx)
    (mov @logic_pair r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov ebx r8d) (shr 3 r8d)
    (mov @check_direction r11d) (jmp r11)))

(fn logic_pair () (declare (naked) (link-name "logic_pair"))
  (asm
    (mov 8 r8d) (cmp 0x86 ebx)
    (mov @read_source r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x88 ebx)
    (mov @exchange_pair r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 9 r8d)
    (mov @check_direction r11d) (jmp r11)))

(fn exchange_pair () (declare (naked) (link-name "exchange_pair"))
  (asm
    (test 1 bl)
    (mov @exchange_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[rdi] dx) (mov word[rsi] ax)
    (mov dx word[rsi]) (mov ax word[rdi])
    (mov @fetch r11d) (jmp r11)))

(fn exchange_byte () (declare (naked) (link-name "exchange_byte"))
  (asm
    (mov byte[rdi] dl) (mov byte[rsi] al)
    (mov dl byte[rsi]) (mov al byte[rdi])
    (mov @fetch r11d) (jmp r11)))

(fn check_direction () (declare (naked) (link-name "check_direction"))
  (asm
    (mov edi eax) (test 2 bl) (cmovne esi edi) (cmovne eax esi)
    (mov @read_source r11d) (jmp r11)))

(fn read_source () (declare (naked) (link-name "read_source"))
  (asm
    (test 1 bl)
    (mov @read_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[rsi] dx)
    (mov @alu r11d) (jmp r11)))

(fn read_byte () (declare (naked) (link-name "read_byte"))
  (asm
    (mov byte[rsi] dl)
    (mov @alu r11d) (jmp r11)))

(fn alu () (declare (naked) (link-name "alu"))
  (asm
    (cmp 0 r8d)
    (mov @alu_add r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 r8d)
    (mov @alu_or r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 r8d)
    (mov @alu_adc r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 r8d)
    (mov @alu_sbb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 r8d)
    (mov @alu_and r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 r8d)
    (mov @alu_sub r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 r8d)
    (mov @alu_xor r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 r8d)
    (mov @alu_cmp r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 r8d)
    (mov @alu_test r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @alu_mov r11d) (jmp r11)))

(fn alu_add () (declare (naked) (link-name "alu_add"))
  (asm
    (test 1 bl)
    (mov @alu_add_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add dx word[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_add_byte () (declare (naked) (link-name "alu_add_byte"))
  (asm
    (add dl byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_or () (declare (naked) (link-name "alu_or"))
  (asm
    (test 1 bl)
    (mov @alu_or_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or dx word[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_or_byte () (declare (naked) (link-name "alu_or_byte"))
  (asm
    (or dl byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_adc () (declare (naked) (link-name "alu_adc"))
  (asm
    (test 1 bl)
    (mov @alu_adc_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r15+18] eax) (shr 1 eax)
    (adc dx word[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_adc_byte () (declare (naked) (link-name "alu_adc_byte"))
  (asm
    (movzx word[r15+18] eax) (shr 1 eax)
    (adc dl byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_sbb () (declare (naked) (link-name "alu_sbb"))
  (asm
    (test 1 bl)
    (mov @alu_sbb_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r15+18] eax) (shr 1 eax)
    (sbb dx word[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_sbb_byte () (declare (naked) (link-name "alu_sbb_byte"))
  (asm
    (movzx word[r15+18] eax) (shr 1 eax)
    (sbb dl byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_and () (declare (naked) (link-name "alu_and"))
  (asm
    (test 1 bl)
    (mov @alu_and_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and dx word[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_and_byte () (declare (naked) (link-name "alu_and_byte"))
  (asm
    (and dl byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_sub () (declare (naked) (link-name "alu_sub"))
  (asm
    (test 1 bl)
    (mov @alu_sub_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub dx word[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_sub_byte () (declare (naked) (link-name "alu_sub_byte"))
  (asm
    (sub dl byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_xor () (declare (naked) (link-name "alu_xor"))
  (asm
    (test 1 bl)
    (mov @alu_xor_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor dx word[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_xor_byte () (declare (naked) (link-name "alu_xor_byte"))
  (asm
    (xor dl byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_cmp () (declare (naked) (link-name "alu_cmp"))
  (asm
    (test 1 bl)
    (mov @alu_cmp_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dx word[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_cmp_byte () (declare (naked) (link-name "alu_cmp_byte"))
  (asm
    (cmp dl byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_test () (declare (naked) (link-name "alu_test"))
  (asm
    (test 1 bl)
    (mov @alu_test_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test dx word[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_test_byte () (declare (naked) (link-name "alu_test_byte"))
  (asm
    (test dl byte[rdi])
    (mov @save_flags r11d) (jmp r11)))

(fn alu_mov () (declare (naked) (link-name "alu_mov"))
  (asm
    (test 1 bl)
    (mov @alu_mov_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dx word[rdi])
    (mov @fetch r11d) (jmp r11)))

(fn alu_mov_byte () (declare (naked) (link-name "alu_mov_byte"))
  (asm
    (mov dl byte[rdi])
    (mov @fetch r11d) (jmp r11)))

(fn save_flags () (declare (naked) (link-name "save_flags"))
  (asm
    (pushfq) (pop rax)
    (mov @merge_flags r11d) (call r11)
    (mov @fetch r11d) (jmp r11)))

; fold the sixteen conditions into eight predicates and an inversion bit
(fn condition_value () (declare (naked) (link-name "condition_value"))
  (asm
    (movzx word[r15+18] edx)
    (mov eax ebx) (and 14 ebx)
    (cmp 12 ebx)
    (mov @signed_condition r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @condition_masks ecx)
    (movzx word[rcx+rbx] ecx) (and ecx edx)
    (mov @evaluate r11d) (jmp r11)))

(static condition_masks (Array u16 6) (declare (used) (link-name "condition_masks"))
  (arr (2048 1 64 65 128 4)))

(fn signed_condition () (declare (naked) (link-name "signed_condition"))
  (asm
    (mov edx ecx) (shr 4 ecx) (xor edx ecx) (and 128 ecx)
    (and 64 edx) (or ecx edx)
    (cmp 12 ebx) (cmove ecx edx)
    (mov @evaluate r11d) (jmp r11)))

(fn evaluate () (declare (naked) (link-name "evaluate"))
  (asm
    (test edx edx) (setne dl) (xor dl al) (test 1 al) (ret)))

(fn conditional () (declare (naked) (link-name "conditional"))
  (asm
    (mov @condition_value r11d) (call r11)
    (mov @branch_short r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc r12d)
    (mov @fetch r11d) (jmp r11)))

(fn branch_short () (declare (naked) (link-name "branch_short"))
  (asm
    (cmp r13d r12d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movsx byte[r12] eax)
    (lea [r12+rax+1] r12d)
    (mov @wrap_ip r11d) (jmp r11)))

(fn exit_zero () (declare (naked) (link-name "exit_zero"))
  (asm
    (cmp 0 byte[@db_active])
    (mov @db_finished r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor eax eax)
    (mov @end_task r11d) (jmp r11)))

(fn child_registers () (declare (naked) (link-name "child_registers"))
  (asm
    (mov dword[@task_base] edi) (mov byte[rdi+92] dl)
    (mov @drive_present r11d) (call r11)
    (seta al) (neg al) (mov al byte[r15])
    (mov dword[@task_base] edi) (mov byte[rdi+108] dl)
    (mov @drive_present r11d) (call r11)
    (seta al) (neg al) (mov al byte[r15+1])
    (cmp 1 byte[@exec_mode])
    (mov @loaded_child r11d) (mov @fetch r10d) (cmove r11d r10d) (jmp r10)))
