; Copyright (c) 2026 David Lucius Severus

; opcodes with no operands begin at mnemonic index 40.
(static db_mn0 (Str 241) (declare (used) (link-name "db_mn0")) "ADD   OR    ADC   SBB   AND   SUB   XOR   CMP   INC   DEC   PUSH  POP   MOV   INT   XCHG  DB    DW    JMP   CALL  LOOP  LOOPZ LOOPNZJCXZ  TEST  JO    JNO   JB    JNB   JZ    JNZ   JBE   JA    JS    JNS   JPE   JPO   JL    JGE   JLE   JG    ")
(static db_mn1 (Str 211) (declare (used) (link-name "db_mn1")) "NOP   RET   RETF  IRET  CLC   STC   CLI   STI   CLD   STD   HLT   PUSHF POPF  SAHF  LAHF  CBW   CWD   CMC   DAA   DAS   AAA   AAS   INTO  WAIT  MOVSB MOVSW CMPSB CMPSW STOSB STOSW LODSB LODSW SCASB SCASW XLAT  ")
(static db_fixed (Array u8 35) (declare (used) (link-name "db_fixed")) (arr (0x90 0xc3 0xcb 0xcf 0xf8 0xf9 0xfa 0xfb 0xfc 0xfd 0xf4 0x9c 0x9d 0x9e 0x9f 0x98 0x99 0xf5 0x27 0x2f 0x37 0x3f 0xce 0x9b 0xa4 0xa5 0xa6 0xa7 0xaa 0xab 0xac 0xad 0xae 0xaf 0xd7)))

(static db_alias (Str 97) (declare (used) (link-name "db_alias")) "JNAE  JC    JAE   JNC   JE    JNE   JNA   JNBE  JP    JNP   JNGE  JNL   JNG   JNLE  LOOPE LOOPNE")
(static db_alias_id (Array u8 16) (declare (used) (link-name "db_alias_id")) (arr (26 26 27 27 28 29 30 31 34 35 36 37 38 39 20 21)))
(static db_bases (Str 41) (declare (used) (link-name "db_bases")) "BX+SIBX+DIBP+SIBP+DISI   DI   BP   BX   ")

; u and the register display share the same 8086 instruction reader.
; r12 is the far address, r15 the byte budget, r14 the instruction
; length and r13 the mnemonic. ebp and ebx hold operand descriptors.
(fn db_disassemble () (declare (naked) (link-name "db_disassemble"))
  (asm
    (mov 0 byte[0x9e845c]) (mov @db_unasm r11d) (call r11)
    (mov r12d dword[0x9e8414]) (mov @db_loop r11d) (jmp r11)))

(fn db_unasm () (declare (naked) (link-name "db_unasm"))
  (asm
    (test r15d r15d) (mov @return r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov @db_decode r11d) (call r11)
    (mov r12d eax) (mov @db_print r11d) (call r11)
    (xor ecx ecx) (mov @db_code_hex r11d) (jmp r11)))

(fn db_code_hex () (declare (naked) (link-name "db_code_hex"))
  (asm
    (mov r12d eax) (add cx ax) (mov @db_get r11d) (call r11) (mov @db_byte r11d) (call r11)
    (inc ecx) (cmp r14d ecx) (mov @db_code_hex r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (neg ecx) (lea [rcx+rcx+14] ecx) (mov @mem_spaces r11d) (call r11)
    (mov @db_mn_address r11d) (call r11)
    (mov 6 ecx) (mov @db_code_name r11d) (jmp r11)))

(fn db_mn_address () (declare (naked) (link-name "db_mn_address"))
  (asm
    (lea [r13+r13*2] edx) (mov @db_mn0 esi) (mov @db_mn1 eax) (sub 240 eax)
    (cmp 40 r13d) (cmovae eax esi)
    (mov @db_alias eax) (sub 450 eax) (cmp 75 r13d) (cmovae eax esi) (lea [rsi+rdx*2] esi) (ret)))

(fn db_code_name () (declare (naked) (link-name "db_code_name"))
  (asm
    (lodsb) (cmp 32 al) (mov @db_operands r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (dec ecx) (mov @db_code_name r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_operands r11d) (jmp r11)))

(fn db_operands () (declare (naked) (link-name "db_operands"))
  (asm
    (mov 9 al) (mov @putc r11d) (call r11)
    (mov 35 ecx) (mov ebp eax) (mov @db_operand r11d) (call r11)
    (test ebx ebx) (mov @db_finish_row r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 44 al) (mov @putc r11d) (call r11)
    (dec ecx) (mov ebx eax) (mov @db_operand r11d) (call r11)
    (mov @db_finish_row r11d) (jmp r11)))

(fn db_finish_row () (declare (naked) (link-name "db_finish_row"))
  (asm
    (mov @mem_spaces r11d) (call r11) (mov @db_memory r11d) (call r11) (mov @newline r11d) (call r11)
    (add r14w r12w) (sub r14d r15d) (mov @db_unasm r11d) (jmp r11)))

(fn db_operand () (declare (naked) (link-name "db_operand"))
  (asm
    (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (shr 16 edx) (and 65535 eax)
    (cmp 7 edx) (mov @db_brackets r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 5 edx) (mov @db_three r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 edx) (mov @db_signed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (sub 2 ecx) (cmp 3 edx) (mov @db_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 edx) (mov @db_four r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_regs edi) (mov @db_low esi) (cmp 2 edx) (cmove esi edi)
    (mov @db_name_pair r11d) (jmp r11)))

(fn db_three () (declare (naked) (link-name "db_three"))
  (asm
    (dec ecx) (mov 51 al) (mov @putc r11d) (jmp r11)))

(fn db_four () (declare (naked) (link-name "db_four"))
  (asm
    (sub 2 ecx) (mov @db_word r11d) (jmp r11)))

(fn db_signed () (declare (naked) (link-name "db_signed"))
  (asm
    (sub 3 ecx) (mov eax edx) (mov 43 al) (cmp 128 edx) (mov @db_sign r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (neg edx) (mov 45 al) (mov @db_sign r11d) (jmp r11)))

(fn db_sign () (declare (naked) (link-name "db_sign"))
  (asm
    (mov @putc r11d) (call r11)
    (mov edx eax) (mov @db_byte r11d) (jmp r11)))

(fn db_decode () (declare (naked) (link-name "db_decode"))
  (asm
    (mov 1 r14d) (xor ebp ebp) (xor ebx ebx)
    (mov r12d eax) (mov @db_get r11d) (call r11)
    (mov eax r8d) (mov @db_fixed edi) (mov 35 ecx) (repne scasb) (mov @db_fixed_code r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r12d eax) (inc ax) (mov @db_get r11d) (call r11)
    (mov eax r9d) (mov r8d eax)
    (cmp 64 eax) (mov @db_alu_low r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10))
  (asm
    (cmp 96 eax) (mov @db_register_op r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 112 eax) (mov @db_unknown r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 128 eax) (mov @db_condition r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 132 eax) (mov @db_group_one r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 140 eax) (mov @db_binary r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10))
  (asm
    (cmp 145 eax) (mov @db_unknown r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 152 eax) (mov @db_exchange r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 160 eax) (mov @db_unknown r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 164 eax) (mov @db_acc_memory r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 176 eax) (mov @db_unknown r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10))
  (asm
    (cmp 192 eax) (mov @db_immediate_move r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 204 eax) (mov @db_int3 r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 205 eax) (mov @db_int r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 224 eax) (mov @db_unknown r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 228 eax) (mov @db_loop_branch r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10))
  (asm
    (cmp 232 eax) (mov @db_near r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 233 eax) (mov @db_near r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 235 eax) (mov @db_short r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 254 eax) (mov @db_byte_inc r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_unknown r11d) (jmp r11)))

(fn db_fixed_code () (declare (naked) (link-name "db_fixed_code"))
  (asm
    (mov 74 r13d) (sub ecx r13d) (ret)))

(fn db_unknown () (declare (naked) (link-name "db_unknown"))
  (asm
    (mov 15 r13d) (mov 1 r14d) (lea [r8+0x30000] ebp) (xor ebx ebx) (ret)))

(fn db_register_op () (declare (naked) (link-name "db_register_op"))
  (asm
    (mov eax r13d) (shr 3 r13d) (and 7 eax)
    (lea [rax+0x10000] ebp) (ret)))

(fn db_exchange () (declare (naked) (link-name "db_exchange"))
  (asm
    (mov 14 r13d) (and 7 eax) (lea [rax+0x10000] ebp)
    (mov 0x10000 ebx) (ret)))

(fn db_int3 () (declare (naked) (link-name "db_int3"))
  (asm
    (mov 13 r13d) (mov 0x50003 ebp) (ret)))

(fn db_int () (declare (naked) (link-name "db_int"))
  (asm
    (mov 2 r14d) (mov 13 r13d) (lea [r9+0x30000] ebp) (ret)))

(fn db_short () (declare (naked) (link-name "db_short"))
  (asm
    (mov 17 r13d) (mov @db_relative r11d) (jmp r11)))

(fn db_loop_branch () (declare (naked) (link-name "db_loop_branch"))
  (asm
    (mov 245 r13d) (sub eax r13d)
    (cmp 227 eax) (mov 22 edx) (cmove edx r13d) (mov @db_relative r11d) (jmp r11)))

(fn db_condition () (declare (naked) (link-name "db_condition"))
  (asm
    (lea [rax-88] r13d) (mov @db_relative r11d) (jmp r11)))

(fn db_relative () (declare (naked) (link-name "db_relative"))
  (asm
    (mov 2 r14d) (movsx r9b eax) (lea [r12+rax+2] ebp)
    (and 65535 ebp) (or 0x40000 ebp) (ret)))

(fn db_near () (declare (naked) (link-name "db_near"))
  (asm
    (mov 250 r13d) (sub eax r13d) (mov 3 r14d)
    (mov r12d eax) (add 2 ax) (mov @db_get r11d) (call r11)
    (shl 8 eax) (add r9d eax) (lea [r12+rax+3] ebp)
    (and 65535 ebp) (or 0x40000 ebp) (ret)))

(fn db_immediate_move () (declare (naked) (link-name "db_immediate_move"))
  (asm
    (mov 12 r13d) (mov eax ebp) (and 7 ebp)
    (shr 3 eax) (mov @db_register_immediate r11d) (jmp r11)))

(fn db_alu_low () (declare (naked) (link-name "db_alu_low"))
  (asm
    (mov eax edx) (and 7 edx)
    (cmp 4 edx) (mov @db_binary r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 6 edx) (mov @db_unknown r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov eax r13d) (shr 3 r13d) (mov @db_register_immediate r11d) (jmp r11)))

(fn db_register_immediate () (declare (naked) (link-name "db_register_immediate"))
  (asm
    (mov 2 r14d) (test 1 eax) (mov @db_register_wide r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 0x20000 ebp) (lea [r9+0x30000] ebx) (ret)))

(fn db_register_wide () (declare (naked) (link-name "db_register_wide"))
  (asm
    (or 0x10000 ebp) (mov 3 r14d)
    (mov r12d eax) (add 2 ax) (mov @db_get r11d) (call r11)
    (shl 8 eax) (lea [rax+r9+0x40000] ebx) (ret)))

(fn db_byte_inc () (declare (naked) (link-name "db_byte_inc"))
  (asm
    (cmp 192 r9d) (mov @db_unknown r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 208 r9d) (mov @db_unknown r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 2 r14d) (mov r9d r13d) (shr 3 r13d) (sub 16 r13d)
    (mov r9d ebp) (and 7 ebp) (or 0x20000 ebp) (ret)))

(fn db_binary () (declare (naked) (link-name "db_binary"))
  (asm
    (mov 2 r14d) (mov r9d ebp) (and 7 ebp)
    (mov r9d ebx) (shr 3 ebx) (and 7 ebx)
    (mov 0x10000 ecx) (mov 0x20000 edx) (test 1 eax) (cmove edx ecx)
    (or ecx ebx) (cmp 192 r9d) (mov @db_mode r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (or ecx ebp) (mov @db_mn_binary r11d) (jmp r11)))

(fn db_mn_binary () (declare (naked) (link-name "db_mn_binary"))
  (asm
    (mov r8d eax) (mov eax r13d) (shr 3 r13d)
    (cmp 132 eax) (mov @db_direction r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 23 r13d) (cmp 134 eax) (mov @return r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 14 r13d) (cmp 136 eax) (mov @return r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 12 r13d) (mov @db_direction r11d) (jmp r11)))

(fn db_direction () (declare (naked) (link-name "db_direction"))
  (asm
    (test 2 eax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xchg ebx ebp) (ret)))

(fn db_group_one () (declare (naked) (link-name "db_group_one"))
  (asm
    (cmp 192 r9d) (mov @db_unknown r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov r9d r13d) (shr 3 r13d) (and 7 r13d)
    (mov r9d ebp) (and 7 ebp)
    (mov 0x10000 ecx) (mov 0x20000 edx) (test 1 eax) (cmove edx ecx)
    (or ecx ebp) (mov 3 r14d)
    (mov r12d eax) (add 2 ax) (mov @db_get r11d) (call r11)
    (lea [rax+0x30000] ebx) (lea [rax+0x60000] edx)
    (cmp 131 r8d) (cmove edx ebx))
  (asm
    (cmp 129 r8d) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc r14d) (mov r12d eax) (add 3 ax) (mov @db_get r11d) (call r11)
    (shl 8 eax) (add 65536 eax) (add eax ebx) (ret)))

; the top four operand bits distinguish a direct address (7) from
; the eight effective address forms (8 through 15). the low word
; carries the displacement. r14d determines its printed width.
(fn db_mode () (declare (naked) (link-name "db_mode"))
  (asm
    (mov r9d ecx) (shr 6 ecx) (add ecx r14d)
    (cmp 6 ebp) (mov @db_indexed r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test ecx ecx) (mov @db_indexed r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 4 r14d) (mov 0x70000 ebp) (mov @db_get_disp r11d) (jmp r11)))

(fn db_indexed () (declare (naked) (link-name "db_indexed"))
  (asm
    (add 8 ebp) (shl 16 ebp)
    (test ecx ecx) (mov @db_mn_binary r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_get_disp r11d) (jmp r11)))

(fn db_get_disp () (declare (naked) (link-name "db_get_disp"))
  (asm
    (mov r12d eax) (add 2 ax) (mov @db_get r11d) (call r11)
    (add eax ebp) (cmp 4 r14d) (mov @db_mn_binary r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r12d eax) (add 3 ax) (mov @db_get r11d) (call r11)
    (shl 8 eax) (add eax ebp) (mov @db_mn_binary r11d) (jmp r11)))

(fn db_acc_memory () (declare (naked) (link-name "db_acc_memory"))
  (asm
    (mov 3 r14d) (mov 12 r13d)
    (mov r12d eax) (add 2 ax) (mov @db_get r11d) (call r11)
    (shl 8 eax) (lea [rax+r9+0x70000] ebx)
    (mov 0x10000 ebp) (mov 0x20000 eax) (test 1 r8d) (cmove eax ebp)
    (test 2 r8d) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xchg ebx ebp) (ret)))

(fn db_brackets () (declare (naked) (link-name "db_brackets"))
  (asm
    (mov eax edi) (mov 91 al) (mov @putc r11d) (call r11)
    (sub 2 ecx) (sub 7 edx) (mov @db_direct r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec edx) (mov @db_bases esi) (lea [rdx+rdx*4] edx)
    (add edx esi) (mov 5 edx) (mov @db_base_char r11d) (jmp r11)))

(fn db_base_char () (declare (naked) (link-name "db_base_char"))
  (asm
    (lodsb) (cmp 32 al) (mov @db_base_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (dec ecx) (dec edx) (mov @db_base_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_base_end r11d) (jmp r11)))

(fn db_base_end () (declare (naked) (link-name "db_base_end"))
  (asm
    (cmp 2 r14d) (mov @db_close r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 r14d) (mov @db_index_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 43 al) (mov @putc r11d) (call r11)
    (dec ecx) (mov @db_direct r11d) (jmp r11)))

(fn db_index_byte () (declare (naked) (link-name "db_index_byte"))
  (asm
    (mov edi eax) (mov @db_signed r11d) (call r11) (mov @db_close r11d) (jmp r11)))

(fn db_direct () (declare (naked) (link-name "db_direct"))
  (asm
    (sub 2 ecx) (mov edi eax) (mov @db_four r11d) (call r11) (mov @db_close r11d) (jmp r11)))

(fn db_close () (declare (naked) (link-name "db_close"))
  (asm
    (mov 93 al) (mov @putc r11d) (jmp r11)))

; the register display includes the current value at the effective
; address. bp selects ss. all other bases select ds.
(fn db_memory () (declare (naked) (link-name "db_memory"))
  (asm
    (cmp 0 byte[0x9e845c]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x70000 ebp) (cmovb ebx ebp)
    (cmp 0x70000 ebp) (mov @return r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov ebp ecx) (shr 16 ecx) (and 65535 ebp)
    (mov 8 edx) (cmp 7 ecx) (mov @db_location r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 r14d) (mov @db_add_base r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (shl 24 ebp) (sar 24 ebp) (mov @db_add_base r11d) (jmp r11)))

(fn db_add_base () (declare (naked) (link-name "db_add_base"))
  (asm
    (mov @regs edi) (sub 8 ecx)
    (cmp 4 ecx) (mov @db_single_base r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov ecx eax) (and 1 eax) (add word[rdi+rax*2+12] bp)
    (cmp 2 ecx) (mov @db_use_bx r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @db_use_bp r11d) (jmp r11)))

(fn db_single_base () (declare (naked) (link-name "db_single_base"))
  (asm
    (cmp 6 ecx) (mov @db_use_bp r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 ecx) (mov @db_use_bx r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add word[rdi+rcx*2+4] bp) (mov @db_location r11d) (jmp r11)))

(fn db_use_bx () (declare (naked) (link-name "db_use_bx"))
  (asm
    (add word[rdi+6] bp) (mov @db_location r11d) (jmp r11)))

(fn db_use_bp () (declare (naked) (link-name "db_use_bp"))
  (asm
    (add word[rdi+10] bp) (mov 11 edx) (mov @db_location r11d) (jmp r11)))

(fn db_location () (declare (naked) (link-name "db_location"))
  (asm
    (mov edx eax) (mov @db_register_name r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (mov ebp eax) (mov @db_word r11d) (call r11)
    (mov 61 al) (mov @putc r11d) (call r11)
    (mov @regs edi) (movzx word[rdi+rdx*2] edx)
    (shl 16 edx) (mov bp dx) (mov edx eax) (mov @db_get r11d) (call r11)
    (test 1 r8d) (mov @db_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (mov eax ebx) (inc dx) (mov edx eax) (mov @db_get r11d) (call r11)
    (shl 8 eax) (or ebx eax) (mov @db_word r11d) (jmp r11)))
