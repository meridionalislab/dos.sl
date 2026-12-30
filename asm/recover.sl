; Copyright (c) 2026 David Lucius Severus

; us recover for amd64, after ibm and microsoft's cmd/recover/recover.asm.
(static rc_invalid (Str 40) (declare (used) (link-name "rc_invalid")) "\r\nInvalid drive or file name\r\n")
(static rc_alias (Str 56) (declare (used) (link-name "rc_alias")) "\r\nCannot RECOVER an ASSIGNed or SUBSTed drive\r\n")
(static rc_full (Str 40) (declare (used) (link-name "rc_full")) "\r\nWARNING - directory full\r\n")
(static rc_ask (Str 80) (declare (used) (link-name "rc_ask")) "\r\nPress any key to begin recovery of the\r\nfile(s) on drive A:\r\n\r\n")
(static rc_read (Str 48) (declare (used) (link-name "rc_read")) "\r\nCannot read file allocation table\r\n")
(static rc_write (Str 48) (declare (used) (link-name "rc_write")) "\r\nCannot write file allocation table\r\n")
(static rc_of (Str 8) (declare (used) (link-name "rc_of")) " of ")
(static rc_files (Str 32) (declare (used) (link-name "rc_files")) " file(s) recovered\r\n")
(static rc_bytes (Str 32) (declare (used) (link-name "rc_bytes")) " bytes recovered\r\n")
(static rc_name (Str 16) (declare (used) (link-name "rc_name")) "FILE0000REC")

; one positional drive or filespec. preserve the word and leading space
; for the common parser diagnostic even on attached switches.
(fn recover_command () (declare (naked) (link-name "recover_command"))
  (asm
    (mov dword[@cmd_start] esi) (add 7 esi)
    (xor ebp ebp) (xor r13d r13d)
    (mov @rc_arg r11d) (jmp r11)))

(fn rc_arg () (declare (naked) (link-name "rc_arg"))
  (asm
    (mov @parser_skip r11d) (call r11)
    (mov esi r15d) (lodsb) (test al al)
    (mov @rc_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9d0000 edi) (mov @file_argument r11d) (call r11)
    (test edx edx)
    (mov @rc_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 r13d) (mov esi ebx) (mov @file_after r11d) (call r11)
    (cmp 58 word[0x9d0001])
    (mov @rc_arg r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 32 byte[rbx])
    (mov @rc_arg r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @parser_skip r11d) (call r11) (cmp 0 byte[rsi])
    (mov @rc_bad_name r11d) (mov @rc_arg r10d) (cmove r11d r10d) (jmp r10)))

(fn rc_error () (declare (naked) (link-name "rc_error"))
  (asm
    (mov dword[@cmd_start] ecx) (add 7 ecx)
    (mov @rc_word r11d) (jmp r11)))

(fn rc_word () (declare (naked) (link-name "rc_word"))
  (asm
    (cmp ecx r15d)
    (mov @chk_syntax r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 32 byte[r15-1])
    (mov @chk_syntax r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (dec r15d) (mov @rc_word r11d) (jmp r11)))

(fn rc_drive () (declare (naked) (link-name "rc_drive"))
  (asm
    (mov @rc_invalid esi) (test ebp ebp)
    (mov @chk_stderr r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[@default_drive] ebx) (inc ebx)
    (movzx byte[0x9d0000] eax) (sub 64 eax)
    (cmp 58 byte[0x9d0001]) (cmove eax ebx)
    (mov ebx eax) (mov @map_drive r11d) (call r11)
    (cmp 1 eax)
    (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rc_alias esi) (cmp 1 ebx)
    (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 58 word[0x9d0001])
    (mov @rc_confirm r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rc_write esi) (cmp 0 dword[@output_file])
    (mov @chk_stderr r11d) (mov @rc_confirm r10d) (cmovne r11d r10d) (jmp r10)))

(fn rc_confirm () (declare (naked) (link-name "rc_confirm"))
  (asm
    (mov 1 eax) (mov @volume_select r11d) (call r11)
    (mov @rc_ask esi) (mov @write r11d) (call r11)
    (mov @ed_get r11d) (call r11)
    (cmp 3 eax)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @rc_validate r11d) (jmp r11)))

; only a mounted primary fat with identical mirrors may be changed.
(fn rc_validate () (declare (naked) (link-name "rc_validate"))
  (asm
    (mov @fat_mirrors r11d) (call r11)
    (test eax eax) (mov @rc_fault r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rc_begin r11d) (jmp r11)))

(fn rc_fault () (declare (naked) (link-name "rc_fault"))
  (asm (mov @rc_read esi) (mov @chk_stderr r11d) (jmp r11)))

(fn rc_begin () (declare (naked) (link-name "rc_begin"))
  (asm
    (mov 0x9d0000 esi) (cmp 58 word[rsi+1])
    (mov @rc_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rc_index r11d) (call r11)
    (test eax eax)
    (mov @rc_fault r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov eax ebp) (mov 2 ebx) (xor r12d r12d)
    (mov @rc_terminals r11d) (jmp r11)))

; reverse every live edge into a word table bounded by the volume size.
; eax returns the number of allocated units or -1 on a cross-link.
(fn rc_index () (declare (naked) (link-name "rc_index"))
  (asm
    (mov 0x9d1000 edi) (xor eax eax) (mov dword[@fat_limit] ecx) (rep stosw)
    (mov 2 ebx) (xor ebp ebp)
    (mov @rc_link r11d) (jmp r11)))

(fn rc_link () (declare (naked) (link-name "rc_link"))
  (asm
    (mov ebp eax) (cmp dword[@fat_limit] ebx)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov ebx eax) (mov @fat_read r11d) (call r11)
    (test eax eax)
    (mov @rc_link_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@end_link] edx) (sub 8 edx) (cmp edx eax)
    (mov @rc_link_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc ebp) (cmp edx eax)
    (mov @rc_link_next r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 4080 eax)
    (mov @rc_media r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rc_predecessor r11d) (jmp r11)))

(fn rc_media () (declare (naked) (link-name "rc_media"))
  (asm
    (cmp 4095 dword[@end_link])
    (mov @rc_link_next r11d) (mov @rc_predecessor r10d) (cmove r11d r10d) (jmp r10)))

(fn rc_predecessor () (declare (naked) (link-name "rc_predecessor"))
  (asm
    (cmp 2 eax)
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[@fat_limit] eax)
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 word[rax*2+0x9d1000])
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov bx word[rax*2+0x9d1000])
    (mov @rc_link_next r11d) (jmp r11)))

(fn rc_link_next () (declare (naked) (link-name "rc_link_next"))
  (asm (inc ebx) (mov @rc_link r11d) (jmp r11)))

; trace each terminal cluster back to the head, in physical fat order.
; a cycle or a link into free space leaves an unmatched allocation.
(fn rc_terminals () (declare (naked) (link-name "rc_terminals"))
  (asm
    (cmp dword[@fat_limit] ebx)
    (mov @rc_capacity r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov ebx eax) (mov @fat_read r11d) (call r11)
    (mov ebx edi) (inc ebx) (xor ecx ecx)
    (mov dword[@end_link] edx) (sub 7 edx) (cmp edx eax)
    (mov @rc_back r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 4095 dword[@end_link])
    (mov @rc_terminals r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 4080 eax)
    (mov @rc_terminals r11d) (mov @rc_back r10d) (cmovne r11d r10d) (jmp r10)))

(fn rc_back () (declare (naked) (link-name "rc_back"))
  (asm
    (dec ebp) (inc ecx)
    (movzx word[rdi*2+0x9d1000] eax) (test eax eax)
    (cmovne eax edi)
    (mov @rc_back r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (shl 16 ecx) (or edi ecx)
    (mov ecx dword[r12*4+0x9d5000]) (inc r12d)
    (mov @rc_terminals r11d) (jmp r11)))

(fn rc_capacity () (declare (naked) (link-name "rc_capacity"))
  (asm
    (test ebp ebp)
    (mov @rc_fault r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rc_full esi) (mov dword[@root_dir] edi)
    (mov dword[@root_end] eax) (sub edi eax) (shr 5 eax) (cmp eax r12d)
    (mov @chk_stderr r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (xor ebx ebx)
    (mov @rc_emit r11d) (jmp r11)))

; no directory writes until every chain fits. rebuild only the root.
(fn rc_emit () (declare (naked) (link-name "rc_emit"))
  (asm
    (cmp r12d ebx)
    (mov @rc_slack r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov edi r10d) (xor eax eax) (mov 8 ecx) (rep stosd)
    (mov r10d edi) (mov @rc_name esi) (mov 11 ecx) (rep movsb)
    (mov dword[rbx*4+0x9d5000] eax) (mov ax word[r10+26])
    (shr 16 eax) (imul dword[@unit] eax) (mov eax dword[r10+28])
    (inc ebx) (mov ebx eax) (mov 10 ecx) (lea [r10+8] edi)
    (mov @rc_digit r11d) (jmp r11)))

(fn rc_digit () (declare (naked) (link-name "rc_digit"))
  (asm
    (xor edx edx) (div ecx) (add 48 dl) (dec edi) (mov dl byte[rdi])
    (test eax eax)
    (mov @rc_digit r11d) (lea [rip+7] r9) (cmovne r11d r9d) (jmp r9)
    (mov @fat_stamp r11d) (call r11)
    (lea [r10+32] edi)
    (mov @rc_emit r11d) (jmp r11)))

(fn rc_slack () (declare (naked) (link-name "rc_slack"))
  (asm
    (mov dword[@data_area] ecx) (sub edi ecx) (mov 229 al) (rep stosb)
    ; drop logical paths and cache entries into the former directories.
    (mov 0 dword[@fast_used]) (mov 0 byte[@default_drive])
    (mov 0 dword[@joined]) (mov 0 dword[@join_point]) (mov 0 dword[@join_host])
    (mov 0x9e0000 edi) (xor eax eax) (mov 13824 ecx) (rep stosb)
    (mov @newline r11d) (call r11)
    (mov r12d eax) (mov @decimal r11d) (call r11)
    (mov @rc_files esi) (mov @write r11d) (call r11)
    (mov @filter_success r11d) (jmp r11)))

; fcb open uses the first visible matching file. a failed chdir in
; the original leaves the basename relative to the current directory.
(fn rc_path () (declare (naked) (link-name "rc_path"))
  (asm
    (mov esi edi) (mov esi ebx)
    (mov @rc_leaf r11d) (jmp r11)))

(fn rc_leaf () (declare (naked) (link-name "rc_leaf"))
  (asm
    (mov byte[rdi] al) (inc edi) (cmp 92 al) (cmove edi ebx)
    (test al al)
    (mov @rc_leaf r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[rbx])
    (mov @rc_bad_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rbx) (mov 1 r12d) (mov @parse_name r11d) (call r11)
    (pop rsi) (test eax eax)
    (mov @rc_open r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 r12d) (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @rc_missing r11d) (mov @rc_open r10d) (cmove r11d r10d) (jmp r10)))

(fn rc_bad_name () (declare (naked) (link-name "rc_bad_name"))
  (asm (mov @rc_invalid esi) (mov @chk_stderr r11d) (jmp r11)))
(fn rc_missing () (declare (naked) (link-name "rc_missing"))
  (asm (mov @missing esi) (mov @chk_stderr r11d) (jmp r11)))

(fn rc_open () (declare (naked) (link-name "rc_open"))
  (asm (mov @lookup r11d) (call r11) (mov @rc_match r11d) (jmp r11)))

(fn rc_match () (declare (naked) (link-name "rc_match"))
  (asm
    (test eax eax)
    (mov @rc_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 22 byte[r14+11])
    (mov @rc_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @next_entry r11d) (call r11)
    (mov @rc_match r11d) (jmp r11)))

(fn rc_file () (declare (naked) (link-name "rc_file"))
  (asm
    (mov @check_chain r11d) (call r11) (test eax eax)
    (mov @rc_fault r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r14d r15d) (mov dword[r15+28] r13d) (mov r13d ebp)
    (movzx word[r15+26] ebx) (xor r12d r12d)
    (mov @rc_scan r11d) (jmp r11)))

; probe one complete allocation unit through the same device boundary
; as disk_commit. a short last unit contributes only its logical length.
; r15 holds the file, r13 the original length and r12 the recovered bytes.
(fn rc_scan () (declare (naked) (link-name "rc_scan"))
  (asm
    (test ebp ebp)
    (mov @rc_scanned r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx eax) (mov @cluster_address r11d) (call r11)
    (mov eax edi) (mov dword[@unit] esi)
    (mov rsp r14) (and -16 rsp)
    (mov dword[0x4ffff4] r11d) (call r11) (mov r14 rsp)
    (test eax eax)
    (mov @rc_fault r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov al byte[rbx+0x9dd000])
    (mov dword[@unit] ecx) (cmp ebp ecx) (cmova ebp ecx)
    (sub ecx ebp) (imul ecx eax) (add eax r12d)
    (mov ebx eax) (mov @fat_read r11d) (call r11) (mov eax ebx)
    (mov @rc_scan r11d) (jmp r11)))

(fn rc_scanned () (declare (naked) (link-name "rc_scanned"))
  (asm
    (cmp r12d r13d)
    (mov @rc_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rc_owners r11d) (call r11) (test eax eax)
    (mov @rc_fault r11d) (mov @rc_commit r10d) (cmove r11d r10d) (jmp r10)))

(fn rc_owners () (declare (naked) (link-name "rc_owners"))
  (asm
    (mov @rc_index r11d) (call r11) (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov 0x9d5000 ebx) (mov 0 dword[rbx]) (lea [rbx+4] ebp)
    (mov @rc_directory r11d) (jmp r11)))

; each directory owns its head exactly once. reuse the reverse index
; and queue subdirectory heads to avoid recursion over untrusted slots.
(fn rc_directory () (declare (naked) (link-name "rc_directory"))
  (asm
    (cmp ebp ebx)
    (mov @success r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[rbx] eax) (add 4 ebx) (mov eax dword[@parent_dir])
    (mov @start_scan r11d) (call r11)
    (mov @rc_entry r11d) (jmp r11)))

(fn rc_next () (declare (naked) (link-name "rc_next"))
  (asm
    (mov @advance_entry r11d) (call r11)
    (test eax eax)
    (mov @rc_directory r11d) (mov @rc_entry r10d) (cmove r11d r10d) (jmp r10)))

(fn rc_entry () (declare (naked) (link-name "rc_entry"))
  (asm
    (mov byte[r14] al) (test al al)
    (mov @rc_directory r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 229 al)
    (mov @rc_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 al)
    (mov @rc_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 8 byte[r14+11])
    (mov @rc_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r14+26] eax) (test eax eax)
    (mov @rc_zero r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[@fat_limit] eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 word[rax*2+0x9d1000])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov 65535 word[rax*2+0x9d1000]) (test 16 byte[r14+11])
    (mov @rc_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @check_child r11d) (call r11) (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] eax) (mov eax dword[rbp]) (add 4 ebp)
    (mov @rc_next r11d) (jmp r11)))

(fn rc_zero () (declare (naked) (link-name "rc_zero"))
  (asm
    (test 16 byte[r14+11])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[r14+28])
    (mov @fail r11d) (mov @rc_next r10d) (cmovne r11d r10d) (jmp r10)))

; relink the readable units without moving or overwriting their data.
; ebp is the first good unit and ebx is its latest successor.
(fn rc_commit () (declare (naked) (link-name "rc_commit"))
  (asm
    (mov dword[r15+28] r13d) (movzx word[r15+26] r14d)
    (xor ebp ebp) (xor ebx ebx)
    (mov @rc_splice r11d) (jmp r11)))

(fn rc_splice () (declare (naked) (link-name "rc_splice"))
  (asm
    (cmp dword[@fat_limit] r14d)
    (mov @rc_last r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov r14d eax) (mov @fat_read r11d) (call r11) (mov eax r8d)
    (cmp 0 byte[r14+0x9dd000])
    (mov @rc_keep r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r14d eax) (mov dword[@end_link] edx) (sub 8 edx)
    (mov @fat_write r11d) (call r11)
    (mov r8d r14d)
    (mov @rc_splice r11d) (jmp r11)))

(fn rc_keep () (declare (naked) (link-name "rc_keep"))
  (asm
    (test ebp ebp) (cmove r14d ebp)
    (mov ebx eax) (mov r14d ebx) (mov r8d r14d)
    (test eax eax)
    (mov @rc_splice r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx edx) (mov @fat_write r11d) (call r11)
    (mov @rc_splice r11d) (jmp r11)))

(fn rc_last () (declare (naked) (link-name "rc_last"))
  (asm
    (mov bp word[r15+26]) (mov r12d dword[r15+28])
    (test ebx ebx)
    (mov @rc_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx eax) (mov r14d edx) (mov @fat_write r11d) (call r11)
    (mov @rc_report r11d) (jmp r11)))

(fn rc_report () (declare (naked) (link-name "rc_report"))
  (asm
    (mov @newline r11d) (call r11)
    (mov r12d eax) (mov @decimal r11d) (call r11)
    (mov @rc_of esi) (mov @write r11d) (call r11)
    (mov r13d eax) (mov @decimal r11d) (call r11)
    (mov @rc_bytes esi) (mov @write r11d) (call r11)
    (mov @filter_success r11d) (jmp r11)))
