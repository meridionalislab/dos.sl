; Copyright (c) 2026 David Lucius Severus

; parse both masks before changing any directory entry
(static attrib_set u8 (declare (section ".data") (mutable) (used) (link-name "attrib_set")))
(static attrib_clear u8 (declare (section ".data") (mutable) (used) (link-name "attrib_clear")))
(static attrib_deep u8 (declare (section ".data") (mutable) (used) (link-name "attrib_deep")))
(static attrib_spec (Array u8 128) (declare (section ".data") (mutable) (used) (link-name "attrib_spec")))
(static attrib_pattern (Array u8 11) (declare (section ".data") (mutable) (used) (link-name "attrib_pattern")))
; one bit per possible directory head on a four megabyte volume
(static attrib_visited (Array u32 256) (declare (section ".data") (mutable) (used) (link-name "attrib_visited")))
; reserve twelve bytes and a terminator after the longest directory prefix
(static attrib_path (Array u8 140) (declare (section ".data") (mutable) (used) (link-name "attrib_path")))
(static attrib_columns (Array u8 14) (declare (section ".data") (mutable) (used) (link-name "attrib_columns")))
(static attrib_drive (Str 40) (declare (used) (link-name "attrib_drive")) "Invalid drive specification - ")
(static attrib_params (Str 40) (declare (used) (link-name "attrib_params")) "Required parameter missing")
(static attrib_wild (Str 4) (declare (used) (link-name "attrib_wild")) "*.*")
(static attrib_break (Array u8 11) (declare (used) (link-name "attrib_break"))
  (arr (34 43 44 58 59 60 61 62 91 93 124)))

(fn attrib_command () (declare (naked) (link-name "attrib_command"))
  (asm
    (mov 0 byte[@attrib_set]) (mov 0 byte[@attrib_clear])
    (mov 0 byte[@attrib_deep]) (mov 0 byte[@attrib_spec])
    (mov 1 byte[@errorlevel])
    (mov @attrib_options r11d) (jmp r11)))

(fn attrib_options () (declare (naked) (link-name "attrib_options"))
  (asm
    (lodsb) (test al al)
    (mov @attrib_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @attrib_options r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (lea [rsi-1] r12d) (mov al bl) (cmp 47 al)
    (mov @attrib_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 43 al)
    (mov @attrib_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 45 al)
    (mov @attrib_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@attrib_spec])
    (mov @attrib_extra r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @attrib_spec edi) (dec esi) (mov 127 ecx)
    (mov @attrib_copy r11d) (jmp r11)))

(fn attrib_copy () (declare (naked) (link-name "attrib_copy"))
  (asm
    (lodsb)
    (mov @uppercase r11d) (call r11)
    (stosb) (mov 0 byte[rdi]) (cmp 32 byte[rsi])
    (mov @attrib_options r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (dec ecx)
    (mov @attrib_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @attrib_bad_option r11d) (jmp r11)))

(fn attrib_option () (declare (naked) (link-name "attrib_option"))
  (asm
    (lodsb) (test al al)
    (mov @attrib_bad_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rsi])
    (mov @attrib_bad_option r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (or 32 al) (cmp 47 bl)
    (mov @attrib_recursive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ecx ecx) (mov 1 edx) (cmp 114 al) (cmove edx ecx)
    (mov 32 edx) (cmp 97 al) (cmove edx ecx) (test ecx ecx)
    (mov @attrib_bad_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[@attrib_set] al) (or byte[@attrib_clear] al) (test cl al)
    (mov @attrib_conflict r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @attrib_set edi) (mov @attrib_clear edx) (cmp 45 bl) (cmove edx edi)
    (or cl byte[rdi])
    (mov @attrib_options r11d) (jmp r11)))

(fn attrib_recursive () (declare (naked) (link-name "attrib_recursive"))
  (asm
    (cmp 115 al)
    (mov @attrib_bad_option r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@attrib_deep])
    (mov @attrib_repeat r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[@attrib_deep])
    (mov @attrib_options r11d) (jmp r11)))

(fn attrib_bad_option () (declare (naked) (link-name "attrib_bad_option"))
  (asm
    (mov @file_format r9d) (mov @file_switch edx)
    (cmp 47 bl) (cmove edx r9d)
    (mov @attrib_span r11d) (jmp r11)))

(fn attrib_repeat () (declare (naked) (link-name "attrib_repeat"))
  (asm
    (mov @file_format r9d) (mov @attrib_span r11d) (jmp r11)))

(fn attrib_conflict () (declare (naked) (link-name "attrib_conflict"))
  (asm
    (mov @file_format r9d) (mov r12d ebp) (mov @attrib_report r11d) (jmp r11)))

(fn attrib_span () (declare (naked) (link-name "attrib_span"))
  (asm
    (mov r12d ebp) (mov @attrib_span_end r11d) (jmp r11)))

(fn attrib_span_end () (declare (naked) (link-name "attrib_span_end"))
  (asm
    (inc ebp) (cmp 32 byte[rbp]) (mov @attrib_span_end r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @attrib_report r11d) (jmp r11)))

(fn attrib_extra () (declare (naked) (link-name "attrib_extra"))
  (asm
    (mov @assign_invalid r9d) (mov r12d ebp) (mov @attrib_fold r11d) (jmp r11)))

(fn attrib_fold () (declare (naked) (link-name "attrib_fold"))
  (asm
    (mov byte[rbp] al) (mov @uppercase r11d) (call r11)
    (mov al byte[rbp]) (inc ebp) (cmp 32 byte[rbp]) (mov @attrib_fold r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @attrib_report r11d) (jmp r11)))

(fn attrib_report () (declare (naked) (link-name "attrib_report"))
  (asm
    (mov r12d r8d) (mov 1 edx) (mov @assign_error r11d) (jmp r11)))

(fn attrib_error () (declare (naked) (link-name "attrib_error"))
  (asm
    (mov esi r9d) (mov @attrib_spec r12d) (mov r12d ebp)
    (mov @attrib_end_name r11d) (jmp r11)))

(fn attrib_end_name () (declare (naked) (link-name "attrib_end_name"))
  (asm
    (cmp 0 byte[rbp]) (mov @attrib_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc ebp) (mov @attrib_end_name r11d) (jmp r11)))


(fn attrib_ready () (declare (naked) (link-name "attrib_ready"))
  (asm
    (mov @attrib_params esi) (cmp 0 byte[@attrib_spec])
    (mov @attrib_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @attrib_spec ebx) (cmp 58 byte[rbx+1])
    (mov @attrib_start r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @attrib_drive esi)
    (mov byte[rbx] al) (mov @drive_letter r11d) (call r11)
    (mov @attrib_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 2 ebx)
    (mov @attrib_start r11d) (jmp r11)))

; keep explicit dot components in the printed prefix while resolving the search
(fn attrib_start () (declare (naked) (link-name "attrib_start"))
  (asm
    (mov @attrib_path edi)
    (movzx byte[@default_drive] eax) (add 65 eax)
    (mov @attrib_spec edx) (cmp edx ebx) (movzx byte[rdx] edx) (cmovne edx eax)
    (mov 58 ah) (stosw)
    (mov ebx ebp) (cmp 92 byte[rbx])
    (mov @attrib_split r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx al eax) (or 32 eax) (sub 96 eax)
    (mov @drive_text r11d) (call r11)
    (cmp 0 byte[rsi+1])
    (mov @attrib_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @attrib_cwd r11d) (jmp r11)))

(fn attrib_cwd () (declare (naked) (link-name "attrib_cwd"))
  (asm
    (lodsb) (test al al)
    (mov @attrib_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb)
    (mov @attrib_cwd r11d) (jmp r11)))

(fn attrib_separator () (declare (naked) (link-name "attrib_separator"))
  (asm
    (mov 92 al) (stosb)
    (mov @attrib_split r11d) (jmp r11)))

(fn attrib_split () (declare (naked) (link-name "attrib_split"))
  (asm
    (mov ebx esi)
    (mov @attrib_scan r11d) (jmp r11)))

(fn attrib_scan () (declare (naked) (link-name "attrib_scan"))
  (asm
    (lodsb) (cmp 58 al)
    (mov @attrib_not_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @attrib_not_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al) (cmove esi ebp) (test al al)
    (mov @attrib_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[rbp])
    (mov @attrib_not_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebp ecx) (sub ebx ecx)
    (cmp 0x2e2e word[rbp])
    (mov @attrib_parent r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @attrib_wild eax) (cmp 46 word[rbp]) (cmove eax ebp)
    (mov @attrib_resolve r11d) (jmp r11)))

; the final double dot becomes part of the prefix before the wildcard
(fn attrib_parent () (declare (naked) (link-name "attrib_parent"))
  (asm
    (cmp 0 byte[rbp+2])
    (mov @attrib_resolve r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 92 byte[rbp+2]) (add 3 ecx) (mov @attrib_wild ebp)
    (mov @attrib_resolve r11d) (jmp r11)))

(fn attrib_resolve () (declare (naked) (link-name "attrib_resolve"))
  (asm
    (lea [rdi+rcx] r15d)
    (mov r15d eax) (sub @attrib_path eax) (cmp 127 eax)
    (mov @attrib_not_found r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ebx esi) (rep movsb) (mov 0 byte[rdi])
    (mov @attrib_path esi) (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @attrib_not_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @attrib_prepare r11d) (jmp r11)))

; expand the star to the rest of its field and ignore characters up to the dot
(fn attrib_prepare () (declare (naked) (link-name "attrib_prepare"))
  (asm
    (mov ebp esi) (mov @attrib_pattern edi)
    (mov 11 ecx) (mov 32 al) (rep stosb)
    (mov @attrib_pattern edi) (mov 8 ecx)
    (mov @attrib_field r11d) (call r11)
    (test al al)
    (mov @attrib_search r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 al)
    (mov @attrib_not_found r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @attrib_pattern edi) (add 8 edi) (mov 3 ecx)
    (mov @attrib_field r11d) (call r11)
    (test al al)
    (mov @attrib_not_found r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @attrib_search r11d) (jmp r11)))

(fn attrib_field () (declare (naked) (link-name "attrib_field"))
  (asm
    (lodsb) (test al al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rcx) (push rdi)
    (mov 11 ecx) (mov @attrib_break edi) (repne scasb)
    (pop rdi) (pop rcx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @attrib_field r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 42 al)
    (mov @attrib_star r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (dec ecx)
    (mov @attrib_field r11d) (jmp r11)))

(fn attrib_star () (declare (naked) (link-name "attrib_star"))
  (asm
    (mov 63 al) (rep stosb)
    (mov @attrib_field r11d) (jmp r11)))

; ebp records any match across the whole traversal
(fn attrib_search () (declare (naked) (link-name "attrib_search"))
  (asm
    (mov @attrib_pattern edi) (movzx byte[rdi] eax)
    (mov 5 edx) (cmp 229 al) (cmove edx eax) (mov al byte[rdi])
    (mov @attrib_visited edi) (mov 256 ecx) (xor eax eax) (rep stosd)
    (xor ebp ebp)
    (mov @attrib_walk r11d) (call r11)
    (test eax eax)
    (mov @attrib_not_found r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov 7 byte[@errorlevel]) (test ebp ebp)
    (mov @prompt r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @country_missing esi) (mov @attrib_error r11d) (jmp r11)))

(fn attrib_not_found () (declare (naked) (link-name "attrib_not_found"))
  (asm
    (mov @e2b_path esi)
    (mov @attrib_error r11d) (jmp r11)))

; scan all child directories before matching files in their parent
(fn attrib_walk () (declare (naked) (link-name "attrib_walk"))
  (asm
    (cmp 0 byte[@attrib_deep])
    (mov @attrib_files r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @attrib_visited edi) (mov dword[@parent_dir] eax)
    (bts eax dword[rdi])
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @attrib_children r11d) (call r11)
    (mov @attrib_first r11d) (jmp r11)))

(fn attrib_children () (declare (naked) (link-name "attrib_children"))
  (asm
    (mov 16 r12d) (mov @name edi) (mov 11 ecx) (mov 63 al) (rep stosb)
    (ret)))

(fn attrib_files () (declare (naked) (link-name "attrib_files"))
  (asm
    (xor r12d r12d) (mov @attrib_pattern esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (mov @attrib_first r11d) (jmp r11)))

(fn attrib_first () (declare (naked) (link-name "attrib_first"))
  (asm
    (mov @lookup r11d) (call r11)
    (mov @attrib_entry r11d) (jmp r11)))

(fn attrib_next () (declare (naked) (link-name "attrib_next"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @attrib_entry r11d) (jmp r11)))

; r12 selects visible directories or visible files
(fn attrib_entry () (declare (naked) (link-name "attrib_entry"))
  (asm
    (test eax eax)
    (mov @attrib_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 byte[r14])
    (mov @attrib_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r14+11] eax) (and 22 eax) (cmp r12d eax)
    (mov @attrib_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r12d r12d)
    (mov @attrib_child r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @attrib_file r11d) (jmp r11)))

(fn attrib_end () (declare (naked) (link-name "attrib_end"))
  (asm
    (test r12d r12d)
    (mov @attrib_files r11d) (mov @success r10d) (cmovne r11d r10d) (jmp r10)))

; the first byte of a short name can escape a deleted entry marker
(fn attrib_name () (declare (naked) (link-name "attrib_name"))
  (asm
    (mov r15d edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11)
    (cmp 5 byte[r15])
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 229 byte[r15]) (ret)))

; each descent consumes a name and a separator within the prefix limit
(fn attrib_child () (declare (naked) (link-name "attrib_child"))
  (asm
    (mov @check_child r11d) (call r11)
    (test eax eax)
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @attrib_name r11d) (call r11)
    (mov edi eax) (sub @attrib_path eax) (cmp 126 eax)
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 92 al) (stosb)
    (mov @attrib_descend r11d) (jmp r11)))

; preserve the parent cursor across a child with its own cluster chain
(fn attrib_descend () (declare (naked) (link-name "attrib_descend"))
  (asm
    (push r14) (push r15)
    (mov dword[@parent_dir] eax) (push rax)
    (mov dword[@scan_cluster] eax) (push rax)
    (mov dword[@scan_end] eax) (push rax)
    (movzx word[r14+26] eax) (mov eax dword[@parent_dir]) (mov edi r15d)
    (mov @attrib_walk r11d) (call r11)
    (pop rdx) (mov edx dword[@scan_end])
    (pop rdx) (mov edx dword[@scan_cluster])
    (pop rdx) (mov edx dword[@parent_dir])
    (pop r15) (pop r14) (test eax eax)
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @attrib_children r11d) (call r11)
    (mov @attrib_next r11d) (jmp r11)))

(fn attrib_file () (declare (naked) (link-name "attrib_file"))
  (asm
    (mov 1 ebp)
    (mov byte[@attrib_clear] al) (mov byte[@attrib_set] dl)
    (mov al cl) (or dl cl)
    (mov @attrib_show r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (not al) (and byte[r14+11] al) (or dl al) (mov al byte[r14+11])
    (mov @attrib_next r11d) (jmp r11)))

(fn attrib_show () (declare (naked) (link-name "attrib_show"))
  (asm
    (mov @attrib_name r11d) (call r11)
    (mov @attrib_columns edi) (mov 13 ecx) (mov 32 al) (rep stosb)
    (mov 0 byte[rdi])
    (mov 65 edx) (test 32 byte[r14+11]) (cmovne edx eax) (mov al byte[rdi-11])
    (mov 32 eax) (mov 82 edx) (test 1 byte[r14+11]) (cmovne edx eax) (mov al byte[rdi-6])
    (mov @attrib_columns esi)
    (mov @write r11d) (call r11)
    (mov @attrib_path esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @attrib_next r11d) (jmp r11)))
