; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft us dos 4.00 diskcomp and diskcopy. us messages
; from usa-ms.msg. the two utilities share the same drive syntax.
(static dc_comp_help (Str 80) (declare (used) (link-name "dc_comp_help")) "Do not specify filename(s)\r\nCommand format: DISKCOMP d: d: [/1][/8]\n\r")
(static dc_copy_help (Str 80) (declare (used) (link-name "dc_copy_help")) "Do not specify filename(s)\r\nCommand Format: DISKCOPY d: d: [/1]\r\n")
(static dc_invalid (Str 96) (declare (used) (link-name "dc_invalid")) "\r\nInvalid drive specification\r\nSpecified drive does not exist\r\nor is non-removable\r\n")
(static dc_first (Str 48) (declare (used) (link-name "dc_first")) "\r\nInsert FIRST diskette in drive ")
(static dc_second (Str 48) (declare (used) (link-name "dc_second")) "\r\nInsert SECOND diskette in drive ")
(static dc_source (Str 48) (declare (used) (link-name "dc_source")) "\r\nInsert SOURCE diskette in drive ")
(static dc_target (Str 48) (declare (used) (link-name "dc_target")) "\r\nInsert TARGET diskette in drive ")
(static dc_press (Str 48) (declare (used) (link-name "dc_press")) "\r\nPress any key to continue . . .\r\n")
(static dc_comparing (Str 16) (declare (used) (link-name "dc_comparing")) "\r\nComparing ")
(static dc_copying (Str 16) (declare (used) (link-name "dc_copying")) "\r\nCopying ")
(static dc_track_text (Str 16) (declare (used) (link-name "dc_track_text")) " tracks\r\n")
(static dc_comp_width (Str 32) (declare (used) (link-name "dc_comp_width")) " sectors per track, ")
(static dc_copy_width (Str 32) (declare (used) (link-name "dc_copy_width")) " Sectors/Track, ")
(static dc_comp_side (Str 16) (declare (used) (link-name "dc_comp_side")) " side(s)\r\n")
(static dc_copy_side (Str 16) (declare (used) (link-name "dc_copy_side")) " Side(s)\r\n")
(static dc_ok (Str 16) (declare (used) (link-name "dc_ok")) "\r\nCompare OK\r\n")
(static dc_error (Str 32) (declare (used) (link-name "dc_error")) "\r\nCompare error on\r\nside ")
(static dc_track (Str 16) (declare (used) (link-name "dc_track")) ", track ")
(static dc_comp_more (Str 48) (declare (used) (link-name "dc_comp_more")) "\r\nCompare another diskette (Y/N) ?")
(static dc_copy_more (Str 48) (declare (used) (link-name "dc_copy_more")) "\r\nCopy another diskette (Y/N)? ")
(static dc_formatting (Str 32) (declare (used) (link-name "dc_formatting")) "\r\nFormatting while copying\r\n")
(static dc_bad (Str 56) (declare (used) (link-name "dc_bad")) "\r\nDrive types or diskette types\r\nnot compatible\r\n")
(static dc_comp_ended (Str 32) (declare (used) (link-name "dc_comp_ended")) "\r\nCompare process ended\r\n")
(static dc_copy_ended (Str 32) (declare (used) (link-name "dc_copy_ended")) "\r\nCopy process ended\r\n")
(static dc_fault (Str 40) (declare (used) (link-name "dc_fault")) "\r\nTarget diskette may be unusable\r\n")

; r12 records /1 and /8. bit 2 selects diskcopy. r13 and r14
; hold the source and destination drive numbers, defaulting independently.
(fn diskcomp_command () (declare (naked) (link-name "diskcomp_command"))
  (asm (xor r12d r12d) (mov @dc_start r11d) (jmp r11)))
(fn diskcopy_command () (declare (naked) (link-name "diskcopy_command"))
  (asm (mov 4 r12d) (mov @dc_start r11d) (jmp r11)))
(fn dc_start () (declare (naked) (link-name "dc_start"))
  (asm
    (mov dword[@cmd_start] esi) (add 8 esi)
    (xor r13d r13d) (xor r14d r14d)
    (mov @dc_arg r11d) (jmp r11)))

(fn dc_arg () (declare (naked) (link-name "dc_arg"))
  (asm
    (mov esi r15d) (mov @parser_skip r11d) (call r11)
    (mov esi ebx) (lodsb) (test al al)
    (mov @dc_drives r11d) (mov @dc_token r10d) (cmove r11d r10d) (jmp r10)))

(fn dc_token () (declare (naked) (link-name "dc_token"))
  (asm
    (lodsb) (mov @file_delimiters edi) (mov 7 ecx) (repne scasb)
    (mov @dc_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (mov esi ecx) (sub ebx ecx)
    (cmp 47 byte[rbx])
    (mov @dc_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_keyword edx) (mov ebx edi) (mov 61 al) (repne scasb)
    (mov @dc_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_extra edx) (test r14d r14d)
    (mov @dc_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_format edx) (lea [rbx+2] eax) (cmp esi eax)
    (mov @dc_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rbx] eax) (and 0xffdf eax) (sub 0x3a41 eax) (cmp 25 eax)
    (mov @dc_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (inc eax) (test r13d r13d) (cmovne eax r14d) (cmove eax r13d)
    (mov @dc_next r11d) (jmp r11)))

(fn dc_switch () (declare (naked) (link-name "dc_switch"))
  (asm
    (mov @file_switch edx)
    (mov 1 eax) (cmp 49 byte[rbx+1])
    (mov @dc_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 4 r12d)
    (mov @dc_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 eax) (cmp 56 byte[rbx+1])
    (mov @dc_syntax r11d) (mov @dc_option r10d) (cmovne r11d r10d) (jmp r10)))

(fn dc_option () (declare (naked) (link-name "dc_option"))
  (asm
    (test eax r12d)
    (mov @dc_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or eax r12d) (cmp 2 ecx)
    (mov @dc_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rbx+2])
    (mov @dc_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_format edx) (test 4 r12d)
    (mov @dc_syntax r11d) (mov @dc_next r10d) (cmove r11d r10d) (jmp r10)))

(fn dc_next () (declare (naked) (link-name "dc_next"))
  (asm
    (xor edx edx) (mov @file_after r11d) (call r11)
    (mov @dc_arg r11d) (jmp r11)))

; only the parser diagnostic uses standard error. usage text follows stdout.
(fn dc_syntax () (declare (naked) (link-name "dc_syntax"))
  (asm
    (mov esi ecx) (sub r15d ecx) (mov edx esi)
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov r15d esi) (mov @volume_char r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @dc_comp_help esi) (mov @dc_copy_help eax) (test 4 r12d) (cmovne eax esi)
    (mov 1 byte[@errorlevel]) (mov @message r11d) (jmp r11)))

(fn dc_invalid_drive () (declare (naked) (link-name "dc_invalid_drive"))
  (asm
    (mov @dc_invalid esi) (mov 1 byte[@errorlevel]) (mov @message r11d) (jmp r11)))

; keep the operation across console input. the first three words hold
; source, destination and b capacity. then mode, drive numbers, geometry,
; exchange count, serial flag and the original switch bits.
(fn dc_drives () (declare (naked) (link-name "dc_drives"))
  (asm
    (movzx byte[@default_drive] eax) (inc eax)
    (test r13d r13d) (cmove eax r13d) (test r14d r14d) (cmove eax r14d)
    (mov rsp rbp) (and -16 rsp) (mov dword[0x4ffff8] r11d) (call r11) (mov rbp rsp)
    (mov 0x9f0000 r15d) (mov eax dword[r15+8])
    (mov 1 edx) (mov 2 ecx) (test eax eax) (cmovne ecx edx)
    (cmp edx r13d)
    (mov @dc_invalid_drive r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp edx r14d)
    (mov @dc_invalid_drive r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov r13d dword[r15+16]) (mov r14d dword[r15+20])
    (shl 24 r13d) (mov r13d dword[r15])
    (shl 24 r14d) (mov r14d dword[r15+4])
    (mov r12d dword[r15+44]) (and 4 r12d) (mov r12d dword[r15+12])
    (mov @dc_begin r11d) (jmp r11)))

(fn dc_begin () (declare (naked) (link-name "dc_begin"))
  (asm
    (mov 1 eax) (mov @volume_select r11d) (call r11)
    (mov 0 dword[r15+40])
    (mov @dc_insert_first r11d) (call r11)
    (mov dword[r15] eax) (cmp dword[r15+4] eax)
    (mov @dc_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dc_insert_second r11d) (call r11)
    (mov @dc_ready r11d) (jmp r11)))

(fn dc_insert_first () (declare (naked) (link-name "dc_insert_first"))
  (asm
    (mov @dc_first esi) (mov @dc_source eax) (cmp 0 dword[r15+12]) (cmovne eax esi)
    (mov dword[r15+16] edx) (mov @dc_letter r11d) (jmp r11)))
(fn dc_insert_second () (declare (naked) (link-name "dc_insert_second"))
  (asm
    (mov @dc_second esi) (mov @dc_target eax) (cmp 0 dword[r15+12]) (cmovne eax esi)
    (mov dword[r15+20] edx) (mov @dc_letter r11d) (jmp r11)))
(fn dc_letter () (declare (naked) (link-name "dc_letter"))
  (asm
    (mov @write r11d) (call r11)
    (lea [rdx+64] eax) (mov @putc r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (mov @newline r11d) (jmp r11)))
(fn dc_confirm () (declare (naked) (link-name "dc_confirm"))
  (asm
    (mov @dc_press esi) (mov @write r11d) (call r11)
    (push r15) (mov @ed_get r11d) (call r11) (pop r15)
    (cmp 3 eax) (mov -1 edx) (cmove edx eax) (test eax eax) (ret)))
(fn dc_cancel () (declare (naked) (link-name "dc_cancel"))
  (asm (mov 2 byte[@errorlevel]) (mov @prompt r11d) (jmp r11)))

; check against device capacity before using bpb values in a divide.
; return tracks in eax. zero denotes an unrecognized layout.
(fn dc_geometry () (declare (naked) (link-name "dc_geometry"))
  (asm
    (mov dword[@disk_size] eax) (shr 9 eax)
    (cmp 0x2000000 esi) (cmove dword[r15+8] eax)
    (cmp ax word[rsi+19])
    (mov @dc_unknown r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 512 word[rsi+11])
    (mov @dc_unknown r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+24] ecx) (lea [rcx-8] edx) (cmp 28 edx)
    (mov @dc_unknown r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rsi+26] ebx) (lea [rbx-1] edx) (cmp 1 edx)
    (mov @dc_unknown r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (imul ebx ecx) (xor edx edx) (div ecx)
    (test edx edx)
    (mov @dc_unknown r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 80 eax) (cmova edx eax) (ret)))
(fn dc_unknown () (declare (naked) (link-name "dc_unknown"))
  (asm (xor eax eax) (ret)))

(fn dc_ready () (declare (naked) (link-name "dc_ready"))
  (asm
    (mov @dc_confirm r11d) (call r11)
    (mov @dc_cancel r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov dword[r15] esi) (mov @dc_geometry r11d) (call r11) (test eax eax)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax dword[r15+24])
    (movzx word[rsi+26] ebx) (mov 1 ecx) (test 1 dword[r15+44]) (cmovne ecx ebx)
    (mov ebx dword[r15+28])
    (movzx word[rsi+24] ebx) (mov 8 ecx) (test 2 dword[r15+44]) (cmovne ecx ebx)
    (mov ebx dword[r15+32])
    (mov @dc_comparing esi) (mov @dc_copying eax) (cmp 0 dword[r15+12]) (cmovne eax esi)
    (mov @write r11d) (call r11)
    (mov dword[r15+24] eax) (mov @decimal r11d) (call r11)
    (mov @dc_track_text esi) (mov @write r11d) (call r11)
    (mov dword[r15+32] eax) (mov @decimal r11d) (call r11))
  (asm
    (mov @dc_comp_width esi) (mov @dc_copy_width eax) (cmp 0 dword[r15+12]) (cmovne eax esi)
    (mov @write r11d) (call r11)
    (mov dword[r15+28] eax) (mov @decimal r11d) (call r11)
    (mov @dc_comp_side esi) (mov @dc_copy_side eax) (cmp 0 dword[r15+12]) (cmovne eax esi)
    (mov @write r11d) (call r11)
    (mov dword[r15] eax) (cmp dword[r15+4] eax)
    (mov @dc_check_target r11d) (mov @dc_exchanges r10d) (cmovne r11d r10d) (jmp r10)))

; match the observed reference buffer passes on the single medium.
; comparison exchanges roles after every pass. copy reloads the source.
(fn dc_exchanges () (declare (naked) (link-name "dc_exchanges"))
  (asm
    (mov 1080 eax) (mov dword[r15+28] ecx) (imul dword[r15+32] ecx)
    (xor edx edx) (div ecx)
    (mov eax ebx) (dec ebx) (cmp 0 dword[r15+12]) (cmovne eax ebx)
    (mov dword[r15+24] eax) (add ebx eax) (dec eax) (xor edx edx) (div ebx)
    (lea [rax+rax-1] edx) (cmp 0 dword[r15+12]) (cmovne edx eax)
    (mov eax dword[r15+36]) (mov @dc_second_prompt r11d) (jmp r11)))
(fn dc_second_prompt () (declare (naked) (link-name "dc_second_prompt"))
  (asm
    (mov @dc_insert_second r11d) (call r11) (mov @dc_confirm r11d) (call r11)
    (mov @dc_cancel r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (dec dword[r15+36])
    (mov @dc_check_target r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dc_insert_first r11d) (call r11) (mov @dc_confirm r11d) (call r11)
    (mov @dc_cancel r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (dec dword[r15+36])
    (mov @dc_check_target r11d) (mov @dc_second_prompt r10d) (cmove r11d r10d) (jmp r10)))

(fn dc_incompatible () (declare (naked) (link-name "dc_incompatible"))
  (asm
    (mov @dc_bad esi) (mov @write r11d) (call r11)
    (mov @dc_comp_ended esi) (mov @dc_copy_ended eax) (cmp 0 dword[r15+12]) (cmovne eax esi)
    (mov @write r11d) (call r11) (mov @dc_again r11d) (jmp r11)))

(fn dc_check_target () (declare (naked) (link-name "dc_check_target"))
  (asm
    (cmp 0 dword[r15+12])
    (mov @dc_check_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[r15+4] esi) (mov @dc_geometry r11d) (call r11)
    (cmp dword[r15+24] eax)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+24] eax) (cmp dword[r15+32] eax)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx word[rsi+26] eax) (cmp dword[r15+28] eax)
    (mov @dc_incompatible r11d) (mov @dc_begin_tracks r10d) (cmovb r11d r10d) (jmp r10)))

; do not change the layout under the active mounted filesystem or
; invalidate a pending redirected file. an unformatted raw b is allowed.
(fn dc_check_copy () (declare (naked) (link-name "dc_check_copy"))
  (asm
    (mov dword[r15] esi) (mov dword[r15+4] edi) (cmp esi edi)
    (mov @dc_check_fat r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@disk_size] eax) (shr 9 eax) (cmp dword[r15+8] eax)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x2000000 dword[@output_file])
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0x1000000 edi)
    (mov @dc_check_fat r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@output_file])
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+26] eax) (cmp dword[r15+28] eax)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 11 esi) (add 11 edi) (mov 17 ecx) (repe cmpsb)
    (mov @dc_incompatible r11d) (mov @dc_check_fat r10d) (cmovne r11d r10d) (jmp r10)))

; bound every replica by the device capacity before reading any fat.
; r8d gives reserved sectors, r9d fat stride and ebp replica count.
(fn dc_check_fat () (declare (naked) (link-name "dc_check_fat"))
  (asm
    (mov dword[r15] esi)
    (movzx byte[rsi+13] ebx) (test ebx ebx)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rbx-1] eax) (test eax ebx)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+14] r8d) (test r8d r8d)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[rsi+16] ebp) (lea [rbp-1] eax) (cmp 3 eax)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rsi+17] ecx) (test ecx ecx)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 15 ecx) (shr 4 ecx) (add r8d ecx)
    (movzx word[rsi+22] r9d) (mov r9d eax) (imul ebp eax) (add eax ecx)
    (movzx word[rsi+19] eax) (sub ecx eax)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10))
  (asm
    (xor edx edx) (div ebx) (test eax eax)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc eax) (lea [rax+rax] ecx) (mov eax edx) (shr 1 edx) (add eax edx)
    (cmp 4086 eax) (cmovb edx ecx) (add 2 ecx) (shl 9 r9d) (cmp r9d ecx)
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (shl 9 r8d) (add esi r8d)
    (mov byte[rsi+21] al) (cmp al byte[r8])
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 65535 word[r8+1])
    (mov @dc_incompatible r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [r8+r9] edi) (mov @dc_mirror r11d) (jmp r11)))

(fn dc_mirror () (declare (naked) (link-name "dc_mirror"))
  (asm
    (dec ebp)
    (mov @dc_prepare r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r8d esi) (mov r9d ecx) (repe cmpsb)
    (mov @dc_incompatible r11d) (mov @dc_mirror r10d) (cmovne r11d r10d) (jmp r10)))

(fn dc_prepare () (declare (naked) (link-name "dc_prepare"))
  (asm
    (mov dword[r15+4] esi) (cmp dword[r15] esi)
    (mov @dc_new_serial r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dc_geometry r11d) (call r11) (cmp dword[r15+24] eax)
    (mov @dc_begin_tracks r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dc_formatting esi) (mov @write r11d) (call r11)
    (mov @dc_begin_tracks r11d) (jmp r11)))

; walk physical track/head pairs, preserving full source stride under /1.
; a target compared under /8 can have a different sectors-per-track field.
(fn dc_begin_tracks () (declare (naked) (link-name "dc_begin_tracks"))
  (asm
    (xor r12d r12d) (xor r13d r13d) (xor r14d r14d)
    (mov @dc_side r11d) (jmp r11)))

(fn dc_side () (declare (naked) (link-name "dc_side"))
  (asm
    (mov dword[r15] esi) (mov dword[r15+4] edi)
    (movzx word[rsi+26] eax) (imul r12d eax) (add r13d eax)
    (movzx word[rsi+24] edx) (imul edx eax) (shl 9 eax)
    (add eax esi) (mov dword[r15+32] ecx) (shl 9 ecx)
    (cmp 0 dword[r15+12])
    (mov @dc_write_side r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rdi+26] eax) (imul r12d eax) (add r13d eax)
    (movzx word[rdi+24] edx) (imul edx eax) (shl 9 eax) (add eax edi)
    (test eax eax)
    (mov @dc_compare_side r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 240 byte[rdi+21])
    (mov @dc_compare_side r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx byte[rdi+38] eax) (sub 40 eax) (cmp 1 eax)
    (mov @dc_compare_side r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ecx ebx) (mov 39 ecx) (repe cmpsb)
    (mov @dc_difference r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 4 esi) (add 4 edi) (lea [rbx-43] ecx)
    (mov @dc_compare_side r11d) (jmp r11)))

(fn dc_write_side () (declare (naked) (link-name "dc_write_side"))
  (asm (add eax edi) (rep movsb) (mov @dc_advance r11d) (jmp r11)))
(fn dc_compare_side () (declare (naked) (link-name "dc_compare_side"))
  (asm
    (repe cmpsb)
    (mov @dc_difference r11d) (mov @dc_advance r10d) (cmovne r11d r10d) (jmp r10)))

(fn dc_difference () (declare (naked) (link-name "dc_difference"))
  (asm
    (inc r14d) (mov @dc_error esi) (mov @write r11d) (call r11)
    (mov r13d eax) (mov @decimal r11d) (call r11)
    (mov @dc_track esi) (mov @write r11d) (call r11)
    (mov r12d eax) (mov @decimal r11d) (call r11)
    (mov @newline r11d) (call r11) (mov @dc_advance r11d) (jmp r11)))

(fn dc_advance () (declare (naked) (link-name "dc_advance"))
  (asm
    (inc r13d) (cmp dword[r15+28] r13d)
    (mov @dc_side r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (xor r13d r13d) (inc r12d) (cmp dword[r15+24] r12d)
    (mov @dc_side r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0 dword[r15+12])
    (mov @dc_replaced r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @dc_again r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dc_ok esi) (mov @write r11d) (call r11) (mov @dc_again r11d) (jmp r11)))

; a partial copy cannot publish a valid filesystem until a new full mount.
(fn dc_replaced () (declare (naked) (link-name "dc_replaced"))
  (asm
    (mov @volume_forget_secondary r11d)
    (movzx word[0x100001a] eax) (cmp dword[r15+28] eax)
    (mov @volume_reload_secondary r10d) (cmove r10d r11d)
    (cmp 0x1000000 dword[r15+4])
    (mov @volume_forget_paths r10d) (cmove r10d r11d)
    (call r11)
    (mov @dc_new_serial r11d) (jmp r11)))

; reproduce the two independent word additions in maybe_adjust_serial.
(fn dc_new_serial () (declare (naked) (link-name "dc_new_serial"))
  (asm
    (mov dword[r15+4] r14d)
    (cmp 240 byte[r14+21])
    (mov @dc_flush r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx byte[r14+38] eax) (sub 40 eax) (cmp 1 eax)
    (mov @dc_flush r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @clock_refresh r11d) (call r11)
    (mov @clock_date_parts r11d) (call r11)
    (shl 8 ecx) (add edi ecx) (mov ecx r12d) (mov ebx r13d)
    (mov @clock_time_parts r11d) (call r11)
    (shl 8 edi) (add esi edi) (add r12d edi) (mov edi eax) (mov ax word[r14+39])
    (shl 8 ebx) (add ecx ebx) (add r13d ebx) (mov bx word[r14+41])
    (mov 1 dword[r15+40]) (mov @dc_flush r11d) (jmp r11)))

(fn dc_flush () (declare (naked) (link-name "dc_flush"))
  (asm
    (mov dword[0x4ffff0] r11d) (cmp 0x2000000 r14d) (cmove dword[0x4ffffc] r11d)
    (mov rsp rbp) (and -16 rsp) (call r11) (mov rbp rsp)
    (test eax eax)
    (mov @dc_write_error r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (cmp 0 dword[r15+40])
    (mov @dc_again r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11)
    (mov @serial_text esi) (inc esi) (mov @write r11d) (call r11)
    (movzx word[r14+41] edx) (mov @hex_word r11d) (call r11)
    (mov 45 al) (mov @putc r11d) (call r11)
    (movzx word[r14+39] edx) (mov @hex_word r11d) (call r11)
    (mov @newline r11d) (call r11) (mov @dc_again r11d) (jmp r11)))
(fn dc_write_error () (declare (naked) (link-name "dc_write_error"))
  (asm
    (mov @dc_fault esi) (mov @write r11d) (call r11)
    (mov @dc_copy_ended esi) (mov @write r11d) (call r11)
    (mov @dc_again r11d) (jmp r11)))

(fn dc_again () (declare (naked) (link-name "dc_again"))
  (asm
    (mov @dc_comp_more esi) (mov @dc_copy_more eax) (cmp 0 dword[r15+12]) (cmovne eax esi)
    (mov @write r11d) (call r11)
    (push r15) (mov @ed_get r11d) (call r11) (pop r15)
    (test eax eax)
    (mov @dc_eof r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11) (push rax) (mov @newline r11d) (call r11) (pop rax)
    (cmp 3 al)
    (mov @dc_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 32 al) (cmp 121 al)
    (mov @dc_begin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 110 al)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[r15+12])
    (mov @dc_again r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11) (mov @dc_again r11d) (jmp r11)))
(fn dc_eof () (declare (naked) (link-name "dc_eof"))
  (asm (mov @newline r11d) (call r11) (mov @filter_success r11d) (jmp r11)))
