; Copyright (c) 2026 David Lucius Severus

; config.sys country. retain the name of the file that dos opened for
; nlsfunc, even when its directory is malformed or lacks the requested pair.
(static cfg_country_syntax (Str 32) (declare (used) (link-name "cfg_country_syntax")) "Error in COUNTRY command")
(static cfg_country_invalid (Str 40) (declare (used) (link-name "cfg_country_invalid")) "Invalid country code or code page")
(static cfg_country_missing (Str 24) (declare (used) (link-name "cfg_country_missing")) "Bad or missing ")

(fn country_config () (declare (naked) (link-name "country_config"))
  (asm
    (mov dword[rsi] eax) (or 0x20202020 eax) (cmp 0x6e756f63 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rsi+3] eax) (or 0x20202020 eax) (cmp 0x7972746e eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 7 esi) (mov @skip_spaces r11d) (call r11) (cmp 61 byte[rsi]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @skip_spaces r11d) (call r11) (mov @cfg_country_value r11d) (call r11)
    (test eax eax) (mov @cfg_country_error r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
; a negative key means the first page in the directory for this country.
    (mov -1 rbx) (mov ax bx)
    (cmp 32 byte[rsi]) (mov @cfg_country_default r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 44 byte[rsi]) (mov @cfg_country_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @skip_spaces r11d) (call r11)
    (cmp 44 byte[rsi]) (mov @cfg_country_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rsi]) (mov @cfg_country_default r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @cfg_country_value r11d) (call r11)
    (test eax eax) (mov @cfg_country_error r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (shl 16 eax) (mov bx ax) (mov eax ebx)
    (cmp 32 byte[rsi]) (mov @cfg_country_default r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 44 byte[rsi]) (mov @cfg_country_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @cfg_country_path r11d) (jmp r11)))

(fn cfg_country_value () (declare (naked) (link-name "cfg_country_value"))
  (asm
    (mov @cfg_decimal r11d) (call r11) (mov @skip_spaces r11d) (jmp r11)))

(fn cfg_country_path () (declare (naked) (link-name "cfg_country_path"))
  (asm
    (inc esi) (mov @skip_spaces r11d) (call r11) (cmp 32 byte[rsi]) (mov @cfg_country_default r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov 0x990a00 edi) (mov @cfg_country_copy r11d) (jmp r11)))

(fn cfg_country_copy () (declare (naked) (link-name "cfg_country_copy"))
  (asm
    (cmp 0x990a7f edi) (mov @cfg_country_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (mov @uppercase r11d) (call r11) (stosb)
    (cmp 32 byte[rsi]) (mov @cfg_country_copy r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0 byte[rdi]) (mov @cfg_country_load r11d) (jmp r11)))

(fn cfg_country_default () (declare (naked) (link-name "cfg_country_default"))
  (asm
    (mov @country_default esi) (mov 0x990a00 edi) (mov 13 ecx) (rep movsb)
    (mov @cfg_country_load r11d) (jmp r11)))

(fn cfg_country_load () (declare (naked) (link-name "cfg_country_load"))
  (asm
    (mov 0x990a00 esi) (mov @cfg_country_read r11d) (call r11)
    (cmp 3 eax) (mov @cfg_country_bad_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x990a00 esi) (mov 0x990900 edi) (mov 128 ecx) (rep movsb)
    (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 eax) (mov @cfg_country_bad_file r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11) (mov @cfg_country_invalid esi) (mov @drv_error r11d) (jmp r11)))

(fn cfg_country_read () (declare (naked) (link-name "cfg_country_read"))
  (asm
    (push rbx) (push rbp) (push r12) (push r13) (push r14) (push r15)
    (xor ecx ecx) (mov @country_open r11d) (jmp r11)))

(fn cfg_country_bad_file () (declare (naked) (link-name "cfg_country_bad_file"))
  (asm
    (mov @newline r11d) (call r11) (mov @cfg_country_missing esi) (mov @write r11d) (call r11) (mov 0x990a00 esi) (mov @drv_error r11d) (jmp r11)))

(fn cfg_country_error () (declare (naked) (link-name "cfg_country_error"))
  (asm
    (mov @newline r11d) (call r11) (mov @cfg_country_syntax esi) (mov @drv_error r11d) (jmp r11)))
