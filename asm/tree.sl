; Copyright (c) 2026 David Lucius Severus

; preserve the original path spelling apart from the resolved directory
(static tree_path (Array u8 66) (declare (section ".data") (mutable) (used) (link-name "tree_path")))
(static tree_line (Array u8 148) (declare (section ".data") (mutable) (used) (link-name "tree_line")))
(static tree_id u8 (declare (section ".data") (mutable) (used) (link-name "tree_id")))
(static tree_flags u8 (declare (section ".data") (mutable) (used) (link-name "tree_flags")))
; a four megabyte volume holds fewer than 8192 data clusters
(static tree_visited (Array u32 256) (declare (section ".data") (mutable) (used) (link-name "tree_visited")))
(static tree_title (Str 32) (declare (used) (link-name "tree_title")) "Directory PATH listing")
(static tree_label (Str 16) (declare (used) (link-name "tree_label")) " for Volume ")
(static tree_empty (Str 32) (declare (used) (link-name "tree_empty")) "No sub-directories exist\r\n\n")
(static tree_invalid (Str 24) (declare (used) (link-name "tree_invalid")) "Invalid path - ")
(static tree_switch (Str 24) (declare (used) (link-name "tree_switch")) "Invalid switch - ")
(static tree_extra (Str 24) (declare (used) (link-name "tree_extra")) "Too many parameters - ")
(static tree_format (Str 40) (declare (used) (link-name "tree_format")) "Parameter format not correct - ")
(static tree_keyword (Str 24) (declare (used) (link-name "tree_keyword")) "Invalid keyword - ")
(static tree_drive (Str 32) (declare (used) (link-name "tree_drive")) "Invalid drive specification\r\n")

; bits zero and one select ascii and files
; bits two and three record a path and an invalid drive
(fn tree () (declare (naked) (link-name "tree"))
  (asm
    (mov byte[@default_drive] al) (inc al) (mov al byte[@tree_id])
    (mov 46 word[@tree_path]) (mov 0 byte[@tree_flags])
    (mov @tree_options r11d) (jmp r11)))

(fn tree_options () (declare (naked) (link-name "tree_options"))
  (asm
    (mov esi r12d) (lodsb) (test al al)
    (mov @tree_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @tree_options r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @tree_omitted r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @tree_token r11d) (jmp r11)))

(fn tree_omitted () (declare (naked) (link-name "tree_omitted"))
  (asm
    (mov esi r13d) (mov @tree_extra edx) (test 4 byte[@tree_flags])
    (mov @tree_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 4 byte[@tree_flags])
    (mov @tree_options r11d) (jmp r11)))

(fn tree_token () (declare (naked) (link-name "tree_token"))
  (asm
    (mov esi r13d) (lodsb) (cmp 32 al)
    (mov @tree_argument r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @tree_argument r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 43 al)
    (mov @tree_argument r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @tree_argument r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al)
    (mov @tree_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @tree_argument r11d) (jmp r11)))

(fn tree_argument () (declare (naked) (link-name "tree_argument"))
  (asm
    (mov r13d esi) (mov esi ecx) (sub r12d ecx)
    (cmp 47 byte[r12])
    (mov @tree_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @tree_keyword edx) (mov r12d edi) (mov 61 al) (repne scasb)
    (mov @tree_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @tree_extra edx) (test 4 byte[@tree_flags])
    (mov @tree_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @tree_format edx) (cmp 34 byte[r12])
    (mov @tree_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 43 byte[r12])
    (mov @tree_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 byte[r12])
    (mov @tree_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 4 byte[@tree_flags]) (mov r12d esi)
    (cmp 58 byte[rsi+1])
    (mov @tree_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lodsb) (inc esi) (or 32 al) (sub 96 al) (mov al byte[@tree_id])
    (add 64 al) (mov @drive_letter r11d) (call r11)
    (mov @tree_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 8 byte[@tree_flags])
    (mov @tree_copy r11d) (jmp r11)))

(fn tree_option () (declare (naked) (link-name "tree_option"))
  (asm
    (mov @tree_switch edx) (mov byte[r12+1] al) (or 32 al)
    (mov 1 bl) (cmp 97 al)
    (mov @tree_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 2 bl) (cmp 102 al)
    (mov @tree_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @tree_check r11d) (jmp r11)))

(fn tree_check () (declare (naked) (link-name "tree_check"))
  (asm
    (mov @tree_format eax) (cmp 58 byte[r12+2]) (cmove eax edx)
    (cmp 2 ecx)
    (mov @tree_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test bl byte[@tree_flags])
    (mov @tree_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or bl byte[@tree_flags])
    (mov @tree_options r11d) (jmp r11)))

(fn tree_copy () (declare (naked) (link-name "tree_copy"))
  (asm
    (cmp r13d esi)
    (mov @tree_delimiter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @tree_path edi) (mov 64 ecx)
    (mov @tree_letter r11d) (jmp r11)))

(fn tree_letter () (declare (naked) (link-name "tree_letter"))
  (asm
    (lodsb)
    (mov @uppercase r11d) (call r11)
    (stosb) (cmp r13d esi)
    (mov @tree_trim r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ecx)
    (mov @tree_letter r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @tree_invalid edx) (mov @tree_path r12d) (mov edi r13d)
    (mov @tree_error r11d) (jmp r11)))

; remove a single trailing separator unless it names the root
(fn tree_trim () (declare (naked) (link-name "tree_trim"))
  (asm
    (mov 0 byte[rdi]) (cmp 64 ecx)
    (mov @tree_delimiter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 byte[rdi-1])
    (mov @tree_delimiter r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 92 byte[rdi-2])
    (mov @tree_delimiter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[rdi-1])
    (mov @tree_delimiter r11d) (jmp r11)))

(fn tree_delimiter () (declare (naked) (link-name "tree_delimiter"))
  (asm
    (cmp 32 byte[rsi])
    (mov @tree_space r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 byte[rsi]) (lea [rsi+1] eax) (cmovne eax esi)
    (mov @tree_options r11d) (jmp r11)))

(fn tree_space () (declare (naked) (link-name "tree_space"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (cmp 44 byte[rsi]) (lea [rsi+1] eax) (cmove eax esi)
    (mov @tree_options r11d) (jmp r11)))

; diagnostics bypass redirection and include the offending argument
(fn tree_error () (declare (naked) (link-name "tree_error"))
  (asm
    (mov edx esi)
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (cmp 0 byte[@tree_flags])
    (mov @tree_detail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 32 byte[r12-1])
    (mov @tree_detail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 32 al)
    (mov @putc r11d) (call r11)
    (mov @tree_detail r11d) (jmp r11)))

(fn tree_detail () (declare (naked) (link-name "tree_detail"))
  (asm
    (mov r12d esi) (mov r13d ecx) (sub esi ecx)
    (mov @volume_char r11d) (call r11)
    (mov @tree_failed r11d) (jmp r11)))

(fn tree_failed () (declare (naked) (link-name "tree_failed"))
  (asm
    (mov @filter_attach r11d) (call r11)
    (mov 1 byte[@errorlevel])
    (mov @prompt r11d) (jmp r11)))

(fn tree_ready () (declare (naked) (link-name "tree_ready"))
  (asm
    (test 8 byte[@tree_flags])
    (mov @tree_header r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @filter_detach r11d) (call r11)
    (mov @tree_drive esi)
    (mov @write r11d) (call r11)
    (mov @tree_failed r11d) (jmp r11)))

(fn tree_header () (declare (naked) (link-name "tree_header"))
  (asm
    (mov @tree_title esi)
    (mov @write r11d) (call r11)
    (mov @volume_entry r11d) (call r11)
    (mov @tree_lookup_label r11d) (call r11)
    (mov dword[@volume_base] eax) (cmp 0x29 byte[rax+38])
    (mov @tree_location r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @serial_text esi) (inc esi)
    (mov @write r11d) (call r11)
    (mov dword[@volume_base] eax) (movzx word[rax+41] edx)
    (mov @hex_word r11d) (call r11)
    (mov 45 al)
    (mov @putc r11d) (call r11)
    (mov dword[@volume_base] eax) (movzx word[rax+39] edx)
    (mov @hex_word r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @tree_location r11d) (jmp r11)))

; trim the label even on redirected output
(fn tree_lookup_label () (declare (naked) (link-name "tree_lookup_label"))
  (asm
    (test edi edi)
    (mov @newline r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @tree_label esi)
    (mov @write r11d) (call r11)
    (mov edi esi) (mov 11 ecx)
    (mov @volume_trim r11d) (jmp r11)))

; dos writes the path terminator to the output handle
(fn tree_location () (declare (naked) (link-name "tree_location"))
  (asm
    (mov byte[@tree_id] al) (add 64 al) (mov @putc r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (mov @tree_path esi)
    (mov @write r11d) (call r11)
    (lea [rsi-1] edi) (xor eax eax)
    (mov @putc r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @tree_path esi) (mov 2 r12d)
    (cmp 0x5c5c word[rsi])
    (mov @tree_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rsi+1] eax) (cmp eax edi)
    (mov @tree_resolve r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 byte[rdi-1])
    (mov @tree_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @tree_resolve r11d) (jmp r11)))

; resolve one component at a time so that a parent above the root fails
; the shared path scanner writes only its temporary directory
(fn tree_resolve () (declare (naked) (link-name "tree_resolve"))
  (asm
    (mov esi r15d) (mov edi esi)
    (movzx byte[@tree_id] eax) (mov @drive_row r11d) (call r11)
    (mov eax dword[@path_drive])
    (lea [rax+4] edx) (add 8 eax) (cmp 92 byte[r15]) (cmove edx eax)
    (mov @path_begin r11d) (call r11)
    (mov @tree_component r11d) (jmp r11)))

(fn tree_component () (declare (naked) (link-name "tree_component"))
  (asm
    (mov r15d esi)
    (mov dword[@path_drive] eax) (mov dword[rax+4] eax) (cmp eax dword[@parent_dir])
    (mov @tree_boundary r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x2e2e word[rsi])
    (mov @tree_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @tree_boundary r11d) (jmp r11)))

(fn tree_boundary () (declare (naked) (link-name "tree_boundary"))
  (asm
    (movzx byte[r15] ebp) (test ebp ebp)
    (mov @tree_descend r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 ebp)
    (mov @tree_descend r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r15d)
    (mov @tree_boundary r11d) (jmp r11)))

(fn tree_descend () (declare (naked) (link-name "tree_descend"))
  (asm
    (mov 0 byte[r15])
    (mov @path_part r11d) (call r11)
    (mov ebp edx) (mov dl byte[r15]) (test eax eax)
    (mov @tree_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@parent_dir] eax)
    (mov @chain_length r11d) (call r11)
    (test eax eax)
    (mov @tree_bad_path r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (inc r15d) (test ebp ebp)
    (mov @tree_component r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @name edi) (mov 11 ecx) (mov 63 al) (rep stosb)
    (mov @tree_visited edi) (mov 256 ecx) (xor eax eax) (rep stosd)
    (mov @tree_line edi) (mov edi r15d) (mov 37 ecx) (rep stosd)
    (mov @tree_walk r11d) (call r11)
    (test eax eax)
    (mov @tree_bad_path r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[@errorlevel])
    (mov @tree_none r11d) (jmp r11)))

(fn tree_bad_path () (declare (naked) (link-name "tree_bad_path"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @tree_invalid esi)
    (mov @write r11d) (call r11)
    (mov @tree_path esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov 1 byte[@errorlevel])
    (mov @tree_none r11d) (jmp r11)))

(fn tree_none () (declare (naked) (link-name "tree_none"))
  (asm
    (mov @tree_empty esi)
    (mov @message r11d) (jmp r11)))

; directory lookahead returns a slot address or zero in r14
(fn tree_next () (declare (naked) (link-name "tree_next"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @tree_select r11d) (jmp r11)))

(fn tree_select () (declare (naked) (link-name "tree_select"))
  (asm
    (test eax eax)
    (mov @tree_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 16 byte[r14+11])
    (mov @tree_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 46 byte[r14])
    (mov @tree_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (ret)))

(fn tree_end () (declare (naked) (link-name "tree_end"))
  (asm
    (xor r14d r14d) (ret)))

; mark each validated head before scanning to reject repeated directory links
; r15 points to the four columns for this level
(fn tree_walk () (declare (naked) (link-name "tree_walk"))
  (asm
    (mov @tree_visited edi) (mov dword[@parent_dir] eax)
    (bts eax dword[rdi])
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11)
    (mov @tree_select r11d) (call r11)
    (test 2 byte[@tree_flags])
    (mov @tree_children r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r14d r12d)
    (mov @tree_stem r11d) (call r11)
    (mov dword[@scan_cluster] eax) (push rax)
    (mov dword[@scan_end] eax) (push rax)
    (mov @tree_files r11d) (call r11)
    (pop rax) (mov eax dword[@scan_end])
    (pop rax) (mov eax dword[@scan_cluster])
    (mov r12d r14d)
    (mov @tree_children r11d) (jmp r11)))

(fn tree_children () (declare (naked) (link-name "tree_children"))
  (asm
    (test r14d r14d)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r15d eax) (sub @tree_line eax) (cmp 128 eax)
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @tree_branch r11d) (jmp r11)))

; look ahead one directory to choose a tee or an elbow
(fn tree_branch () (declare (naked) (link-name "tree_branch"))
  (asm
    (push r14)
    (mov @tree_next r11d) (call r11)
    (mov r14d r12d) (pop r14)
    (mov 0xc4c4c4c0 eax) (mov 0xc4c4c4c3 edx)
    (mov 0x2d2d2d5c ebx) (mov 0x2d2d2d2b ecx)
    (test 1 byte[@tree_flags]) (cmovne ebx eax) (cmovne ecx edx)
    (test r12d r12d) (cmovne edx eax) (mov eax dword[r15])
    (mov @tree_show r11d) (call r11)
    (mov @tree_stem r11d) (call r11)
    (mov @check_child r11d) (call r11)
    (test eax eax)
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @tree_recurse r11d) (jmp r11)))

; resume the parent scan at the saved sibling even across cluster boundaries
(fn tree_recurse () (declare (naked) (link-name "tree_recurse"))
  (asm
    (push r12)
    (mov dword[@parent_dir] eax) (push rax)
    (mov dword[@scan_cluster] eax) (push rax)
    (mov dword[@scan_end] eax) (push rax)
    (movzx word[r14+26] eax) (mov eax dword[@parent_dir])
    (add 4 r15d)
    (mov @tree_walk r11d) (call r11)
    (sub 4 r15d)
    (pop rdx) (mov edx dword[@scan_end])
    (pop rdx) (mov edx dword[@scan_cluster])
    (pop rdx) (mov edx dword[@parent_dir])
    (pop r14) (test eax eax)
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @tree_branch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn tree_stem () (declare (naked) (link-name "tree_stem"))
  (asm
    (mov 0x202020b3 eax) (mov 0x2020207c edx)
    (test 1 byte[@tree_flags]) (cmovne edx eax)
    (mov 0x20202020 edx) (test r12d r12d) (cmove edx eax)
    (mov eax dword[r15]) (ret)))

(fn tree_files () (declare (naked) (link-name "tree_files"))
  (asm
    (xor ebp ebp)
    (mov @lookup r11d) (call r11)
    (mov @tree_file r11d) (jmp r11)))

(fn tree_file () (declare (naked) (link-name "tree_file"))
  (asm
    (test eax eax)
    (mov @tree_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 22 byte[r14+11])
    (mov @tree_skip r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 46 byte[r14])
    (mov @tree_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 ebp)
    (mov @tree_show r11d) (call r11)
    (mov @tree_skip r11d) (jmp r11)))

(fn tree_skip () (declare (naked) (link-name "tree_skip"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @tree_file r11d) (jmp r11)))

; dos blanks the thirteen name bytes and leaves earlier padding in place
(fn tree_separator () (declare (naked) (link-name "tree_separator"))
  (asm
    (lea [r15+4] edi) (mov 13 ecx) (mov 32 al) (rep stosb)
    (test ebp ebp)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @tree_print r11d) (jmp r11)))

(fn tree_show () (declare (naked) (link-name "tree_show"))
  (asm
    (lea [r15+4] edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11)
    (cmp 5 byte[r15+4])
    (mov @tree_print r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 229 byte[r15+4])
    (mov @tree_print r11d) (jmp r11)))

(fn tree_print () (declare (naked) (link-name "tree_print"))
  (asm
    (mov @tree_line esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (jmp r11)))
