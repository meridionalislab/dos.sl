; Copyright (c) 2026 David Lucius Severus

; command/tcmd1b parses the target through int 21h/29h. only
; the leaf can change. int 21h/56h still has separate move semantics.
(static ren_new (Array u8 256) (declare (section ".data") (mutable) (used) (link-name "ren_new")))
(static ren_mask (Array u8 12) (declare (section ".data") (mutable) (used) (link-name "ren_mask")))
(static ren_target (Array u8 16) (declare (section ".data") (mutable) (used) (link-name "ren_target")))
(static ren_parameter (Str 24) (declare (used) (link-name "ren_parameter")) "Invalid parameter\r\n")
(static ren_invalid (Str 32) (declare (used) (link-name "ren_invalid")) "Invalid path or file name\r\n")

(fn rename_file () (declare (naked) (link-name "ren"))
  (asm
    (mov dword[@cmd_start] esi) (add 3 esi) (lea [rsi+3] eax)
    (cmp 0x204e4552 dword[@token]) (cmovne eax esi)
    (mov 64 byte[@listing_flags]) (mov @listing_init r11d) (jmp r11)))

(fn ren_argument () (declare (naked) (link-name "ren_argument"))
  (asm
    (cmp 2 r13d) (mov @listing_after r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ren_parameter edx) (cmp 58 byte[rdi+1]) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @listing_after r11d) (jmp r11)))

(fn ren_begin () (declare (naked) (link-name "ren_begin"))
  (asm
    (cmp 2 r13d) (mov @del_required r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_raw esi) (cmp 58 word[rsi+1]) (mov @del_path_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov -2 r15d) (mov @dir_qualify r11d) (jmp r11)))

(fn ren_qualified () (declare (naked) (link-name "ren_qualified"))
  (asm
    (mov @dir_raw edi) (mov 128 ecx) (rep movsb) (mov @listing_path r11d) (jmp r11)))

(fn ren_resolve () (declare (naked) (link-name "ren_resolve"))
  (asm
    (mov @ren_invalid edx) (cmp 0 byte[rdi]) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_raw esi) (mov 2 r12d) (mov @parse_name r11d) (call r11)
    (mov @ren_invalid edx) (test eax eax) (mov @dir_simple r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @listing_spec r11d) (jmp r11)))

(fn ren_bad_name () (declare (naked) (link-name "ren_bad_name"))
  (asm
    (mov @invalid_name edx) (mov @dir_simple r11d) (jmp r11)))

(fn ren_duplicate () (declare (naked) (link-name "ren_duplicate"))
  (asm
    (mov @duplicate edx) (mov @dir_simple r11d) (jmp r11)))

; save the original wildcard pattern while the shared fcb service
; checks each expanded destination. stop at the first collision.
(fn ren_search () (declare (naked) (link-name "ren_search"))
  (asm
    (mov @ren_mask edi) (mov @save_name r11d) (call r11)
    (mov @ren_new esi) (lea [rsi+256] ebp) (mov @ren_target edi)
    (mov 1 r8d) (mov @fcb_make r11d) (call r11)
    (cmp 92 byte[rsi]) (mov @ren_bad_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ren_target edi) (cmp 32 byte[rdi+1]) (mov @del_path_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@listing_leaf] esi) (mov @shell_device r11d) (call r11) (test eax eax) (mov @ren_duplicate r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fat_mirrors r11d) (call r11) (test eax eax) (mov @del_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor r15d r15d) (mov @lookup r11d) (call r11) (mov @ren_entry r11d) (jmp r11)))

(fn ren_entry () (declare (naked) (link-name "ren_entry"))
  (asm
    (test eax eax) (mov @ren_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 22 byte[r14+11]) (mov @ren_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11) (test eax eax) (mov @ren_duplicate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ren_target esi) (inc esi) (mov @fcb_rename_one r11d) (call r11) (test eax eax) (mov @ren_duplicate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 r15d) (mov @ren_mask esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (mov @ren_next r11d) (jmp r11)))

(fn ren_next () (declare (naked) (link-name "ren_next"))
  (asm
    (mov @next_entry r11d) (call r11) (mov @ren_entry r11d) (jmp r11)))

(fn ren_done () (declare (naked) (link-name "ren_done"))
  (asm
    (test r15d r15d) (mov @ren_duplicate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @prompt r11d) (jmp r11)))
