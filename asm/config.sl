; Copyright (c) 2026 David Lucius Severus

; bios/sysinit1 defaults files to eight independent system file slots.
(static system_limit u32 (declare (section ".data") (mutable) (used) (link-name "system_limit")) 8)
(static cfg_parameter (Str 32) (declare (used) (link-name "cfg_parameter")) "Bad command or parameters - ")

; read a decimal word. leave the first unconsumed character in rsi.
(fn cfg_decimal () (declare (naked) (link-name "cfg_decimal"))
  (asm
    (mov -1 eax) (movzx byte[rsi] edx) (sub 48 edx)
    (cmp 9 edx) (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (xor eax eax) (mov @cfg_decimal_next r11d) (jmp r11)))

(fn cfg_decimal_next () (declare (naked) (link-name "cfg_decimal_next"))
  (asm
    (imul 10 eax eax) (add edx eax) (inc esi)
    (mov -1 ecx) (cmp 65535 eax) (cmova ecx eax) (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[rsi] edx) (sub 48 edx)
    (cmp 9 edx) (mov @cfg_decimal_next r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (ret)))

; system configuration options with exactly one value. ebx selects
; validation only (cpsw and multitrack), break, lastdrive or files.
(fn cfg_option () (declare (naked) (link-name "cfg_option"))
  (asm
    (mov dword[rsi] eax) (or 0x20202020 eax)
    (cmp 0x656c6966 eax) (mov @cfg_files r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x61657262 eax) (mov @cfg_break r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x7473616c eax) (mov @cfg_last r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x746c756d eax) (mov @cfg_multi r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x77737063 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor ebx ebx) (add 4 esi) (mov @cfg_boundary r11d) (jmp r11)))

(fn cfg_files () (declare (naked) (link-name "cfg_files"))
  (asm
    (mov byte[rsi+4] al) (or 32 al) (cmp 115 al) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 3 ebx) (add 5 esi) (mov @cfg_boundary r11d) (jmp r11)))

(fn cfg_break () (declare (naked) (link-name "cfg_break"))
  (asm
    (mov byte[rsi+4] al) (or 32 al) (cmp 107 al) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 ebx) (add 5 esi) (mov @cfg_boundary r11d) (jmp r11)))

(fn cfg_last () (declare (naked) (link-name "cfg_last"))
  (asm
    (mov dword[rsi+4] eax) (or 0x20202020 eax) (cmp 0x76697264 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi+8] al) (or 32 al) (cmp 101 al) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 ebx) (add 9 esi) (mov @cfg_boundary r11d) (jmp r11)))

(fn cfg_multi () (declare (naked) (link-name "cfg_multi"))
  (asm
    (mov dword[rsi+4] eax) (or 0x20202020 eax) (cmp 0x61727469 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+8] eax) (or 0x2020 eax) (cmp 0x6b63 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor ebx ebx) (add 10 esi) (mov @cfg_boundary r11d) (jmp r11)))

(fn cfg_boundary () (declare (naked) (link-name "cfg_boundary"))
  (asm
    (cmp 32 byte[rsi]) (mov @cfg_argument r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @cfg_delimiter r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cfg_argument r11d) (jmp r11)))

(fn cfg_argument () (declare (naked) (link-name "cfg_argument"))
  (asm
    (mov @cfg_skip r11d) (call r11) (mov esi ebp)
    (cmp 3 ebx) (mov @cfg_count r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 ebx) (mov @cfg_letter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rsi] eax) (or 0x2020 eax)
    (cmp 0x6e6f eax) (mov @cfg_on r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x666f eax) (mov @cfg_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi+2] al) (or 32 al) (cmp 102 al) (mov @cfg_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor edi edi) (add 3 esi) (mov @cfg_checked r11d) (jmp r11)))

(fn cfg_on () (declare (naked) (link-name "cfg_on"))
  (asm
    (mov 1 edi) (add 2 esi) (mov @cfg_checked r11d) (jmp r11)))

(fn cfg_count () (declare (naked) (link-name "cfg_count"))
  (asm
    (mov @cfg_decimal r11d) (call r11) (cmp 8 eax) (mov @cfg_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 255 eax) (mov @cfg_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax edi) (mov @cfg_checked r11d) (jmp r11)))

(fn cfg_letter () (declare (naked) (link-name "cfg_letter"))
  (asm
    (movzx byte[rsi] edi) (or 32 edi) (sub 97 edi)
    (cmp 25 edi) (mov @cfg_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (inc edi) (inc esi)
    (mov 2 eax) (cmp eax edi) (cmovb eax edi)
    (cmp 58 byte[rsi]) (mov @cfg_checked r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @cfg_checked r11d) (jmp r11)))

; report an invalid token from its start. once validated, point
; a surplus parameter error at that parameter and keep the old state.
(fn cfg_checked () (declare (naked) (link-name "cfg_checked"))
  (asm
    (cmp 32 byte[rsi]) (mov @cfg_tail r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @cfg_delimiter r11d) (call r11) (test eax eax) (mov @cfg_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cfg_tail r11d) (jmp r11)))

(fn cfg_tail () (declare (naked) (link-name "cfg_tail"))
  (asm
    (mov @cfg_skip r11d) (call r11) (mov esi ebp) (cmp 32 byte[rsi]) (mov @cfg_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 3 ebx) (mov @cfg_set_files r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 ebx) (mov @cfg_set_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ebx ebx) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi eax) (mov al byte[@check_break]) (ret)))

(fn cfg_set_files () (declare (naked) (link-name "cfg_set_files"))
  (asm
    (mov edi dword[@system_limit]) (ret)))

(fn cfg_set_drive () (declare (naked) (link-name "cfg_set_drive"))
  (asm
    (mov edi eax) (cmp dword[@physical_count] eax)
    (cmovb dword[@physical_count] eax) (mov al byte[@last_drive]) (ret)))

(fn cfg_skip () (declare (naked) (link-name "cfg_skip"))
  (asm
    (mov @skip_spaces r11d) (call r11) (mov @cfg_delimiter r11d) (call r11)
    (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @cfg_skip r11d) (jmp r11)))

(fn cfg_delimiter () (declare (naked) (link-name "cfg_delimiter"))
  (asm
    (xor eax eax) (mov 1 ecx)
    (cmp 44 byte[rsi]) (cmove ecx eax)
    (cmp 59 byte[rsi]) (cmove ecx eax)
    (cmp 61 byte[rsi]) (cmove ecx eax) (ret)))

(fn cfg_error () (declare (naked) (link-name "cfg_error"))
  (asm
    (mov @newline r11d) (call r11) (mov @cfg_parameter esi) (mov @write r11d) (call r11) (mov ebp esi)
    (mov @cfg_bad_text r11d) (jmp r11)))

(fn cfg_bad_text () (declare (naked) (link-name "cfg_bad_text"))
  (asm
    (lodsb) (cmp 0 al) (mov @cfg_bad_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al) (mov @cfg_bad_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al) (mov @cfg_bad_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 al) (mov @cfg_bad_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11) (mov @putc r11d) (call r11) (mov @cfg_bad_text r11d) (jmp r11)))

(fn cfg_bad_line () (declare (naked) (link-name "cfg_bad_line"))
  (asm
    (mov @drv_line esi) (mov @write r11d) (call r11) (mov dword[0x9e530c] eax) (mov @decimal r11d) (call r11) (mov @newline r11d) (jmp r11)))
