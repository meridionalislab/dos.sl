; Copyright (c) 2026 David Lucius Severus

; tucode asks once for eleven wildcard bytes. with /p the question
; instead identifies each visible file in its logical directory.
(static del_sure (Str 72) (declare (used) (link-name "del_sure")) "All files in directory will be deleted!\r\nAre you sure (Y/N)?")
(static del_this (Str 24) (declare (used) (link-name "del_this")) ",    Delete (Y/N)?")
(static del_line (Array u8 120) (declare (section ".data") (mutable) (used) (link-name "del_line")))

(fn delete_file () (declare (naked) (link-name "del"))
  (asm
    (mov dword[@cmd_start] esi) (add 3 esi) (lea [rsi+2] eax)
    (cmp 0x204c4544 dword[@token]) (cmovne eax esi)
    (mov 16 byte[@listing_flags]) (mov @listing_init r11d) (jmp r11)))

(fn del_required () (declare (naked) (link-name "del_required"))
  (asm
    (mov @sys_required edx) (mov @dir_simple r11d) (jmp r11)))

(fn del_begin () (declare (naked) (link-name "del_begin"))
  (asm
    (mov @dir_raw esi) (cmp 0 byte[rsi]) (mov @del_required r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rsi+1]) (mov @del_qualify r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @missing edx) (cmp 0 byte[rsi+2]) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @del_qualify r11d) (jmp r11)))

; use the shell's lexical parent rules before visiting any fat entry.
(fn del_qualify () (declare (naked) (link-name "del_qualify"))
  (asm
    (mov @listing_letter r11d) (call r11) (xor r15d r15d) (mov @dir_qualify r11d) (jmp r11)))

(fn del_qualified () (declare (naked) (link-name "del_qualified"))
  (asm
    (mov @dir_raw edi) (mov 128 ecx) (rep movsb) (mov @listing_path r11d) (jmp r11)))

(fn del_path_error () (declare (naked) (link-name "del_path_error"))
  (asm
    (mov @input_path_error edx) (mov @dir_simple r11d) (jmp r11)))

(fn del_denied () (declare (naked) (link-name "del_denied"))
  (asm
    (mov @denied edx) (mov @dir_simple r11d) (jmp r11)))

(fn del_search () (declare (naked) (link-name "del_search"))
  (asm
    (mov dword[@listing_leaf] esi) (mov @shell_device r11d) (call r11) (test eax eax) (mov @del_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fat_mirrors r11d) (call r11) (test eax eax) (mov @del_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 2 byte[@listing_flags]) (mov @del_first r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @name edi) (mov 11 ecx) (mov 63 al) (repe scasb) (mov @del_first r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @del_all r11d) (jmp r11)))

(fn del_all () (declare (naked) (link-name "del_all"))
  (asm
    (mov @del_sure esi) (mov @write r11d) (call r11) (mov @del_reply r11d) (call r11)
    (cmp -1 eax) (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 78 al) (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test al al) (mov @del_all r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rax) (mov @newline r11d) (call r11) (pop rax)
    (cmp 89 al) (mov @del_all r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @del_first r11d) (jmp r11)))

; r15d is zero without a match, one after a protected file and two
; after a successful deletion or a declined per-file prompt.
(fn del_first () (declare (naked) (link-name "del_first"))
  (asm
    (xor r15d r15d) (mov @lookup r11d) (call r11) (mov @del_entry r11d) (jmp r11)))

(fn del_entry () (declare (naked) (link-name "del_entry"))
  (asm
    (test eax eax) (mov @del_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 22 byte[r14+11]) (mov @del_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 2 byte[@listing_flags]) (mov @del_ask r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 1 byte[r14+11]) (mov @del_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r15d r15d) (mov 1 eax) (cmove eax r15d) (mov @del_next r11d) (jmp r11)))

(fn del_ask () (declare (naked) (link-name "del_ask"))
  (asm
    (mov @newline r11d) (call r11) (mov byte[@listing_drive] al) (mov @putc r11d) (call r11) (mov 58 al) (mov @putc r11d) (call r11)
    (mov dword[@path_drive] eax) (mov @resolved esi) (add dword[rax+12] esi)
    (cmp 0 byte[rsi]) (mov @del_slash r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi+1]) (mov @del_slash r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @write r11d) (call r11) (mov @del_slash r11d) (jmp r11)))

(fn del_slash () (declare (naked) (link-name "del_slash"))
  (asm
    (mov 92 al) (mov @putc r11d) (call r11) (mov @show_name r11d) (call r11) (mov @del_this esi) (mov @write r11d) (call r11)
    (push r14) (push r15) (mov @del_reply r11d) (call r11) (pop r15) (pop r14)
    (cmp -1 eax) (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 2 r15d) (cmp 78 al) (mov @del_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 89 al) (mov @del_ask r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 1 byte[r14+11]) (mov @del_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @del_file r11d) (jmp r11)))

(fn del_file () (declare (naked) (link-name "del_file"))
  (asm
    (mov @check_chain r11d) (call r11) (test eax eax) (mov @del_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] r12d) (mov @release r11d) (call r11)
    (mov 229 byte[r14]) (mov 2 r15d) (mov @del_next r11d) (jmp r11)))

(fn del_next () (declare (naked) (link-name "del_next"))
  (asm
    (mov @next_entry r11d) (call r11) (mov @del_entry r11d) (jmp r11)))

(fn del_done () (declare (naked) (link-name "del_done"))
  (asm
    (mov @missing edx) (test r15d r15d) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 r15d) (mov @del_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 2 byte[@listing_flags]) (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @blank r11d) (jmp r11)))

; echo a bounded input line to stdout. only a complete reply can
; authorize a change. consume a pending lf from the previous crlf.
(fn del_reply () (declare (naked) (link-name "del_reply"))
  (asm
    (mov @del_line edi) (mov @del_read r11d) (jmp r11)))

(fn del_read () (declare (naked) (link-name "del_read"))
  (asm
    (push rdi) (mov @ed_get r11d) (call r11) (pop rdi)
    (cmp -1 eax) (mov @del_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al) (mov @del_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 al) (mov @del_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al) (mov @del_return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al) (mov @del_back r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 127 al) (mov @del_back r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 27 al) (mov @del_clear r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al) (mov @del_read r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov edi ecx) (sub @del_line ecx) (cmp 119 ecx) (mov @del_full r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (stosb) (mov @putc r11d) (call r11) (mov @del_read r11d) (jmp r11)))

(fn del_full () (declare (naked) (link-name "del_full"))
  (asm
    (mov 7 al) (mov @putc r11d) (call r11) (mov @del_read r11d) (jmp r11)))

(fn del_back () (declare (naked) (link-name "del_back"))
  (asm
    (cmp @del_line edi) (mov @del_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec edi) (mov @erase_key esi) (mov @write r11d) (call r11) (mov @del_read r11d) (jmp r11)))

(fn del_clear () (declare (naked) (link-name "del_clear"))
  (asm
    (mov @newline r11d) (call r11) (mov @del_reply r11d) (jmp r11)))

(fn del_return () (declare (naked) (link-name "del_return"))
  (asm
    (mov @putc r11d) (call r11) (mov 0 byte[rdi]) (mov @del_line esi) (mov @skip_spaces r11d) (call r11)
    (movzx byte[rsi] eax) (mov @uppercase r11d) (jmp r11)))

(fn del_cancel () (declare (naked) (link-name "del_cancel"))
  (asm
    (mov -1 eax) (ret)))
