; Copyright (c) 2026 David Lucius Severus

; debug.com command loop. ibm and microsoft, dos 4.00.
(static db_error (Str 16) (declare (used) (link-name "db_error")) "^ Error\r\n")
(static db_bad_reg (Str 16) (declare (used) (link-name "db_bad_reg")) "br Error\r\n")
(static db_bad_flag (Str 16) (declare (used) (link-name "db_bad_flag")) "bf Error\r\n")
(static db_dup_flag (Str 16) (declare (used) (link-name "db_dup_flag")) "df Error\r\n")
(static db_no_name (Str 48) (declare (used) (link-name "db_no_name")) "(W)rite error, no destination defined\r\n")
(static db_no_write (Str 48) (declare (used) (link-name "db_no_write")) "EXE and HEX files cannot be written\r\n")
(static db_writing (Str 16) (declare (used) (link-name "db_writing")) "Writing ")
(static db_bytes (Str 16) (declare (used) (link-name "db_bytes")) " bytes\r\n")
(static db_missing (Str 24) (declare (used) (link-name "db_missing")) "File not found\r\n")
(static db_denied (Str 24) (declare (used) (link-name "db_denied")) "Access denied\r\n")
(static db_normal (Str 40) (declare (used) (link-name "db_normal")) "\r\nProgram terminated normally\r\n")
(static db_ems (Str 48) (declare (used) (link-name "db_ems")) "Missing or invalid EMS parameter\r\n")
(static db_regs (Str 32) (declare (used) (link-name "db_regs")) "AXCXDXBXSPBPSIDIDSPCESSSCSIP")
(static db_low (Str 20) (declare (used) (link-name "db_low")) "ALCLDLBLAHCHDHBH")
(static db_order (Array u8 13) (declare (used) (link-name "db_order")) (arr (0 3 1 2 4 5 6 7 8 10 11 12 13)))
(static db_flags (Str 40) (declare (used) (link-name "db_flags")) "NVOVUPDNDIEIPLNGNZZRNAACPOPENCCY")
(static db_masks (Array u16 8) (declare (used) (link-name "db_masks")) (arr (2048 1024 512 128 64 16 4 1)))

; edlin's byte reader also handles pipes and keyboard resumption.
(fn db_line () (declare (naked) (link-name "db_line"))
  (asm
    (mov 0x9e8000 edi) (mov @db_line_next r11d) (jmp r11)))

(fn db_line_next () (declare (naked) (link-name "db_line_next"))
  (asm
    (mov @ed_get r11d) (call r11)
    (test eax eax) (mov @fail r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (cmp 26 al) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al) (mov @db_line_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 13 al) (mov @db_cr r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al) (mov @db_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 127 al) (mov @db_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x9e804f edi) (mov @db_bell r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (stosb) (mov @putc r11d) (call r11) (mov @db_line_next r11d) (jmp r11)))

(fn db_erase () (declare (naked) (link-name "db_erase"))
  (asm
    (cmp 0x9e8000 edi) (mov @db_line_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec edi) (mov @erase_key esi) (mov @write r11d) (call r11) (mov @db_line_next r11d) (jmp r11)))

(fn db_bell () (declare (naked) (link-name "db_bell"))
  (asm
    (mov 7 al) (mov @putc r11d) (call r11) (mov @db_line_next r11d) (jmp r11)))

(fn db_cr () (declare (naked) (link-name "db_cr"))
  (asm
    (mov 0 byte[rdi]) (mov 13 al) (mov @putc r11d) (call r11) (mov @newline r11d) (call r11)
    (mov 0x9e8000 esi) (mov @skip_spaces r11d) (call r11) (mov @success r11d) (jmp r11)))

(fn db_loop () (declare (naked) (link-name "db_loop"))
  (asm
    (mov 45 al) (mov @putc r11d) (call r11) (mov @db_line r11d) (call r11)
    (test eax eax) (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (mov @uppercase r11d) (call r11)
    (test al al) (mov @db_loop r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov al byte[0x9e8400]) (mov @skip_spaces r11d) (call r11)
    (cmp 81 al) (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 72 al) (mov @db_arithmetic r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 82 al) (mov @db_registers r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 78 al) (mov @db_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 76 al) (mov @db_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 87 al) (mov @db_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 65 al) (mov @db_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 69 al) (mov @db_enter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 71 al) (mov @db_run r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 80 al) (mov @db_run r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 84 al) (mov @db_run r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 88 al) (mov @db_expanded r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 67 al) (mov @db_range r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 68 al) (mov @db_range r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 70 al) (mov @db_range r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 77 al) (mov @db_range r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 83 al) (mov @db_range r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 85 al) (mov @db_range r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec esi) (mov @db_bad r11d) (jmp r11)))

(fn db_expanded () (declare (naked) (link-name "db_expanded"))
  (asm
    (mov @db_ems esi) (mov @db_message r11d) (jmp r11)))

(fn db_bad () (declare (naked) (link-name "db_bad"))
  (asm
    (mov esi ecx) (sub 0x9e7fff ecx) (mov @mem_spaces r11d) (call r11)
    (mov @db_error esi) (mov @db_message r11d) (jmp r11)))

(fn db_message () (declare (naked) (link-name "db_message"))
  (asm
    (mov @write r11d) (call r11) (mov @db_loop r11d) (jmp r11)))

(fn db_skip () (declare (naked) (link-name "db_skip"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (cmp 44 byte[rsi]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @skip_spaces r11d) (jmp r11)))

; parse one through four hexadecimal digits. preserve the error cursor.
(fn db_number () (declare (naked) (link-name "db_number"))
  (asm
    (mov @db_skip r11d) (call r11)
    (xor ecx ecx) (xor eax eax) (mov @db_number_next r11d) (jmp r11)))

(fn db_number_next () (declare (naked) (link-name "db_number_next"))
  (asm
    (movzx byte[rsi] edx) (sub 48 edx)
    (cmp 9 edx) (mov @db_digit r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (movzx byte[rsi] edx) (or 32 edx) (sub 97 edx)
    (cmp 5 edx) (mov @db_number_end r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (add 10 edx) (mov @db_digit r11d) (jmp r11)))

(fn db_digit () (declare (naked) (link-name "db_digit"))
  (asm
    (cmp 4 ecx) (mov @db_number_fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shl 4 eax) (or edx eax) (inc ecx) (inc esi) (mov @db_number_next r11d) (jmp r11)))

(fn db_number_end () (declare (naked) (link-name "db_number_end"))
  (asm
    (test ecx ecx) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_number_fail r11d) (jmp r11)))

(fn db_number_fail () (declare (naked) (link-name "db_number_fail"))
  (asm
    (mov -1 eax) (ret)))

; addresses are packed as segment:offset. cf indicates a parse error.
(fn db_data_address () (declare (naked) (link-name "db_data_address"))
  (asm
    (mov @regs eax) (movzx word[rax+16] eax) (mov @db_address r11d) (jmp r11)))

(fn db_code_address () (declare (naked) (link-name "db_code_address"))
  (asm
    (mov @regs eax) (movzx word[rax+24] eax) (mov @db_address r11d) (jmp r11)))

(fn db_address () (declare (naked) (link-name "db_address"))
  (asm
    (mov @db_skip r11d) (call r11)
    (mov eax r8d) (cmp 58 byte[rsi+2]) (mov @db_address_digit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi] eax) (and 0xdfdf eax) (mov @db_regs edi) (add 16 edi)
    (mov 5 ecx) (repne scasw) (mov @db_address_digit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 12 eax) (sub ecx eax) (cmp 9 eax) (mov @db_address_fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @regs edi))
  (asm
    (movzx word[rdi+rax*2] r8d) (add 3 esi) (mov @db_offset r11d) (jmp r11)))

(fn db_address_digit () (declare (naked) (link-name "db_address_digit"))
  (asm
    (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_address_fail r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (cmp 58 byte[rsi]) (mov @db_address_ok r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov eax r8d) (inc esi) (mov @db_offset r11d) (jmp r11)))

(fn db_offset () (declare (naked) (link-name "db_offset"))
  (asm
    (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_address_fail r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov @db_address_ok r11d) (jmp r11)))

(fn db_address_fail () (declare (naked) (link-name "db_address_fail"))
  (asm
    (stc) (ret)))

(fn db_address_ok () (declare (naked) (link-name "db_address_ok"))
  (asm
    (shl 16 r8d) (or r8d eax) (clc) (ret)))

; map only to the 1 mib guest bus. advance offset words independently.
(fn db_pointer () (declare (naked) (link-name "db_pointer"))
  (asm
    (push rdx) (mov eax edx) (shr 16 edx) (shl 4 edx)
    (and 65535 eax) (add edx eax) (and 0xfffff eax) (add 0x600000 eax)
    (pop rdx) (ret)))

(fn db_get () (declare (naked) (link-name "db_get"))
  (asm
    (mov @db_pointer r11d) (call r11)
    (movzx byte[rax] eax) (ret)))

(fn db_word () (declare (naked) (link-name "db_word"))
  (asm
    (push rsi) (push rcx) (push rdx) (push rax)
    (mov eax edx) (mov @hex_word r11d) (call r11)
    (pop rax) (pop rdx) (pop rcx) (pop rsi) (ret)))

(fn db_byte () (declare (naked) (link-name "db_byte"))
  (asm
    (push rsi) (push rcx) (push rdx) (push rax)
    (mov eax edx) (shl 8 edx) (mov @hex_digits esi) (mov 2 ecx) (mov @hex_more r11d) (call r11)
    (pop rax) (pop rdx) (pop rcx) (pop rsi) (ret)))

(fn db_print () (declare (naked) (link-name "db_print"))
  (asm
    (push rax) (shr 16 eax) (mov @db_word r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (pop rax) (mov @db_word r11d) (call r11)
    (mov @db_space r11d) (jmp r11)))

(fn db_two () (declare (naked) (link-name "db_two"))
  (asm
    (mov @db_space r11d) (call r11) (mov @db_space r11d) (jmp r11)))

(fn db_space () (declare (naked) (link-name "db_space"))
  (asm
    (mov 32 al) (mov @putc r11d) (jmp r11)))

(fn db_arithmetic () (declare (naked) (link-name "db_arithmetic"))
  (asm
    (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov eax ebx) (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @db_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ebx edx) (sub eax edx) (add ebx eax))
  (asm
    (mov @db_word r11d) (call r11) (mov @db_two r11d) (call r11)
    (mov edx eax) (mov @db_word r11d) (call r11) (mov @newline r11d) (call r11) (mov @db_loop r11d) (jmp r11)))

; parse an inclusive end or an l count. only d and u have defaults.
(fn db_range () (declare (naked) (link-name "db_range"))
  (asm
    (xor ebp ebp) (mov 128 ecx) (cmp 68 al) (cmove ecx ebp)
    (mov 32 ecx) (cmp 85 al) (cmove ecx ebp)
    (test ebp ebp) (mov @db_explicit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi]) (mov @db_explicit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9e8410] edx) (cmp 85 al) (mov dword[0x9e8414] eax) (cmove eax edx)
    (mov edx dword[0x9e8404]) (mov ebp dword[0x9e8408]) (mov @db_action r11d) (jmp r11)))

(fn db_explicit () (declare (naked) (link-name "db_explicit"))
  (asm
    (cmp 85 byte[0x9e8400]) (mov @db_code_range r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_data_address r11d) (call r11) (mov @db_first r11d) (jmp r11)))

(fn db_code_range () (declare (naked) (link-name "db_code_range"))
  (asm
    (mov @db_code_address r11d) (call r11) (mov @db_first r11d) (jmp r11)))

(fn db_first () (declare (naked) (link-name "db_first"))
  (asm
    (mov @db_bad r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov eax dword[0x9e8404]) (mov @db_skip r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @db_last r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_default r11d) (jmp r11)))

(fn db_default () (declare (naked) (link-name "db_default"))
  (asm
    (test ebp ebp) (mov 128 eax) (cmove eax ebp)
    (movzx word[0x9e8404] edx) (mov 65536 eax) (sub edx eax)
    (cmp ebp eax) (cmova ebp eax) (mov @db_count r11d) (jmp r11)))

(fn db_last () (declare (naked) (link-name "db_last"))
  (asm
    (cmp 34 byte[rsi]) (mov @db_default r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 39 byte[rsi]) (mov @db_default r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rsi] al) (or 32 al) (cmp 108 al) (mov @db_length r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10))
  (asm
    (movzx word[0x9e8404] edx) (sub edx eax) (mov @db_bad r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (inc eax) (mov @db_count r11d) (jmp r11)))

(fn db_length () (declare (naked) (link-name "db_length"))
  (asm
    (inc esi) (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov 65536 edx) (cmove edx eax) (mov @db_count r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[0x9e8404] edx) (add eax edx) (cmp 65536 edx) (mov @db_bad r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @db_count r11d) (jmp r11)))

(fn db_count () (declare (naked) (link-name "db_count"))
  (asm
    (mov eax dword[0x9e8408]) (mov @skip_spaces r11d) (call r11) (mov @db_action r11d) (jmp r11)))

(fn db_action () (declare (naked) (link-name "db_action"))
  (asm
    (mov dword[0x9e8404] r12d) (mov dword[0x9e8408] r15d)
    (mov byte[0x9e8400] al)
    (cmp 70 al) (mov @db_pattern r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 83 al) (mov @db_pattern r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 67 al) (mov @db_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 77 al) (mov @db_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 0 byte[rsi]) (mov @db_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 85 al) (mov @db_disassemble r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_dump r11d) (jmp r11)))

; four columns for the offset and sixteen for the printable bytes.
(fn db_dump () (declare (naked) (link-name "db_dump"))
  (asm
    (mov r12d r13d) (and 15 r13d) (sub r13d r12d)
    (lea [r13+r15] r14d) (mov 16 ecx) (cmp ecx r14d) (cmova ecx r14d)
    (mov r12d eax) (mov @db_print r11d) (call r11) (mov @db_space r11d) (call r11)
    (xor ebp ebp) (mov @db_dump_hex r11d) (jmp r11)))

(fn db_dump_hex () (declare (naked) (link-name "db_dump_hex"))
  (asm
    (cmp r13d ebp) (mov @db_dump_blank r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp r14d ebp) (mov @db_dump_blank r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lea [r12+rbp] eax) (mov @db_get r11d) (call r11) (mov @db_byte r11d) (call r11)
    (cmp 7 ebp) (mov @db_dump_space r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 8 r14d) (mov @db_dump_space r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10))
  (asm
    (mov 45 al) (mov @putc r11d) (call r11) (mov @db_dump_next r11d) (jmp r11)))

(fn db_dump_blank () (declare (naked) (link-name "db_dump_blank"))
  (asm
    (mov @db_two r11d) (call r11) (mov @db_dump_space r11d) (jmp r11)))

(fn db_dump_space () (declare (naked) (link-name "db_dump_space"))
  (asm
    (mov @db_space r11d) (call r11) (mov @db_dump_next r11d) (jmp r11)))

(fn db_dump_next () (declare (naked) (link-name "db_dump_next"))
  (asm
    (inc ebp) (cmp 16 ebp) (mov @db_dump_hex r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (lea [r13+2] ecx) (mov @mem_spaces r11d) (call r11)
    (mov r13d ebp) (mov @db_dump_ascii r11d) (jmp r11)))

(fn db_dump_ascii () (declare (naked) (link-name "db_dump_ascii"))
  (asm
    (lea [r12+rbp] eax) (mov @db_get r11d) (call r11)
    (lea [rax-32] edx) (cmp 94 edx) (mov 46 ecx) (cmova ecx eax)
    (mov @putc r11d) (call r11)
    (inc ebp) (cmp r14d ebp) (mov @db_dump_ascii r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11)
    (add r13d r15d) (add r14w r12w) (sub r14d r15d) (mov @db_dump r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov r12d dword[0x9e8410]) (mov @db_loop r11d) (jmp r11)))

; list values are hexadecimal or quoted strings. adjacent delimiters
; inside a string quote one literal delimiter. width two is used by dw.
(fn db_list () (declare (naked) (link-name "db_list"))
  (asm
    (mov 0x9e8100 edi) (mov @db_list_next r11d) (jmp r11)))

(fn db_list_next () (declare (naked) (link-name "db_list_next"))
  (asm
    (mov @db_skip r11d) (call r11)
    (mov byte[rsi] al) (test al al) (mov @db_list_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 39 al) (mov @db_quoted r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 34 al) (mov @db_quoted r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rsi+2] r9d) (mov @db_number r11d) (call r11)
    (test eax eax) (mov @db_list_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10))
  (asm
    (cmp 2 ebp) (mov @db_list_word r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r9d esi) (mov @db_list_too_long r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (stosb) (mov @db_list_next r11d) (jmp r11)))

(fn db_list_word () (declare (naked) (link-name "db_list_word"))
  (asm
    (stosw) (mov @db_list_next r11d) (jmp r11)))

(fn db_quoted () (declare (naked) (link-name "db_quoted"))
  (asm
    (mov al bl) (inc esi) (mov @db_string r11d) (jmp r11)))

(fn db_string () (declare (naked) (link-name "db_string"))
  (asm
    (lodsb) (test al al) (mov @db_string_bad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp bl al) (mov @db_string_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp bl byte[rsi]) (mov @db_list_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @db_string_byte r11d) (jmp r11)))

(fn db_string_byte () (declare (naked) (link-name "db_string_byte"))
  (asm
    (stosb) (mov @db_string r11d) (jmp r11)))

(fn db_string_bad () (declare (naked) (link-name "db_string_bad"))
  (asm
    (dec esi) (mov @db_list_bad r11d) (jmp r11)))

(fn db_list_too_long () (declare (naked) (link-name "db_list_too_long"))
  (asm
    (mov r9d esi) (mov @db_list_bad r11d) (jmp r11)))

(fn db_list_bad () (declare (naked) (link-name "db_list_bad"))
  (asm
    (xor eax eax) (ret)))

(fn db_list_end () (declare (naked) (link-name "db_list_end"))
  (asm
    (mov edi eax) (sub 0x9e8100 eax) (ret)))

(fn db_enter () (declare (naked) (link-name "db_enter"))
  (asm
    (mov @db_data_address r11d) (call r11) (mov @db_bad r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov eax r12d) (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @db_pattern r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_edit_row r11d) (jmp r11)))

(fn db_edit_row () (declare (naked) (link-name "db_edit_row"))
  (asm
    (mov r12d eax) (mov @db_print r11d) (call r11) (mov @db_space r11d) (call r11)
    (mov @db_edit r11d) (jmp r11)))

(fn db_edit () (declare (naked) (link-name "db_edit"))
  (asm
    (mov r12d eax) (mov @db_get r11d) (call r11) (mov @db_byte r11d) (call r11)
    (mov 46 al) (mov @putc r11d) (call r11)
    (xor r14d r14d) (xor r15d r15d) (mov @db_edit_next r11d) (jmp r11)))

(fn db_edit_next () (declare (naked) (link-name "db_edit_next"))
  (asm
    (mov @ed_get r11d) (call r11)
    (test eax eax) (mov @filter_success r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (cmp 3 eax) (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 eax) (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 127 eax) (mov @db_edit_rub r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 8 eax) (mov @db_edit_back r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 r14d) (mov @db_edit_end r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx al edx) (sub 48 edx) (cmp 9 edx) (mov @db_edit_digit r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (movzx al edx) (or 32 edx) (sub 97 edx) (cmp 5 edx) (mov @db_edit_end r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10))
  (asm
    (add 10 edx) (mov @db_edit_digit r11d) (jmp r11)))

(fn db_edit_digit () (declare (naked) (link-name "db_edit_digit"))
  (asm
    (mov @putc r11d) (call r11)
    (shl 4 r15d) (or edx r15d) (inc r14d) (mov @db_edit_next r11d) (jmp r11)))

(fn db_edit_rub () (declare (naked) (link-name "db_edit_rub"))
  (asm
    (mov @putc r11d) (call r11)
    (mov 8 al) (mov @db_edit_back r11d) (jmp r11)))

(fn db_edit_back () (declare (naked) (link-name "db_edit_back"))
  (asm
    (mov @putc r11d) (call r11)
    (test r14d r14d) (mov @db_edit_dot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_space r11d) (call r11)
    (mov 8 al) (mov @putc r11d) (call r11)
    (dec r14d) (shr 4 r15d) (mov @db_edit_next r11d) (jmp r11)))

(fn db_edit_dot () (declare (naked) (link-name "db_edit_dot"))
  (asm
    (mov 46 al) (mov @putc r11d) (call r11) (mov @db_edit_next r11d) (jmp r11)))

(fn db_edit_end () (declare (naked) (link-name "db_edit_end"))
  (asm
    (cmp 32 al) (mov @db_edit_store r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 45 al) (mov @db_edit_store r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al) (mov @db_edit_store r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (mov @erase_key esi) (mov @write r11d) (call r11) (mov @db_edit_next r11d) (jmp r11)))

(fn db_edit_store () (declare (naked) (link-name "db_edit_store"))
  (asm
    (mov eax ebx) (test r14d r14d) (mov @db_edit_after r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r12d eax) (mov @db_pointer r11d) (call r11)
    (mov r15b byte[rax]) (mov @db_edit_after r11d) (jmp r11)))

(fn db_edit_after () (declare (naked) (link-name "db_edit_after"))
  (asm
    (cmp 45 ebx) (mov @db_edit_previous r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 ebx) (mov @db_edit_cr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 5 ecx) (sub r14d ecx) (mov @mem_spaces r11d) (call r11)
    (inc r12w) (test 7 r12w) (mov @db_edit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11) (mov @db_edit_row r11d) (jmp r11)))

(fn db_edit_previous () (declare (naked) (link-name "db_edit_previous"))
  (asm
    (mov 45 al) (mov @putc r11d) (call r11) (mov @newline r11d) (call r11)
    (dec r12w) (mov @db_edit_row r11d) (jmp r11)))

(fn db_edit_cr () (declare (naked) (link-name "db_edit_cr"))
  (asm
    (mov 13 al) (mov @putc r11d) (call r11) (mov @newline r11d) (call r11) (mov @db_loop r11d) (jmp r11)))

(fn db_pattern () (declare (naked) (link-name "db_pattern"))
  (asm
    (mov 1 ebp) (mov @db_list r11d) (call r11)
    (test eax eax) (mov @db_bad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax r14d)
    (cmp 83 byte[0x9e8400]) (mov @db_search r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 69 byte[0x9e8400]) (cmove r14d r15d)
    (mov @db_fill r11d) (jmp r11)))

(fn db_fill () (declare (naked) (link-name "db_fill"))
  (asm
    (xor ecx ecx) (mov @db_fill_next r11d) (jmp r11)))

(fn db_fill_next () (declare (naked) (link-name "db_fill_next"))
  (asm
    (mov r12d eax) (mov @db_pointer r11d) (call r11)
    (mov byte[rcx+0x9e8100] dl) (mov dl byte[rax])
    (inc r12w) (inc ecx) (dec r15d) (mov @db_loop r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r14d ecx) (mov @db_fill_next r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @db_fill r11d) (jmp r11)))

(fn db_search () (declare (naked) (link-name "db_search"))
  (asm
    (cmp r14d r15d) (mov @db_loop r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (xor ecx ecx) (mov @db_match r11d) (jmp r11)))

(fn db_match () (declare (naked) (link-name "db_match"))
  (asm
    (mov r12d eax) (add cx ax) (mov @db_get r11d) (call r11)
    (cmp byte[rcx+0x9e8100] al) (mov @db_search_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc ecx) (cmp r14d ecx) (mov @db_match r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov r12d eax) (mov @db_print r11d) (call r11) (mov @newline r11d) (call r11)
    (mov @db_search_next r11d) (jmp r11)))

(fn db_search_next () (declare (naked) (link-name "db_search_next"))
  (asm
    (inc r12w) (dec r15d) (mov @db_search r11d) (jmp r11)))

; a complete source snapshot gives m memmove semantics for overlapping
; aliases and for guest bus or offset wrap. c leaves both ranges intact.
(fn db_copy () (declare (naked) (link-name "db_copy"))
  (asm
    (mov @db_data_address r11d) (call r11) (mov @db_bad r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov eax r13d) (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @db_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 67 byte[0x9e8400]) (mov @db_compare r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_snapshot r11d) (call r11)
    (mov r13d r12d) (mov @db_restore r11d) (call r11) (mov @db_loop r11d) (jmp r11)))

(fn db_snapshot () (declare (naked) (link-name "db_snapshot"))
  (asm
    (xor ecx ecx) (mov r12d edx) (mov @db_snapshot_next r11d) (jmp r11)))

(fn db_snapshot_next () (declare (naked) (link-name "db_snapshot_next"))
  (asm
    (cmp r15d ecx) (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov edx eax) (mov @db_get r11d) (call r11)
    (mov al byte[rcx+0xa00000]) (inc ecx) (inc dx) (mov @db_snapshot_next r11d) (jmp r11)))

(fn db_restore () (declare (naked) (link-name "db_restore"))
  (asm
    (xor ecx ecx) (mov r12d edx) (mov @db_restore_next r11d) (jmp r11)))

(fn db_restore_next () (declare (naked) (link-name "db_restore_next"))
  (asm
    (cmp r15d ecx) (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov edx eax) (mov @db_pointer r11d) (call r11)
    (mov byte[rcx+0xa00000] bl) (mov bl byte[rax]) (inc ecx) (inc dx) (mov @db_restore_next r11d) (jmp r11)))

(fn db_compare () (declare (naked) (link-name "db_compare"))
  (asm
    (mov r12d eax) (mov @db_get r11d) (call r11)
    (mov eax ebp) (mov r13d eax) (mov @db_get r11d) (call r11)
    (cmp eax ebp) (mov @db_compare_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax r14d) (mov r12d eax) (mov @db_print r11d) (call r11) (mov @db_space r11d) (call r11)
    (mov ebp eax) (mov @db_byte r11d) (call r11) (mov @db_two r11d) (call r11))
  (asm
    (mov r14d eax) (mov @db_byte r11d) (call r11) (mov @db_two r11d) (call r11)
    (mov r13d eax) (shr 16 eax) (mov @db_word r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (mov r13d eax) (mov @db_word r11d) (call r11) (mov @newline r11d) (call r11)
    (mov @db_compare_next r11d) (jmp r11)))

(fn db_compare_next () (declare (naked) (link-name "db_compare_next"))
  (asm
    (inc r12w) (inc r13w) (dec r15d) (mov @db_compare r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_loop r11d) (jmp r11)))

; n saves a name independently of the input and output redirects.
(fn db_name () (declare (naked) (link-name "db_name"))
  (asm
    (mov @db_filename r11d) (call r11) (mov @db_loop r11d) (jmp r11)))

(fn db_filename () (declare (naked) (link-name "db_filename"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (mov 0x9e8200 edi) (mov 0 dword[0x9e8424]) (mov @db_filename_next r11d) (jmp r11)))

(fn db_filename_next () (declare (naked) (link-name "db_filename_next"))
  (asm
    (lodsb) (cmp 32 al) (mov @db_filename_end r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 44 al) (mov @db_filename_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11)
    (stosb) (mov @db_filename_next r11d) (jmp r11)))

(fn db_filename_end () (declare (naked) (link-name "db_filename_end"))
  (asm
    (mov 0 byte[rdi]) (cmp 0x9e8204 edi) (mov @return r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[rdi-4] eax) (mov eax dword[0x9e8424]) (ret)))

(fn db_file () (declare (naked) (link-name "db_file"))
  (asm
    (cmp 0 byte[rsi]) (mov @db_file_default r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_code_address r11d) (call r11) (mov @db_bad r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @db_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @db_file_at r11d) (jmp r11)))

(fn db_file_default () (declare (naked) (link-name "db_file_default"))
  (asm
    (mov @regs eax) (movzx word[rax+24] eax) (shl 16 eax) (add 256 eax)
    (cmp 65 byte[0x9e8400]) (mov dword[0x9e8418] edx) (cmove edx eax)
    (mov @db_file_at r11d) (jmp r11)))

(fn db_file_at () (declare (naked) (link-name "db_file_at"))
  (asm
    (mov eax dword[0x9e8404])
    (cmp 65 byte[0x9e8400]) (mov @db_assemble r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 87 byte[0x9e8400]) (mov @db_save r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_load r11d) (jmp r11)))

; TODO: handle exe relocation and intel hex records in the l command.
; the current loader copies the file bytes directly into guest memory.
(fn db_load () (declare (naked) (link-name "db_load"))
  (asm
    (mov 0x9e8200 esi) (mov @source_file r11d) (call r11)
    (test eax eax) (mov @db_missing_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xff00 dword[r14+28]) (mov @db_missing_file r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0xa00000 edi) (mov @read_file r11d) (call r11)
    (mov edi r15d) (sub 0xa00000 r15d)
    (mov dword[0x9e8404] r12d) (mov @db_restore r11d) (call r11)
    (mov @regs edi) (mov r15w word[rdi+2]) (mov 0 word[rdi+6]))
  (asm
    (cmp 0x4d4f432e dword[0x9e8424]) (mov @db_loop r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 dword[0x9e841c]) (mov 65534 word[rdi+8]) (mov 256 dword[0x9e8420])
    (mov @db_loop r11d) (jmp r11)))

(fn db_missing_file () (declare (naked) (link-name "db_missing_file"))
  (asm
    (cmp 0x4d4f432e dword[0x9e8424]) (mov @db_missing_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11) (mov @db_missing_message r11d) (jmp r11)))

(fn db_missing_message () (declare (naked) (link-name "db_missing_message"))
  (asm
    (mov @db_missing esi) (mov @db_stderr r11d) (jmp r11)))

(fn db_stderr () (declare (naked) (link-name "db_stderr"))
  (asm
    (mov @filter_detach r11d) (call r11) (mov @write r11d) (call r11) (mov @filter_attach r11d) (call r11) (mov @db_loop r11d) (jmp r11)))

(fn db_save () (declare (naked) (link-name "db_save"))
  (asm
    (mov @db_no_name esi) (cmp 0 byte[0x9e8200]) (mov @db_message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_no_write esi)
    (cmp 0x4558452e dword[0x9e8424]) (mov @db_message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5845482e dword[0x9e8424]) (mov @db_message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @regs edi) (cmp 0 word[rdi+6]) (mov @db_access r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rdi+2] r15d) (mov dword[0x9e8404] r12d))
  (asm
    (mov @db_snapshot r11d) (call r11)
    (mov r15d dword[0x9e851c]) (mov 0x9e8200 esi) (mov @single_name r11d) (call r11)
    (test eax eax) (mov @db_access r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9e8500 r15d) (mov r15d r10d) (mov @fat_stamp r11d) (call r11)
    (mov 0xa00000 ebp) (mov @store_file r11d) (call r11)
    (test eax eax) (mov @db_access r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov @db_writing esi) (mov @write r11d) (call r11))
  (asm
    (mov dword[0x9e851c] eax) (mov @db_word r11d) (call r11)
    (mov @db_bytes esi) (mov @db_message r11d) (jmp r11)))

(fn db_access () (declare (naked) (link-name "db_access"))
  (asm
    (mov @db_denied esi) (mov @db_message r11d) (jmp r11)))
