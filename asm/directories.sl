; Copyright (c) 2026 David Lucius Severus

; command scans one path and preserves the exact offending span on
; syntax errors. keep the unqualified name intact for dos errors.
(static dir_raw (Array u8 256) (declare (section ".data") (mutable) (used) (link-name "dir_raw")))
(static dir_path (Array u8 160) (declare (section ".data") (mutable) (used) (link-name "dir_path")))
(static dir_full (Array u8 272) (declare (section ".data") (mutable) (used) (link-name "dir_full")))
(static dir_exists (Str 32) (declare (used) (link-name "dir_exists")) "Directory already exists\r\n")
(static dir_create (Str 32) (declare (used) (link-name "dir_create")) "Unable to create directory\r\n")
(static dir_remove (Str 64) (declare (used) (link-name "dir_remove")) "Invalid path, not directory,\r\nor directory not empty\r\n")
(static dir_current (Str 48) (declare (used) (link-name "dir_current")) "Attempt to remove current directory - ")
(static dir_denied (Str 24) (declare (used) (link-name "dir_denied")) "Access denied  - ")
(static dir_file (Str 24) (declare (used) (link-name "dir_file")) "File not found - ")
(static dir_seps (Array u8 8) (declare (used) (link-name "dir_seps")) (arr (34 43 44 46 47 59 61 92)))

; only directory commands treat the attached text as a path.
(fn dir_attached () (declare (naked) (link-name "dir_attached"))
  (asm
    (push rdi) (push rcx) (push rax) (mov @dir_seps edi) (mov 8 ecx) (repne scasb) (mov @dir_other r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov qword[@token] rax) (mov @names edi) (add 48 edi) (mov 2 ecx) (repne scasq) (mov @dir_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @more_names edi) (add 8 edi) (mov 5 ecx) (repne scasq) (mov @dir_other r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_found r11d) (jmp r11)))

(fn dir_found () (declare (naked) (link-name "dir_found"))
  (asm
    (pop rax) (pop rcx) (pop rdi) (mov @dispatch r11d) (jmp r11)))

(fn dir_other () (declare (naked) (link-name "dir_other"))
  (asm
    (pop rax) (pop rcx) (pop rdi) (mov @ordinary_byte r11d) (jmp r11)))

; r15 selects cd, md, rd or truename. r14 keeps the untrimmed start.
(fn dir_tail () (declare (naked) (link-name "dir_tail"))
  (asm
    (mov dword[@cmd_start] esi) (mov 2 eax) (mov 5 edx)
    (mov @token edi) (cmp 32 byte[rdi+2]) (cmovne edx eax)
    (mov 8 edx) (cmp 4 r15d) (cmove edx eax)
    (add eax esi) (mov esi r14d) (mov @parser_skip r11d) (call r11)
    (mov @dir_raw edi) (mov 0 word[rdi]) (cmp 0 byte[rsi]) (mov @dir_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 r13d) (xor ebp ebp) (inc esi) (mov @file_argument r11d) (call r11)
    (test edx edx) (mov @dir_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_raw edi) (cmp 58 byte[rdi+1]) (mov @dir_extra r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rdi] al) (mov @drive_letter r11d) (call r11)
    (mov @invalid_drive edx) (mov @dir_simple r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_extra r11d) (jmp r11)))

(fn dir_extra () (declare (naked) (link-name "dir_extra"))
  (asm
    (xor edx edx) (mov @file_after r11d) (call r11) (mov @parser_skip r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @dir_qualify r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi r14d) (inc esi) (mov @file_argument r11d) (call r11)
    (mov @dir_syntax r11d) (jmp r11)))

(fn dir_syntax () (declare (naked) (link-name "dir_syntax"))
  (asm
    (mov esi ebp) (mov edx esi) (mov @filter_detach r11d) (call r11) (mov @write r11d) (call r11)
    (mov r14d esi) (mov @dir_span r11d) (jmp r11)))

(fn dir_span () (declare (naked) (link-name "dir_span"))
  (asm
    (cmp ebp esi) (mov @dir_crlf r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (mov @putc r11d) (call r11) (mov @dir_span r11d) (jmp r11)))

(fn dir_empty () (declare (naked) (link-name "dir_empty"))
  (asm
    (cmp 1 r15d) (mov @show_cd r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sys_required edx) (cmp 4 r15d) (mov @dir_simple r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_qualify r11d) (jmp r11)))

(fn dir_qualify () (declare (naked) (link-name "dir_qualify"))
  (asm
    (mov @dir_raw esi) (movzx byte[@default_drive] eax) (add 65 eax)
    (cmp 58 byte[rsi+1]) (mov @dir_letter r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi] al) (add 2 esi)
    (cmp 0 byte[rsi]) (mov @dir_letter r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 1 r15d) (mov @dir_query r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 r15d) (mov @dir_path_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_letter r11d) (jmp r11)))

(fn dir_query () (declare (naked) (link-name "dir_query"))
  (asm
    (mov @print_drive_cwd r11d) (call r11) (mov @blank r11d) (jmp r11)))

; start at the logical root or the current directory of the selected
; letter. do not visit any disk entries while removing dot components.
(fn dir_letter () (declare (naked) (link-name "dir_letter"))
  (asm
    (mov @dir_path edi) (mov 58 ah) (stosw) (mov edi r14d)
    (cmp 92 byte[rsi]) (mov @dir_part r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rsi) (movzx al eax) (sub 64 eax) (mov @drive_text r11d) (call r11)
    (cmp 92 word[rsi]) (mov @dir_cwd_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_cwd r11d) (jmp r11)))

(fn dir_cwd () (declare (naked) (link-name "dir_cwd"))
  (asm
    (cmp 0 byte[rsi]) (mov @dir_cwd_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movsb) (mov @dir_cwd r11d) (jmp r11)))

(fn dir_cwd_end () (declare (naked) (link-name "dir_cwd_end"))
  (asm
    (pop rsi) (mov @dir_part r11d) (jmp r11)))

(fn dir_part () (declare (naked) (link-name "dir_part"))
  (asm
    (mov edi eax) (sub r14d eax) (cmp 125 eax) (mov @dir_overflow r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov byte[rsi] al) (test al al) (mov @dir_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al) (mov @dir_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 al) (mov @dir_piece r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi+1] al) (test al al) (mov @dir_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al) (mov @dir_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 al) (mov @dir_file_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi+2] al) (test al al) (mov @dir_parent r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al) (mov @dir_file_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_parent r11d) (jmp r11)))

(fn dir_parent () (declare (naked) (link-name "dir_parent"))
  (asm
    (cmp r14d edi) (mov @dir_path_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @dir_pop r11d) (jmp r11)))

(fn dir_pop () (declare (naked) (link-name "dir_pop"))
  (asm
    (dec edi) (cmp 92 byte[rdi]) (mov @dir_pop r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_skip r11d) (jmp r11)))

(fn dir_skip () (declare (naked) (link-name "dir_skip"))
  (asm
    (inc esi) (mov @dir_part r11d) (jmp r11)))

; clip the stem and extension separately. a star fills the rest of
; the current field with question marks and leaves the next field free.
(fn dir_piece () (declare (naked) (link-name "dir_piece"))
  (asm
    (cmp 32 byte[rsi]) (mov @dir_file_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 al) (stosb) (mov 8 ecx) (xor edx edx) (mov @dir_char r11d) (jmp r11)))

(fn dir_char () (declare (naked) (link-name "dir_char"))
  (asm
    (mov byte[rsi] al) (test al al) (mov @dir_close_field r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al) (mov @dir_close_field r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (cmp 46 al) (mov @dir_dot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 42 al) (mov @dir_star r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 63 al) (mov @dir_store r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al) (mov @dir_file_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (push rdi) (push rcx) (mov @illegal edi) (mov 15 ecx) (repne scasb)
    (pop rcx) (pop rdi) (mov @dir_file_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_store r11d) (jmp r11)))

(fn dir_store () (declare (naked) (link-name "dir_store"))
  (asm
    (test ecx ecx) (mov @dir_char r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (dec ecx) (mov @dir_char r11d) (jmp r11)))

(fn dir_star () (declare (naked) (link-name "dir_star"))
  (asm
    (mov 63 al) (rep stosb) (mov @dir_char r11d) (jmp r11)))

; trim the name and extension separately. a padded empty extension
; leaves no dot in the output.
(fn dir_close_field () (declare (naked) (link-name "dir_close_field"))
  (asm
    (mov @dir_unpad r11d) (call r11)
    (cmp 46 byte[rdi-1]) (mov @dir_part r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi) (mov @dir_part r11d) (jmp r11)))

(fn dir_unpad () (declare (naked) (link-name "dir_unpad"))
  (asm
    (cmp 32 byte[rdi-1]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi) (mov @dir_unpad r11d) (jmp r11)))

(fn dir_dot () (declare (naked) (link-name "dir_dot"))
  (asm
    (mov @dir_unpad r11d) (call r11)
    (test edx edx) (mov @dir_file_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[rsi]) (mov @dir_part r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 byte[rsi]) (mov @dir_part r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (inc edx) (mov 3 ecx) (mov @dir_char r11d) (jmp r11)))

(fn dir_end () (declare (naked) (link-name "dir_end"))
  (asm
    (cmp r14d edi) (mov @dir_slash r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 byte[rsi-1]) (mov @dir_ready r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp -2 r15d) (mov @dir_slash r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 r15d) (mov @dir_path_error r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @dir_slash r11d) (jmp r11)))

(fn dir_slash () (declare (naked) (link-name "dir_slash"))
  (asm
    (mov 92 al) (stosb) (mov @dir_ready r11d) (jmp r11)))

(fn dir_ready () (declare (naked) (link-name "dir_ready"))
  (asm
    (cmp -3 r15d) (mov @cp_resolved r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[rdi]) (mov @dir_path esi)
    (test r15d r15d) (mov @del_qualified r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -1 r15d) (mov @type_open r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -2 r15d) (mov @ren_qualified r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 r15d) (mov @dir_true r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 r15d) (mov @unc_ready r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 4 r15d) (mov @dir_true r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 2 r15d) (mov @dir_make r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 r15d) (mov @dir_delete r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @change_dir r11d) (call r11) (test eax eax) (mov @prompt r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_lookup r11d) (call r11) (test eax eax) (mov @dir_bad_cd r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_denied esi) (mov @dir_with_name r11d) (jmp r11)))

(fn dir_lookup () (declare (naked) (link-name "dir_lookup"))
  (asm
    (mov @dir_path esi) (mov @single_name r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (jmp r11)))

(fn dir_make () (declare (naked) (link-name "dir_make"))
  (asm
    (mov @make_dir r11d) (call r11) (test eax eax) (mov @prompt r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_lookup r11d) (call r11) (test eax eax) (mov @dir_bad_md r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r14+11] al) (and 22 al)
    (mov @dir_exists edx) (cmp 16 al) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_bad_md r11d) (jmp r11)))

(fn dir_delete () (declare (naked) (link-name "dir_delete"))
  (asm
    (mov esi edi) (mov @dir_delete_scan r11d) (jmp r11)))

(fn dir_delete_scan () (declare (naked) (link-name "dir_delete_scan"))
  (asm
    (cmp 63 byte[rdi]) (mov @dir_in_use r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc edi) (cmp 0 byte[rdi-1]) (mov @dir_delete_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @remove_dir r11d) (call r11) (test eax eax) (mov @prompt r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_path esi) (mov 2 r12d) (mov @parse_name r11d) (call r11)
    (test eax eax) (mov @dir_bad_rd r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@path_drive] eax) (mov dword[rax+8] edx)
    (cmp dword[@parent_dir] edx) (mov @dir_bad_rd r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@volume_id] ebx) (add 8 eax) (mov @volume_path r11d) (call r11)
    (cmp dword[@volume_id] ebx) (mov @dir_bad_rd r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_in_use r11d) (jmp r11)))

(fn dir_in_use () (declare (naked) (link-name "dir_in_use"))
  (asm
    (mov @dir_current esi) (mov @dir_with_name r11d) (jmp r11)))

(fn dir_overflow () (declare (naked) (link-name "dir_overflow"))
  (asm
    (cmp 5 r15d) (mov @full_file_error r11d) (lea [rip+7] r10) (cmovge r11d r10d) (jmp r10)
    (mov @dir_file_error r11d) (jmp r11)))

(fn dir_file_error () (declare (naked) (link-name "dir_file_error"))
  (asm
    (cmp -3 r15d) (mov @cp_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -2 r15d) (mov @ren_bad_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -1 r15d) (mov @type_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 r15d) (mov @full_invalid r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @dir_file esi) (cmp 4 r15d) (mov @dir_with_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_path_error r11d) (jmp r11)))

(fn dir_path_error () (declare (naked) (link-name "dir_path_error"))
  (asm
    (cmp -3 r15d) (mov @cp_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -2 r15d) (mov @del_path_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -1 r15d) (mov @type_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r15d r15d) (mov @del_path_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 r15d) (mov @full_path_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 1 r15d) (mov @dir_bad_cd r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 r15d) (mov @dir_bad_md r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 r15d) (mov @dir_bad_rd r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @subst_missing esi) (mov @dir_with_name r11d) (jmp r11)))

(fn dir_bad_cd () (declare (naked) (link-name "dir_bad_cd"))
  (asm
    (mov @invalid edx) (mov @dir_simple r11d) (jmp r11)))

(fn dir_bad_md () (declare (naked) (link-name "dir_bad_md"))
  (asm
    (mov @dir_create edx) (mov @dir_simple r11d) (jmp r11)))

(fn dir_bad_rd () (declare (naked) (link-name "dir_bad_rd"))
  (asm
    (mov @dir_remove edx) (mov @dir_simple r11d) (jmp r11)))

(fn dir_simple () (declare (naked) (link-name "dir_simple"))
  (asm
    (mov edx esi) (mov @label_diagnostic r11d) (call r11) (mov @prompt r11d) (jmp r11)))

(fn dir_with_name () (declare (naked) (link-name "dir_with_name"))
  (asm
    (mov @filter_detach r11d) (call r11) (mov @write r11d) (call r11) (mov @dir_raw esi) (mov @write r11d) (call r11) (mov @dir_crlf r11d) (jmp r11)))

(fn dir_crlf () (declare (naked) (link-name "dir_crlf"))
  (asm
    (mov @newline r11d) (call r11) (mov @filter_attach r11d) (call r11) (mov @prompt r11d) (jmp r11)))

; prefix a physical path with a subst root, then test the join point
; on a component boundary. translation does not require the file to exist.
(fn dir_true () (declare (naked) (link-name "dir_true"))
  (asm
    (movzx byte[rsi] eax) (sub 64 eax) (mov @drive_row r11d) (call r11) (mov eax ebx)
    (mov @dir_full edi) (cmp 0 byte[rbx]) (mov @dir_alias r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (sub 0x9e0000 eax) (shr 9 eax) (add 0x3a40 eax) (stosw) (mov @dir_suffix r11d) (jmp r11)))

(fn dir_alias () (declare (naked) (link-name "dir_alias"))
  (asm
    (lea [rbx+272] esi) (mov @dir_prefix r11d) (jmp r11)))

(fn dir_prefix () (declare (naked) (link-name "dir_prefix"))
  (asm
    (cmp 0 byte[rsi]) (mov @dir_trim r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movsb) (mov @dir_prefix r11d) (jmp r11)))

(fn dir_trim () (declare (naked) (link-name "dir_trim"))
  (asm
    (cmp 92 byte[rdi-1]) (mov @dir_suffix r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi) (mov @dir_suffix r11d) (jmp r11)))

(fn dir_suffix () (declare (naked) (link-name "dir_suffix"))
  (asm
    (mov @dir_path esi) (add 2 esi)
    (mov @dir_full eax) (add 2 eax) (cmp eax edi) (mov @dir_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 word[rsi]) (mov @dir_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[rdi]) (mov @dir_special r11d) (jmp r11)))

(fn dir_copy () (declare (naked) (link-name "dir_copy"))
  (asm
    (lodsb) (stosb) (test al al) (mov @dir_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_special r11d) (jmp r11)))

(fn dir_special () (declare (naked) (link-name "dir_special"))
  (asm
    (mov @dir_raw esi) (lea [rsi+2] eax) (cmp 58 byte[rsi+1]) (cmove eax esi)
    (mov @shell_device r11d) (call r11) (test eax eax) (mov @dir_dev_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_cross r11d) (jmp r11)))

; test a folded final component without publishing a device name.
(fn shell_device () (declare (naked) (link-name "shell_device"))
  (asm
    (mov dword[rsi] eax) (and 0xffffff eax)
    (cmp 0x4e4f43 eax) (mov @dir_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4c554e eax) (mov @dir_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x585541 eax) (mov @dir_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4e5250 eax) (mov @dir_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4d4f43 eax) (mov @dir_serial r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x54504c eax) (mov @dir_port r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x434f4c43 dword[rsi]) (mov @dir_ems r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x244b word[rsi+4]) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rsi+6] edi) (mov @dir_dev_end r11d) (jmp r11)))

(fn dir_ems () (declare (naked) (link-name "dir_ems"))
  (asm
    (cmp 0 dword[0x9e53b0]) (mov @dir_smart r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x584d4d45 dword[rsi]) (mov @dir_smart r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x30585858 dword[rsi+4]) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rsi+8] edi) (mov @dir_dev_end r11d) (jmp r11)))

(fn dir_smart () (declare (naked) (link-name "dir_smart"))
  (asm
    (cmp 0 word[0x9ec01a]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x52414d53 dword[rsi]) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x52414154 dword[rsi+4]) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rsi+8] edi) (mov @dir_dev_end r11d) (jmp r11)))

(fn dir_port () (declare (naked) (link-name "dir_port"))
  (asm
    (cmp 51 byte[rsi+3]) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @dir_serial r11d) (jmp r11)))

(fn dir_serial () (declare (naked) (link-name "dir_serial"))
  (asm
    (cmp 49 byte[rsi+3]) (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 52 byte[rsi+3]) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rsi+4] edi) (mov @dir_dev_end r11d) (jmp r11)))

(fn dir_device () (declare (naked) (link-name "dir_device"))
  (asm
    (lea [rsi+3] edi) (mov @dir_dev_end r11d) (jmp r11)))

(fn dir_dev_end () (declare (naked) (link-name "dir_dev_end"))
  (asm
    (cmp 0 byte[rdi]) (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 byte[rdi]) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_dev_check r11d) (jmp r11)))

(fn dir_dev_check () (declare (naked) (link-name "dir_dev_check"))
  (asm
    (inc edi) (cmp 92 byte[rdi]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rdi]) (mov @dir_dev_check r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn dir_dev_copy () (declare (naked) (link-name "dir_dev_copy"))
  (asm
    (mov @dir_full edi) (add 2 edi) (mov 47 al) (stosb) (mov @dir_dev_next r11d) (jmp r11)))

(fn dir_dev_next () (declare (naked) (link-name "dir_dev_next"))
  (asm
    (lodsb) (stosb) (test al al) (mov @dir_dev_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_print r11d) (jmp r11)))

(fn dir_cross () (declare (naked) (link-name "dir_cross"))
  (asm
    (cmp 0 dword[@joined]) (mov @dir_print r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_full esi) (mov 0x9e5000 edi)
    (mov dword[@join_length] ecx) (add 2 ecx) (repe cmpsb) (mov @dir_print r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 92 byte[rsi]) (mov @dir_mounted r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi]) (mov @dir_print r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @root_text esi) (mov @dir_mounted r11d) (jmp r11)))

(fn dir_mounted () (declare (naked) (link-name "dir_mounted"))
  (asm
    (mov @dir_full edi) (mov byte[@joined] al) (add 64 al) (mov 58 ah) (stosw)
    (mov @dir_dev_next r11d) (jmp r11)))

(fn dir_print () (declare (naked) (link-name "dir_print"))
  (asm
    (cmp 8 r15d) (mov @move_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_full esi) (cmp 5 r15d) (mov @full_status r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rsi) (mov @newline r11d) (call r11) (pop rsi) (mov @write r11d) (call r11) (mov @blank r11d) (jmp r11)))
