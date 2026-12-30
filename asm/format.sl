; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft us format. physical image assembly is independent
; of the currently selected drive. validate before replacing either disk.
(static fmt_ask (Str 40) (declare (used) (link-name "fmt_ask")) "Insert new diskette for drive ")
(static fmt_ready (Str 40) (declare (used) (link-name "fmt_ready")) ":\r\n\rand press ENTER when ready...")
(static fmt_percent (Str 32) (declare (used) (link-name "fmt_percent")) " percent of disk formatted")
(static fmt_complete (Str 24) (declare (used) (link-name "fmt_complete")) "\rFormat complete")
(static fmt_more (Str 32) (declare (used) (link-name "fmt_more")) "\r\n\rFormat another (Y/N)?")
(static fmt_system (Str 32) (declare (used) (link-name "fmt_system")) " bytes used by system\r\n")
(static fmt_free (Str 48) (declare (used) (link-name "fmt_free")) " allocation units available on disk\r\n\r\n")
(static fmt_alias (Str 64) (declare (used) (link-name "fmt_alias")) "\rCannot format an ASSIGNed, SUBSTed, or JOINed drive. \r\n")
(static fmt_missing (Str 32) (declare (used) (link-name "fmt_missing")) "\rCannot find System Files\r\n")
(static fmt_options_bad (Str 32) (declare (used) (link-name "fmt_options_bad")) "\rParameters not compatible\r\n")
(static fmt_pair (Str 48) (declare (used) (link-name "fmt_pair")) "\rMust enter both /T and /N parameters\r\n")
(static fmt_device (Str 48) (declare (used) (link-name "fmt_device")) "\rParameters not supported by drive\r\n")
(static fmt_unsupported (Str 40) (declare (used) (link-name "fmt_unsupported")) "\rParameters not supported\r\n")
(static fmt_failed (Str 40) (declare (used) (link-name "fmt_failed")) "\rError writing FAT           \r\n")
(static fmt_stop (Str 24) (declare (used) (link-name "fmt_stop")) "\rFormat terminated")
(static fmt_cancel (Str 24) (declare (used) (link-name "fmt_cancel")) "\rFormat Broken\r\n")
(static fmt_fat (Str 12) (declare (used) (link-name "fmt_fat")) "FAT12   ")
(static fmt_command (Str 16) (declare (used) (link-name "fmt_command")) "A:\\COMMAND.COM")
(static fmt_files (Str 40) (declare (used) (link-name "fmt_files")) "IO      SYSMSDOS   SYSCOMMAND COM")

; the seventeen bytes of the bpb starting at offset 11, followed by
; tracks and capacity in kib. see msfor.asm custombpbs.
(static fmt_layouts (Array u8 140) (declare (used) (link-name "fmt_layouts"))
  (arr (0 2 1 1 0 2 64 0 64 1 254 1 0 8 0 1 0 40 160 0
        0 2 1 1 0 2 64 0 104 1 252 2 0 9 0 1 0 40 180 0
        0 2 2 1 0 2 112 0 128 2 255 1 0 8 0 2 0 40 64 1
        0 2 2 1 0 2 112 0 208 2 253 2 0 9 0 2 0 40 104 1
        0 2 2 1 0 2 112 0 160 5 249 3 0 9 0 2 0 80 208 2
        0 2 1 1 0 2 224 0 96 9 249 7 0 15 0 2 0 80 176 4
        0 2 1 1 0 2 224 0 64 11 240 9 0 18 0 2 0 80 160 5)))
(static fmt_masks (Array u16 9) (declare (used) (link-name "fmt_masks")) (arr (1 2 4 8 16 32 64 128 256)))
(static fmt_keys (Str 12) (declare (used) (link-name "fmt_keys")) "SB148VFTN")
; r15 holds flags, drive, /f /t /n, target, bpb, unit size, root slot,
; data, next cluster, total clusters, label, file index, sectors and files.
(fn format_command () (declare (naked) (link-name "format_command"))
  (asm
    (mov 0x9e7000 r15d) (mov r15d edi) (xor eax eax) (mov 64 ecx) (rep stosd)
    (mov dword[@cmd_start] esi) (add 6 esi) (mov @fmt_arg r11d) (jmp r11)))

(fn fmt_arg () (declare (naked) (link-name "fmt_arg"))
  (asm
    (mov esi dword[r15+64]) (mov @parser_skip r11d) (call r11)
    (mov esi ebx) (lodsb) (test al al) (mov @fmt_drives r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fmt_token r11d) (jmp r11)))

(fn fmt_token () (declare (naked) (link-name "fmt_token"))
  (asm
    (lodsb) (mov @file_delimiters edi) (mov 7 ecx) (repne scasb) (mov @fmt_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (mov esi dword[r15+68])
    (cmp 47 byte[rbx]) (mov @fmt_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_extra edx) (cmp 0 dword[r15+4]) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_format edx) (lea [rbx+2] eax) (cmp esi eax) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rbx] eax) (and 0xffdf eax) (sub 0x3a41 eax) (cmp 25 eax) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (inc eax) (mov eax dword[r15+4]) (mov @fmt_next r11d) (jmp r11)))

(fn fmt_option () (declare (naked) (link-name "fmt_option"))
  (asm
    (mov @file_switch edx) (lea [rbx+2] eax) (cmp esi eax) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[rbx+1] eax) (mov eax ecx) (and 0xdf ecx) (cmp 97 al) (cmovae ecx eax)
    (mov @fmt_keys edi) (mov 9 ecx) (repne scasb) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 8 eax) (sub ecx eax) (mov eax ecx) (mov @fmt_masks ebp) (movzx word[rbp+rcx*2] ebp)
    (test ebp dword[r15]) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or ebp dword[r15]) (lea [rbx+2] eax) (cmp esi eax) (mov @fmt_plain r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rbx+2]) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_format edx) (cmp 32 ebp) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (add 3 ebx) (cmp esi ebx) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 ebp) (mov @fmt_label_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 64 ebp) (mov @fmt_kb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fmt_number r11d) (jmp r11)))

(fn fmt_plain () (declare (naked) (link-name "fmt_plain"))
  (asm
    (mov @e2b_required edx) (cmp 32 ebp) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @fmt_next r11d) (jmp r11)))

(fn fmt_label_option () (declare (naked) (link-name "fmt_label_option"))
  (asm
    (mov esi ecx) (sub ebx ecx) (mov ebx esi) (mov 0x9e7100 edi)
    (rep movsb) (mov 0 byte[rdi]) (mov @fmt_next r11d) (jmp r11)))

(fn fmt_kb () (declare (naked) (link-name "fmt_kb"))
  (asm
    (mov @file_value edx) (mov esi edi)
    (mov byte[rdi-1] al) (and 0xdf al) (cmp 66 al) (mov @fmt_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 75 al) (mov @fmt_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 77 al) (mov @fmt_kb_value r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_suffix r11d) (jmp r11)))

(fn fmt_suffix () (declare (naked) (link-name "fmt_suffix"))
  (asm
    (cmp 66 al) (mov @fmt_suffix_unit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi) (mov byte[rdi-1] al) (and 0xdf al)
    (mov @fmt_suffix_unit r11d) (jmp r11)))

(fn fmt_suffix_unit () (declare (naked) (link-name "fmt_suffix_unit"))
  (asm
    (mov 75 ecx) (mov 77 esi) (cmp 0x2e31 word[rbx]) (cmove esi ecx)
    (cmp cl al) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi) (mov @fmt_kb_value r11d) (jmp r11)))

(fn fmt_kb_value () (declare (naked) (link-name "fmt_kb_value"))
  (asm
    (mov edi esi) (sub ebx edi) (cmp 0 edi) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (cmp 0x2e31 word[rbx]) (mov @fmt_number r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1200 ecx) (cmp 3 edi) (mov @fmt_twelve r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 edi) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x3434 word[rbx+2]) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1440 ecx) (mov @fmt_store_size r11d) (jmp r11)))

(fn fmt_twelve () (declare (naked) (link-name "fmt_twelve"))
  (asm
    (cmp 50 byte[rbx+2]) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_store_size r11d) (jmp r11)))

(fn fmt_number () (declare (naked) (link-name "fmt_number"))
  (asm
    (xor ecx ecx) (mov @fmt_digit r11d) (jmp r11)))

(fn fmt_digit () (declare (naked) (link-name "fmt_digit"))
  (asm
    (movzx byte[rbx] eax) (inc ebx) (sub 48 eax) (cmp 9 eax) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (imul 10 rcx rcx) (add rax rcx) (mov ecx eax) (cmp rax rcx) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp esi ebx) (mov @fmt_digit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 64 ebp) (mov @fmt_size_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chcp_range edx) (lea [rcx-1] eax) (cmp 65534 eax) (mov @fmt_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 128 ebp) (mov @fmt_store_t r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ecx dword[r15+16]) (mov @fmt_next r11d) (jmp r11)))

(fn fmt_store_t () (declare (naked) (link-name "fmt_store_t"))
  (asm
    (mov ecx dword[r15+12]) (mov @fmt_next r11d) (jmp r11)))

(fn fmt_size_check () (declare (naked) (link-name "fmt_size_check"))
  (asm
    (mov @fmt_layouts edi) (mov 7 ebx) (mov @fmt_size_loop r11d) (jmp r11)))

(fn fmt_size_loop () (declare (naked) (link-name "fmt_size_loop"))
  (asm
    (movzx word[rdi+18] eax) (cmp ecx eax) (mov @fmt_store_size r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 20 edi) (dec ebx) (mov @fmt_size_loop r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_syntax r11d) (jmp r11)))

(fn fmt_store_size () (declare (naked) (link-name "fmt_store_size"))
  (asm
    (mov ecx dword[r15+8]) (mov @fmt_next r11d) (jmp r11)))

(fn fmt_next () (declare (naked) (link-name "fmt_next"))
  (asm
    (mov dword[r15+68] esi) (xor edx edx) (mov @file_after r11d) (call r11) (mov @fmt_arg r11d) (jmp r11)))

(fn fmt_syntax () (declare (naked) (link-name "fmt_syntax"))
  (asm
    (mov dword[r15+68] ecx) (sub dword[r15+64] ecx) (mov edx esi)
    (mov @filter_detach r11d) (call r11) (mov @write r11d) (call r11)
    (mov dword[r15+64] esi) (mov @volume_char r11d) (call r11) (mov @filter_attach r11d) (call r11) (mov @filter_success r11d) (jmp r11)))

(fn fmt_drives () (declare (naked) (link-name "fmt_drives"))
  (asm
    (mov dword[r15+4] eax) (test eax eax) (mov @fmt_required r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @assigned_drive r11d) (call r11) (mov @fmt_alias esi) (cmp dword[r15+4] eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp dword[@joined] eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shl 9 eax) (cmp 0 byte[rax+0x9e0000]) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @invalid_drive esi) (cmp 2 dword[r15+4]) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 1 eax) (mov @volume_select r11d) (call r11)
    (mov dword[@disk_size] eax) (shr 9 eax)
    (cmp 1 dword[r15+4]) (mov @fmt_capacity r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov rsp rbp) (and -16 rsp) (mov dword[0x4ffff8] r11d) (call r11) (mov rbp rsp)
    (mov @invalid_drive esi) (test eax eax) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fmt_capacity r11d) (jmp r11)))

(fn fmt_required () (declare (naked) (link-name "fmt_required"))
  (asm
    (mov @e2b_required esi) (mov @filter_detach r11d) (call r11) (mov @write r11d) (call r11) (mov @newline r11d) (call r11) (mov @filter_attach r11d) (call r11) (mov @filter_success r11d) (jmp r11)))

(fn fmt_capacity () (declare (naked) (link-name "fmt_capacity"))
  (asm
    (mov eax dword[r15+56]) (mov dword[r15+4] edx) (shl 24 edx) (mov edx dword[r15+20])
    (mov @fmt_options_bad esi) (mov dword[r15] eax) (and 3 eax) (cmp 3 eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[r15+8]) (mov @fmt_both r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 412 dword[r15]) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_both r11d) (jmp r11)))

(fn fmt_both () (declare (naked) (link-name "fmt_both"))
  (asm
    (mov @fmt_pair esi) (mov dword[r15] eax) (and 384 eax)
    (test eax eax) (mov @fmt_layout r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 384 eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_layout r11d) (jmp r11)))

(fn fmt_layout () (declare (naked) (link-name "fmt_layout"))
  (asm
    (mov @fmt_options_bad esi)
    (mov dword[r15] eax) (and 48 eax) (cmp 48 eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 28 dword[r15]) (mov @fmt_legacy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2880 dword[r15+56]) (mov @fmt_normal r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[r15+12]) (mov @fmt_explicit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[r15+8] eax) (test eax eax) (mov @fmt_normal r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 720 eax) (mov @fmt_explicit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1440 eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_explicit r11d) (jmp r11)))

(fn fmt_explicit () (declare (naked) (link-name "fmt_explicit"))
  (asm
    (mov 1 dword[r15+76]) (mov @fmt_begin r11d) (jmp r11)))

(fn fmt_legacy () (declare (naked) (link-name "fmt_legacy"))
  (asm
    (cmp 0 dword[r15+12]) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_device esi) (cmp 2880 dword[r15+56]) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fmt_normal r11d) (jmp r11)))

(fn fmt_normal () (declare (naked) (link-name "fmt_normal"))
  (asm
    (mov @fmt_unsupported esi) (cmp 0xaa55 word[0x9efffe]) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 dword[r15]) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_layouts edi) (mov 7 ebx) (mov @fmt_layout_scan r11d) (jmp r11)))

(fn fmt_layout_scan () (declare (naked) (link-name "fmt_layout_scan"))
  (asm
    (movzx word[rdi+8] eax) (cmp dword[r15+56] eax) (mov @fmt_match r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 20 edi) (dec ebx) (mov @fmt_layout_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_abort r11d) (jmp r11)))

(fn fmt_match () (declare (naked) (link-name "fmt_match"))
  (asm
    (mov edi dword[r15+24])
    (movzx word[rdi+18] eax) (mov dword[r15+8] edx) (test edx edx) (cmove eax edx) (cmp edx eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 ebx) (mov 3 ecx) (test 1 dword[r15]) (cmovne ecx ebx)
    (mov 2 ecx) (test 2 dword[r15]) (cmovne ecx ebx)
    (mov ebx dword[r15+60]) (cmp 2 ebx) (mov @fmt_dimensions r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x1f0e word[0x9efd00]) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_dimensions r11d) (jmp r11)))

(fn fmt_dimensions () (declare (naked) (link-name "fmt_dimensions"))
  (asm
    (mov 360 ecx) (test 8 dword[r15]) (cmovne ecx edx) (cmp edx eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rdi+15] eax) (mov 1 edx) (test 4 dword[r15]) (cmove eax edx) (cmp edx eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[rdi+17] eax) (mov dword[r15+12] edx) (test edx edx) (cmove eax edx) (cmp edx eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rdi+13] eax) (mov dword[r15+16] edx) (test edx edx) (cmove eax edx) (cmp edx eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x2000000 dword[@output_file]) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 2 dword[r15+4]) (mov @fmt_begin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[@output_file]) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x100000b esi) (mov 17 ecx) (repe cmpsb) (mov @fmt_unsupported esi) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_begin r11d) (jmp r11)))

(fn fmt_abort () (declare (naked) (link-name "fmt_abort"))
  (asm
    (mov @write r11d) (call r11) (mov @fmt_stop esi) (mov @write r11d) (call r11) (mov 51 ecx) (mov @fmt_spaces r11d) (call r11) (mov @newline r11d) (call r11)
    (mov 4 byte[@errorlevel]) (mov @prompt r11d) (jmp r11)))

(fn fmt_spaces () (declare (naked) (link-name "fmt_spaces"))
  (asm
    (mov 32 al) (mov @putc r11d) (call r11) (dec ecx) (mov @fmt_spaces r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

(fn fmt_begin () (declare (naked) (link-name "fmt_begin"))
  (asm
    (mov @fmt_ask esi) (mov @write r11d) (call r11) (mov dword[r15+4] eax) (add 64 al) (mov @putc r11d) (call r11)
    (mov @fmt_ready esi) (mov @write r11d) (call r11) (mov @fmt_wait r11d) (jmp r11)))

(fn fmt_wait () (declare (naked) (link-name "fmt_wait"))
  (asm
    (push r15) (mov @ed_get r11d) (call r11) (pop r15)
    (test eax eax) (mov @fmt_break r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (cmp 3 al) (mov @fmt_break r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al) (mov @fmt_wait r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 13 al) (mov @putc r11d) (call r11) (mov @newline r11d) (call r11) (mov @newline r11d) (call r11)
    (cmp 0 dword[r15+76]) (mov @fmt_stage r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fmt_unsupported esi) (mov @write r11d) (call r11) (mov 4 byte[@errorlevel]) (mov @prompt r11d) (jmp r11)))

(fn fmt_break () (declare (naked) (link-name "fmt_break"))
  (asm
    (mov @fmt_cancel esi) (mov @write r11d) (call r11) (mov 3 byte[@errorlevel]) (mov @prompt r11d) (jmp r11)))

; build the new volume in scratch at c00000h. use byte counts from
; the verified physical capacity and the canonical table exclusively.
(fn fmt_stage () (declare (naked) (link-name "fmt_stage"))
  (asm
    (mov dword[r15+20] esi) (mov 0xc00000 edi)
    (mov dword[r15+56] ecx) (shl 7 ecx) (rep movsd)
    (mov dword[r15+24] ebx)
    (movzx byte[rbx+2] eax) (shl 9 eax) (mov eax dword[r15+28])
    (movzx word[rbx+11] eax) (shl 10 eax) (add 0xc00200 eax) (mov eax dword[r15+32])
    (movzx word[rbx+6] edx) (shl 5 edx) (add edx eax) (mov eax dword[r15+36])
    (mov 0xc00200 edi) (mov eax ecx) (sub edi ecx)
    (xor eax eax) (rep stosb)
    (mov dword[r15+56] eax) (shl 9 eax) (add 0xc00000 eax)
    (sub dword[r15+36] eax) (xor edx edx) (div dword[r15+28]) (mov eax dword[r15+44])
    (mov 2 dword[r15+40]) (mov 0 dword[r15+52])
    (mov 0x9efe00 esi) (mov 0xc00000 edi) (mov 128 ecx) (rep movsd)
    (mov ebx esi) (mov 0xc0000b edi) (mov 17 ecx) (rep movsb)
    (xor eax eax) (stosd) (stosd) (stosw)
    (mov @label_none esi) (mov 0xc0002b edi) (mov 11 ecx) (rep movsb)
    (mov @fmt_fat esi) (mov 8 ecx) (rep movsb)
    (mov byte[rbx+10] al) (mov al byte[0xc00200]) (mov 65535 word[0xc00201])
    (mov @fmt_file r11d) (jmp r11)))

(fn fmt_file () (declare (naked) (link-name "fmt_file"))
  (asm
    (mov dword[r15+52] ebx) (cmp dword[r15+60] ebx) (mov @fmt_progress r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r15+40] eax) (sub 2 eax) (imul dword[r15+28] eax) (add dword[r15+36] eax)
    (mov eax dword[r15+72]) (add 65536 eax)
    (mov dword[r15+56] ecx) (shl 9 ecx) (add 0xc00000 ecx)
    (mov @fmt_unsupported esi) (cmp ecx eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[r15+32] edi) (imul 11 ebx esi) (add @fmt_files esi) (mov 11 ecx) (rep movsb)
    (test 2 dword[r15]) (mov @fmt_reserve r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sys_bios esi) (mov @sys_dos eax) (cmp 1 ebx) (cmove eax esi)
    (mov @fmt_command eax) (cmp 2 ebx) (cmove eax esi))
  (asm
    (push r15) (mov @source_file r11d) (call r11) (pop r15)
    (mov @fmt_missing esi) (test eax eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] eax) (dec eax) (cmp 65535 eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (inc eax) (mov dword[r15+32] edi)
    (mov eax dword[rdi+28]) (mov dword[r14+22] edx) (mov edx dword[rdi+22])
    (mov 39 eax) (mov 32 edx) (cmp 2 dword[r15+52]) (cmove edx eax)
    (mov al byte[rdi+11])
    (mov dword[r15+72] edi) (mov @read_file r11d) (call r11)
    (cmp 0 dword[r15+52]) (mov @fmt_chain r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_bios r11d) (jmp r11)))

(fn fmt_bios () (declare (naked) (link-name "fmt_bios"))
  (asm
    (mov @fmt_missing esi) (mov dword[r15+32] edi)
    (cmp 1536 dword[rdi+28]) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[r15+72] edi) (cmp 4 word[rdi+3]) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_chain r11d) (jmp r11)))

(fn fmt_reserve () (declare (naked) (link-name "fmt_reserve"))
  (asm
    (mov dword[r15+32] r10d) (mov @fat_stamp r11d) (call r11)
    (mov 35000 ecx) (mov 37000 eax) (test ebx ebx) (cmovne eax ecx)
    (mov dword[r15+32] edi) (mov 38 byte[rdi+11]) (mov ecx dword[rdi+28])
    (mov dword[r15+72] edi) (xor eax eax) (rep stosb)
    (test ebx ebx) (mov @fmt_chain r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x9efd00 esi) (mov dword[r15+72] edi) (mov 102 ecx) (rep movsb) (mov @fmt_chain r11d) (jmp r11)))

(fn fmt_chain () (declare (naked) (link-name "fmt_chain"))
  (asm
    (mov dword[r15+32] edi) (mov dword[r15+40] ebx) (mov bx word[rdi+26])
    (mov dword[rdi+28] eax) (add dword[r15+28] eax) (dec eax)
    (xor edx edx) (div dword[r15+28]) (add ebx eax)
    (mov eax dword[r15+40]) (add 32 dword[r15+32]) (inc dword[r15+52])
    (mov @fmt_link r11d) (jmp r11)))

(fn fmt_link () (declare (naked) (link-name "fmt_link"))
  (asm
    (mov ebx edi) (shr 1 edi) (add ebx edi) (add 0xc00200 edi)
    (lea [rbx+1] eax) (mov 4095 edx) (cmp dword[r15+40] eax) (cmove edx eax)
    (test 1 bl) (mov @fmt_odd r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (and 0xf000 word[rdi]) (mov @fmt_store r11d) (jmp r11)))

(fn fmt_odd () (declare (naked) (link-name "fmt_odd"))
  (asm
    (shl 4 eax) (and 15 word[rdi]) (mov @fmt_store r11d) (jmp r11)))

(fn fmt_store () (declare (naked) (link-name "fmt_store"))
  (asm
    (or ax word[rdi]) (inc ebx) (cmp dword[r15+40] ebx) (mov @fmt_link r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @fmt_file r11d) (jmp r11)))

(fn fmt_progress () (declare (naked) (link-name "fmt_progress"))
  (asm
    (xor ebx ebx) (mov @fmt_percent_row r11d) (jmp r11)))

(fn fmt_percent_row () (declare (naked) (link-name "fmt_percent_row"))
  (asm
    (mov 13 al) (mov @putc r11d) (call r11) (mov 32 al)
    (cmp 100 ebx) (mov @fmt_digits r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11) (cmp 10 ebx) (mov @fmt_digits r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11) (mov @fmt_digits r11d) (jmp r11)))

(fn fmt_digits () (declare (naked) (link-name "fmt_digits"))
  (asm
    (mov ebx eax) (mov @decimal r11d) (call r11) (mov @fmt_percent esi) (mov @write r11d) (call r11) (mov 40 ecx) (mov @fmt_spaces r11d) (call r11)
    (mov 13 al) (mov @putc r11d) (call r11) (inc ebx) (cmp 100 ebx) (mov @fmt_percent_row r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @fmt_complete esi) (mov @write r11d) (call r11) (mov 53 ecx) (mov @fmt_spaces r11d) (call r11) (mov @newline r11d) (call r11)
    (test 1 dword[r15]) (mov @fmt_label r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sys_ok esi) (mov @write r11d) (call r11) (mov @fmt_label r11d) (jmp r11)))

(fn fmt_label () (declare (naked) (link-name "fmt_label"))
  (asm
    (mov 0x9e7100 esi) (mov @label_parse r11d) (call r11)
    (cmp 1 eax) (mov @fmt_save r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fmt_prompt r11d) (jmp r11)))

(fn fmt_prompt () (declare (naked) (link-name "fmt_prompt"))
  (asm
    (mov @newline r11d) (call r11) (mov @label_prompt esi) (mov @write r11d) (call r11) (mov 0 dword[r15+48]) (mov @fmt_input r11d) (jmp r11)))

(fn fmt_input () (declare (naked) (link-name "fmt_input"))
  (asm
    (push r15) (mov @ed_get r11d) (call r11) (pop r15)
    (test eax eax) (mov @fmt_break r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (cmp 3 al) (mov @fmt_break r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al) (mov @fmt_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r15+48] ebx) (cmp 8 al) (mov @fmt_back r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al) (mov @fmt_input r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 127 ebx) (mov @fmt_input r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov al byte[rbx+0x9e7300]) (inc dword[r15+48])
    (mov @putc r11d) (call r11) (mov @fmt_input r11d) (jmp r11)))

(fn fmt_back () (declare (naked) (link-name "fmt_back"))
  (asm
    (test ebx ebx) (mov @fmt_input r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec dword[r15+48]) (mov @putc r11d) (call r11) (mov 32 al) (mov @putc r11d) (call r11) (mov 8 al) (mov @putc r11d) (call r11) (mov @fmt_input r11d) (jmp r11)))

(fn fmt_line () (declare (naked) (link-name "fmt_line"))
  (asm
    (mov 13 al) (mov @putc r11d) (call r11)
    (mov dword[r15+48] ebx) (mov 0 byte[rbx+0x9e7300])
    (mov 0x9e7300 esi) (mov @skip_spaces r11d) (call r11) (mov @label_parse r11d) (call r11)
    (test eax eax) (mov @fmt_publish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 eax) (mov @fmt_save r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @label_invalid esi) (mov @write r11d) (call r11) (mov @fmt_prompt r11d) (jmp r11)))

(fn fmt_save () (declare (naked) (link-name "fmt_save"))
  (asm
    (mov dword[r15+32] edi) (mov edi r10d) (mov @fat_stamp r11d) (call r11)
    (mov 40 byte[rdi+11]) (mov @name esi) (mov 11 ecx) (rep movsb)
    (mov @name esi) (mov 0xc0002b edi) (mov 11 ecx) (rep movsb)
    (mov @fmt_publish r11d) (jmp r11)))

(fn fmt_publish () (declare (naked) (link-name "fmt_publish"))
  (asm
    (movzx word[0xc00016] ecx) (shl 9 ecx) (mov 0xc00200 esi)
    (mov esi edi) (add ecx edi) (rep movsb)
    (mov @clock_refresh r11d) (call r11) (mov @clock_date_parts r11d) (call r11)
    (shl 8 ecx) (add edi ecx) (mov ecx r12d) (mov ebx r13d)
    (mov @clock_time_parts r11d) (call r11)
    (shl 8 edi) (add esi edi) (add r12d edi) (mov edi eax) (mov ax word[0xc00029])
    (shl 8 ebx) (add ecx ebx) (add r13d ebx) (mov bx word[0xc00027])
    (mov 0xc00000 esi) (mov dword[r15+20] edi) (mov dword[r15+56] ecx)
    (shl 7 ecx) (rep movsd)
    (cmp 2 dword[r15+4]) (mov @fmt_second r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @volume_forget_paths r11d) (call r11)
    (mov dword[0x4ffff0] r11d) (mov rsp rbp) (and -16 rsp) (call r11) (mov rbp rsp)
    (mov @fmt_report r11d) (jmp r11)))

(fn fmt_second () (declare (naked) (link-name "fmt_second"))
  (asm
    (mov @volume_reload_secondary r11d) (call r11)
    (mov dword[0x4ffffc] r11d) (mov rsp rbp) (and -16 rsp) (call r11) (mov rbp rsp)
    (mov @fmt_report r11d) (jmp r11)))

(fn fmt_report () (declare (naked) (link-name "fmt_report"))
  (asm
    (mov @fmt_failed esi) (test eax eax) (mov @fmt_abort r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11) (mov @newline r11d) (call r11)
    (mov dword[r15+44] eax) (imul dword[r15+28] eax) (mov @chk_total esi) (mov @chk_row r11d) (call r11)
    (mov dword[r15+40] eax) (sub 2 eax) (mov @fmt_available r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (imul dword[r15+28] eax) (mov @fmt_system esi) (mov @chk_row r11d) (call r11)
    (mov @fmt_available r11d) (jmp r11)))

(fn fmt_available () (declare (naked) (link-name "fmt_available"))
  (asm
    (mov dword[r15+44] ebx) (add 2 ebx) (sub dword[r15+40] ebx)
    (mov ebx eax) (imul dword[r15+28] eax) (mov @chk_avail esi) (mov @chk_row r11d) (call r11)
    (mov dword[r15+28] eax) (mov @chk_unit esi) (mov @chk_row r11d) (call r11)
    (mov ebx eax) (mov @fmt_free esi) (mov @chk_row r11d) (call r11)
    (mov @serial_text esi) (inc esi) (mov @write r11d) (call r11)
    (movzx word[0xc00029] edx) (mov @hex_word r11d) (call r11) (mov 45 al) (mov @putc r11d) (call r11)
    (movzx word[0xc00027] edx) (mov @hex_word r11d) (call r11) (mov @newline r11d) (call r11)
    (cmp 1 dword[r15+4]) (mov @fmt_again r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@stream_pos]) (mov @filter_success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fmt_again r11d) (jmp r11)))

(fn fmt_again () (declare (naked) (link-name "fmt_again"))
  (asm
    (mov @fmt_more esi) (mov @write r11d) (call r11)
    (push r15) (mov @ed_get r11d) (call r11) (pop r15) (test eax eax) (mov @filter_success r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (cmp 3 al) (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11) (mov al bl) (mov 13 al) (mov @putc r11d) (call r11)
    (or 32 bl) (cmp 121 bl) (mov @fmt_begin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 110 bl) (mov @fmt_again r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @filter_success r11d) (jmp r11)))
