; Copyright (c) 2026 David Lucius Severus

; emm386.sys for the pc. decode the complete config.sys request before
; touching the ems pool. the four temporary dwords at 9e53a0h are the
; size, frame number, excluded windows and accumulated warnings.
(static emm_title (Str 104) (declare (used) (link-name "emm_title")) "\r\nMICROSOFT Expanded Memory Manager 386  Version 4.00\r\n(C) Copyright MICROSOFT Corporation 1988\r\n")
(static emm_size (Str 48) (declare (used) (link-name "emm_size")) "Size of expanded memory pool adjusted.\r\n")
(static emm_base (Str 40) (declare (used) (link-name "emm_base")) "Page Frame Base Address adjusted.\r\n")
(static emm_bad (Str 40) (declare (used) (link-name "emm_bad")) "Invalid parameter specified.\r\n")
(static emm_warn (Str 64) (declare (used) (link-name "emm_warn")) "WARNING - Option ROM or RAM detected within page frame.\r\n")
(static emm_unable (Str 72) (declare (used) (link-name "emm_unable")) "EMM386 not installed - unable to set page frame base address.\r\n")
(static emm_short (Str 56) (declare (used) (link-name "emm_short")) "EMM386 not installed - insufficient memory.\r\n")
(static emm_already (Str 32) (declare (used) (link-name "emm_already")) "EMM386 already installed.\r\n")
(static emm_ready (Str 80) (declare (used) (link-name "emm_ready")) "EMM386 Installed.\r\n                   Extended memory allocated:    ")
(static emm_system (Str 128) (declare (used) (link-name "emm_system")) " KB\r\n                   System memory allocated:        384 KB\r\n                                                 --------\r\n")
(static emm_pool (Str 56) (declare (used) (link-name "emm_pool")) "                   Expanded memory available:    ")
(static emm_address (Str 64) (declare (used) (link-name "emm_address")) " KB\r\n                   Page frame base address:      ")
(static emm_hex (Str 8) (declare (used) (link-name "emm_hex")) "0 H\r\n")
(fn emm_name () (declare (naked) (link-name "emm_name"))
  (asm
    (mov dword[rdi] eax) (or 0x20202020 eax) (cmp 0x336d6d65 eax) (mov @drv_name r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdi+4] eax) (or 0x20202020 eax) (cmp 0x732e3638 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rdi+8] eax) (or 0x2020 eax) (cmp 0x7379 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (push rsi) (mov @emm_title esi) (mov @write r11d) (call r11) (pop rsi)
    (cmp 0 dword[0x9e53b0]) (mov @emm_duplicate r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x9e53a0 ebp) (mov 0 dword[rbp]) (mov -1 dword[rbp+4])
    (mov 0 dword[rbp+8]) (mov 0 dword[rbp+12]) (mov @emm_scan r11d) (jmp r11)))

(fn emm_scan () (declare (naked) (link-name "emm_scan"))
  (asm
    (mov @skip_spaces r11d) (call r11) (cmp 44 byte[rsi]) (mov @emm_more r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rsi]) (mov @emm_end r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov esi edi) (mov @emm_token r11d) (jmp r11)))

(fn emm_more () (declare (naked) (link-name "emm_more"))
  (asm
    (inc esi) (mov @emm_scan r11d) (jmp r11)))

(fn emm_token () (declare (naked) (link-name "emm_token"))
  (asm
    (inc edi) (cmp 44 byte[rdi]) (mov @emm_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rdi]) (mov @emm_token r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @emm_check r11d) (jmp r11)))

(fn emm_check () (declare (naked) (link-name "emm_check"))
  (asm
    (mov byte[rsi] al) (or 32 al)
    (cmp 104 al) (mov @emm_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 109 al) (mov @emm_frame r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 120 al) (mov @emm_exclude r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[rbp]) (mov @emm_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor edx edx) (mov @emm_digit r11d) (jmp r11)))

(fn emm_digit () (declare (naked) (link-name "emm_digit"))
  (asm
    (lodsb) (sub 48 al) (cmp 9 al) (mov @emm_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 32768 edx) (mov @emm_skip_digit r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx al eax) (imul 10 edx edx) (add eax edx)
    (mov @emm_skip_digit r11d) (jmp r11)))

(fn emm_skip_digit () (declare (naked) (link-name "emm_skip_digit"))
  (asm
    (cmp edi esi) (mov @emm_digit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 16 edx) (mov @emm_default_size r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 32768 edx) (mov @emm_default_size r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test 15 edx) (mov @emm_store r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and -16 edx) (or 1 dword[rbp+12]) (mov @emm_store r11d) (jmp r11)))

(fn emm_default_size () (declare (naked) (link-name "emm_default_size"))
  (asm
    (mov 256 edx) (or 1 dword[rbp+12]) (mov @emm_store r11d) (jmp r11)))

(fn emm_store () (declare (naked) (link-name "emm_store"))
  (asm
    (mov edx dword[rbp]) (mov @emm_next r11d) (jmp r11)))

(fn emm_frame () (declare (naked) (link-name "emm_frame"))
  (asm
    (lea [rsi+2] eax) (cmp edi eax) (mov @emm_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp -1 dword[rbp+4]) (mov @emm_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[rsi+1] eax) (sub 48 eax) (cmp 8 eax) (mov @emm_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax dword[rbp+4]) (mov @emm_next r11d) (jmp r11)))

(fn emm_invalid () (declare (naked) (link-name "emm_invalid"))
  (asm
    (or 4 dword[rbp+12]) (mov @emm_next r11d) (jmp r11)))

(fn emm_next () (declare (naked) (link-name "emm_next"))
  (asm
    (mov edi esi) (mov @emm_scan r11d) (jmp r11)))

(fn emm_exclude () (declare (naked) (link-name "emm_exclude"))
  (asm
    (lea [rsi+5] eax) (cmp edi eax) (mov @emm_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 58 byte[rsi+1]) (mov @emm_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 2 esi) (xor ecx ecx) (mov -1 ebx) (mov @emm_hex_digit r11d) (jmp r11)))

(fn emm_hex_digit () (declare (naked) (link-name "emm_hex_digit"))
  (asm
    (lodsb) (cmp 45 al) (mov @emm_dash r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 32 al) (sub 48 al) (cmp 9 al) (mov @emm_hex_add r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (sub 49 al) (cmp 5 al) (mov @emm_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (add 10 al) (mov @emm_hex_add r11d) (jmp r11)))

(fn emm_dash () (declare (naked) (link-name "emm_dash"))
  (asm
    (cmp -1 ebx) (mov @emm_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp edi esi) (mov @emm_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ecx ebx) (xor ecx ecx) (mov @emm_hex_digit r11d) (jmp r11)))

(fn emm_hex_add () (declare (naked) (link-name "emm_hex_add"))
  (asm
    (shl 4 ecx) (movzx al eax) (add eax ecx) (and 65535 ecx)
    (cmp edi esi) (mov @emm_hex_digit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp -1 ebx) (mov @emm_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 4 eax) (mov 0xd000 edx) (mov @emm_mask r11d) (jmp r11)))

(fn emm_mask () (declare (naked) (link-name "emm_mask"))
  (asm
    (cmp edx ecx) (mov @emm_next r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (add 1024 edx) (cmp edx ebx) (mov @emm_mask_skip r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (bts eax dword[rbp+8]) (mov @emm_mask_skip r11d) (jmp r11)))

(fn emm_mask_skip () (declare (naked) (link-name "emm_mask_skip"))
  (asm
    (inc eax) (cmp 10 eax) (mov @emm_mask r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @emm_next r11d) (jmp r11)))

(fn emm_end () (declare (naked) (link-name "emm_end"))
  (asm
    (cmp 0 dword[rbp]) (mov @emm_choose r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 256 dword[rbp]) (or 1 dword[rbp+12]) (mov @emm_choose r11d) (jmp r11)))

(fn emm_choose () (declare (naked) (link-name "emm_choose"))
  (asm
    (mov dword[rbp+4] eax) (cmp -1 eax) (mov @emm_explicit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 2 dword[rbp+12]) (mov 4 eax) (test 0xf0 dword[rbp+8]) (mov @emm_check_size r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc eax) (test 0x1e0 dword[rbp+8]) (mov @emm_check_size r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc eax) (test 0x3c0 dword[rbp+8]) (mov @emm_check_size r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @emm_unable esi) (mov @write r11d) (jmp r11)))

(fn emm_explicit () (declare (naked) (link-name "emm_explicit"))
  (asm
    (cmp 4 eax) (mov @emm_warning r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 6 eax) (mov @emm_warning r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax ecx) (mov 4 edx) (mov @emm_overlap r11d) (jmp r11)))

(fn emm_overlap () (declare (naked) (link-name "emm_overlap"))
  (asm
    (bt ecx dword[rbp+8]) (mov @emm_warning r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (inc ecx) (dec edx) (mov @emm_overlap r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @emm_check_size r11d) (jmp r11)))

(fn emm_warning () (declare (naked) (link-name "emm_warning"))
  (asm
    (or 8 dword[rbp+12]) (mov @emm_check_size r11d) (jmp r11)))

(fn emm_check_size () (declare (naked) (link-name "emm_check_size"))
  (asm
    (shl 10 eax) (add 0xc000 eax) (mov eax dword[rbp+4])
    (mov dword[rbp] edx) (shr 4 edx) (cmp dword[0x9e53b4] edx) (mov @emm_build r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @emm_short esi) (mov @write r11d) (jmp r11)))

(fn emm_build () (declare (naked) (link-name "emm_build"))
  (asm
    (mov ax word[0x3810002]) (mov dx word[0x3810004]) (add 24 edx)
    (mov dx word[0x3810006]) (mov 1 word[0x3810008])
    (xor ecx ecx) (mov @emm_primary r11d) (jmp r11)))

(fn emm_primary () (declare (naked) (link-name "emm_primary"))
  (asm
    (mov ax word[rcx*2+0x3810100]) (mov 65535 word[rcx*2+0x3810200])
    (add 1024 eax) (inc ecx) (cmp 4 ecx) (mov @emm_primary r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 4 ebx) (mov 0xd000 eax) (mov @emm_upper r11d) (jmp r11)))

(fn emm_upper () (declare (naked) (link-name "emm_upper"))
  (asm
    (bt ebx dword[rbp+8]) (mov @emm_skip r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov eax edx) (sub dword[rbp+4] edx) (cmp 4096 edx) (mov @emm_skip r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov ax word[rcx*2+0x3810100]) (mov 65535 word[rcx*2+0x3810200])
    (inc ecx) (mov @emm_skip r11d) (jmp r11)))

(fn emm_skip () (declare (naked) (link-name "emm_skip"))
  (asm
    (inc ebx) (add 1024 eax) (cmp 10 ebx) (mov @emm_upper r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (xor eax eax) (mov 0x3820000 edi) (mov ecx ebx)
    (mov 269280 ecx) (rep stosd) (mov ebx ecx)
    (mov 1 byte[0x3820000]) (mov 24 word[0x3820002])
    (mov 0x4000 edx) (mov @emm_low r11d) (jmp r11)))

(fn emm_low () (declare (naked) (link-name "emm_low"))
  (asm
    (mov dx word[rcx*2+0x3810100]) (mov ax word[rcx*2+0x3810200])
    (mov ax word[rax*2+0x3820020]) (add 1024 edx)
    (inc ecx) (inc eax) (cmp 24 eax) (mov @emm_low r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 65535 word[rcx*2+0x3810200]) (mov cx word[0x381000a])
    (mov @emm_free_stack r11d) (jmp r11)))

(fn emm_free_stack () (declare (naked) (link-name "emm_free_stack"))
  (asm
    (mov ax word[rax*2+0x3811000]) (inc eax) (cmp word[0x3810006] ax) (mov @emm_free_stack r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 0x3813000 edi) (mov 4096 ecx) (xor eax eax) (rep stosd)
    (mov 0x3810500 edi) (mov 448 ecx) (rep stosd) (mov 1 byte[0x3810600])
    (mov 0x3810200 esi) (mov 0x3810280 edi) (mov 20 ecx) (rep movsd)
    (cmp 0 word[0x9ec01a]) (setne al) (mov al byte[0x3810518])
    (mov 1 dword[0x9e53b0])
    (test 1 dword[rbp+12]) (mov @emm_base_msg r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @emm_size esi) (mov @write r11d) (call r11) (mov @emm_base_msg r11d) (jmp r11)))

(fn emm_base_msg () (declare (naked) (link-name "emm_base_msg"))
  (asm
    (test 2 dword[rbp+12]) (mov @emm_bad_msg r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @emm_base esi) (mov @write r11d) (call r11) (mov @emm_bad_msg r11d) (jmp r11)))

(fn emm_bad_msg () (declare (naked) (link-name "emm_bad_msg"))
  (asm
    (test 4 dword[rbp+12]) (mov @emm_warn_msg r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @emm_bad esi) (mov @write r11d) (call r11) (mov @emm_warn_msg r11d) (jmp r11)))

(fn emm_warn_msg () (declare (naked) (link-name "emm_warn_msg"))
  (asm
    (test 8 dword[rbp+12]) (mov @emm_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @emm_warn esi) (mov @write r11d) (call r11) (mov @emm_report r11d) (jmp r11)))

(fn emm_report () (declare (naked) (link-name "emm_report"))
  (asm
    (mov @emm_ready esi) (mov @write r11d) (call r11) (mov dword[rbp] eax) (mov @emm_width r11d) (call r11)
    (mov @emm_system esi) (mov @write r11d) (call r11) (mov @emm_pool esi) (mov @write r11d) (call r11)
    (mov dword[rbp] eax) (add 384 eax) (mov @emm_width r11d) (call r11)
    (mov @emm_address esi) (mov @write r11d) (call r11) (mov dword[rbp+4] edx) (mov @hex_word r11d) (call r11)
    (mov @emm_hex esi) (mov @write r11d) (jmp r11)))

(fn emm_width () (declare (naked) (link-name "emm_width"))
  (asm
    (push rax) (mov 32 al)
    (cmp 10000 dword[rsp]) (mov @emm_number r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11) (cmp 1000 dword[rsp]) (mov @emm_number r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11) (cmp 100 dword[rsp]) (mov @emm_number r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11) (mov @emm_number r11d) (jmp r11)))

(fn emm_number () (declare (naked) (link-name "emm_number"))
  (asm
    (pop rax) (mov @decimal r11d) (jmp r11)))

(fn emm_duplicate () (declare (naked) (link-name "emm_duplicate"))
  (asm
    (mov @emm_already esi) (mov @write r11d) (jmp r11)))
