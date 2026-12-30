; Copyright (c) 2026 David Lucius Severus

; a uses the instruction names from u. esi scans the input, r13d is
; the mnemonic index. keep a complete line in scratch until it parses.
(fn db_assemble () (declare (naked) (link-name "db_assemble"))
  (asm
    (mov dword[0x9e8404] eax) (mov @db_print r11d) (call r11) (mov @db_line r11d) (call r11)
    (test eax eax) (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi]) (mov @db_asm_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi ebp) (xor r13d r13d) (mov @db_mn_find r11d) (jmp r11)))

(fn db_asm_done () (declare (naked) (link-name "db_asm_done"))
  (asm
    (mov dword[0x9e8404] eax) (mov eax dword[0x9e8418]) (mov @db_loop r11d) (jmp r11)))

(fn db_mn_find () (declare (naked) (link-name "db_mn_find"))
  (asm
    (mov @db_mn_address r11d) (call r11)
    (xor ecx ecx) (mov @db_mn_compare r11d) (jmp r11)))

(fn db_mn_compare () (declare (naked) (link-name "db_mn_compare"))
  (asm
    (mov byte[rbp+rcx] al) (cmp 6 ecx) (mov @db_mn_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rsi+rcx]) (mov @db_mn_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11)
    (cmp byte[rsi+rcx] al) (mov @db_mn_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc ecx) (mov @db_mn_compare r11d) (jmp r11)))

(fn db_mn_next () (declare (naked) (link-name "db_mn_next"))
  (asm
    (inc r13d) (cmp 91 r13d) (mov @db_mn_find r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov ebp esi) (mov @db_asm_bad r11d) (jmp r11)))

(fn db_asm_bad () (declare (naked) (link-name "db_asm_bad"))
  (asm
    (mov esi ecx) (sub 0x9e7ff6 ecx) (mov @mem_spaces r11d) (call r11)
    (mov @db_error esi) (mov @write r11d) (call r11) (mov @db_assemble r11d) (jmp r11)))

(fn db_mn_end () (declare (naked) (link-name "db_mn_end"))
  (asm
    (cmp 32 al) (mov @db_mn_next r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rbp+rcx] esi) (mov @skip_spaces r11d) (call r11)
    (cmp 75 r13d) (mov @db_asm_kind r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @db_alias_id edi) (movzx byte[rdi+r13-75] r13d) (mov @db_asm_kind r11d) (jmp r11)))

(fn db_asm_kind () (declare (naked) (link-name "db_asm_kind"))
  (asm
    (cmp 40 r13d) (mov @db_asm_fixed r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 15 r13d) (mov @db_asm_list r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 16 r13d) (mov @db_asm_list r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 r13d) (mov @db_asm_reg r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 14 r13d) (mov @db_asm_reg r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 23 r13d) (mov @db_asm_reg r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi ebp) (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 13 r13d) (mov @db_asm_int r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (mov eax edx) (movzx word[0x9e8404] ecx) (sub ecx edx) (sub 2 edx)
    (lea [rdx+128] ecx) (cmp 18 r13d) (mov @db_asm_near r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 17 r13d) (mov @db_asm_jump r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 255 ecx) (mov @db_operand_bad r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 245 eax) (sub r13d eax)
    (mov 227 ebx) (cmp 22 r13d) (cmove ebx eax))
  (asm
    (lea [r13+88] ebx) (cmp 24 r13d) (cmovae ebx eax) (mov @db_asm_two r11d) (jmp r11)))

(fn db_asm_fixed () (declare (naked) (link-name "db_asm_fixed"))
  (asm
    (cmp 0 byte[rsi]) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_fixed edi) (mov byte[rdi+r13-40] al) (mov @db_asm_one r11d) (jmp r11)))

(fn db_asm_list () (declare (naked) (link-name "db_asm_list"))
  (asm
    (lea [r13-14] ebp) (mov @db_list r11d) (call r11)
    (test eax eax) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax r15d) (mov @db_asm_emit r11d) (jmp r11)))

(fn db_asm_int () (declare (naked) (link-name "db_asm_int"))
  (asm
    (cmp 255 eax) (mov @db_operand_bad r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax edx) (mov 204 eax) (cmp 3 edx) (mov @db_asm_one r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc eax) (mov @db_asm_two r11d) (jmp r11)))

(fn db_asm_jump () (declare (naked) (link-name "db_asm_jump"))
  (asm
    (cmp 255 ecx) (mov @db_asm_near r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 235 eax) (mov @db_asm_two r11d) (jmp r11)))

(fn db_asm_near () (declare (naked) (link-name "db_asm_near"))
  (asm
    (mov 250 eax) (sub r13d eax) (dec edx) (mov @db_asm_three r11d) (jmp r11)))

(fn db_operand_bad () (declare (naked) (link-name "db_operand_bad"))
  (asm
    (mov ebp esi) (mov @db_asm_bad r11d) (jmp r11)))

; return 0 through 7 for byte registers, 8 through 15 for words.
(fn db_reg_code () (declare (naked) (link-name "db_reg_code"))
  (asm
    (movzx word[rsi] eax) (and 0xdfdf eax) (mov @db_regs edi)
    (mov 8 ecx) (repne scasw) (mov @db_reg_wide r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_low edi) (mov 8 ecx) (repne scasw) (mov @db_number_fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 7 eax) (sub ecx eax) (ret)))

(fn db_reg_wide () (declare (naked) (link-name "db_reg_wide"))
  (asm
    (mov 15 eax) (sub ecx eax) (ret)))

(fn db_asm_reg () (declare (naked) (link-name "db_asm_reg"))
  (asm
    (xor r8d r8d) (cmp 91 byte[rsi]) (mov @db_asm_memory r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi ebp) (mov @db_reg_code r11d) (call r11)
    (test eax eax) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov eax r12d) (mov eax r14d) (shr 3 r14d) (and 7 r12d)
    (add 2 esi) (mov @db_skip r11d) (call r11))
  (asm
    (mov 1 r8d) (cmp 91 byte[rsi]) (mov @db_asm_memory r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 r13d) (mov @db_asm_pair r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 11 r13d) (mov @db_asm_pair r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0 byte[rsi]) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (lea [r12+r13*8] eax) (test r14d r14d) (mov @db_asm_one r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 10 r13d) (mov @db_operand_bad r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lea [rax+128] edx) (mov 254 eax) (mov @db_asm_two r11d) (jmp r11)))

(fn db_asm_pair () (declare (naked) (link-name "db_asm_pair"))
  (asm
    (mov esi ebp) (mov @db_reg_code r11d) (call r11)
    (test eax eax) (mov @db_asm_immediate r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov eax edx) (shr 3 eax) (cmp r14d eax) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 2 esi) (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (and 7 edx) (lea [r12+rdx*8+192] edx))
  (asm
    (mov @db_binary_opcode r11d) (call r11) (mov @db_asm_two r11d) (jmp r11)))

(fn db_binary_opcode () (declare (naked) (link-name "db_binary_opcode"))
  (asm
    (mov r13d eax) (shl 3 eax)
    (mov 136 ebx) (cmp 12 r13d) (cmove ebx eax)
    (mov 134 ebx) (cmp 14 r13d) (cmove ebx eax)
    (mov 132 ebx) (cmp 23 r13d) (cmove ebx eax)
    (add r14d eax) (ret)))

(fn db_asm_immediate () (declare (naked) (link-name "db_asm_immediate"))
  (asm
    (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r14d r14d) (mov @db_asm_value r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 2 ebp) (cmp 255 eax) (mov @db_operand_bad r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10))
  (asm
    (mov @db_asm_value r11d) (jmp r11)))

(fn db_asm_value () (declare (naked) (link-name "db_asm_value"))
  (asm
    (mov eax edx) (lea [r12+r14*8+176] eax)
    (cmp 12 r13d) (mov @db_asm_width r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 r13d) (mov @db_operand_bad r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lea [r14+r13*8+4] eax) (test r12d r12d) (mov @db_asm_width r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [r12+r13*8+192] eax) (mov al byte[0x9e8101])
    (lea [r14+128] eax) (lea [r14+3] r15d))
  (asm
    (test r14d r14d) (mov @db_asm_group r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 128 edx) (mov @db_asm_group r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 r13d) (mov @db_asm_small r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 r13d) (mov @db_asm_small r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 r13d) (mov @db_asm_group r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov @db_asm_small r11d) (jmp r11)))

(fn db_asm_small () (declare (naked) (link-name "db_asm_small"))
  (asm
    (add 2 eax) (dec r15d) (mov @db_asm_group r11d) (jmp r11)))

(fn db_asm_group () (declare (naked) (link-name "db_asm_group"))
  (asm
    (mov dx word[0x9e8102]) (mov @db_asm_opcode r11d) (jmp r11)))

(fn db_asm_width () (declare (naked) (link-name "db_asm_width"))
  (asm
    (test r14d r14d) (mov @db_asm_two r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_asm_three r11d) (jmp r11)))

(fn db_asm_three () (declare (naked) (link-name "db_asm_three"))
  (asm
    (mov dx word[0x9e8101]) (mov 3 r15d) (mov @db_asm_opcode r11d) (jmp r11)))

(fn db_asm_two () (declare (naked) (link-name "db_asm_two"))
  (asm
    (mov dl byte[0x9e8101]) (mov 2 r15d) (mov @db_asm_opcode r11d) (jmp r11)))

(fn db_asm_one () (declare (naked) (link-name "db_asm_one"))
  (asm
    (mov 1 r15d) (mov @db_asm_opcode r11d) (jmp r11)))

(fn db_asm_opcode () (declare (naked) (link-name "db_asm_opcode"))
  (asm
    (mov al byte[0x9e8100]) (mov @db_asm_emit r11d) (jmp r11)))

(fn db_asm_emit () (declare (naked) (link-name "db_asm_emit"))
  (asm
    (mov dword[0x9e8404] r12d) (xor ecx ecx) (mov @db_asm_byte r11d) (jmp r11)))

(fn db_asm_byte () (declare (naked) (link-name "db_asm_byte"))
  (asm
    (mov r12d eax) (mov @db_pointer r11d) (call r11)
    (mov byte[rcx+0x9e8100] dl) (mov dl byte[rax])
    (inc r12w) (inc ecx) (cmp r15d ecx) (mov @db_asm_byte r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov r12d dword[0x9e8404]) (mov @db_assemble r11d) (jmp r11)))

; for a bracketed operand, r8d gives the direction, r9d the mode and
; r/m field and ebp the optional displacement. scan the eight bases
; in encoding order before attempting a direct address.
(fn db_asm_memory () (declare (naked) (link-name "db_asm_memory"))
  (asm
    (cmp 8 r13d) (mov @db_asm_bracket r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 12 r13d) (mov @db_asm_bracket r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 14 r13d) (mov @db_asm_bracket r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 23 r13d) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_asm_bracket r11d) (jmp r11)))

(fn db_asm_bracket () (declare (naked) (link-name "db_asm_bracket"))
  (asm
    (inc esi) (mov @skip_spaces r11d) (call r11)
    (mov @db_bases edi) (xor r9d r9d) (mov @db_asm_base r11d) (jmp r11)))

(fn db_asm_base () (declare (naked) (link-name "db_asm_base"))
  (asm
    (xor ecx ecx) (mov 2 edx) (mov 5 eax) (cmp 4 r9d) (cmovb eax edx)
    (mov @db_asm_base_char r11d) (jmp r11)))

(fn db_asm_base_char () (declare (naked) (link-name "db_asm_base_char"))
  (asm
    (mov byte[rsi+rcx] al) (mov @uppercase r11d) (call r11)
    (cmp byte[rdi+rcx] al) (mov @db_asm_other_base r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc ecx) (cmp edx ecx) (mov @db_asm_base_char r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (add ecx esi) (mov @skip_spaces r11d) (call r11)
    (xor ebp ebp) (cmp 93 byte[rsi]) (mov @db_asm_disp r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (cmp 6 r9d) (mov @db_asm_close r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 64 r9d) (mov @db_asm_close r11d) (jmp r11)))

(fn db_asm_other_base () (declare (naked) (link-name "db_asm_other_base"))
  (asm
    (add 5 edi) (inc r9d) (cmp 8 r9d) (mov @db_asm_base r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 6 r9d) (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov eax ebp) (mov @db_asm_close r11d) (jmp r11)))

(fn db_asm_disp () (declare (naked) (link-name "db_asm_disp"))
  (asm
    (mov byte[rsi] bl) (cmp 43 bl) (mov @db_asm_plus r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 45 bl) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_asm_plus r11d) (jmp r11)))

(fn db_asm_plus () (declare (naked) (link-name "db_asm_plus"))
  (asm
    (inc esi) (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov eax ebp) (neg eax) (cmp 45 bl) (cmove eax ebp)
    (lea [rbp+128] ecx) (mov 64 eax) (mov 128 edx)
    (cmp 255 ecx) (cmova edx eax) (add eax r9d) (mov @db_asm_close r11d) (jmp r11)))

(fn db_asm_close () (declare (naked) (link-name "db_asm_close"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (cmp 93 byte[rsi]) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @db_skip r11d) (call r11)
    (test r8d r8d) (mov @db_asm_mem_reg r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_reg_code r11d) (call r11)
    (test eax eax) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov eax r14d) (shr 3 r14d) (and 7 eax) (mov eax r12d))
  (asm
    (add 2 esi) (mov @skip_spaces r11d) (call r11) (mov @db_asm_mem_reg r11d) (jmp r11)))

(fn db_asm_mem_reg () (declare (naked) (link-name "db_asm_mem_reg"))
  (asm
    (cmp 0 byte[rsi]) (mov @db_asm_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 12 r13d) (mov @db_asm_mod r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 6 r9d) (mov @db_asm_mod r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r12d r12d) (mov @db_asm_mod r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [r14+162] eax) (add r8d r8d) (sub r8d eax)
    (mov ebp edx) (mov @db_asm_three r11d) (jmp r11)))

(fn db_asm_mod () (declare (naked) (link-name "db_asm_mod"))
  (asm
    (mov @db_binary_opcode r11d) (call r11)
    (cmp 14 r13d) (mov @db_asm_rm r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lea [rax+r8*2] eax) (mov @db_asm_rm r11d) (jmp r11)))

(fn db_asm_rm () (declare (naked) (link-name "db_asm_rm"))
  (asm
    (lea [r9+r12*8] edx) (mov dl byte[0x9e8101]) (mov bp word[0x9e8102])
    (mov r9d r15d) (shr 6 r15d) (add 2 r15d) (mov 4 edx)
    (cmp 6 r9d) (cmove edx r15d) (mov @db_asm_opcode r11d) (jmp r11)))
