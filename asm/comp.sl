; Copyright (c) 2026 David Lucius Severus

; each path keeps the spelling used in the heading while its leaf becomes a short name
(static comp_path1 (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "comp_path1")))
(static comp_path2 (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "comp_path2")))
(static comp_mask1 (Array u8 11) (declare (section ".data") (mutable) (used) (link-name "comp_mask1")))
(static comp_mask2 (Array u8 11) (declare (section ".data") (mutable) (used) (link-name "comp_mask2")))
(static comp_line (Array u8 128) (declare (section ".data") (mutable) (used) (link-name "comp_line")))
(static comp_retry u8 (declare (section ".data") (mutable) (used) (link-name "comp_retry")))
(static comp_seen u8 (declare (section ".data") (mutable) (used) (link-name "comp_seen")))
(static comp_first (Str 40) (declare (used) (link-name "comp_first")) "\r\n\r\nEnter primary filename\r\n")
(static comp_second (Str 48) (declare (used) (link-name "comp_second")) "\r\n\r\nEnter 2nd filename or drive id\r\n")
(static comp_more (Str 32) (declare (used) (link-name "comp_more")) "Compare more files (Y/N) ?")
(static comp_and (Str 8) (declare (used) (link-name "comp_and")) " and ")
(static comp_sizes (Str 32) (declare (used) (link-name "comp_sizes")) "Files are different sizes\r\n")
(static comp_ok (Str 24) (declare (used) (link-name "comp_ok")) "Files compare OK\r\n")
(static comp_eof (Str 24) (declare (used) (link-name "comp_eof")) "EOF mark not found\r\n")
(static comp_offset (Str 32) (declare (used) (link-name "comp_offset")) "Compare error at OFFSET ")
(static comp_left (Str 16) (declare (used) (link-name "comp_left")) "File 1 = ")
(static comp_right (Str 16) (declare (used) (link-name "comp_right")) "File 2 = ")
(static comp_ten (Str 40) (declare (used) (link-name "comp_ten")) "10 Mismatches - ending compare\r\n")
(static comp_read_error (Str 32) (declare (used) (link-name "comp_read_error")) "Error reading drive A\r\n")
(static comp_bad_path (Str 24) (declare (used) (link-name "comp_bad_path")) "Invalid path - ")

; ebp counts names and r12 records which prompt supplied this line
(fn comp_command () (declare (naked) (link-name "comp_command"))
  (asm
    (mov 0 byte[@comp_retry]) (mov 0 byte[@cooked_column])
    ; preserve an empty primary position until the supplied drive is checked
    (xor r14d r14d) (cmp 44 byte[rsi]) (sete r14b)
    (xor ebp ebp) (xor r13d r13d) (mov -1 r12d)
    (mov @comp_parse r11d) (jmp r11)))

(fn comp_parse () (declare (naked) (link-name "comp_parse"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (lodsb) (test al al)
    (mov @comp_parsed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @comp_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @comp_path1 edi) (mov @comp_path2 eax) (test ebp ebp) (cmovne eax edi)
    (mov @file_argument r11d) (call r11)
    (test edx edx)
    (mov @comp_refuse r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_after r11d) (call r11)
    (mov @comp_parse r11d) (jmp r11)))

(fn comp_empty () (declare (naked) (link-name "comp_empty"))
  (asm
    (lea [rsi-1] ebx) (mov @file_extra edx) (inc r13d) (cmp 2 r13d)
    (mov @comp_refuse r11d) (mov @comp_parse r10d) (cmova r11d r10d) (jmp r10)))

(fn comp_refuse () (declare (naked) (link-name "comp_refuse"))
  (asm
    (mov 0 byte[rsi]) (mov edx esi)
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov ebx esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @comp_cancel r11d) (jmp r11)))

(fn comp_cancel () (declare (naked) (link-name "comp_cancel"))
  (asm
    (mov 1 byte[@errorlevel])
    (mov @prompt r11d) (jmp r11)))

(fn comp_parsed () (declare (naked) (link-name "comp_parsed"))
  (asm
    (test ebp ebp)
    (mov @comp_ask r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @comp_path1 esi)
    (mov @comp_drive r11d) (call r11)
    (test eax eax)
    (mov @comp_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor edx edx) (test r14d r14d) (cmovne edx ebp)
    (cmp 2 ebp)
    (mov @comp_ask r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r12d r12d)
    (mov @comp_double r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @comp_path2 esi)
    (mov @comp_drive r11d) (call r11)
    (test eax eax)
    (mov @comp_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @comp_files r11d) (jmp r11)))

(fn comp_drive () (declare (naked) (link-name "comp_drive"))
  (asm
    (cmp 58 byte[rsi+1])
    (mov @success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi] al) (mov @drive_letter r11d) (call r11)
    (sete al) (movzx al eax) (ret)))

(fn comp_invalid () (declare (naked) (link-name "comp_invalid"))
  (asm
    (mov @label_drive_error esi)
    (mov @label_diagnostic r11d) (call r11)
    (mov r12d ebp) (test ebp ebp)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @comp_ask r11d) (jmp r11)))

; two names in the first reply reuse the first fcb unless the session restarted
(fn comp_double () (declare (naked) (link-name "comp_double"))
  (asm
    (mov 1 ebp) (cmp 0 byte[@comp_retry])
    (mov @comp_ask r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @comp_path1 esi) (mov @comp_path2 edi) (mov 136 ecx) (rep movsb)
    (mov @comp_files r11d) (jmp r11)))

; prompts bypass output redirection while input echo follows standard output
(fn comp_ask () (declare (naked) (link-name "comp_ask"))
  (asm
    (mov ebp r12d) (mov @comp_first esi) (mov @comp_second eax)
    (test ebp ebp) (cmovne eax esi)
    (mov @label_diagnostic r11d) (call r11)
    (mov @comp_line edi) (mov 1 r13d)
    (mov @comp_read r11d) (jmp r11)))

(fn comp_again () (declare (naked) (link-name "comp_again"))
  (asm
    (mov 2 ebp) (mov @comp_more esi)
    (mov @label_diagnostic r11d) (call r11)
    (mov @comp_read r11d) (jmp r11)))

(fn comp_read () (declare (naked) (link-name "comp_read"))
  (asm
    (mov dword[@stream_pos] esi) (test esi esi)
    (mov @comp_wait r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@stream_end] esi)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (mov esi dword[@stream_pos])
    (mov @comp_key r11d) (jmp r11)))

(fn comp_wait () (declare (naked) (link-name "comp_wait"))
  (asm
    (mov 7 byte[@filter_wait])
    (mov @poll r11d) (jmp r11)))

(fn comp_key () (declare (naked) (link-name "comp_key"))
  (asm
    (mov 0 byte[@filter_wait]) (cmp 3 al)
    (mov @comp_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 ebp)
    (mov @comp_answer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r13d ecx) (xor r13d r13d) (cmp 10 al)
    (mov @comp_lf r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @comp_enter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 27 al)
    (mov @comp_reset r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @comp_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 127 al)
    (mov @comp_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @comp_append r11d) (jmp r11)))

(fn comp_answer () (declare (naked) (link-name "comp_answer"))
  (asm
    (push rax)
    (mov @comp_echo r11d) (call r11)
    (mov @crlf esi)
    (mov @label_diagnostic r11d) (call r11)
    (mov @newline r11d) (call r11)
    (pop rax) (or 32 al) (cmp 110 al)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 121 al)
    (mov @comp_again r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor ebp ebp) (mov 1 byte[@comp_retry])
    (mov @comp_ask r11d) (jmp r11)))

(fn comp_append () (declare (naked) (link-name "comp_append"))
  (asm
    (mov edi ecx) (sub @comp_line ecx) (cmp 126 ecx)
    (mov @comp_bell r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (stosb) (cmp 32 al)
    (mov @comp_print r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 9 al)
    (mov @comp_print r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rax) (mov 94 al)
    (mov @comp_echo r11d) (call r11)
    (pop rax) (add 64 al)
    (mov @comp_print r11d) (jmp r11)))

(fn comp_print () (declare (naked) (link-name "comp_print"))
  (asm
    (mov @comp_echo r11d) (call r11)
    (mov @comp_read r11d) (jmp r11)))

(fn comp_echo () (declare (naked) (link-name "comp_echo"))
  (asm
    (cmp 9 al)
    (mov @comp_tab r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc byte[@cooked_column])
    (mov @putc r11d) (jmp r11)))

(fn comp_tab () (declare (naked) (link-name "comp_tab"))
  (asm
    (mov 32 al)
    (mov @putc r11d) (call r11)
    (inc byte[@cooked_column]) (test 7 byte[@cooked_column])
    (mov @comp_tab r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

(fn comp_enter () (declare (naked) (link-name "comp_enter"))
  (asm
    (mov 0 byte[@cooked_column]) (mov 0 byte[rdi])
    (mov @putc r11d) (call r11)
    (mov @comp_line esi) (mov ebp r13d) (xor r14d r14d)
    (mov @comp_parse r11d) (jmp r11)))

(fn comp_reset () (declare (naked) (link-name "comp_reset"))
  (asm
    (mov @comp_line edi) (mov 92 al)
    (mov @putc r11d) (call r11)
    (xor ecx ecx)
    (mov @comp_lf r11d) (jmp r11)))

(fn comp_lf () (declare (naked) (link-name "comp_lf"))
  (asm
    (test ecx ecx)
    (mov @comp_read r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[@cooked_column])
    (mov @newline r11d) (call r11)
    (mov @comp_read r11d) (jmp r11)))

(fn comp_erase () (declare (naked) (link-name "comp_erase"))
  (asm
    (cmp @comp_line edi)
    (mov @comp_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec edi) (dec byte[@cooked_column]) (mov @erase_key esi)
    (mov @write r11d) (call r11)
    (mov @comp_read r11d) (jmp r11)))

(fn comp_bell () (declare (naked) (link-name "comp_bell"))
  (asm
    (mov 7 al)
    (mov @putc r11d) (call r11)
    (mov @comp_read r11d) (jmp r11)))

; a directory or drive alone supplies all eleven wildcard positions
; return the directory cluster in eax or minus one for a bad path
(fn comp_directory () (declare (naked) (link-name "comp_directory"))
  (asm
    (push rsi) (push rdi) (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (pop rdi) (pop r15) (test eax eax)
    (mov @comp_split r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 63 al) (mov 11 ecx) (rep stosb)
    (mov dword[@parent_dir] eax)
    (cmp 92 byte[rsi-1])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rsi-1])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 word[rsi]) (ret)))

(fn comp_split () (declare (naked) (link-name "comp_split"))
  (asm
    (mov r15d esi) (mov r15d ebx)
    (mov @comp_leaf r11d) (jmp r11)))

(fn comp_leaf () (declare (naked) (link-name "comp_leaf"))
  (asm
    (lodsb) (cmp 92 al) (cmove esi ebx) (cmp 58 al) (cmove esi ebx)
    (test al al)
    (mov @comp_leaf r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ebx esi) (mov edi r13d)
    (mov 32 al) (mov 11 ecx) (rep stosb)
    (mov r13d edi) (mov 8 ecx)
    (mov @comp_field r11d) (call r11)
    (cmp 46 al)
    (mov @comp_parent r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [r13+8] edi) (mov 3 ecx)
    (mov @comp_field r11d) (call r11)
    (mov @comp_parent r11d) (jmp r11)))

; fcb parsing consumes the entire field even when only the first bytes fit
(fn comp_field () (declare (naked) (link-name "comp_field"))
  (asm
    (lodsb) (cmp 32 al)
    (mov @return r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 46 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 42 al)
    (mov @comp_star r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 63 al)
    (mov @comp_store r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rdi) (push rcx)
    (mov @illegal edi) (mov 15 ecx) (repne scasb)
    (pop rcx) (pop rdi)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @comp_store r11d) (jmp r11)))

(fn comp_star () (declare (naked) (link-name "comp_star"))
  (asm
    (mov 63 al) (rep stosb)
    (mov @comp_field r11d) (jmp r11)))

(fn comp_store () (declare (naked) (link-name "comp_store"))
  (asm
    (test ecx ecx)
    (mov @comp_field r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (dec ecx)
    (mov @comp_field r11d) (jmp r11)))

(fn comp_parent () (declare (naked) (link-name "comp_parent"))
  (asm
    ; a live name escapes the deleted marker in the first position
    (movzx byte[r13] eax) (mov 5 edx) (cmp 229 al) (cmove edx eax) (mov al byte[r13])
    (mov 0 byte[rbx]) (mov r15d esi) (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax) (mov -1 eax) (mov dword[@parent_dir] edx) (cmovne edx eax)
    (ret)))

(fn comp_files () (declare (naked) (link-name "comp_files"))
  (asm
    (mov @comp_path1 esi) (mov @comp_mask1 edi)
    (mov @comp_directory r11d) (call r11)
    (mov @comp_bad_path edx) (test eax eax)
    (mov @comp_primary_error r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (push rax) (mov @comp_path2 esi) (mov @comp_mask2 edi)
    (mov @comp_directory r11d) (call r11)
    (mov eax r12d) (pop rax) (mov eax dword[@parent_dir])
    (mov 0 byte[@comp_seen])
    (mov @comp_mask1 esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (mov @lookup r11d) (call r11)
    (mov @comp_entry r11d) (jmp r11)))

; preserve the primary search across each lookup in the second directory
(fn comp_entry () (declare (naked) (link-name "comp_entry"))
  (asm
    (test eax eax)
    (mov @comp_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 22 byte[r14+11])
    (mov @comp_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[@comp_seen])
    (push r12) (push r14)
    (mov dword[@scan_cluster] eax) (push rax)
    (mov dword[@scan_end] eax) (push rax)
    (mov @comp_pair r11d) (call r11)
    (pop rax) (mov eax dword[@scan_end])
    (pop rax) (mov eax dword[@scan_cluster])
    (pop r14) (pop r12)
    (test r12d r12d)
    (mov @comp_again r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @comp_mask1 esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (mov @comp_next r11d) (jmp r11)))

(fn comp_next () (declare (naked) (link-name "comp_next"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @comp_entry r11d) (jmp r11)))

(fn comp_end () (declare (naked) (link-name "comp_end"))
  (asm
    (mov @find_absent edx) (cmp 0 byte[@comp_seen])
    (mov @comp_again r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @comp_primary_error r11d) (jmp r11)))

(fn comp_primary_error () (declare (naked) (link-name "comp_primary_error"))
  (asm
    (mov @comp_path1 r8d) (mov @comp_mask1 r14d) (mov 2 ecx)
    (mov @comp_file_error r11d) (call r11)
    (mov @comp_again r11d) (jmp r11)))

; substitute each question mark from the same column including padding
(fn comp_pair () (declare (naked) (link-name "comp_pair"))
  (asm
    (mov r14d r15d) (mov @comp_mask2 esi) (mov @name edi) (xor ecx ecx)
    (mov @comp_substitute r11d) (jmp r11)))

(fn comp_substitute () (declare (naked) (link-name "comp_substitute"))
  (asm
    (lodsb) (movzx byte[r15+rcx] edx) (cmp 63 al) (cmove edx eax)
    (stosb) (inc ecx) (cmp 11 ecx)
    (mov @comp_substitute r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @comp_heading r11d) (jmp r11)))

(fn comp_heading () (declare (naked) (link-name "comp_heading"))
  (asm
    (mov @newline r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @comp_path1 r8d)
    (mov @comp_name r11d) (call r11)
    (mov @comp_and esi)
    (mov @write r11d) (call r11)
    (mov @comp_path2 r8d) (mov @name r14d)
    (mov @comp_name r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @comp_bad_path edx) (xor ecx ecx) (test r12d r12d)
    (mov @comp_file_error r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov r12d dword[@parent_dir])
    (mov @lookup r11d) (call r11)
    (mov @comp_target r11d) (jmp r11)))

(fn comp_name () (declare (naked) (link-name "comp_name"))
  (asm
    (mov @drive_prefix esi)
    (mov @write r11d) (call r11)
    (mov r8d esi) (lea [r8+2] eax) (cmp 58 byte[r8+1]) (cmove eax esi)
    (mov @write r11d) (call r11)
    (mov @comp_line edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11)
    (mov @comp_line esi)
    (movzx byte[rsi] eax) (mov 229 edx) (cmp 5 al) (cmove edx eax) (mov al byte[rsi])
    (mov @write r11d) (jmp r11)))

(fn comp_target () (declare (naked) (link-name "comp_target"))
  (asm
    (test eax eax)
    (mov @comp_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 22 byte[r14+11])
    (mov @comp_missing r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @comp_sizes esi) (mov dword[r15+28] ebp) (cmp dword[r14+28] ebp)
    (mov @write r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @comp_compare r11d) (jmp r11)))

(fn comp_missing () (declare (naked) (link-name "comp_missing"))
  (asm
    (mov @comp_path2 r8d) (mov @name r14d) (mov 1 ecx) (mov @find_absent edx)
    (mov @comp_file_error r11d) (jmp r11)))

(fn comp_file_error () (declare (naked) (link-name "comp_file_error"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (test ecx ecx)
    (mov @comp_diagnostic r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11)
    (dec ecx)
    (mov @comp_diagnostic r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11)
    (mov @comp_diagnostic r11d) (jmp r11)))

(fn comp_diagnostic () (declare (naked) (link-name "comp_diagnostic"))
  (asm
    (mov edx esi)
    (mov @write r11d) (call r11)
    (mov @comp_name r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (jmp r11)))

; compare the checked chains in place without moving either file cursor.
(fn comp_compare () (declare (naked) (link-name "comp_compare"))
  (asm
    (mov @check_chain r11d) (call r11)
    (mov @comp_read_error esi) (test eax eax)
    (mov @label_diagnostic r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] r13d) (mov r15d r14d)
    (mov @check_chain r11d) (call r11)
    (mov @comp_read_error esi) (test eax eax)
    (mov @label_diagnostic r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] ebx)
    (xor r8d r8d) (xor r12d r12d) (test ebp ebp)
    (mov @comp_no_marker r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @comp_cluster r11d) (jmp r11)))

; ebp holds unread bytes and r12 holds the file offset past this cluster
(fn comp_cluster () (declare (naked) (link-name "comp_cluster"))
  (asm
    (mov ebx eax)
    (mov @cluster_address r11d) (call r11)
    (mov eax esi) (mov r13d eax)
    (mov @cluster_address r11d) (call r11)
    (mov eax edi)
    (mov dword[@unit] ecx) (cmp ecx ebp) (cmovb ebp ecx)
    (sub ecx ebp) (add ecx r12d)
    (mov @comp_scan r11d) (jmp r11)))

(fn comp_scan () (declare (naked) (link-name "comp_scan"))
  (asm
    (repe cmpsb)
    (mov @comp_mismatch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @comp_advance r11d) (jmp r11)))

(fn comp_advance () (declare (naked) (link-name "comp_advance"))
  (asm
    (test ebp ebp)
    (mov @comp_marker r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx eax)
    (mov @fat_read r11d) (call r11)
    (mov eax ebx) (mov r13d eax)
    (mov @fat_read r11d) (call r11)
    (mov eax r13d)
    (mov @comp_cluster r11d) (jmp r11)))

(fn comp_mismatch () (declare (naked) (link-name "comp_mismatch"))
  (asm
    (push rsi) (push rcx) (movzx byte[rsi-1] r9d)
    (mov @comp_offset esi)
    (mov @write r11d) (call r11)
    (mov r12d eax) (sub ecx eax) (dec eax)
    (mov @comp_hex r11d) (call r11)
    (mov @comp_left esi)
    (mov @write r11d) (call r11)
    (mov r9d eax)
    (mov @comp_hex r11d) (call r11)
    (mov @comp_right esi)
    (mov @write r11d) (call r11)
    (movzx byte[rdi-1] eax)
    (mov @comp_hex r11d) (call r11)
    (pop rcx) (pop rsi)
    (inc r8d) (cmp 10 r8d)
    (mov @comp_stop r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @comp_scan r11d) (mov @comp_advance r10d) (cmovne r11d r10d) (jmp r10)))

(fn comp_stop () (declare (naked) (link-name "comp_stop"))
  (asm (mov @comp_ten esi) (mov @write r11d) (jmp r11)))

; the original swaps files after each full buffer and tests only a partial read
(fn comp_marker () (declare (naked) (link-name "comp_marker"))
  (asm
    (mov r12d eax) (xor edx edx) (mov 61440 ecx) (div ecx)
    (test edx edx)
    (mov @comp_no_marker r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 1 eax) (cmovne edi esi) (cmp 26 byte[rsi-1])
    (mov @comp_summary r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @comp_no_marker r11d) (jmp r11)))

(fn comp_no_marker () (declare (naked) (link-name "comp_no_marker"))
  (asm
    (mov @comp_eof esi)
    (mov @write r11d) (call r11)
    (mov @comp_summary r11d) (jmp r11)))

(fn comp_summary () (declare (naked) (link-name "comp_summary"))
  (asm
    (mov @comp_ok esi) (test r8d r8d)
    (mov @write r11d) (mov @return r10d) (cmove r11d r10d) (jmp r10)))

; print at least one hexadecimal digit without leading zeros
(fn comp_hex () (declare (naked) (link-name "comp_hex"))
  (asm
    (mov @newline edx) (push rdx)
    (mov @hex_digits esi) (xor ecx ecx)
    (mov @comp_digit r11d) (jmp r11)))

(fn comp_digit () (declare (naked) (link-name "comp_digit"))
  (asm
    (mov eax edx) (and 15 edx) (movzx byte[rsi+rdx] edx)
    (push rdx) (inc ecx) (shr 4 eax)
    (mov @comp_digit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @digit_write r11d) (jmp r11)))
