; Copyright (c) 2026 David Lucius Severus

; exe2bin reads a page aligned load module and writes its relocated bytes
(static e2b_source (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "e2b_source")))
(static e2b_dest (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "e2b_dest")))
(static e2b_entry (Array u8 32) (declare (section ".data") (mutable) (used) (link-name "e2b_entry")))
(static e2b_digits (Array u8 4) (declare (section ".data") (mutable) (used) (link-name "e2b_digits")))
(static e2b_required (Str 32) (declare (used) (link-name "e2b_required")) "Required parameter missing - ")
(static e2b_missing (Str 32) (declare (used) (link-name "e2b_missing")) "Required parameter missing -  ")
(static e2b_data (Str 24) (declare (used) (link-name "e2b_data")) "Invalid data - ")
(static e2b_path (Str 24) (declare (used) (link-name "e2b_path")) "Path not found - ")
(static e2b_denied (Str 24) (declare (used) (link-name "e2b_denied")) "Access denied  - ")
(static e2b_invalid (Str 32) (declare (used) (link-name "e2b_invalid")) "File cannot be converted\r\n")
(static e2b_full (Str 32) (declare (used) (link-name "e2b_full")) "Insufficient disk space\r\n")
(static e2b_prompt (Str 40) (declare (used) (link-name "e2b_prompt")) "Fix-ups needed - base segment (hex):")

; the original returns zero even after parser and conversion errors
(fn exe2bin_command () (declare (naked) (link-name "exe2bin_command"))
  (asm
    (mov 0 byte[@errorlevel]) (mov 0 byte[@e2b_dest]) (xor ebp ebp)
    (mov dword[@cmd_start] esi) (add 7 esi)
    (mov @e2b_arg r11d) (jmp r11)))

(fn e2b_arg () (declare (naked) (link-name "e2b_arg"))
  (asm
    (mov esi r12d) (mov ebp r13d)
    (mov @skip_spaces r11d) (call r11)
    (lodsb) (test al al)
    (mov @e2b_names r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @e2b_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al)
    (mov @e2b_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @e2b_source edi) (mov @e2b_dest eax) (test ebp ebp) (cmovne eax edi)
    (mov @file_argument r11d) (call r11)
    (test edx edx)
    (mov @e2b_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r8d r8d)
    (mov @e2b_next_arg r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @e2b_data esi) (mov r9d edi)
    (mov @e2b_error r11d) (jmp r11)))

(fn e2b_next_arg () (declare (naked) (link-name "e2b_next_arg"))
  (asm
    (mov 1 edx)
    (mov @file_after r11d) (call r11)
    (mov @e2b_arg r11d) (jmp r11)))

(fn e2b_empty () (declare (naked) (link-name "e2b_empty"))
  (asm
    (mov @e2b_required edx) (test ebp ebp)
    (mov @e2b_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_extra edx) (inc ebp) (cmp 2 ebp)
    (mov @e2b_syntax r11d) (mov @e2b_arg r10d) (cmova r11d r10d) (jmp r10)))

; include whitespace skipped by the current call to the dos parser
(fn e2b_syntax () (declare (naked) (link-name "e2b_syntax"))
  (asm
    (mov 0 byte[rsi]) (mov edx esi) (mov r12d edi)
    (mov @e2b_error r11d) (jmp r11)))

; parser and file errors bypass the redirected output
(fn e2b_error () (declare (naked) (link-name "e2b_error"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov edi esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

; return the final component in esi and its terminator in edi
; only a dot in this component suppresses the default extension
(fn e2b_leaf () (declare (naked) (link-name "e2b_leaf"))
  (asm
    (mov edi esi) (xor edx edx)
    (mov @e2b_scan r11d) (jmp r11)))

(fn e2b_scan () (declare (naked) (link-name "e2b_scan"))
  (asm
    (mov byte[rdi] al) (test al al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc edi) (cmp 92 al)
    (mov @e2b_leaf r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 al)
    (mov @e2b_leaf r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 al) (cmove edi edx)
    (mov @e2b_scan r11d) (jmp r11)))

(fn e2b_names () (declare (naked) (link-name "e2b_names"))
  (asm
    (mov @e2b_missing esi) (mov @e2b_dest edi) (test ebp ebp)
    (mov @e2b_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @e2b_source edi)
    (mov @e2b_leaf r11d) (call r11)
    (mov esi ebp) (test edx edx)
    (mov @e2b_output_name r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x4558452e dword[rdi]) (mov 0 byte[rdi+4])
    (mov @e2b_output_name r11d) (jmp r11)))

; a missing name or a directory inherits the input stem
(fn e2b_output_name () (declare (naked) (link-name "e2b_output_name"))
  (asm
    (mov @e2b_dest edi)
    (mov @e2b_leaf r11d) (call r11)
    (cmp edi esi)
    (mov @e2b_stem r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rdi) (push rdx) (mov @e2b_dest esi) (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (pop rdx) (pop rdi) (test eax eax)
    (mov @e2b_extension r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 al) (stosb)
    (mov @e2b_stem r11d) (jmp r11)))

(fn e2b_stem () (declare (naked) (link-name "e2b_stem"))
  (asm
    (mov ebp esi) (xor edx edx)
    (mov @e2b_copy_stem r11d) (jmp r11)))

(fn e2b_copy_stem () (declare (naked) (link-name "e2b_copy_stem"))
  (asm
    (lodsb) (cmp 46 al)
    (mov @e2b_extension r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb)
    (mov @e2b_copy_stem r11d) (jmp r11)))

(fn e2b_extension () (declare (naked) (link-name "e2b_extension"))
  (asm
    (test edx edx)
    (mov @e2b_open r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x4e49422e dword[rdi]) (mov 0 byte[rdi+4])
    (mov @e2b_open r11d) (jmp r11)))

(fn e2b_open () (declare (naked) (link-name "e2b_open"))
  (asm
    (mov @e2b_source esi)
    (mov @single_name r11d) (call r11)
    (mov @e2b_path esi) (mov @e2b_source edi) (test eax eax)
    (mov @e2b_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11)
    (mov @find_absent esi) (mov @e2b_source edi) (test eax eax)
    (mov @e2b_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @e2b_denied esi) (test 16 byte[r14+11])
    (mov @e2b_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @e2b_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @e2b_load r11d) (jmp r11)))

; clear the copy buffer so short reads cannot expose another command
; the header and the module each have at most 127 pages
(fn e2b_load () (declare (naked) (link-name "e2b_load"))
  (asm
    (mov 0xc00000 edi) (mov 32768 ecx) (xor eax eax) (rep stosd)
    (mov 0xc00000 edi) (movzx word[r14+26] r8d)
    (mov dword[r14+28] r9d) (mov 130048 eax) (cmp eax r9d) (cmova eax r9d)
    (mov @read_block r11d) (call r11)
    (mov 0xc00000 esi) (sub esi edi)
    (cmp 0x5a4d word[rsi])
    (mov @e2b_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+8] ebp) (add 31 ebp) (shr 5 ebp)
    (cmp 128 ebp)
    (mov @e2b_big r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx word[rsi+4] eax) (sub ebp eax) (cmp 128 eax)
    (mov @e2b_big r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (shl 9 ebp) (shl 9 eax)
    (mov @e2b_module r11d) (jmp r11)))

(fn e2b_big () (declare (naked) (link-name "e2b_big"))
  (asm (mov @no_room esi) (mov @message r11d) (jmp r11)))

(fn e2b_bad () (declare (naked) (link-name "e2b_bad"))
  (asm (mov @e2b_invalid esi) (mov @message r11d) (jmp r11)))

; a com image starts at offset 256 and must have no relocations
(fn e2b_module () (declare (naked) (link-name "e2b_module"))
  (asm
    (movzx word[rsi+22] edx) (or dword[rsi+14] edx)
    (mov @e2b_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+2] edx) (lea [rax+rdx-512] ecx)
    (test edx edx) (cmovne ecx eax)
    (movzx word[rsi+6] r14d) (movzx word[rsi+20] edx)
    (test edx edx)
    (mov @e2b_size r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 256 edx)
    (mov @e2b_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @e2b_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @e2b_size r11d) (jmp r11)))

; preserve word arithmetic for the length after stripping the prefix
; the entire table must be present in the header bytes actually read
(fn e2b_size () (declare (naked) (link-name "e2b_size"))
  (asm
    (mov @e2b_entry r15d) (mov r15d r10d) (mov @fat_stamp r11d) (call r11)
    (sub edx eax) (and 65535 eax) (mov eax dword[r15+28])
    (cmp ebp edi) (cmova ebp edi)
    (add esi ebp) (add edx ebp)
    (test r14d r14d)
    (mov @e2b_save r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rsi+24] r13d) (cmp 26 r13d)
    (mov @e2b_bad r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (lea [r13+r14*4] eax) (cmp edi eax)
    (mov @e2b_bad r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (add esi r13d) (xor r12d r12d)
    (mov @e2b_request r11d) (jmp r11)))

; check the second byte before applying each word fixup
(fn e2b_fix () (declare (naked) (link-name "e2b_fix"))
  (asm
    (movzx word[r13+2] eax) (shl 4 eax) (movzx word[r13] edx)
    (add edx eax) (lea [rax+1] edx) (cmp dword[r15+28] edx)
    (mov @e2b_bad r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (add r12w word[rbp+rax])
    (add 4 r13d) (dec r14d)
    (mov @e2b_fix r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @e2b_save r11d) (jmp r11)))

; leave the old destination intact until conversion and allocation succeed
(fn e2b_save () (declare (naked) (link-name "e2b_save"))
  (asm
    (mov @e2b_dest esi)
    (mov @single_name r11d) (call r11)
    (mov @e2b_path esi) (mov @e2b_dest edi) (test eax eax)
    (mov @e2b_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @store_file r11d) (call r11)
    (mov @e2b_full esi) (test eax eax)
    (mov @message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @e2b_denied esi) (mov @e2b_dest edi)
    (mov @e2b_error r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @prompt r11d) (jmp r11)))

; echo the reply through standard output even when input comes from a file
(fn e2b_request () (declare (naked) (link-name "e2b_request"))
  (asm
    (mov @e2b_prompt esi)
    (mov @write r11d) (call r11)
    (mov @e2b_digits edi) (mov 1 r8d)
    (mov @e2b_next r11d) (jmp r11)))

(fn e2b_next () (declare (naked) (link-name "e2b_next"))
  (asm
    (mov dword[@stream_pos] esi) (test esi esi)
    (mov @e2b_wait r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@stream_end] esi)
    (mov @e2b_bad r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (mov esi dword[@stream_pos])
    (mov @e2b_key r11d) (jmp r11)))

(fn e2b_wait () (declare (naked) (link-name "e2b_wait"))
  (asm (mov 8 byte[@filter_wait]) (mov @poll r11d) (jmp r11)))

; skip only the initial line feed and leave room for the carriage return
(fn e2b_key () (declare (naked) (link-name "e2b_key"))
  (asm
    (mov 0 byte[@filter_wait]) (mov r8d ecx) (xor r8d r8d)
    (cmp 3 al)
    (mov @e2b_bad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @e2b_reply r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 27 al)
    (mov @e2b_reset r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @e2b_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 127 al)
    (mov @e2b_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @e2b_append r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @e2b_next r11d) (mov @e2b_lf r10d) (cmovne r11d r10d) (jmp r10)))

(fn e2b_reset () (declare (naked) (link-name "e2b_reset"))
  (asm
    (mov @e2b_digits edi) (mov 92 al)
    (mov @putc r11d) (call r11)
    (mov @e2b_lf r11d) (jmp r11)))

(fn e2b_lf () (declare (naked) (link-name "e2b_lf"))
  (asm
    (mov 0 byte[@cooked_column])
    (mov @newline r11d) (call r11)
    (mov @e2b_next r11d) (jmp r11)))

(fn e2b_erase () (declare (naked) (link-name "e2b_erase"))
  (asm
    (cmp @e2b_digits edi)
    (mov @e2b_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec edi) (dec byte[@cooked_column]) (mov @erase_key esi)
    (mov @write r11d) (call r11)
    (mov @e2b_next r11d) (jmp r11)))

(fn e2b_append () (declare (naked) (link-name "e2b_append"))
  (asm
    (mov @e2b_digits ecx) (add 4 ecx) (cmp ecx edi)
    (mov @e2b_bell r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (stosb) (cmp 9 al)
    (mov @e2b_tab r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @e2b_echo r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (push rax) (mov 94 al) (inc byte[@cooked_column])
    (mov @putc r11d) (call r11)
    (pop rax) (add 64 al)
    (mov @e2b_echo r11d) (jmp r11)))

(fn e2b_tab () (declare (naked) (link-name "e2b_tab"))
  (asm
    (mov 32 al)
    (mov @putc r11d) (call r11)
    (inc byte[@cooked_column]) (test 7 byte[@cooked_column])
    (mov @e2b_tab r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @e2b_next r11d) (jmp r11)))

(fn e2b_bell () (declare (naked) (link-name "e2b_bell"))
  (asm
    (mov 7 al)
    (mov @putc r11d) (call r11)
    (mov @e2b_next r11d) (jmp r11)))

(fn e2b_echo () (declare (naked) (link-name "e2b_echo"))
  (asm
    (inc byte[@cooked_column])
    (mov @putc r11d) (call r11)
    (mov @e2b_next r11d) (jmp r11)))

; retain the valid prefix in r12w when an invalid digit forces a retry
(fn e2b_reply () (declare (naked) (link-name "e2b_reply"))
  (asm
    (mov 0 byte[@cooked_column])
    (mov @putc r11d) (call r11)
    (mov @e2b_digits esi) (cmp edi esi)
    (mov @e2b_request r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @e2b_hex r11d) (jmp r11)))

(fn e2b_hex () (declare (naked) (link-name "e2b_hex"))
  (asm
    (lodsb)
    (mov @uppercase r11d) (call r11)
    (sub 48 al) (cmp 9 al)
    (mov @e2b_digit r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (sub 17 al) (cmp 5 al)
    (mov @e2b_request r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (add 10 al)
    (mov @e2b_digit r11d) (jmp r11)))

(fn e2b_digit () (declare (naked) (link-name "e2b_digit"))
  (asm
    (shl 4 r12w) (or al r12b) (cmp edi esi)
    (mov @e2b_hex r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @e2b_fix r11d) (jmp r11)))
