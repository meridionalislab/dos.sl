; Copyright (c) 2026 David Lucius Severus

; command/copy, copypr1 and copypr2. row zero holds the target.
; each 192-byte row has the switches, wildcard and device flags,
; the path at +4, its 11-byte fcb mask at +148 and the selected
; volume, directory and displayed leaf pointer at +160, +164, +168.
(static cp_rows (Array u8 12480) (declare (section ".data") (mutable) (used) (link-name "cp_rows")))
(static cp_meta (Array u8 32) (declare (section ".data") (mutable) (used) (link-name "cp_meta")))
(static cp_flags u32 (declare (section ".data") (mutable) (used) (link-name "cp_flags")))
(static cp_last u32 (declare (section ".data") (mutable) (used) (link-name "cp_last")))
(static cp_row u32 (declare (section ".data") (mutable) (used) (link-name "cp_row")))
(static cp_first u32 (declare (section ".data") (mutable) (used) (link-name "cp_first")))
(static cp_used u32 (declare (section ".data") (mutable) (used) (link-name "cp_used")))
(static cp_ascii u8 (declare (section ".data") (mutable) (used) (link-name "cp_ascii")))
(static cp_join u8 (declare (section ".data") (mutable) (used) (link-name "cp_join")))
(static cp_match u8 (declare (section ".data") (mutable) (used) (link-name "cp_match")))
(static cp_cursor u32 (declare (section ".data") (mutable) (used) (link-name "cp_cursor")))
(static cp_cluster u32 (declare (section ".data") (mutable) (used) (link-name "cp_cluster")))
(static cp_end u32 (declare (section ".data") (mutable) (used) (link-name "cp_end")))
(static cp_old u32 (declare (section ".data") (mutable) (used) (link-name "cp_old")))
(static cp_deferred u32 (declare (section ".data") (mutable) (used) (link-name "cp_deferred")))
(static cp_pair_scan u32 (declare (section ".data") (mutable) (used) (link-name "cp_pair_scan")))
(static cp_pair_limit u32 (declare (section ".data") (mutable) (used) (link-name "cp_pair_limit")))
(static cp_matched_row u8 (declare (section ".data") (mutable) (used) (link-name "cp_matched_row")))
(static cp_initial u8 (declare (section ".data") (mutable) (used) (link-name "cp_initial")))
(static cp_mid u8 (declare (section ".data") (mutable) (used) (link-name "cp_mid")))
(static cp_later u8 (declare (section ".data") (mutable) (used) (link-name "cp_later")))
(static cp_seed u32 (declare (section ".data") (mutable) (used) (link-name "cp_seed")))
(static cp_shifted u8 (declare (section ".data") (mutable) (used) (link-name "cp_shifted")))
(static cp_binary_error (Str 48) (declare (used) (link-name "cp_binary_error")) "Cannot do binary reads from a device\r\n")
(static cp_con (Str 32) (declare (used) (link-name "cp_con")) "CON        ")
(static cp_nul (Str 32) (declare (used) (link-name "cp_nul")) "NUL        ")
(static cp_lost (Str 48) (declare (used) (link-name "cp_lost")) "Content of destination lost before copy\r\n")
(static cp_handle (Str 24) (declare (used) (link-name "cp_handle")) "Invalid handle - ")

; prefix switches apply to both the first input and the destination.
; r13 advances only for a new source. r14 selects the last operand.
(fn copy () (declare (naked) (link-name "copy"))
  (asm
    (mov 0 dword[@cp_old]) (mov 0 dword[@xc_count]) (mov 0 dword[@cp_flags])
    (mov 0 dword[@cp_first]) (mov 0 dword[@cp_used])
    (mov 0 byte[@cp_match]) (mov 0 byte[@cp_join]) (mov 0 dword[@cp_deferred])
    (mov 0 byte[@cp_mid]) (mov 0 byte[@cp_initial])
    (mov @cp_rows r13d) (xor r14d r14d) (mov 0 dword[r13]) (mov 0 byte[@cp_shifted])
    (movzx byte[@default_drive] eax) (add 0x3a41 eax) (mov eax dword[r13+4])
    (mov dword[@cmd_start] esi) (add 4 esi) (mov @cp_token r11d) (jmp r11)))

(fn cp_token () (declare (naked) (link-name "cp_token"))
  (asm
    (mov esi r15d) (mov @skip_spaces r11d) (call r11) (movzx byte[rsi] eax)
    (test al al) (mov @cp_parsed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al) (mov @cp_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 43 al) (mov @cp_plus r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al) (mov @cp_comma r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al) (mov @cp_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 61 al) (mov @cp_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 32 byte[@cp_flags]) (mov @cp_after_target r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r14d r14d) (mov @cp_source r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 8 byte[@cp_flags]) (mov @cp_source r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 128 byte[@cp_flags]) (mov @cp_omitted r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_target r11d) (jmp r11)))

(fn cp_omitted () (declare (naked) (link-name "cp_omitted"))
  (asm
    (and 127 byte[@cp_flags]) (mov @cp_unused r11d) (jmp r11)))

(fn cp_unused () (declare (naked) (link-name "cp_unused"))
  (asm
    (mov byte[rsi] al) (cmp 61 al) (mov @cp_token r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_delimiters edi) (mov 7 ecx) (repne scasb) (mov @cp_token r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @cp_unused r11d) (jmp r11)))

(fn cp_after_target () (declare (naked) (link-name "cp_after_target"))
  (asm
    (test 8 byte[@cp_flags]) (mov @cp_extra r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 247 byte[@cp_flags]) (mov @cp_target r11d) (jmp r11)))

(fn cp_target () (declare (naked) (link-name "cp_target"))
  (asm
    (mov @cp_rows r14d) (or 32 byte[@cp_flags]) (mov @cp_word r11d) (jmp r11)))

(fn cp_source () (declare (naked) (link-name "cp_source"))
  (asm
    (mov @cp_rows eax) (add 12288 eax) (cmp eax r13d) (mov @cp_extra r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (and 247 byte[@cp_flags]) (add 192 r13d) (mov r13d r14d) (mov @cp_word r11d) (jmp r11)))

(fn cp_word () (declare (naked) (link-name "cp_word"))
  (asm
    (mov 0 dword[r14]) (lea [r14+4] ebx) (mov 0 word[rbx])
    (cmp 92 byte[rsi]) (mov @cp_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[@default_drive] eax) (add 0x3a41 eax) (mov ax word[rbx]) (add 2 ebx)
    (mov @cp_char r11d) (jmp r11)))

(fn cp_char () (declare (naked) (link-name "cp_char"))
  (asm
    (mov byte[rsi] al) (cmp 61 al) (mov @cp_end_word r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_delimiters edi) (mov 7 ecx) (repne scasb) (mov @cp_end_word r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [r14+133] edx) (cmp edx ebx) (mov @cp_extra r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11) (mov al byte[rbx]) (inc ebx) (inc esi) (mov @cp_char r11d) (jmp r11)))

(fn cp_end_word () (declare (naked) (link-name "cp_end_word"))
  (asm
    (mov 0 byte[rbx]) (lea [r14+8] edx) (cmp edx ebx) (mov @cp_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x3a4e4f43 dword[r14+4]) (mov @cp_colon r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x3a4c554e dword[r14+4]) (mov @cp_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_colon r11d) (jmp r11)))

(fn cp_colon () (declare (naked) (link-name "cp_colon"))
  (asm
    (mov 0 byte[r14+7]) (mov @cp_token r11d) (jmp r11)))

(fn cp_plus () (declare (naked) (link-name "cp_plus"))
  (asm
    (test r14d r14d) (mov @cp_add r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 128 byte[@cp_flags]) (mov @cp_add r11d) (jmp r11)))

(fn cp_add () (declare (naked) (link-name "cp_add"))
  (asm
    (or 24 byte[@cp_flags]) (mov @cp_skip r11d) (jmp r11)))

(fn cp_comma () (declare (naked) (link-name "cp_comma"))
  (asm
    (test 8 byte[@cp_flags]) (mov @cp_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x2c2c word[rsi]) (mov @cp_skip r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (and 247 byte[@cp_flags]) (or 64 byte[@cp_flags]) (inc esi)
    (test 32 byte[@cp_flags]) (mov @cp_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 128 byte[@cp_flags]) (mov @cp_skip r11d) (jmp r11)))

(fn cp_skip () (declare (naked) (link-name "cp_skip"))
  (asm
    (inc esi) (mov @cp_token r11d) (jmp r11)))

(fn cp_option () (declare (naked) (link-name "cp_option"))
  (asm
    (inc esi) (cmp 0 byte[rsi]) (mov @cp_bad_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (mov @uppercase r11d) (call r11) (mov 1 edx) (cmp 65 al) (mov @cp_mode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc edx) (cmp 66 al) (mov @cp_mode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 86 al) (mov @cp_bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 4 byte[@cp_flags]) (mov @cp_bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 4 byte[@cp_flags]) (mov @cp_token r11d) (jmp r11)))

(fn cp_mode () (declare (naked) (link-name "cp_mode"))
  (asm
    (mov @cp_flags edi) (test r14d r14d) (cmovne r14d edi)
    (or dl byte[rdi]) (mov @cp_token r11d) (jmp r11)))

(fn cp_bad_switch () (declare (naked) (link-name "cp_bad_switch"))
  (asm
    (cmp 61 byte[rsi-1]) (mov @cp_bad_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11) (cmp 0 byte[rsi]) (mov @cp_bad_token r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @cp_bad_token r11d) (jmp r11)))

(fn cp_bad_token () (declare (naked) (link-name "cp_bad_token"))
  (asm
    (mov 0 byte[rsi]) (mov r15d edi) (mov @file_switch esi) (mov @cp_report r11d) (call r11) (mov @prompt r11d) (jmp r11)))

(fn cp_extra () (declare (naked) (link-name "cp_extra"))
  (asm
    (mov @ifs_extra edx) (mov @dir_simple r11d) (jmp r11)))

(fn cp_parsed () (declare (naked) (link-name "cp_parsed"))
  (asm
    (test r14d r14d) (mov @del_required r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 128 byte[@cp_flags]) (mov @cp_args_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @invalid edx) (test 32 byte[@cp_flags]) (mov @dir_simple r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @del_required r11d) (jmp r11)))

(fn cp_args_ready () (declare (naked) (link-name "cp_args_ready"))
  (asm
    (mov r13d dword[@cp_last]) (mov @cp_rows ebx) (add 192 ebx)
    (cmp ebx r13d) (mov @cp_prepare r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 32 byte[@cp_flags]) (mov @cp_prepare r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 8 byte[@cp_flags]) (mov @cp_self r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_prepare r11d) (jmp r11)))

; qualify the raw paths using the same parent and drive rules as
; del. keep the unqualified prefix for output and diagnostic lines.
(fn cp_prepare () (declare (naked) (link-name "cp_prepare"))
  (asm
    (mov 0 dword[rbx+172]) (mov ebx dword[@cp_row]) (lea [rbx+4] esi) (mov @fold_path r11d) (call r11)
    (mov @dir_raw esi) (cmp 58 byte[rsi+1]) (mov @cp_part r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi] al) (mov @drive_letter r11d) (call r11) (mov @invalid_drive edx) (mov @cp_defer r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_raw esi) (add 2 esi) (mov @cp_part r11d) (jmp r11)))

(fn cp_part () (declare (naked) (link-name "cp_part"))
  (asm
    (mov 144 byte[@listing_flags])
    (cmp 0 byte[rsi]) (mov @listing_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi edi) (xor ecx ecx) (mov @cp_segment r11d) (jmp r11)))

(fn cp_segment () (declare (naked) (link-name "cp_segment"))
  (asm
    (lodsb) (test al al) (mov @cp_trailing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 42 al) (mov 1 edx) (cmove edx ecx)
    (cmp 63 al) (cmove edx ecx)
    (cmp 92 al) (mov @cp_segment r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @invalid edx) (test ecx ecx) (mov @dir_simple r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_segment r11d) (jmp r11)))

(fn cp_trailing () (declare (naked) (link-name "cp_trailing"))
  (asm
    (lea [rdi+2] eax) (cmp eax esi) (mov @cp_qualify r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 92 byte[rsi-2]) (mov @cp_qualify r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @invalid edx) (cmp @cp_rows dword[@cp_row]) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_path_failure r11d) (jmp r11)))

(fn cp_qualify () (declare (naked) (link-name "cp_qualify"))
  (asm
    (mov -3 r15d) (mov @dir_qualify r11d) (jmp r11)))

(fn cp_bad_path () (declare (naked) (link-name "cp_bad_path"))
  (asm
    (cmp 0x2e2e word[@dir_raw]) (mov @cp_path_failure r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_raw edi) (cmp 0 byte[rdi+2]) (mov @cp_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_path_failure r11d) (jmp r11)))

(fn cp_path_failure () (declare (naked) (link-name "cp_path_failure"))
  (asm
    (mov @input_path_error edx) (mov @cp_defer r11d) (jmp r11)))

(fn cp_invalid () (declare (naked) (link-name "cp_invalid"))
  (asm
    (mov @output_create_error edx) (cmp @cp_rows dword[@cp_row]) (mov @cp_defer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_file esi) (mov @dir_raw edi) (mov @cp_named_error r11d) (jmp r11)))

; destination lookup follows the first match. a path error in a later
; source terminates the stream after flushing the preceding bytes.
(fn cp_defer () (declare (naked) (link-name "cp_defer"))
  (asm
    (mov dword[@cp_row] ebx) (mov @cp_rows eax)
    (cmp eax ebx) (mov @cp_operand_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp @invalid_drive edx) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[rbx+1]) (mov edx dword[rbx+172]) (mov @cp_begin r11d) (jmp r11)))

(fn cp_operand_error () (declare (naked) (link-name "cp_operand_error"))
  (asm
    (add 192 eax) (cmp ebx eax) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edx dword[rbx+172]) (mov @cp_rows ebx) (mov @cp_prepare r11d) (jmp r11)))

(fn cp_resolved () (declare (naked) (link-name "cp_resolved"))
  (asm
    (mov 0 byte[rdi])
    (mov @dir_path esi) (mov @dir_raw edi) (mov 128 ecx) (rep movsb) (mov @listing_path r11d) (jmp r11)))

(fn cp_all () (declare (naked) (link-name "cp_all"))
  (asm
    (mov @name edi) (mov 11 ecx) (mov 63 al) (rep stosb)
    (mov dword[@cp_row] ebx) (lea [rbx+4] edi)
    (xor eax eax) (mov 128 ecx) (repne scasb) (dec edi)
    (lea [rbx+4] eax) (cmp eax edi) (mov @cp_saved r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rdi-1]) (mov @cp_saved r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 byte[rdi-1]) (mov @cp_saved r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 al) (stosb) (mov @cp_saved r11d) (jmp r11)))

(fn cp_mask () (declare (naked) (link-name "cp_mask"))
  (asm
    (mov dword[@cp_row] ebx) (lea [rbx+4] edi) (mov edi esi) (mov @cp_leaf r11d) (jmp r11)))

(fn cp_leaf () (declare (naked) (link-name "cp_leaf"))
  (asm
    (lodsb) (test al al) (mov @cp_saved r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 al) (cmove esi edi) (cmp 92 al) (cmove esi edi)
    (mov @cp_leaf r11d) (jmp r11)))

(fn cp_saved () (declare (naked) (link-name "cp_saved"))
  (asm
    (mov edi dword[rbx+168]) (mov 0 byte[rdi])
    (mov dword[@volume_id] eax) (mov eax dword[rbx+160])
    (mov dword[@parent_dir] eax) (mov eax dword[rbx+164])
    (lea [rbx+148] edi) (mov @save_name r11d) (call r11)
    (mov @name edi) (mov 11 ecx) (mov 63 al) (repne scasb) (mov @cp_exact r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[rbx+1]) (mov @cp_advance r11d) (jmp r11)))

(fn cp_exact () (declare (naked) (link-name "cp_exact"))
  (asm
    (cmp 0x204c554e dword[@name]) (mov @cp_console r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 byte[rbx+2]) (mov @cp_advance r11d) (jmp r11)))

(fn cp_console () (declare (naked) (link-name "cp_console"))
  (asm
    (cmp 0x204e4f43 dword[@name]) (mov @cp_advance r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[rbx+2]) (mov @cp_advance r11d) (jmp r11)))

(fn cp_advance () (declare (naked) (link-name "cp_advance"))
  (asm
    (cmp @cp_rows ebx) (mov @cp_begin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@cp_last] ebx) (lea [rbx+192] ebx) (mov @cp_rows eax) (cmove eax ebx)
    (mov @cp_prepare r11d) (jmp r11)))

; copypr2 selects text by default for a source list or a wildcard
; that feeds a single file. /b takes precedence over /a in one group.
(fn cp_begin () (declare (naked) (link-name "cp_begin"))
  (asm
    (mov @cp_rows edi) (lea [rdi+192] ebx)
    (test 16 byte[@cp_flags]) (mov @cp_explicit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[rbx+1]) (mov @cp_initial_mode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rdi+1]) (mov @cp_initial_mode r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_implicit r11d) (jmp r11)))

(fn cp_explicit () (declare (naked) (link-name "cp_explicit"))
  (asm
    (mov 1 byte[@cp_join])
    (cmp 0 byte[rbx+1]) (mov @cp_initial_mode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rdi+1]) (mov @cp_initial_mode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 2 byte[@cp_join]) (mov @cp_initial_mode r11d) (jmp r11)))

; an implicit concatenation is recognized only at the first close.
; ascii may already have emitted one marker at that point.
(fn cp_implicit () (declare (naked) (link-name "cp_implicit"))
  (asm
    (mov 1 byte[@cp_join]) (mov 1 byte[@cp_initial])
    (mov 2 byte[@cp_ascii]) (mov byte[@cp_flags] al) (mov @cp_set_mode r11d) (call r11)
    (mov byte[rbx] al) (mov @cp_set_mode r11d) (call r11) (mov byte[@cp_ascii] dl)
    (mov byte[@cp_flags] al) (or byte[@cp_rows] al) (mov @cp_set_mode r11d) (call r11)
    (mov byte[@cp_ascii] al) (mov 1 byte[@cp_later])
    (test al al) (mov @cp_implicit_binary r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 al) (mov @cp_implicit_auto r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[@cp_mid]) (mov @cp_implicit_binary_read r11d) (jmp r11)))

(fn cp_implicit_binary () (declare (naked) (link-name "cp_implicit_binary"))
  (asm
    (mov 0 byte[@cp_later]) (mov @cp_implicit_binary_read r11d) (jmp r11)))

(fn cp_implicit_binary_read () (declare (naked) (link-name "cp_implicit_binary_read"))
  (asm
    (cmp 1 dl) (mov @cp_implicit_auto r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[@cp_ascii]) (mov @cp_search r11d) (jmp r11)))

(fn cp_implicit_auto () (declare (naked) (link-name "cp_implicit_auto"))
  (asm
    (mov 1 byte[@cp_ascii]) (mov @cp_search r11d) (jmp r11)))

(fn cp_initial_mode () (declare (naked) (link-name "cp_initial_mode"))
  (asm
    (mov 2 byte[@cp_ascii]) (cmp 0 byte[@cp_join]) (mov @cp_primary r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 byte[@cp_ascii]) (mov @cp_primary r11d) (jmp r11)))

(fn cp_primary () (declare (naked) (link-name "cp_primary"))
  (asm
    (mov byte[@cp_flags] al) (mov @cp_set_mode r11d) (call r11) (mov @cp_open r11d) (jmp r11)))

(fn cp_set_mode () (declare (naked) (link-name "cp_set_mode"))
  (asm
    (and 3 al) (cmp 2 al) (mov @cp_binary r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 al) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[@cp_ascii]) (ret)))

(fn cp_binary () (declare (naked) (link-name "cp_binary"))
  (asm
    (mov 0 byte[@cp_ascii]) (ret)))

; restore a search even when the previous destination was on another disk.
(fn cp_select () (declare (naked) (link-name "cp_select"))
  (asm
    (mov dword[rbx+160] eax) (mov @volume_select r11d) (call r11)
    (mov dword[rbx+164] eax) (mov eax dword[@parent_dir])
    (lea [rbx+148] esi) (mov @name edi) (mov 11 ecx) (rep movsb) (ret)))

(fn cp_open () (declare (naked) (link-name "cp_open"))
  (asm
    (mov dword[rbx+172] edx) (test edx edx) (mov @cp_incomplete r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rbx] al) (mov @cp_set_mode r11d) (call r11) (mov @cp_search r11d) (jmp r11)))

(fn cp_incomplete () (declare (naked) (link-name "cp_incomplete"))
  (asm
    (cmp 0 dword[@cp_first]) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edx dword[@cp_deferred]) (or 128 byte[@cp_flags]) (mov @cp_close r11d) (jmp r11)))

(fn cp_search () (declare (naked) (link-name "cp_search"))
  (asm
    (mov ebx dword[@cp_row]) (mov 0 byte[@cp_matched_row])
    (mov @cp_select r11d) (call r11)
    (cmp 0 byte[rbx+2]) (mov @cp_null r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2 byte[@cp_join]) (mov @cp_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@cp_first]) (mov @cp_pair r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_scan r11d) (jmp r11)))

(fn cp_scan () (declare (naked) (link-name "cp_scan"))
  (asm
    (mov @lookup r11d) (call r11) (mov @cp_entry r11d) (jmp r11)))

(fn cp_null () (declare (naked) (link-name "cp_null"))
  (asm
    (mov @cp_nul r14d) (mov @cp_con eax) (cmp 1 byte[rbx+2]) (cmove eax r14d) (mov @cp_found r11d) (jmp r11)))

(fn cp_entry () (declare (naked) (link-name "cp_entry"))
  (asm
    (test eax eax) (mov @cp_more r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 22 byte[r14+11]) (mov @cp_skip_entry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_found r11d) (jmp r11)))

(fn cp_skip_entry () (declare (naked) (link-name "cp_skip_entry"))
  (asm
    (mov @next_entry r11d) (call r11) (mov @cp_entry r11d) (jmp r11)))

(fn cp_found () (declare (naked) (link-name "cp_found"))
  (asm
    (mov 1 byte[@cp_match]) (mov 1 byte[@cp_matched_row]) (mov r14d dword[@cp_cursor])
    (mov dword[@scan_cluster] eax) (mov eax dword[@cp_cluster])
    (mov dword[@scan_end] eax) (mov eax dword[@cp_end])
    (cmp 0 dword[@cp_first]) (mov @cp_show r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@scan_cluster] eax) (mov eax dword[@cp_pair_scan])
    (mov dword[@scan_end] eax) (mov eax dword[@cp_pair_limit])
    (mov r14d dword[@cp_seed]) (mov r14d dword[@cp_first])
    (cmp 0 byte[@cp_shifted]) (mov @cp_reopen r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@cp_join]) (mov @cp_show r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@cp_row] ebx) (cmp 0 byte[rbx+1]) (mov @cp_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_show r11d) (jmp r11)))

; searchnext resumes the primary scan but later pairs open the
; primary filename under the last input prefix still in srctail.
(fn cp_reopen () (declare (naked) (link-name "cp_reopen"))
  (asm
    (mov dword[@cp_last] ebx) (mov @cp_select r11d) (call r11)
    (mov dword[@cp_seed] esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (mov @name r14d) (mov dword[rbx+168] edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11) (lea [rbx+4] esi) (mov @write r11d) (call r11) (mov @newline r11d) (call r11)
    (mov @lookup r11d) (call r11) (test eax eax) (mov @cp_reopen_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 byte[r14+11]) (mov @cp_reopen_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r14d dword[@cp_first]) (mov r14d dword[@cp_cursor]) (mov @cp_read r11d) (jmp r11)))

(fn cp_reopen_error () (declare (naked) (link-name "cp_reopen_error"))
  (asm
    (mov dword[@cp_last] ebx) (mov @dir_file esi) (lea [rbx+4] edi) (mov @cp_named_error r11d) (jmp r11)))

(fn cp_show () (declare (naked) (link-name "cp_show"))
  (asm
    (mov dword[@cp_row] ebx) (mov dword[rbx+168] edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11) (lea [rbx+4] esi) (mov @write r11d) (call r11) (mov @newline r11d) (call r11) (mov @cp_read r11d) (jmp r11)))

(fn cp_read () (declare (naked) (link-name "cp_read"))
  (asm
    (mov @cp_rows ebx) (mov dword[rbx+172] edx) (test edx edx) (mov @cp_target_failed r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@cp_join]) (mov @cp_transfer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rbx+2]) (mov @cp_transfer r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@cp_cursor] eax) (cmp dword[@cp_first] eax) (mov @cp_later_entry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@cp_used]) (mov @cp_later_entry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_select r11d) (call r11) (mov @cp_key r11d) (call r11) (mov @lookup r11d) (call r11) (mov 0 dword[@cp_old])
    (test eax eax) (mov @cp_transfer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r14d dword[@cp_old]) (test 23 byte[r14+11]) (mov @cp_protected r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_transfer r11d) (jmp r11)))

(fn cp_target_failed () (declare (naked) (link-name "cp_target_failed"))
  (asm
    (cmp @output_create_error edx) (mov @dir_simple r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx esi) (mov @cp_error r11d) (jmp r11)))

(fn cp_later_entry () (declare (naked) (link-name "cp_later_entry"))
  (asm
    (cmp dword[@cp_old] eax) (mov @cp_transfer r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_overwritten r11d) (jmp r11)))

(fn cp_overwritten () (declare (naked) (link-name "cp_overwritten"))
  (asm
    (mov @cp_lost esi) (mov @label_diagnostic r11d) (call r11) (or 128 byte[@cp_flags])
    (mov @cp_staged r11d) (jmp r11)))

; scan each cluster for eof before counting bytes against the bound.
(fn cp_transfer () (declare (naked) (link-name "cp_transfer"))
  (asm
    (and 127 byte[@cp_flags])
    (mov dword[@cp_cursor] r14d) (cmp @cp_nul r14d) (mov @cp_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp @cp_con r14d) (mov @cp_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11) (test eax eax) (mov @missing_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fat_mirrors r11d) (call r11) (test eax eax) (mov @cp_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] r9d) (movzx word[r14+26] r8d)
    (mov @cp_block r11d) (jmp r11)))

(fn cp_block () (declare (naked) (link-name "cp_block"))
  (asm
    (test r9d r9d) (mov @cp_staged r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r8d eax) (mov @cluster_address r11d) (call r11)
    (mov dword[@unit] ecx) (cmp ecx r9d) (cmovb r9d ecx) (sub ecx r9d)
    (mov @smart_window r11d) (call r11) (mov eax esi)
    (cmp 1 byte[@cp_ascii]) (mov @cp_bytes r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov esi edi) (mov 26 al) (repne scasb) (mov @cp_whole r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor r9d r9d) (dec edi) (mov @cp_whole r11d) (jmp r11)))

(fn cp_whole () (declare (naked) (link-name "cp_whole"))
  (asm
    (mov edi ecx) (sub esi ecx) (mov @cp_bytes r11d) (jmp r11)))

(fn cp_bytes () (declare (naked) (link-name "cp_bytes"))
  (asm
    (mov dword[@cp_used] edi) (lea [rdi+rcx] eax)
    (cmp 0x400000 eax) (mov @cp_full r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax dword[@cp_used]) (add 0xc00000 edi) (rep movsb)
    (mov r8d eax) (mov @fat_read r11d) (call r11) (mov eax r8d) (mov @cp_block r11d) (jmp r11)))

; only an explicit binary input mode is invalid on a device.
; coperrp removes a destination already opened by an earlier file.
(fn cp_device () (declare (naked) (link-name "cp_device"))
  (asm
    (cmp 0 byte[@cp_ascii]) (mov @cp_binary_fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp @cp_nul r14d) (mov @cp_staged r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_input r11d) (jmp r11)))

(fn cp_binary_fail () (declare (naked) (link-name "cp_binary_fail"))
  (asm
    (mov @cp_binary_error esi) (mov @label_diagnostic r11d) (call r11)
    (mov @cp_rows ebx) (cmp 0 byte[rbx+2]) (mov @xc_total r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@cp_first] eax) (cmp dword[@cp_cursor] eax) (mov @xc_total r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 dword[@cp_used]) (mov 1 byte[@cp_join]) (mov @cp_close r11d) (jmp r11)))

; a named con handle uses the line editor even with redirected stdin.
; consume cr/lf on complete lines and discard the final ctrl-z or f6.
(fn cp_input () (declare (naked) (link-name "cp_input"))
  (asm
    (mov 12 byte[@filter_kind]) (mov 12 byte[@filter_console]) (mov @filter_line r11d) (jmp r11)))

(fn cp_scan_key () (declare (naked) (link-name "cp_scan_key"))
  (asm
    (cmp 15 eax) (mov @cp_tab r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 64 eax) (mov @ordinary_key r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 26 eax) (mov @key r11d) (jmp r11)))

(fn cp_tab () (declare (naked) (link-name "cp_tab"))
  (asm
    (mov 9 eax) (mov @key r11d) (jmp r11)))

(fn cp_line () (declare (naked) (link-name "cp_line"))
  (asm
    (mov 0 byte[@filter_kind]) (mov 0 byte[@filter_console])
    (mov 0x1400000 esi) (mov edi ecx) (sub esi ecx)
    (movzx byte[@filter_eof] eax) (sub eax ecx)
    (mov dword[@cp_used] edi) (lea [rdi+rcx] eax)
    (cmp 0x400000 eax) (mov @cp_full r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax dword[@cp_used]) (add 0xc00000 edi) (rep movsb)
    (cmp 0 byte[@filter_eof]) (mov @cp_input r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_staged r11d) (jmp r11)))

(fn cp_cancel () (declare (naked) (link-name "cp_cancel"))
  (asm
    (mov 0 byte[@filter_kind]) (mov 0 byte[@filter_console])
    (mov 0 byte[@filter_wait]) (mov @newline r11d) (call r11) (mov @filter_attach r11d) (call r11) (mov @xc_total r11d) (jmp r11)))

(fn cp_staged () (declare (naked) (link-name "cp_staged"))
  (asm
    (cmp 0 byte[@cp_initial]) (mov @cp_after_first r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[@cp_initial]) (mov byte[@cp_later] al) (mov al byte[@cp_ascii])
    (cmp 0 byte[@cp_mid]) (mov @cp_after_first r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@cp_used] edi) (test edi edi) (mov @cp_after_first r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x400000 edi) (mov @cp_full r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 26 byte[rdi+0xc00000]) (inc dword[@cp_used]) (mov @cp_after_first r11d) (jmp r11)))

(fn cp_after_first () (declare (naked) (link-name "cp_after_first"))
  (asm
    (cmp 0 byte[@cp_join]) (mov @cp_close r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 byte[@cp_join]) (mov @cp_operand_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_next r11d) (jmp r11)))

(fn cp_next () (declare (naked) (link-name "cp_next"))
  (asm
    (mov dword[@cp_row] ebx) (cmp 0 byte[rbx+1]) (mov @cp_more r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_select r11d) (call r11)
    (mov dword[@cp_cluster] eax) (mov eax dword[@scan_cluster])
    (mov dword[@cp_end] eax) (mov eax dword[@scan_end])
    (mov dword[@cp_cursor] r14d) (mov @cp_skip_entry r11d) (jmp r11)))

(fn cp_more () (declare (naked) (link-name "cp_more"))
  (asm
    (cmp 2 byte[@cp_join]) (mov @xc_total r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@cp_matched_row]) (mov @cp_operand_done r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@cp_first] eax) (test eax eax) (mov @cp_operand_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@cp_row] ebx) (lea [rbx+148] r14d)
    (mov dword[rbx+168] edi) (xor ecx ecx) (mov @search_name r11d) (call r11)
    (mov @cp_is_target r11d) (call r11) (test eax eax) (mov @cp_operand_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rbx+4] esi) (mov @write r11d) (call r11) (mov @newline r11d) (call r11)
    (mov @cp_lost esi) (mov @label_diagnostic r11d) (call r11) (or 128 byte[@cp_flags]) (mov @cp_operand_done r11d) (jmp r11)))

; compare the selected directory and expanded leaf, even when the
; destination has no directory entry yet. a device is never an alias.
(fn cp_is_target () (declare (naked) (link-name "cp_is_target"))
  (asm
    (xor eax eax) (mov @cp_rows edi)
    (cmp 0 byte[rdi+2]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rbx+160] ecx) (cmp dword[rdi+160] ecx) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rbx+164] ecx) (cmp dword[rdi+164] ecx) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rbx+168] esi) (mov dword[rdi+168] edi) (mov @cp_alias r11d) (jmp r11)))

(fn cp_alias () (declare (naked) (link-name "cp_alias"))
  (asm
    (mov byte[rsi] cl) (inc esi) (cmp byte[rdi] cl) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc edi) (test cl cl) (mov @cp_alias r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc eax) (ret)))

(fn cp_operand_done () (declare (naked) (link-name "cp_operand_done"))
  (asm
    (mov dword[@cp_row] ebx) (cmp dword[@cp_last] ebx) (mov @cp_last_row r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 192 ebx) (mov @cp_open r11d) (jmp r11)))

(fn cp_last_row () (declare (naked) (link-name "cp_last_row"))
  (asm
    (cmp 0 byte[@cp_match]) (mov @cp_no_match r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[@cp_first]) (mov @xc_total r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 128 byte[@cp_flags]) (mov @cp_lost_close r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_rows eax) (add 192 eax) (cmp dword[@cp_last] eax) (mov @cp_finish r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2 byte[@cp_join]) (mov @cp_empty_pair r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_finish r11d) (jmp r11)))

; flush a final marker on an append only in ascii mode. if no other
; file was opened, this is a write to the source itself.
(fn cp_finish () (declare (naked) (link-name "cp_finish"))
  (asm
    (test 16 byte[@cp_flags]) (mov @cp_close r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 64 byte[@cp_flags]) (mov @cp_close r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@cp_first] eax) (cmp dword[@cp_old] eax) (mov @cp_close r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp dword[@cp_cursor] eax) (mov @cp_close r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[@cp_rows] al) (or byte[@cp_flags] al) (mov @cp_set_mode r11d) (call r11)
    (cmp 1 byte[@cp_ascii]) (mov @cp_close r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_lost_close r11d) (jmp r11)))

(fn cp_lost_close () (declare (naked) (link-name "cp_lost_close"))
  (asm
    (mov @cp_lost esi) (mov @label_diagnostic r11d) (call r11) (or 128 byte[@cp_flags])
    (mov @cp_close r11d) (jmp r11)))

(fn cp_empty_pair () (declare (naked) (link-name "cp_empty_pair"))
  (asm
    (mov @newline r11d) (call r11) (mov @dir_file esi) (mov @cp_nul edi) (add 11 edi) (mov @cp_report r11d) (call r11)
    (mov @cp_handle esi) (mov @cp_rows edi) (add 4 edi) (mov @cp_named_error r11d) (jmp r11)))

(fn cp_no_match () (declare (naked) (link-name "cp_no_match"))
  (asm
    (test 16 byte[@cp_flags]) (mov @xc_total r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rbx+148] r14d) (mov dword[rbx+168] edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11) (mov @dir_file esi) (lea [rbx+4] edi) (mov @cp_named_error r11d) (jmp r11)))

; build the destination with positional fcb substitution.
(fn cp_close () (declare (naked) (link-name "cp_close"))
  (asm
    (mov @cp_rows ebx) (mov @cp_select r11d) (call r11)
    (cmp 1 byte[rbx+2]) (mov @cp_output r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rbx+2]) (mov @cp_discard r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_key r11d) (call r11)
    (mov dword[rbx+168] esi) (mov @shell_device r11d) (call r11) (test eax eax) (mov @cp_protected r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_write r11d) (jmp r11)))

; in a paired wildcard list, replace question marks in every later
; input with the corresponding bytes of the primary match.
(fn cp_pair () (declare (naked) (link-name "cp_pair"))
  (asm
    (mov @cp_key r11d) (call r11) (mov @lookup r11d) (call r11) (test eax eax) (mov @cp_pair_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 byte[r14+11]) (mov @cp_pair_directory r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_found r11d) (jmp r11)))

(fn cp_pair_missing () (declare (naked) (link-name "cp_pair_missing"))
  (asm
    (mov dword[@cp_row] ebx) (lea [rbx+4] esi) (mov @write r11d) (call r11) (mov @newline r11d) (call r11)
    (mov @cp_is_target r11d) (call r11) (test eax eax) (mov @cp_overwritten r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_file esi) (mov @cp_pair_error r11d) (jmp r11)))

(fn cp_pair_directory () (declare (naked) (link-name "cp_pair_directory"))
  (asm
    (mov dword[@cp_row] ebx) (lea [rbx+4] esi) (mov @write r11d) (call r11) (mov @newline r11d) (call r11)
    (mov @dir_denied esi) (mov @cp_pair_error r11d) (jmp r11)))

; on a failed second open, error_on_source closes the old source
; handle which now belongs to the output. a later error keeps the
; accumulated bytes. both cases terminate the primary search.
(fn cp_pair_error () (declare (naked) (link-name "cp_pair_error"))
  (asm
    (lea [rbx+4] edi) (mov @cp_report r11d) (call r11)
    (mov 1 byte[@cp_join]) (and 127 byte[@cp_flags])
    (mov @cp_rows eax) (add 384 eax) (cmp dword[@cp_row] eax) (mov @cp_close r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_handle esi) (mov @cp_rows edi) (add 4 edi) (mov @cp_report r11d) (call r11)
    (mov 0 dword[@cp_used]) (mov @cp_close r11d) (jmp r11)))

(fn cp_key () (declare (naked) (link-name "cp_key"))
  (asm
    (mov dword[@cp_first] r15d) (mov @name edi) (xor ecx ecx) (mov @cp_substitute r11d) (jmp r11)))

(fn cp_substitute () (declare (naked) (link-name "cp_substitute"))
  (asm
    (mov byte[r15+rcx] al) (cmp 63 byte[rdi+rcx]) (mov @cp_keep r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov al byte[rdi+rcx]) (mov @cp_keep r11d) (jmp r11)))

(fn cp_keep () (declare (naked) (link-name "cp_keep"))
  (asm
    (inc ecx) (cmp 11 ecx) (mov @cp_substitute r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @name r14d) (mov dword[rbx+168] edi) (xor ecx ecx) (mov @search_name r11d) (call r11)
    (ret)))

(fn cp_write () (declare (naked) (link-name "cp_write"))
  (asm
    (mov @fat_mirrors r11d) (call r11) (test eax eax) (mov @cp_protected r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11) (test eax eax) (mov @cp_new r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@cp_join]) (mov @cp_existing r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp dword[@cp_first] r14d) (mov @cp_self r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_existing r11d) (jmp r11)))

(fn cp_existing () (declare (naked) (link-name "cp_existing"))
  (asm
    (test 23 byte[r14+11]) (mov @cp_protected r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@cp_used]) (mov @cp_new r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11) (test eax eax) (mov @cp_protected r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] r12d) (mov @release r11d) (call r11) (mov 229 byte[r14]) (mov @cp_resume r11d) (jmp r11)))

(fn cp_new () (declare (naked) (link-name "cp_new"))
  (asm
    (cmp 0 dword[@cp_used]) (mov @cp_resume r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 128 byte[@cp_flags]) (mov @cp_header r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[@cp_rows] al) (mov byte[@cp_flags] dl) (and 3 dl) (or dl al)
    (mov @cp_set_mode r11d) (call r11) (cmp 1 byte[@cp_ascii]) (mov @cp_header r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@cp_used] edi) (cmp 0x400000 edi) (mov @cp_full r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 26 byte[rdi+0xc00000]) (inc dword[@cp_used]) (mov @cp_header r11d) (jmp r11)))

(fn cp_header () (declare (naked) (link-name "cp_header"))
  (asm
    (mov @cp_meta r15d) (mov r15d edi) (xor eax eax) (mov 32 ecx) (rep stosb)
    (cmp 0 byte[@cp_join]) (mov @cp_stamp r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@cp_first] esi) (cmp @cp_con esi) (mov @cp_stamp r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[rsi+22] eax) (mov eax dword[r15+22])
    (mov @cp_store r11d) (jmp r11)))

(fn cp_stamp () (declare (naked) (link-name "cp_stamp"))
  (asm
    (mov r15d r10d) (mov @fat_stamp r11d) (call r11) (mov @cp_store r11d) (jmp r11)))

(fn cp_store () (declare (naked) (link-name "cp_store"))
  (asm
    (mov dword[@cp_used] eax) (mov eax dword[r15+28])
    (mov 0xc00000 ebp) (mov @store_file r11d) (call r11) (test eax eax) (mov @cp_full r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_protected r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (test 4 byte[@cp_flags]) (mov @cp_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r13d r14d) (mov @check_chain r11d) (call r11) (test eax eax) (mov @cp_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] ebp) (mov dword[@cp_used] ebx) (mov 0xc00000 esi)
    (mov @xc_verify r11d) (call r11) (test eax eax) (mov @cp_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_success r11d) (jmp r11)))

; unless /b is in effect, a device write ends at the first ctrl-z.
; leave the count and operand list on the regular output stream.
(fn cp_output () (declare (naked) (link-name "cp_output"))
  (asm
    (mov 2 byte[@cp_ascii]) (mov byte[@cp_flags] al) (mov @cp_set_mode r11d) (call r11)
    (mov byte[rbx+192] al) (mov @cp_set_mode r11d) (call r11)
    (mov byte[@cp_flags] al) (or byte[rbx] al) (mov @cp_set_mode r11d) (call r11)
    (mov @filter_detach r11d) (call r11) (mov 0xc00000 esi) (mov dword[@cp_used] ecx) (mov @cp_emit r11d) (jmp r11)))

(fn cp_emit () (declare (naked) (link-name "cp_emit"))
  (asm
    (test ecx ecx) (mov @cp_flush r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (cmp 26 al) (mov @cp_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@cp_ascii]) (mov @cp_flush r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cp_byte r11d) (jmp r11)))

(fn cp_byte () (declare (naked) (link-name "cp_byte"))
  (asm
    (mov @putc r11d) (call r11) (dec ecx) (mov @cp_emit r11d) (jmp r11)))

(fn cp_flush () (declare (naked) (link-name "cp_flush"))
  (asm
    (mov @filter_attach r11d) (call r11) (mov @cp_discard r11d) (jmp r11)))

(fn cp_discard () (declare (naked) (link-name "cp_discard"))
  (asm
    (cmp 0 dword[@cp_used]) (mov @cp_resume r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_success r11d) (jmp r11)))

(fn cp_success () (declare (naked) (link-name "cp_success"))
  (asm
    (inc dword[@xc_count]) (mov @cp_resume r11d) (jmp r11)))

(fn cp_resume () (declare (naked) (link-name "cp_resume"))
  (asm
    (mov dword[@cp_deferred] edx) (test edx edx) (mov @dir_simple r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2 byte[@cp_join]) (mov @cp_next_pair r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@cp_join]) (mov @xc_total r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 dword[@cp_first]) (mov 0 dword[@cp_used])
    (mov dword[@cp_row] ebx) (mov 2 byte[@cp_ascii])
    (mov byte[@cp_flags] al) (mov @cp_set_mode r11d) (call r11)
    (mov byte[rbx] al) (mov @cp_set_mode r11d) (call r11) (mov @cp_next r11d) (jmp r11)))

(fn cp_next_pair () (declare (naked) (link-name "cp_next_pair"))
  (asm
    (mov dword[@cp_last] ebx) (cmp 0 byte[rbx+1]) (mov @xc_total r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cp_rows ebx) (add 192 ebx) (mov ebx dword[@cp_row])
    (mov dword[@cp_pair_scan] eax) (mov eax dword[@cp_cluster])
    (mov dword[@cp_pair_limit] eax) (mov eax dword[@cp_end])
    (mov dword[@cp_seed] eax) (mov eax dword[@cp_cursor]) (mov 1 byte[@cp_shifted])
    (mov 0 dword[@cp_first]) (mov 0 dword[@cp_used]) (mov 1 byte[@cp_ascii])
    (mov byte[@cp_flags] al) (mov @cp_set_mode r11d) (call r11)
    (mov byte[rbx] al) (mov @cp_set_mode r11d) (call r11) (mov @cp_next r11d) (jmp r11)))

(fn cp_self () (declare (naked) (link-name "cp_self"))
  (asm
    (mov @xc_same esi) (mov @cp_error r11d) (jmp r11)))

(fn cp_full () (declare (naked) (link-name "cp_full"))
  (asm
    (mov @xc_full esi) (mov @cp_error r11d) (jmp r11)))

(fn cp_denied () (declare (naked) (link-name "cp_denied"))
  (asm
    (mov @denied esi) (mov @cp_error r11d) (jmp r11)))

(fn cp_error () (declare (naked) (link-name "cp_error"))
  (asm
    (mov @label_diagnostic r11d) (call r11) (mov @xc_total r11d) (jmp r11)))

(fn cp_protected () (declare (naked) (link-name "cp_protected"))
  (asm
    (mov @dir_denied esi) (mov @cp_rows edi) (add 4 edi) (mov @cp_named_error r11d) (jmp r11)))

(fn cp_named_error () (declare (naked) (link-name "cp_named_error"))
  (asm
    (mov @cp_report r11d) (call r11) (mov @xc_total r11d) (jmp r11)))

(fn cp_report () (declare (naked) (link-name "cp_report"))
  (asm
    (mov @filter_detach r11d) (call r11) (mov @write r11d) (call r11) (mov edi esi) (mov @write r11d) (call r11) (mov @newline r11d) (call r11) (mov @filter_attach r11d) (jmp r11)))
