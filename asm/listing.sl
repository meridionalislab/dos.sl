; Copyright (c) 2026 David Lucius Severus

; command/tcmd1a.asm. the path position and the two independent
; options are scanned before the volume heading is written. bit 3
; limits the operand to a drive for vol. bit 4 selects del or erase.
; bit 5 selects type, which requires one operand and has no switches.
; bit 6 selects ren, which fills both positions before qualification.
(static listing_flags u8 (declare (section ".data") (mutable) (used) (link-name "listing_flags")))
(static listing_rows u8 (declare (section ".data") (mutable) (used) (link-name "listing_rows")))
(static listing_leaf u32 (declare (section ".data") (mutable) (used) (link-name "listing_leaf")))
(static listing_sep (Array u8 5) (declare (used) (link-name "listing_sep")) (arr (9 32 44 47 0)))

(fn vol () (declare (naked) (link-name "vol"))
  (asm
    (mov 8 byte[@listing_flags]) (mov @listing_tail r11d) (jmp r11)))

(fn do_dir () (declare (naked) (link-name "dir"))
  (asm
    (mov 0 byte[@listing_flags]) (mov @listing_tail r11d) (jmp r11)))

(fn listing_tail () (declare (naked) (link-name "listing_tail"))
  (asm
    (mov dword[@cmd_start] esi) (add 3 esi) (mov @listing_init r11d) (jmp r11)))

(fn listing_init () (declare (naked) (link-name "listing_init"))
  (asm
    (mov 0 word[@dir_raw])
    (mov 23 byte[@listing_rows])
    (mov 1 r13d) (xor ebp ebp) (test 64 byte[@listing_flags]) (cmovne ebp r13d)
    (mov @listing_parse r11d) (jmp r11)))

(fn listing_parse () (declare (naked) (link-name "listing_parse"))
  (asm
    (mov esi r14d) (mov @parser_skip r11d) (call r11)
    (lodsb) (test al al) (mov @listing_begin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al) (mov @listing_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al) (mov @listing_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rsi]) (mov @listing_name r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 64 byte[@listing_flags]) (mov @listing_drive_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 r13d) (mov @listing_drive_check r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11) (mov @ren_parameter edx) (cmp 66 al) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @listing_drive_check r11d) (jmp r11)))

(fn listing_drive_check () (declare (naked) (link-name "listing_drive_check"))
  (asm
    (mov @drive_letter r11d) (call r11)
    (mov @invalid_drive edx) (mov @dir_simple r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @listing_name r11d) (jmp r11)))

(fn listing_name () (declare (naked) (link-name "listing_name"))
  (asm
    (mov @dir_raw edi) (mov @ren_new ecx)
    (test 64 byte[@listing_flags]) (mov @listing_argument r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 r13d) (cmove ecx edi) (mov @listing_argument r11d) (jmp r11)))

(fn listing_argument () (declare (naked) (link-name "listing_argument"))
  (asm
    (mov @file_argument r11d) (call r11)
    (test edx edx) (mov @dir_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r9d edi) (mov @file_format edx)
    (cmp 91 byte[rdi]) (mov @dir_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 93 byte[rdi]) (mov @dir_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 64 byte[@listing_flags]) (mov @ren_argument r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 8 byte[@listing_flags]) (mov @listing_after r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 word[rdi+1]) (mov @dir_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @listing_after r11d) (jmp r11)))

(fn listing_empty () (declare (naked) (link-name "listing_empty"))
  (asm
    (test 112 byte[@listing_flags]) (mov @del_required r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 r13d) (mov @listing_parse r11d) (jmp r11)))

(fn listing_switch () (declare (naked) (link-name "listing_switch"))
  (asm
    (mov esi ebx) (mov @listing_token r11d) (jmp r11)))

(fn listing_token () (declare (naked) (link-name "listing_token"))
  (asm
    (lodsb) (mov @listing_sep edi) (mov 5 ecx) (repne scasb) (mov @listing_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (mov @file_switch edx) (cmp esi ebx) (mov @dir_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 104 byte[@listing_flags]) (mov @dir_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rbx] al) (or 32 al)
    (xor ecx ecx) (mov 1 edi) (cmp 119 al) (cmove edi ecx)
    (mov 2 edi) (cmp 112 al) (cmove edi ecx)
    (mov ecx edi) (and 2 edi) (test 16 byte[@listing_flags]) (cmovne edi ecx)
    (test ecx ecx) (mov @dir_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_format edi) (cmp 58 byte[rbx+1]) (cmove edi edx)
    (inc ebx) (cmp esi ebx) (mov @dir_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_extra edx) (test cl byte[@listing_flags]) (mov @dir_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or cl byte[@listing_flags])
    (cmp 44 byte[rsi]) (mov 2 edx) (cmove edx r13d)
    (mov @listing_after r11d) (jmp r11)))

(fn listing_after () (declare (naked) (link-name "listing_after"))
  (asm
    (xor edx edx) (mov @file_after r11d) (call r11) (mov @listing_parse r11d) (jmp r11)))

; locate the last component independently of any dots in its parents.
(fn listing_begin () (declare (naked) (link-name "listing_begin"))
  (asm
    (test 64 byte[@listing_flags]) (mov @ren_begin r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 32 byte[@listing_flags]) (mov @type_begin r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[@listing_flags]) (mov @del_begin r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_raw esi) (mov @listing_letter r11d) (call r11) (sub 64 eax) (mov @volume_drive r11d) (call r11) (mov @volume r11d) (call r11)
    (test 8 byte[@listing_flags]) (mov @prompt r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @listing_path r11d) (jmp r11)))

(fn listing_path () (declare (naked) (link-name "listing_path"))
  (asm
    (mov @dir_raw esi) (cmp 58 byte[rsi+1]) (lea [rsi+2] eax) (cmove eax esi)
    (mov esi ebx) (mov esi edi) (mov @listing_part r11d) (jmp r11)))

(fn listing_part () (declare (naked) (link-name "listing_part"))
  (asm
    (lodsb) (test al al) (mov @listing_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al) (cmove esi edi) (mov @listing_part r11d) (jmp r11)))

(fn listing_end () (declare (naked) (link-name "listing_end"))
  (asm
    (dec esi) (mov edi dword[@listing_leaf])
    (test 64 byte[@listing_flags]) (mov @ren_resolve r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[@listing_flags]) (mov @listing_whole r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rbx+1] eax) (cmp eax esi) (mov @listing_whole r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 92 byte[rsi-1]) (mov @listing_trailing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x2e2e word[rbx]) (mov @listing_whole r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[@listing_drive] eax) (sub 64 eax) (mov @drive_row r11d) (call r11)
    (mov dword[rax+4] edx) (cmp dword[rax+8] edx) (mov @listing_whole r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[rbx+2]) (mov @listing_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @input_path_error edx) (cmp 92 byte[rbx+2]) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @listing_whole r11d) (jmp r11)))

(fn listing_trailing () (declare (naked) (link-name "listing_trailing"))
  (asm
    (mov @dir_raw esi) (mov 2 r12d) (mov @parse_name r11d) (call r11)
    (test eax eax) (mov @listing_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@path_drive] eax) (mov dword[rax+4] edx)
    (cmp dword[@parent_dir] edx) (mov @listing_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_all r11d) (jmp r11)))

(fn listing_whole () (declare (naked) (link-name "listing_whole"))
  (asm
    (mov @dir_raw esi) (mov 2 r12d) (mov @parse_name r11d) (call r11)
    (test eax eax) (mov @dir_all r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@listing_leaf] esi)
    (cmp 0x2e2e2e dword[rsi]) (mov @listing_dots r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 byte[rsi]) (mov @listing_nothing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @listing_dot r11d) (jmp r11)))

(fn listing_dots () (declare (naked) (link-name "listing_dots"))
  (asm
    (mov 0x2e2a dword[rsi]) (mov @listing_dot r11d) (jmp r11)))

(fn listing_dot () (declare (naked) (link-name "listing_dot"))
  (asm
    (lodsb) (test al al) (mov @listing_any_ext r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 al) (mov @listing_dot r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 46 byte[rsi]) (mov @listing_spec r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[rsi]) (mov @listing_spec r11d) (jmp r11)))

(fn listing_any_ext () (declare (naked) (link-name "listing_any_ext"))
  (asm
    (test 16 byte[@listing_flags]) (mov @listing_spec r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x2a2e word[rsi-1]) (mov 0 byte[rsi+1]) (mov @listing_spec r11d) (jmp r11)))

(fn listing_spec () (declare (naked) (link-name "listing_spec"))
  (asm
    (mov @dir_raw esi) (mov 1 r12d) (mov @parse_name r11d) (call r11)
    (test eax eax) (mov @dir_start r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@listing_leaf] edi) (mov @dir_raw esi)
    (cmp esi edi) (mov @listing_nothing r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 92 byte[rdi-1]) (mov @listing_nothing r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[rdi-1]) (mov @single_name r11d) (call r11)
    (mov @input_path_error edx) (test eax eax) (mov @listing_parent_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11) (mov @input_path_error edx) (test eax eax) (mov @listing_parent_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @denied edx) (mov @listing_parent_error r11d) (jmp r11)))

(fn listing_parent_error () (declare (naked) (link-name "listing_parent_error"))
  (asm
    (cmp 144 byte[@listing_flags]) (mov @cp_defer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_simple r11d) (jmp r11)))

(fn listing_invalid () (declare (naked) (link-name "listing_invalid"))
  (asm
    (test 16 byte[@listing_flags]) (mov @del_path_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @invalid ebp) (mov @listing_current r11d) (jmp r11)))

(fn listing_nothing () (declare (naked) (link-name "listing_nothing"))
  (asm
    (test 16 byte[@listing_flags]) (mov @del_path_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @missing ebp) (mov @listing_current r11d) (jmp r11)))

(fn listing_current () (declare (naked) (link-name "listing_current"))
  (asm
    (push rbp) (mov @dir_raw esi) (mov 0 word[rsi]) (movzx byte[@listing_drive] eax)
    (mov al byte[rsi]) (mov 58 byte[rsi+1]) (mov 0 byte[rsi+2]) (mov 2 r12d) (mov @parse_name r11d) (call r11)
    (mov @listing_header r11d) (call r11) (pop rdx) (mov @dir_simple r11d) (jmp r11)))

(fn dir_all () (declare (naked) (link-name "dir_all"))
  (asm
    (cmp 144 byte[@listing_flags]) (mov @cp_all r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @name edi) (mov 11 ecx) (mov 63 al) (rep stosb) (mov @dir_start r11d) (jmp r11)))

(fn listing_header () (declare (naked) (link-name "listing_header"))
  (asm
    (mov @listing esi) (mov @write r11d) (call r11)
    (mov byte[@listing_drive] al) (mov @putc r11d) (call r11) (mov 58 al) (mov @putc r11d) (call r11)
    (mov dword[@path_drive] eax)
    (mov @resolved esi) (add dword[rax+12] esi)
    (mov @root_text r10d) (cmp 0 byte[rsi]) (cmove r10d esi)
    (mov @write r11d) (call r11) (mov @newline r11d) (call r11) (mov @newline r11d) (jmp r11)))

(fn dir_start () (declare (naked) (link-name "dir_start"))
  (asm
    (cmp 144 byte[@listing_flags]) (mov @cp_mask r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 64 byte[@listing_flags]) (mov @ren_search r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[@listing_flags]) (mov @del_search r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @listing_header r11d) (call r11) (xor r15d r15d) (mov @lookup r11d) (call r11) (mov @dir_entry r11d) (jmp r11)))

(fn dir_entry () (declare (naked) (link-name "dir_entry"))
  (asm
    (test eax eax) (mov @dir_summary r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 6 byte[r14+11]) (mov @dir_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc r15d) (mov r14d esi) (mov 8 ecx) (mov @listing_field r11d) (call r11)
    (mov 32 al) (mov @putc r11d) (call r11) (mov 3 ecx) (mov @listing_field r11d) (call r11)
    (test 1 byte[@listing_flags]) (mov @listing_wide r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[r14+11]) (mov @dir_subdir r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[r14+28] eax) (mov 10 ebx) (mov @listing_number r11d) (call r11)
    (mov @listing_date r11d) (jmp r11)))

(fn listing_field () (declare (naked) (link-name "listing_field"))
  (asm
    (lodsb) (mov @putc r11d) (call r11) (dec ecx) (mov @listing_field r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

(fn dir_subdir () (declare (naked) (link-name "dir_subdir"))
  (asm
    (mov @directory esi) (mov @write r11d) (call r11) (mov @listing_date r11d) (jmp r11)))

; date zero is a short line. the time field by itself may be zero.
(fn listing_date () (declare (naked) (link-name "listing_date"))
  (asm
    (cmp 0 word[r14+24]) (mov @listing_short r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @nls_country ebp) (mov 0x990040 eax) (cmp 0 word[@country_page]) (cmovne eax ebp)
    (movzx word[r14+24] eax) (mov eax ebx) (and 31 ebx)
    (mov eax r12d) (shr 5 r12d) (and 15 r12d)
    (shr 9 eax) (add 80 eax) (xor edx edx) (mov 100 ecx) (div ecx)
    (mov edx r13d) (mov 32 al) (mov @putc r11d) (call r11) (mov 48 r9d)
    (mov r12d eax) (cmp 1 word[rbp+4]) (cmove ebx eax)
    (cmp 2 word[rbp+4]) (cmove r13d eax) (mov @clock_pair r11d) (call r11)
    (mov byte[rbp+15] al) (mov @putc r11d) (call r11)
    (mov ebx eax) (cmp 0 word[rbp+4]) (cmovne r12d eax) (mov @clock_pair r11d) (call r11)
    (mov byte[rbp+15] al) (mov @putc r11d) (call r11)
    (mov r13d eax) (cmp 2 word[rbp+4]) (cmove ebx eax) (mov @clock_pair r11d) (call r11)
    (mov 32 al) (mov @putc r11d) (call r11) (mov 32 al) (mov @putc r11d) (call r11)
    (cmp 0 byte[rbp+21]) (mov @listing_full_time r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @listing_time r11d) (jmp r11)))

(fn listing_full_time () (declare (naked) (link-name "listing_full_time"))
  (asm
    (mov 32 al) (mov @putc r11d) (call r11)
    (movzx word[r14+22] eax) (shr 11 eax) (mov @listing_hour r11d) (jmp r11)))

(fn listing_time () (declare (naked) (link-name "listing_time"))
  (asm
    (movzx word[r14+22] eax) (shr 11 eax) (add 11 eax)
    (xor edx edx) (mov 12 ecx) (div ecx) (lea [rdx+1] eax)
    (mov @listing_hour r11d) (jmp r11)))

(fn listing_hour () (declare (naked) (link-name "listing_hour"))
  (asm
    (mov 32 r9d) (mov @clock_pair r11d) (call r11) (mov byte[rbp+17] al) (mov @putc r11d) (call r11)
    (movzx word[r14+22] eax) (shr 5 eax) (and 63 eax)
    (mov 48 r9d) (mov @clock_pair r11d) (call r11)
    (cmp 0 byte[rbp+21]) (mov @listing_row r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 97 eax) (mov 112 edx) (cmp 0x6000 word[r14+22]) (cmovae edx eax)
    (mov @putc r11d) (call r11) (mov @listing_row r11d) (jmp r11)))

(fn listing_short () (declare (naked) (link-name "listing_short"))
  (asm
    (mov @newline r11d) (call r11) (mov @dir_next r11d) (jmp r11)))

(fn listing_column () (declare (naked) (link-name "listing_column"))
  (asm
    (mov r15d eax) (xor edx edx) (mov 5 ecx) (div ecx) (test edx edx) (ret)))

(fn listing_wide () (declare (naked) (link-name "listing_wide"))
  (asm
    (mov @listing_column r11d) (call r11) (mov @listing_row r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 9 al) (mov @putc r11d) (call r11) (mov @dir_next r11d) (jmp r11)))

(fn listing_row () (declare (naked) (link-name "listing_row"))
  (asm
    (mov @listing_line r11d) (call r11) (mov @dir_next r11d) (jmp r11)))

(fn listing_line () (declare (naked) (link-name "listing_line"))
  (asm
    (mov @newline r11d) (call r11) (test 2 byte[@listing_flags]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec byte[@listing_rows]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 23 byte[@listing_rows]) (mov @pause_text esi) (mov @write r11d) (call r11) (mov @newline r11d) (call r11)
    (push r14) (push r15) (mov 2 byte[@paused]) (mov @poll r11d) (jmp r11)))

(fn listing_resume () (declare (naked) (link-name "listing_resume"))
  (asm
    (mov 0 byte[@paused]) (pop r15) (pop r14) (mov @newline r11d) (jmp r11)))

(fn dir_next () (declare (naked) (link-name "dir_next"))
  (asm
    (mov @next_entry r11d) (call r11) (mov @dir_entry r11d) (jmp r11)))

(fn dir_summary () (declare (naked) (link-name "dir_summary"))
  (asm
    (mov @missing edx) (test r15d r15d) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 1 byte[@listing_flags]) (mov @listing_count r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @listing_column r11d) (call r11) (mov @listing_count r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @listing_line r11d) (call r11) (mov @listing_count r11d) (jmp r11)))

(fn listing_count () (declare (naked) (link-name "listing_count"))
  (asm
    (mov r15d eax) (mov 9 ebx) (mov @listing_number r11d) (call r11)
    (mov @count_msg esi) (mov @write r11d) (call r11)
    (mov @free_clusters r11d) (call r11) (mov eax ebp)
    (mov dword[@output_file] edi) (sub dword[@volume_base] edi)
    (cmp dword[@disk_size] edi) (mov @listing_free r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[@output_file] edi) (mov dword[rdi+28] eax) (mov @cluster_count r11d) (call r11)
    (mov eax ebx) (mov dword[@output] eax) (sub 0x800000 eax) (mov @cluster_count r11d) (call r11)
    (sub ebx eax) (mov @listing_free r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (sub eax ebp) (mov 0 eax) (cmovb eax ebp) (mov @listing_free r11d) (jmp r11)))

(fn listing_free () (declare (naked) (link-name "listing_free"))
  (asm
    (mov ebp eax) (imul dword[@unit] eax) (mov 11 ebx) (mov @listing_number r11d) (call r11)
    (mov @free_msg esi) (mov @message r11d) (jmp r11)))

; pad a decimal field to ebx characters and reuse the console digit writer.
(fn listing_number () (declare (naked) (link-name "listing_number"))
  (asm
    (xor ecx ecx) (mov 10 edi) (mov @listing_divide r11d) (jmp r11)))

(fn listing_divide () (declare (naked) (link-name "listing_divide"))
  (asm
    (xor edx edx) (div edi) (add 48 edx) (push rdx) (inc ecx)
    (test eax eax) (mov @listing_divide r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @listing_padding r11d) (jmp r11)))

(fn listing_padding () (declare (naked) (link-name "listing_padding"))
  (asm
    (cmp ebx ecx) (mov @digit_write r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 32 al) (mov @putc r11d) (call r11) (dec ebx) (mov @listing_padding r11d) (jmp r11)))
