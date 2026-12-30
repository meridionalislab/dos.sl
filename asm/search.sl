; Copyright (c) 2026 David Lucius Severus

; store a directory number and an ordinal in the search prefix
; copied search records never carry a host address
(static dta u32 (declare (section ".data") (mutable) (used) (link-name "dta")))

(fn set_dta () (declare (naked) (link-name "set_dta"))
  (asm
    (mov word[r15+4] ax) (mov ax word[@dta])
    (mov word[r15+16] ax) (mov @dta edi) (mov ax word[rdi+2])
    (mov @fail r11d) (jmp r11)))

(fn get_dta () (declare (naked) (link-name "get_dta"))
  (asm
    (mov @dta edi) (mov word[rdi] ax) (mov ax word[r15+6])
    (mov word[rdi+2] ax) (mov ax word[r15+20])
    (mov @fail r11d) (jmp r11)))

(fn dta_address () (declare (naked) (link-name "dta_address"))
  (asm
    (mov @dta edi) (movzx word[rdi+2] ebp) (shl 4 ebp)
    (movzx word[rdi] eax) (add eax ebp) (and 0xfffff ebp)
    (add 0x600000 ebp) (cmp 0x6fffd5 ebp)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn find_first () (declare (naked) (link-name "find_first"))
  (asm
    (mov @guest_path r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @append_find r11d) (jmp r11)))

(fn dos_find_pattern () (declare (naked) (link-name "dos_find_pattern"))
  (asm
    (mov 1 r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi])
    (mov @bad_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dta_address r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebp edi) (mov 21 ecx) (xor eax eax) (rep stosb)
    (mov byte[@volume_id] al) (mov al byte[rbp+20])
    (mov dword[@parent_dir] eax) (mov ax word[rbp+18])
    (mov byte[r15+2] al) (mov al byte[rbp+4])
    (mov @name esi) (lea [rbp+5] edi) (mov 11 ecx) (rep movsb)
    (mov @search_begin r11d) (jmp r11)))

(fn find_next () (declare (naked) (link-name "find_next"))
  (asm
    (mov @dta_address r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[rbp+20] eax) (mov @volume_select r11d) (call r11)
    (movzx word[rbp+18] eax) (mov eax dword[@parent_dir])
    (mov @chain_length r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (lea [rbp+5] esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (mov @search_begin r11d) (jmp r11)))

(fn search_begin () (declare (naked) (link-name "search_begin"))
  (asm
    (cmp 8 byte[rbp+4])
    (mov @search_volume r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor r12d r12d) (mov byte[rbp+4] bl) (not bl) (and 22 bl)
    (mov @lookup r11d) (call r11)
    (mov @search_match r11d) (jmp r11)))

(fn search_match () (declare (naked) (link-name "search_match"))
  (asm
    (test eax eax)
    (mov @no_more_files r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r12d) (cmp dword[rbp] r12d)
    (mov @search_again r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (test bl byte[r14+11])
    (mov @search_again r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @search_emit r11d) (jmp r11)))

; an exact volume search visits only the root label, once per dta.
(fn search_volume () (declare (naked) (link-name "search_volume"))
  (asm
    (mov dword[rbp] eax) (or dword[@parent_dir] eax)
    (mov @no_more_files r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @volume_entry r11d) (call r11) (test edi edi)
    (mov @no_more_files r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi r14d) (mov @name esi) (mov 11 ecx) (mov 1 r12d)
    (mov @search_label_char r11d) (jmp r11)))

(fn search_label_char () (declare (naked) (link-name "search_label_char"))
  (asm
    (lodsb) (cmp byte[rdi] al)
    (mov @search_label_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 63 al)
    (mov @no_more_files r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @search_label_next r11d) (jmp r11)))

(fn search_label_next () (declare (naked) (link-name "search_label_next"))
  (asm
    (inc edi) (dec ecx)
    (mov @search_label_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @search_emit r11d) (jmp r11)))

(fn search_emit () (declare (naked) (link-name "search_emit"))
  (asm
    (mov r12d dword[rbp])
    (mov byte[r14+11] al) (mov al byte[rbp+21])
    (mov dword[r14+22] eax) (mov eax dword[rbp+22])
    (mov dword[r14+28] eax) (mov eax dword[rbp+26])
    (lea [rbp+30] edi) (xor ecx ecx)
    (mov @search_name r11d) (jmp r11)))

(fn search_name () (declare (naked) (link-name "search_name"))
  (asm
    (mov byte[r14+rcx] al) (cmp 32 al)
    (mov @search_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 ecx)
    (mov @search_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 46 byte[rdi]) (inc edi)
    (mov @search_copy r11d) (jmp r11)))

(fn search_copy () (declare (naked) (link-name "search_copy"))
  (asm
    (stosb)
    (mov @search_skip r11d) (jmp r11)))

(fn search_skip () (declare (naked) (link-name "search_skip"))
  (asm
    (inc ecx) (cmp 11 ecx)
    (mov @search_name r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 0 byte[rdi])
    (mov @fail r11d) (jmp r11)))

(fn search_again () (declare (naked) (link-name "search_again"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @search_match r11d) (jmp r11)))

(fn no_more_files () (declare (naked) (link-name "no_more_files"))
  (asm
    (mov -18 eax) (ret)))
