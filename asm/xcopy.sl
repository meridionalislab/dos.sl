; Copyright (c) 2026 David Lucius Severus

(static xc_number (Str 32) (declare (used) (link-name "xc_number")) "Invalid number of parameters\r\n")
(static xc_extra (Str 40) (declare (used) (link-name "xc_extra")) "Invalid number of parameters - ")
(static xc_path (Str 24) (declare (used) (link-name "xc_path")) "Invalid path\r\n")
(static xc_long (Str 24) (declare (used) (link-name "xc_long")) "Path too long\r\n")
(static xc_cycle (Str 32) (declare (used) (link-name "xc_cycle")) "Cannot perform a cyclic copy\r\n")
(static xc_same (Str 40) (declare (used) (link-name "xc_same")) "File cannot be copied onto itself\r\n")
(static xc_from (Str 48) (declare (used) (link-name "xc_from")) "Cannot XCOPY from a reserved device\r\n")
(static xc_to (Str 48) (declare (used) (link-name "xc_to")) "Cannot XCOPY to a reserved device\r\n")
(static xc_full (Str 32) (declare (used) (link-name "xc_full")) "Insufficient disk space\r\n")
(static xc_mkdir (Str 32) (declare (used) (link-name "xc_mkdir")) "Unable to create directory\r\n")
(static xc_read (Str 32) (declare (used) (link-name "xc_read")) "Reading source file(s)...\r\n")
(static xc_wait (Str 40) (declare (used) (link-name "xc_wait")) "Press any key to begin copying file(s)")
(static xc_ask (Str 16) (declare (used) (link-name "xc_ask")) " (Y/N)?")
(static xc_does (Str 8) (declare (used) (link-name "xc_does")) "Does ")
(static xc_which (Str 96) (declare (used) (link-name "xc_which")) " specify a file name\r\nor directory name on the target\r\n(F = file, D = directory)?")
; share the comp masks and attrib visitation bitmap between shell commands.
(static xc_src (Array u8 144) (declare (section ".data") (mutable) (used) (link-name "xc_src")))
(static xc_dst (Array u8 144) (declare (section ".data") (mutable) (used) (link-name "xc_dst")))
(static xc_flags u8 (declare (section ".data") (mutable) (used) (link-name "xc_flags")))
(static xc_since u16 (declare (section ".data") (mutable) (used) (link-name "xc_since")))
(static xc_count u32 (declare (section ".data") (mutable) (used) (link-name "xc_count")))
(static xc_matched u8 (declare (section ".data") (mutable) (used) (link-name "xc_matched")))
(static xc_source u32 (declare (section ".data") (mutable) (used) (link-name "xc_source")))
(static xc_left u32 (declare (section ".data") (mutable) (used) (link-name "xc_left")))
(static xc_right u32 (declare (section ".data") (mutable) (used) (link-name "xc_right")))

; keep both paths private until all switches have passed validation.
(fn xcopy_command () (declare (naked) (link-name "xcopy_command"))
  (asm
    (mov 4 byte[@errorlevel]) (mov 0 byte[@xc_flags]) (mov 0 word[@xc_since])
    (mov 0 dword[@xc_count]) (mov 0 byte[@xc_matched]) (mov 0 word[@xc_dst])
    (mov dword[@cmd_start] esi) (add 5 esi) (xor r13d r13d) (xor ebp ebp)
    (mov @xc_parse r11d) (jmp r11)))

(fn xc_parse () (declare (naked) (link-name "xc_parse"))
  (asm
    (mov esi r15d)
    (mov @parser_skip r11d) (call r11)
    (lodsb) (test al al)
    (mov @xc_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_src edi) (mov @xc_dst edx) (test r13d r13d) (cmovne edx edi)
    (mov @file_argument r11d) (call r11)
    (test edx edx)
    (mov @xc_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp @file_switch edx)
    (mov @xc_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_extra eax) (cmp @file_extra edx) (cmove eax edx)
    (mov @xc_detail r11d) (jmp r11)))

(fn xc_next () (declare (naked) (link-name "xc_next"))
  (asm
    (mov 1 edx)
    (mov @file_after r11d) (call r11)
    (mov @xc_parse r11d) (jmp r11)))

(fn xc_switch () (declare (naked) (link-name "xc_switch"))
  (asm
    (mov esi r14d) (sub ebx r14d) (mov byte[rbx+1] al) (or 32 al)
    (cmp 100 al)
    (mov @xc_date r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 r14d)
    (mov @xc_detail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor edi edi) (mov 1 ecx) (cmp 115 al) (cmove ecx edi)
    (mov 2 ecx) (cmp 101 al) (cmove ecx edi)
    (mov 4 ecx) (cmp 97 al) (cmove ecx edi)
    (mov 8 ecx) (cmp 109 al) (cmove ecx edi)
    (mov 16 ecx) (cmp 118 al) (cmove ecx edi)
    (mov 32 ecx) (cmp 112 al) (cmove ecx edi)
    (mov 64 ecx) (cmp 119 al) (cmove ecx edi)
    (test edi edi)
    (mov @xc_detail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test dil byte[@xc_flags])
    (mov @xc_detail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 255 eax) (mov 243 ecx) (test 12 edi) (cmovne ecx eax)
    (and al byte[@xc_flags]) (or dil byte[@xc_flags])
    (mov @xc_next r11d) (jmp r11)))

; validate calendar fields without changing the dos clock.
(fn xc_date () (declare (naked) (link-name "xc_date"))
  (asm
    (cmp 2 r14d)
    (mov @xc_no_args r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rbx+2])
    (mov @xc_detail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 word[@xc_since])
    (mov @xc_detail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov esi r14d) (lea [rbx+3] esi)
    (mov @clock_number r11d) (call r11)
    (mov eax ecx) (cmp 45 byte[rsi])
    (mov @xc_bad_param r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi)
    (mov @clock_number r11d) (call r11)
    (mov eax edi) (cmp 45 byte[rsi])
    (mov @xc_bad_param r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi)
    (mov @clock_number r11d) (call r11)
    (cmp r14d esi)
    (mov @xc_bad_param r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp r8d esi)
    (mov @xc_bad_param r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rax+1900] ebx) (cmp 100 eax) (cmovae eax ebx)
    (lea [rbx-1980] eax) (shl 9 eax) (mov ecx edx) (shl 5 edx)
    (or edx eax) (or edi eax) (mov ax word[@xc_since])
    (mov @clock_day_index r11d) (call r11)
    (test eax eax)
    (mov @xc_invalid_date r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov r14d esi)
    (mov @xc_next r11d) (jmp r11)))

(fn xc_invalid_date () (declare (naked) (link-name "xc_invalid_date"))
  (asm
    (mov @clock_bad_date esi)
    (mov @xc_error r11d) (jmp r11)))

(fn xc_bad_param () (declare (naked) (link-name "xc_bad_param"))
  (asm
    (mov r14d esi) (mov @assign_invalid edx)
    (mov @xc_detail r11d) (jmp r11)))

(fn xc_no_args () (declare (naked) (link-name "xc_no_args"))
  (asm
    (mov @xc_number esi)
    (mov @xc_error r11d) (jmp r11)))

(fn xc_detail () (declare (naked) (link-name "xc_detail"))
  (asm
    (mov 0 byte[rsi]) (mov edx esi)
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov r15d esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @xc_total r11d) (jmp r11)))

(fn xc_error () (declare (naked) (link-name "xc_error"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @xc_total r11d) (jmp r11)))

; the output field is nine characters wide, including a zero count.
(fn xc_total () (declare (naked) (link-name "xc_total"))
  (asm
    (mov dword[@xc_count] eax) (mov 8 ecx) (mov 10 edi)
    (mov @xc_digits r11d) (jmp r11)))

(fn xc_digits () (declare (naked) (link-name "xc_digits"))
  (asm
    (cmp 10 eax)
    (mov @xc_pad r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (xor edx edx) (div edi) (dec ecx)
    (mov @xc_digits r11d) (jmp r11)))

(fn xc_pad () (declare (naked) (link-name "xc_pad"))
  (asm
    (mov 32 al)
    (mov @putc r11d) (call r11)
    (dec ecx)
    (mov @xc_pad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@xc_count] eax)
    (mov @decimal r11d) (call r11)
    (mov @copied esi) (add 9 esi)
    (mov @message r11d) (jmp r11)))

(fn xc_ready () (declare (naked) (link-name "xc_ready"))
  (asm
    (test r13d r13d)
    (mov @xc_no_args r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_src esi)
    (mov @comp_drive r11d) (call r11)
    (mov @tree_drive esi) (test eax eax)
    (mov @xc_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_dst esi)
    (mov @comp_drive r11d) (call r11)
    (mov @tree_drive esi) (test eax eax)
    (mov @xc_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_src esi)
    (mov @xc_leaf r11d) (call r11)
    (mov ebx esi)
    (mov @xc_device r11d) (call r11)
    (mov @xc_from esi) (test eax eax)
    (mov @xc_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov @xc_src esi) (mov @comp_mask1 edi)
    (mov @comp_directory r11d) (call r11)
    (mov @xc_path esi) (test eax eax)
    (mov @xc_error r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov eax dword[@xc_source])
    (mov @xc_src esi)
    (mov @xc_leaf r11d) (call r11)
    (mov esi dword[@xc_left])
    (mov @xc_dst esi) (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @xc_dir r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @xc_dst esi)
    (mov @xc_leaf r11d) (call r11)
    (cmp ebx esi)
    (mov @xc_dir r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @xc_mask r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @xc_which_target r11d) (jmp r11)))

; return the final component in ebx, the terminator in esi and wildcard in ecx.
(fn xc_leaf () (declare (naked) (link-name "xc_leaf"))
  (asm
    (mov esi ebx) (xor ecx ecx)
    (mov @xc_scan r11d) (jmp r11)))

(fn xc_scan () (declare (naked) (link-name "xc_scan"))
  (asm
    (lodsb) (cmp 92 al) (cmove esi ebx) (cmp 58 al) (cmove esi ebx)
    (cmp 42 al) (cmove esi ecx) (cmp 63 al) (cmove esi ecx)
    (test al al)
    (mov @xc_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (ret)))

(fn xc_device () (declare (naked) (link-name "xc_device"))
  (asm
    (mov dword[rsi] eax) (cmp 0x4c554e eax)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4e4f43 eax)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x585541 eax)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4e5250 eax)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fail r11d) (jmp r11)))

(fn xc_which_target () (declare (naked) (link-name "xc_which_target"))
  (asm
    (mov @xc_does esi)
    (mov @write r11d) (call r11)
    (mov ebx esi)
    (mov @write r11d) (call r11)
    (mov @xc_which esi)
    (mov @write r11d) (call r11)
    (mov @xc_input r11d) (call r11)
    (cmp 3 al)
    (mov @xc_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 70 al)
    (mov @xc_mask r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 68 al)
    (mov @xc_which_target r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @xc_dir r11d) (jmp r11)))

(fn xc_dir () (declare (naked) (link-name "xc_dir"))
  (asm
    (mov @xc_dst esi)
    (mov @xc_leaf r11d) (call r11)
    (lea [rsi+1] eax) (cmp esi ebx) (cmovne eax esi)
    (mov @xc_all r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 word[rsi-1])
    (mov @xc_all r11d) (jmp r11)))

(fn xc_all () (declare (naked) (link-name "xc_all"))
  (asm
    (mov esi dword[@xc_right])
    (mov @comp_mask2 edi) (mov 11 ecx) (mov 63 al) (rep stosb)
    (mov @xc_target_ready r11d) (jmp r11)))

(fn xc_mask () (declare (naked) (link-name "xc_mask"))
  (asm
    (mov ebx dword[@xc_right]) (mov @xc_dst r15d) (mov @comp_mask2 edi)
    (mov @comp_split r11d) (call r11)
    (mov @xc_target_ready r11d) (jmp r11)))

; read directly from the redirected input or resume the waiting shell.
(fn xc_input () (declare (naked) (link-name "xc_input"))
  (asm
    (mov dword[@stream_pos] esi) (test esi esi)
    (mov @xc_console r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@stream_end] esi)
    (mov @xc_eof r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (mov esi dword[@stream_pos])
    (mov @xc_key r11d) (jmp r11)))

(fn xc_console () (declare (naked) (link-name "xc_console"))
  (asm
    (push rbx) (mov 11 byte[@filter_wait])
    (mov @poll r11d) (jmp r11)))

(fn xc_resume () (declare (naked) (link-name "xc_resume"))
  (asm
    (pop rbx) (mov 0 byte[@filter_wait])
    (mov @xc_key r11d) (jmp r11)))

(fn xc_eof () (declare (naked) (link-name "xc_eof"))
  (asm
    (mov 3 al) (ret)))

(fn xc_key () (declare (naked) (link-name "xc_key"))
  (asm
    (cmp 3 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rax)
    (mov @putc r11d) (call r11)
    (mov @newline r11d) (call r11)
    (pop rax)
    (mov @uppercase r11d) (jmp r11)))

(fn xc_cancel () (declare (naked) (link-name "xc_cancel"))
  (asm
    (mov 2 byte[@errorlevel])
    (mov @xc_total r11d) (jmp r11)))

; the directory parser leaves parent_dir at the deepest valid prefix.
; check all of its parents before creating any new directories.
(fn xc_target_ready () (declare (naked) (link-name "xc_target_ready"))
  (asm
    (test 1 byte[@xc_flags])
    (mov @xc_begin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_dst esi) (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (mov dword[@parent_dir] eax) (mov 128 ebx)
    (mov @xc_ancestor r11d) (jmp r11)))

(fn xc_ancestor () (declare (naked) (link-name "xc_ancestor"))
  (asm
    (mov @xc_cycle esi) (cmp dword[@xc_source] eax)
    (mov @xc_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax)
    (mov @xc_begin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ebx)
    (mov @xc_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 eax)
    (mov @xc_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[@fat_limit] eax)
    (mov @xc_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @cluster_address r11d) (call r11)
    (movzx word[rax+58] eax)
    (mov @xc_ancestor r11d) (jmp r11)))

(fn xc_begin () (declare (naked) (link-name "xc_begin"))
  (asm
    (test 64 byte[@xc_flags])
    (mov @xc_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_wait esi)
    (mov @write r11d) (call r11)
    (mov @xc_input r11d) (call r11)
    (cmp 3 al)
    (mov @xc_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_start r11d) (jmp r11)))

(fn xc_start () (declare (naked) (link-name "xc_start"))
  (asm
    (mov 0 byte[@errorlevel])
    (mov @attrib_visited edi) (mov 256 ecx) (xor eax eax) (rep stosd)
    (mov dword[@xc_source] eax) (mov eax dword[@parent_dir])
    (mov @xc_walk r11d) (call r11)
    (test eax eax)
    (mov @xc_total r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@xc_matched])
    (mov @xc_total r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @find_absent esi)
    (mov @write r11d) (call r11)
    (mov @comp_mask1 r14d) (mov @comp_line edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11)
    (mov @comp_line esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @xc_total r11d) (jmp r11)))

; only /s /e requires empty directories. otherwise defer creation
; until the first selected file in a subtree.
(fn xc_ensure () (declare (naked) (link-name "xc_ensure"))
  (asm
    (mov dword[@xc_right] edi) (mov 0 byte[rdi])
    (mov @xc_dst esi) (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @xc_dst esi)
    (mov @xc_ensure_next r11d) (jmp r11)))

(fn xc_ensure_next () (declare (naked) (link-name "xc_ensure_next"))
  (asm
    (lodsb) (test al al)
    (mov @xc_resolve r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al)
    (mov @xc_ensure_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rsi-1] ecx) (cmp @xc_dst ecx)
    (mov @xc_ensure_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rsi-2])
    (mov @xc_ensure_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rsi) (mov 0 byte[rcx]) (mov @xc_dst esi) (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @xc_ensure_done r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @xc_dst esi)
    (mov @make_dir r11d) (call r11)
    (mov @xc_ensure_done r11d) (jmp r11)))

(fn xc_ensure_done () (declare (naked) (link-name "xc_ensure_done"))
  (asm
    (pop rsi) (mov 92 byte[rsi-1]) (test eax eax)
    (mov @xc_ensure_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @xc_no_dir r11d) (jmp r11)))

(fn xc_resolve () (declare (naked) (link-name "xc_resolve"))
  (asm
    (mov @xc_dst esi) (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @xc_no_dir r11d) (jmp r11)))

(fn xc_no_dir () (declare (naked) (link-name "xc_no_dir"))
  (asm
    (mov @xc_mkdir esi)
    (mov @xc_abort r11d) (jmp r11)))

(fn xc_too_long () (declare (naked) (link-name "xc_too_long"))
  (asm
    (mov @xc_long esi)
    (mov @xc_abort r11d) (jmp r11)))

(fn xc_corrupt () (declare (naked) (link-name "xc_corrupt"))
  (asm
    (mov @xc_path esi)
    (mov @xc_abort r11d) (jmp r11)))

(fn xc_abort () (declare (naked) (link-name "xc_abort"))
  (asm
    (mov 4 byte[@errorlevel])
    (mov @xc_report r11d) (jmp r11)))

(fn xc_report () (declare (naked) (link-name "xc_report"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @fail r11d) (jmp r11)))

; walk files first, then visible subdirectories. keep the two path ends
; and the entire source cursor on the stack during a transfer or descent.
(fn xc_walk () (declare (naked) (link-name "xc_walk"))
  (asm
    (mov @attrib_visited edi) (mov dword[@parent_dir] eax)
    (bts eax dword[rdi])
    (mov @xc_corrupt r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov byte[@xc_flags] al) (and 3 al) (cmp 3 al)
    (mov @xc_files r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@parent_dir] eax) (push rax)
    (mov @xc_ensure r11d) (call r11)
    (pop rdx) (mov edx dword[@parent_dir]) (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_files r11d) (jmp r11)))

(fn xc_files () (declare (naked) (link-name "xc_files"))
  (asm
    (xor r12d r12d)
    (mov @xc_pattern r11d) (call r11)
    (mov @xc_first r11d) (jmp r11)))

(fn xc_pattern () (declare (naked) (link-name "xc_pattern"))
  (asm
    (test r12d r12d)
    (mov @attrib_children r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @comp_mask1 esi) (mov @name edi) (mov 11 ecx) (rep movsb) (ret)))

(fn xc_first () (declare (naked) (link-name "xc_first"))
  (asm
    (mov @lookup r11d) (call r11)
    (mov @xc_entry r11d) (jmp r11)))

(fn xc_next_entry () (declare (naked) (link-name "xc_next_entry"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @xc_entry r11d) (jmp r11)))

(fn xc_entry () (declare (naked) (link-name "xc_entry"))
  (asm
    (test eax eax)
    (mov @xc_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 byte[r14])
    (mov @xc_next_entry r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r14+11] eax) (and 22 eax) (cmp r12d eax)
    (mov @xc_next_entry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (push r14) (push r12)
    (mov dword[@parent_dir] eax) (push rax)
    (mov dword[@scan_cluster] eax) (push rax)
    (mov dword[@scan_end] eax) (push rax)
    (mov dword[@xc_left] eax) (push rax)
    (mov dword[@xc_right] eax) (push rax))
  (asm
    (mov @xc_child r11d) (mov @xc_file r10d) (test r12d r12d) (cmovne r11d r10d))
  (asm
    (call r10)
    (pop rdx) (mov edx dword[@xc_right])
    (pop rdx) (mov edx dword[@xc_left])
    (pop rdx) (mov edx dword[@scan_end])
    (pop rdx) (mov edx dword[@scan_cluster])
    (pop rdx) (mov edx dword[@parent_dir])
    (pop r12) (pop r14) (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_pattern r11d) (call r11)
    (mov @xc_next_entry r11d) (jmp r11)))

(fn xc_end () (declare (naked) (link-name "xc_end"))
  (asm
    (test r12d r12d)
    (mov @success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 1 byte[@xc_flags])
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @attrib_children r11d) (call r11)
    (mov @xc_first r11d) (jmp r11)))

(fn xc_child () (declare (naked) (link-name "xc_child"))
  (asm
    (mov @check_child r11d) (call r11)
    (test eax eax)
    (mov @xc_corrupt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@xc_left] edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11)
    (mov edi eax) (sub @xc_src eax) (cmp 126 eax)
    (mov @xc_too_long r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 92 word[rdi]) (inc edi) (mov edi dword[@xc_left])
    (mov dword[@xc_right] edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11)
    (mov edi eax) (sub @xc_dst eax) (cmp 126 eax)
    (mov @xc_too_long r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 92 word[rdi]) (inc edi) (mov edi dword[@xc_right])
    (movzx word[r14+26] eax) (mov eax dword[@parent_dir])
    (mov @xc_walk r11d) (jmp r11)))

(fn xc_file () (declare (naked) (link-name "xc_file"))
  (asm
    (mov 1 byte[@xc_matched])
    (mov word[@xc_since] ax) (cmp ax word[r14+24])
    (mov @success r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (test 12 byte[@xc_flags])
    (mov @xc_show r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 32 byte[r14+11])
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_show r11d) (jmp r11)))

(fn xc_show () (declare (naked) (link-name "xc_show"))
  (asm
    (mov dword[@xc_left] edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11)
    (mov edi eax) (sub @xc_src eax) (cmp 127 eax)
    (mov @xc_too_long r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test 32 byte[@xc_flags])
    (mov @xc_confirm r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@xc_count])
    (mov @xc_list r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @xc_read esi)
    (mov @write r11d) (call r11)
    (mov @xc_list r11d) (jmp r11)))

(fn xc_list () (declare (naked) (link-name "xc_list"))
  (asm
    (mov @xc_src esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @xc_transfer r11d) (jmp r11)))

(fn xc_confirm () (declare (naked) (link-name "xc_confirm"))
  (asm
    (mov @xc_src esi)
    (mov @write r11d) (call r11)
    (mov @xc_ask esi)
    (mov @write r11d) (call r11)
    (mov @xc_input r11d) (call r11)
    (cmp 78 al)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 89 al)
    (mov @xc_transfer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al)
    (mov @xc_confirm r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 byte[@errorlevel])
    (mov @fail r11d) (jmp r11)))

; the shared store_file routine checks the destination chain and total
; required space before replacement. read the full source before any write.
(fn xc_transfer () (declare (naked) (link-name "xc_transfer"))
  (asm
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @xc_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r14d r15d) (mov 0xc00000 edi)
    (mov @read_file r11d) (call r11)
    (push r15)
    (mov @xc_ensure r11d) (call r11)
    (pop r15) (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @comp_mask2 esi) (mov @name edi) (xor ecx ecx)
    (mov @xc_substitute r11d) (jmp r11)))

(fn xc_substitute () (declare (naked) (link-name "xc_substitute"))
  (asm
    (lodsb) (movzx byte[r15+rcx] edx) (cmp 63 al) (cmove edx eax)
    (stosb) (inc ecx) (cmp 11 ecx)
    (mov @xc_substitute r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @name r14d) (mov dword[@xc_right] edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11)
    (mov edi eax) (sub @xc_dst eax) (cmp 127 eax)
    (mov @xc_too_long r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[@xc_right] esi)
    (mov @xc_device r11d) (call r11)
    (test eax eax)
    (mov @xc_reserved r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @xc_save r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_same esi) (cmp r15d r14d)
    (mov @xc_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_save r11d) (jmp r11)))

(fn xc_save () (declare (naked) (link-name "xc_save"))
  (asm
    (mov 0xc00000 ebp)
    (mov @store_file r11d) (call r11)
    (test eax eax)
    (mov @xc_disk_full r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_denied r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (test 16 byte[@xc_flags])
    (mov @xc_commit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r13d r14d)
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @xc_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r15+28] ebx) (cmp ebx dword[r14+28])
    (mov @xc_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r14+26] ebp) (mov 0xc00000 esi)
    (mov @xc_verify r11d) (call r11) (test eax eax) (mov @xc_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_commit r11d) (jmp r11)))

; compare the staged file against the newly linked volume before /m.
(fn xc_verify () (declare (naked) (link-name "xc_verify"))
  (asm
    (test ebx ebx)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebp eax)
    (mov @cluster_address r11d) (call r11)
    (mov eax edi) (mov dword[@unit] ecx) (cmp ecx ebx) (cmovb ebx ecx)
    (sub ecx ebx) (repe cmpsb)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ebp eax)
    (mov @fat_read r11d) (call r11)
    (mov eax ebp)
    (mov @xc_verify r11d) (jmp r11)))

(fn xc_commit () (declare (naked) (link-name "xc_commit"))
  (asm
    (inc dword[@xc_count]) (test 8 byte[@xc_flags])
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 223 byte[r15+11])
    (mov @success r11d) (jmp r11)))

(fn xc_disk_full () (declare (naked) (link-name "xc_disk_full"))
  (asm
    (mov 5 byte[@errorlevel]) (mov @xc_full esi)
    (mov @xc_report r11d) (jmp r11)))

(fn xc_reserved () (declare (naked) (link-name "xc_reserved"))
  (asm
    (mov @xc_to esi)
    (mov @write r11d) (call r11)
    (mov @fail r11d) (jmp r11)))

(fn xc_denied () (declare (naked) (link-name "xc_denied"))
  (asm
    (mov @denied esi)
    (mov @xc_abort r11d) (jmp r11)))
