; Copyright (c) 2026 David Lucius Severus

; us replace, after ibm and microsoft's cmd/replace/replace.c.
(static rp_source (Str 32) (declare (used) (link-name "rp_source")) "Source path required\r\n")
(static rp_conflict (Str 40) (declare (used) (link-name "rp_conflict")) "Invalid parameter combination\r\n")
(static rp_none (Str 24) (declare (used) (link-name "rp_none")) "\r\nNo files replaced\r\n")
(static rp_empty (Str 24) (declare (used) (link-name "rp_empty")) "\r\nNo files added\r\n")
(static rp_replacing (Str 16) (declare (used) (link-name "rp_replacing")) "\r\nReplacing ")
(static rp_adding (Str 16) (declare (used) (link-name "rp_adding")) "\r\nAdding ")
(static rp_replaced (Str 24) (declare (used) (link-name "rp_replaced")) " file(s) replaced\r\n")
(static rp_added (Str 24) (declare (used) (link-name "rp_added")) " file(s) added\r\n")
(static rp_missing (Str 24) (declare (used) (link-name "rp_missing")) "\r\nNo files found - ")
(static rp_ask (Str 16) (declare (used) (link-name "rp_ask")) "\r\nReplace ")
(static rp_add (Str 16) (declare (used) (link-name "rp_add")) "\r\nAdd ")
(static rp_answer (Str 16) (declare (used) (link-name "rp_answer")) "? (Y/N)")
(static rp_same (Str 40) (declare (used) (link-name "rp_same")) "File cannot be copied onto itself - ")
(static rp_full (Str 32) (declare (used) (link-name "rp_full")) "Insufficient disk space - ")
(static rp_drive (Str 40) (declare (used) (link-name "rp_drive")) "Invalid drive specification - ")

(static rp_flags u8 (declare (section ".data") (mutable) (used) (link-name "rp_flags")))
(static rp_count u32 (declare (section ".data") (mutable) (used) (link-name "rp_count")))
(static rp_limit u32 (declare (section ".data") (mutable) (used) (link-name "rp_limit")))
(static rp_leaf u32 (declare (section ".data") (mutable) (used) (link-name "rp_leaf")))
(static rp_src (Array u8 272) (declare (section ".data") (mutable) (used) (link-name "rp_src")))
(static rp_dst (Array u8 272) (declare (section ".data") (mutable) (used) (link-name "rp_dst")))

(fn replace_command () (declare (naked) (link-name "replace_command"))
  (asm
    (mov 11 byte[@errorlevel]) (mov 0 byte[@rp_flags]) (mov 0 dword[@rp_count])
    (mov 0 word[@comp_path2]) (xor ebp ebp) (xor r13d r13d)
    (mov @rp_src edi)
    (mov @rp_unquote r11d) (jmp r11)))

(fn rp_unquote () (declare (naked) (link-name "rp_unquote"))
  (asm
    (lodsb) (cmp 34 al)
    (mov @rp_unquote r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (test al al)
    (mov @rp_unquote r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rp_src esi)
    (mov @rp_parse r11d) (jmp r11)))

(fn rp_parse () (declare (naked) (link-name "rp_parse"))
  (asm
    (mov @parser_skip r11d) (call r11)
    (lodsb) (test al al)
    (mov @rp_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @comp_path1 edi) (mov @comp_path2 edx) (test ebp ebp) (cmovne edx edi)
    (mov @file_argument r11d) (call r11)
    (test edx edx)
    (mov @rp_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @assign_invalid eax) (cmp @file_format edx) (cmove eax edx)
    (mov ebx r12d) (cmp @file_switch edx)
    (mov @e2b_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rp_switch r11d) (jmp r11)))

(fn rp_switch () (declare (naked) (link-name "rp_switch"))
  (asm
    (mov byte[rbx+1] al) (or 32 al)
    (xor edi edi) (mov 1 ecx) (cmp 97 al) (cmove ecx edi)
    (mov 2 ecx) (cmp 112 al) (cmove ecx edi)
    (mov 4 ecx) (cmp 114 al) (cmove ecx edi)
    (mov 8 ecx) (cmp 115 al) (cmove ecx edi)
    (mov 16 ecx) (cmp 117 al) (cmove ecx edi)
    (mov 32 ecx) (cmp 119 al) (cmove ecx edi)
    (test edi edi)
    (mov @e2b_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test dil byte[@rp_flags])
    (mov @e2b_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rbx+2] eax) (cmp esi eax)
    (mov @rp_option_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or dil byte[@rp_flags])
    (mov @rp_next r11d) (jmp r11)))

(fn rp_option_error () (declare (naked) (link-name "rp_option_error"))
  (asm
    (inc eax) (cmp esi eax)
    (mov @e2b_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @assign_invalid eax) (cmp 58 byte[rbx+2]) (cmove eax edx)
    (mov @e2b_syntax r11d) (jmp r11)))

(fn rp_next () (declare (naked) (link-name "rp_next"))
  (asm
    (mov 1 edx) (mov @file_after r11d) (call r11)
    (mov @rp_parse r11d) (jmp r11)))

(fn rp_syntax () (declare (naked) (link-name "rp_syntax"))
  (asm
    (mov @label_diagnostic r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

(fn rp_ready () (declare (naked) (link-name "rp_ready"))
  (asm
    (mov @rp_source esi) (test ebp ebp)
    (mov @rp_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 1 byte[@rp_flags])
    (mov @rp_begin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rp_conflict esi) (test 24 byte[@rp_flags])
    (mov @rp_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rp_begin r11d) (jmp r11)))

(fn rp_begin () (declare (naked) (link-name "rp_begin"))
  (asm
    (mov 0 byte[@errorlevel]) (test 32 byte[@rp_flags])
    (mov @rp_origin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @filter_detach r11d) (call r11)
    (mov @pause_text esi) (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @ed_get r11d) (call r11)
    (mov @rp_origin r11d) (jmp r11)))

; expand a drive-relative argument before the search so error messages
; can include the original name even when its parent is missing.
(fn rp_expand () (declare (naked) (link-name "rp_expand"))
  (asm
    (mov byte[@default_drive] al) (add 65 al) (mov 58 ah)
    (movzx word[rsi] ecx) (lea [rsi+2] edx) (cmp 58 byte[rsi+1])
    (cmove ecx eax) (cmove edx esi) (stosw)
    (xor r12d r12d) (cmp 92 byte[rsi])
    (mov @rp_string r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @drive_letter r11d) (call r11)
    (setne r12b)
    (mov @rp_separator r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (push rsi) (movzx byte[rdi-2] eax) (or 32 eax) (sub 96 eax)
    (mov @drive_text r11d) (call r11) (mov esi ecx) (pop rsi)
    (cmp 0 byte[rcx+1])
    (mov @rp_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rsi) (mov ecx esi)
    (mov @rp_string r11d) (call r11)
    (pop rsi) (mov @rp_separator r11d) (jmp r11)))

(fn rp_separator () (declare (naked) (link-name "rp_separator"))
  (asm
    (mov 92 al) (stosb)
    (mov @rp_string r11d) (jmp r11)))

(fn rp_string () (declare (naked) (link-name "rp_string"))
  (asm
    (lodsb) (stosb) (test al al)
    (mov @rp_string r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi) (ret)))

; snapshot one entry address per visible source match. four mib bounds
; the number of 32-byte directory slots by 131072, including empty files.
(fn rp_origin () (declare (naked) (link-name "rp_origin"))
  (asm
    (mov @comp_path1 esi) (mov @rp_src edi)
    (mov @rp_expand r11d) (call r11)
    (cmp 92 byte[rdi-1])
    (mov @rp_source_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi ecx) (sub @rp_src ecx) (cmp 127 ecx)
    (mov @rp_source_path r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @rp_src esi) (mov @comp_path1 edi) (inc ecx) (rep movsb)
    (mov @comp_path1 r15d) (mov @comp_mask1 edi)
    (mov @comp_split r11d) (call r11)
    (test eax eax)
    (mov @rp_source_path r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @comp_mask1 esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (mov 0x1f00000 r12d)
    (mov @lookup r11d) (call r11)
    (mov @rp_collect r11d) (jmp r11)))

(fn rp_collect () (declare (naked) (link-name "rp_collect"))
  (asm
    (test eax eax)
    (mov @rp_collected r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 22 byte[r14+11])
    (mov @rp_continue r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x1f80000 r12d)
    (mov @rp_source_path r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov r14d dword[r12]) (add 4 r12d)
    (mov @rp_continue r11d) (jmp r11)))

(fn rp_continue () (declare (naked) (link-name "rp_continue"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @rp_collect r11d) (jmp r11)))

(fn rp_collected () (declare (naked) (link-name "rp_collected"))
  (asm
    (mov r12d dword[@rp_limit]) (cmp 0x1f00000 r12d)
    (mov @rp_target r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 byte[@errorlevel]) (mov @rp_missing esi) (mov @rp_src edi)
    (mov @rp_detail r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

(fn rp_source_path () (declare (naked) (link-name "rp_source_path"))
  (asm
    (mov @rp_src edi)
    (mov @rp_bad_path r11d) (jmp r11)))

(fn rp_target () (declare (naked) (link-name "rp_target"))
  (asm
    (mov @comp_path2 esi) (mov @rp_dst edi)
    (mov @rp_expand r11d) (call r11)
    (test r12d r12d)
    (mov @rp_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edi eax) (sub @rp_dst eax) (cmp 127 eax)
    (mov @rp_target_path r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @rp_dst esi) (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @rp_target_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi edi) (mov @comp_path2 esi)
    (lea [rsi+2] ecx) (cmp 58 byte[rsi+1]) (cmove ecx esi)
    (cmp 46 byte[rsi])
    (mov @rp_target_end r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rp_dst edi) (add 2 edi) (mov @resolved esi)
    (mov @rp_string r11d) (call r11)
    (mov @rp_target_end r11d) (jmp r11)))

(fn rp_invalid () (declare (naked) (link-name "rp_invalid"))
  (asm
    (mov 15 byte[@errorlevel])
    (mov @filter_detach r11d) (call r11)
    (mov @rp_drive esi) (mov @rp_dst edi)
    (mov @rp_detail r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @rp_total r11d) (jmp r11)))

; an /a lookup ignores missing target folders. the ordinary directory
; search reports a missing target even if no names would have matched.
(fn rp_target_path () (declare (naked) (link-name "rp_target_path"))
  (asm
    (test 1 byte[@rp_flags])
    (mov @rp_total r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rp_dst edi)
    (mov @rp_bad_path r11d) (jmp r11)))

(fn rp_bad_path () (declare (naked) (link-name "rp_bad_path"))
  (asm
    (mov 3 byte[@errorlevel]) (mov @e2b_path esi)
    (mov @rp_detail r11d) (call r11)
    (mov @rp_total r11d) (jmp r11)))

(fn rp_target_end () (declare (naked) (link-name "rp_target_end"))
  (asm
    (cmp 92 byte[rdi-1])
    (mov @rp_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 word[rdi]) (inc edi)
    (mov @rp_start r11d) (jmp r11)))

(fn rp_start () (declare (naked) (link-name "rp_start"))
  (asm
    (mov edi dword[@rp_leaf]) (mov 0x1f00000 ebx) (test 1 byte[@rp_flags])
    (mov @rp_insert r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @attrib_visited edi) (xor eax eax) (mov 256 ecx) (rep stosd)
    (mov @rp_walk r11d) (call r11)
    (mov @rp_total r11d) (jmp r11)))

; /a considers source files in source order. the other modes enumerate
; the target and recurse as each child directory is encountered.
(fn rp_insert () (declare (naked) (link-name "rp_insert"))
  (asm
    (cmp dword[@rp_limit] ebx)
    (mov @rp_total r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[rbx] r15d) (add 4 ebx) (push rbx)
    (mov r15d esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @rp_new r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 6 byte[r14+11])
    (mov @rp_new r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (pop rbx)
    (mov @rp_insert r11d) (jmp r11)))

(fn rp_new () (declare (naked) (link-name "rp_new"))
  (asm
    (xor r14d r14d)
    (mov @rp_file r11d) (call r11)
    (pop rbx) (test eax eax)
    (mov @rp_total r11d) (mov @rp_insert r10d) (cmove r11d r10d) (jmp r10)))

(fn rp_walk () (declare (naked) (link-name "rp_walk"))
  (asm
    (mov @attrib_visited edi) (mov dword[@parent_dir] eax)
    (bts eax dword[rdi])
    (mov @rp_corrupt r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @attrib_children r11d) (call r11)
    (mov @lookup r11d) (call r11)
    (mov @rp_entry r11d) (jmp r11)))

(fn rp_step () (declare (naked) (link-name "rp_step"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @rp_entry r11d) (jmp r11)))

; retain the directory cursor while store_file or a child owns the scan.
(fn rp_entry () (declare (naked) (link-name "rp_entry"))
  (asm
    (test eax eax)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 6 byte[r14+11])
    (mov @rp_step r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 46 byte[r14])
    (mov @rp_step r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push r14)
    (mov dword[@scan_cluster] eax) (push rax)
    (mov dword[@scan_end] eax) (push rax)
    (mov dword[@parent_dir] eax) (push rax)
    (mov dword[@rp_leaf] eax) (push rax)
    (mov 0x1f00000 ebx)
    (mov @rp_lookup r11d) (mov @rp_child r10d)
    (test 16 byte[r14+11]) (cmove r11d r10d) (call r10))
  (asm
    (pop rdx) (mov edx dword[@rp_leaf])
    (pop rdx) (mov edx dword[@parent_dir])
    (pop rdx) (mov edx dword[@scan_end])
    (pop rdx) (mov edx dword[@scan_cluster])
    (pop r14) (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @attrib_children r11d) (call r11)
    (mov @rp_step r11d) (jmp r11)))

(fn rp_child () (declare (naked) (link-name "rp_child"))
  (asm
    (test 8 byte[@rp_flags])
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@rp_leaf] edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11)
    (mov edi eax) (sub @rp_dst eax) (cmp 126 eax)
    (mov @rp_corrupt r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 92 word[rdi]) (inc edi) (mov edi dword[@rp_leaf])
    (mov @check_child r11d) (call r11)
    (test eax eax)
    (mov @rp_corrupt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] eax) (mov eax dword[@parent_dir])
    (mov @rp_walk r11d) (jmp r11)))

; the date occupies the high word of the unsigned fat timestamp.
(fn rp_lookup () (declare (naked) (link-name "rp_lookup"))
  (asm
    (cmp dword[@rp_limit] ebx)
    (mov @success r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[rbx] r15d) (add 4 ebx)
    (mov r14d edi) (mov r15d esi) (mov 11 ecx) (repe cmpsb)
    (mov @rp_lookup r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[@rp_flags])
    (mov @rp_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r15+22] eax) (cmp dword[r14+22] eax)
    (mov @rp_file r11d) (mov @success r10d) (cmova r11d r10d) (jmp r10)))

; r15 holds the source. r14 is the matched destination or zero for /a.
(fn rp_file () (declare (naked) (link-name "rp_file"))
  (asm
    (push r14) (mov r15d r14d)
    (mov dword[@rp_leaf] edi) (xor ecx ecx)
    (mov @search_name r11d) (call r11)
    (pop r14)
    (sub @rp_dst edi) (cmp 127 edi)
    (mov @rp_corrupt r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp r15d r14d)
    (mov @rp_self r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 2 byte[@rp_flags])
    (mov @rp_confirm r11d) (mov @rp_transfer r10d) (cmovne r11d r10d) (jmp r10)))

(fn rp_confirm () (declare (naked) (link-name "rp_confirm"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @rp_ask esi) (mov @rp_add edi) (test 1 byte[@rp_flags]) (cmovne edi esi)
    (mov @write r11d) (call r11)
    (mov @rp_dst esi)
    (mov @write r11d) (call r11)
    (mov @rp_answer esi)
    (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (push r14) (push r15)
    (mov @ed_get r11d) (call r11)
    (pop r15) (pop r14)
    (cmp -1 eax)
    (mov @rp_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al)
    (mov @rp_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 32 al) (cmp 110 al)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 121 al)
    (mov @rp_transfer r11d) (mov @rp_confirm r10d) (cmove r11d r10d) (jmp r10)))

(fn rp_cancel () (declare (naked) (link-name "rp_cancel"))
  (asm (mov 1 eax) (cmp 0 byte[@errorlevel]) (movzx byte[@errorlevel] edx)
    (cmovne edx eax) (mov al byte[@errorlevel]) (mov @fail r11d) (jmp r11)))

(fn rp_self () (declare (naked) (link-name "rp_self"))
  (asm
    (mov @rp_same esi)
    (mov @rp_warning r11d) (call r11)
    (mov @success r11d) (jmp r11)))

(fn rp_warning () (declare (naked) (link-name "rp_warning"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @rp_dst edi)
    (mov @rp_detail r11d) (call r11)
    (mov @filter_attach r11d) (jmp r11)))

; read the checked source before enabling a read-only target. store_file
; preflights the existing chain and the free clusters before releasing it.
(fn rp_transfer () (declare (naked) (link-name "rp_transfer"))
  (asm
    (mov @rp_replacing esi) (mov @rp_adding edi) (test 1 byte[@rp_flags]) (cmovne edi esi)
    (mov @rp_dst edi)
    (mov @rp_detail r11d) (call r11)
    (mov r14d ebx) (mov r15d r14d)
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @rp_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0xc00000 edi)
    (mov @read_file r11d) (call r11)
    (mov r15d esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (xor edx edx) (test ebx ebx)
    (mov @rp_store r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[rbx+11] edx) (test 4 byte[@rp_flags])
    (mov @rp_store r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 254 byte[rbx+11])
    (mov @rp_store r11d) (jmp r11)))

(fn rp_store () (declare (naked) (link-name "rp_store"))
  (asm
    (push rbx) (push rdx) (mov 0xc00000 ebp)
    (mov @store_file r11d) (call r11)
    (pop rdx) (pop rbx) (test ebx ebx)
    (mov @rp_result r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dl byte[rbx+11])
    (mov @rp_result r11d) (jmp r11)))

(fn rp_result () (declare (naked) (link-name "rp_result"))
  (asm
    (test eax eax)
    (mov @rp_denied r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @rp_disk_full r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 32 byte[r13+11]) (inc dword[@rp_count])
    (mov @success r11d) (jmp r11)))

(fn rp_disk_full () (declare (naked) (link-name "rp_disk_full"))
  (asm
    ; store_file reports zero for insufficient clusters on a validated
    ; replacement. dos removes the truncated target before continuing.
    (test ebx ebx)
    (mov @rp_short r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rbx+26] r12d) (mov 229 byte[rbx])
    (mov @release r11d) (call r11)
    (mov @rp_short r11d) (jmp r11)))

(fn rp_short () (declare (naked) (link-name "rp_short"))
  (asm
    (mov 8 byte[@errorlevel]) (mov @rp_full esi)
    (mov @rp_warning r11d) (call r11)
    (mov @success r11d) (jmp r11)))

(fn rp_denied () (declare (naked) (link-name "rp_denied"))
  (asm
    (mov 5 eax) (cmp 0 byte[@errorlevel]) (movzx byte[@errorlevel] edx)
    (cmovne edx eax) (mov al byte[@errorlevel]) (mov @e2b_denied esi)
    (mov @rp_failure r11d) (jmp r11)))

(fn rp_corrupt () (declare (naked) (link-name "rp_corrupt"))
  (asm
    (mov 3 eax) (cmp 0 byte[@errorlevel]) (movzx byte[@errorlevel] edx)
    (cmovne edx eax) (mov al byte[@errorlevel]) (mov @e2b_path esi)
    (mov @rp_failure r11d) (jmp r11)))

(fn rp_failure () (declare (naked) (link-name "rp_failure"))
  (asm
    (mov @rp_dst edi)
    (mov @rp_detail r11d) (call r11)
    (mov @fail r11d) (jmp r11)))

(fn rp_detail () (declare (naked) (link-name "rp_detail"))
  (asm
    (mov @write r11d) (call r11)
    (mov edi esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (jmp r11)))

(fn rp_total () (declare (naked) (link-name "rp_total"))
  (asm
    (mov @rp_none esi) (mov @rp_empty edi) (test 1 byte[@rp_flags]) (cmovne edi esi)
    (cmp 0 dword[@rp_count])
    (mov @message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11)
    (mov dword[@rp_count] eax)
    (mov @decimal r11d) (call r11)
    (mov @rp_replaced esi) (mov @rp_added edi) (test 1 byte[@rp_flags]) (cmovne edi esi)
    (mov @message r11d) (jmp r11)))
