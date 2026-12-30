; Copyright (c) 2026 David Lucius Severus

; ms-dos 4.00 fastopen, ibm and microsoft.
(static fo_missing (Str 32) (declare (used) (link-name "fo_missing")) "Required parameter missing")
(static fo_active (Str 24) (declare (used) (link-name "fo_active")) "\r\nFASTOPEN installed")
(static fo_again (Str 32) (declare (used) (link-name "fo_again")) "\r\nFASTOPEN already installed")
(static fo_dup (Str 40) (declare (used) (link-name "fo_dup")) "\r\nSame drive specified more than once")
(static fo_bad_name (Str 40) (declare (used) (link-name "fo_bad_name")) "\r\nInvalid file/directory entry")
(static fo_bad_run (Str 32) (declare (used) (link-name "fo_bad_run")) "\r\nInvalid extent entry")
(static fo_many (Str 32) (declare (used) (link-name "fo_many")) "\r\nToo many extent entries")
(static fo_full (Str 64) (declare (used) (link-name "fo_full")) "\r\nFASTOPEN EMS entry count exceeded.  Use fewer entries")
(static fo_drives u32 (declare (section ".data") (mutable) (used) (link-name "fo_drives")))
(static fo_ems (Str 40) (declare (used) (link-name "fo_ems")) "\r\nExpanded memory not available")
(static fo_invalid (Str 40) (declare (used) (link-name "fo_invalid")) "\r\nInvalid drive specification ")
(static fo_removable (Str 40) (declare (used) (link-name "fo_removable")) "\r\nCannot use FASTOPEN for drive ")

; keep both capacities private until the last token. r14 is zero before
; a drive, one while its counts are pending, and two after its counts.
; r15 records a single /x. every message goes to standard output.
(fn fastopen_command () (declare (naked) (link-name "fastopen_command"))
  (asm
    (mov dword[@cmd_start] esi) (add 8 esi)
    (xor r12d r12d) (xor r13d r13d) (xor r14d r14d) (xor r15d r15d)
    (mov 0 dword[@fo_drives]) (mov 1 byte[@errorlevel])
    (mov @fo_next r11d) (jmp r11)))

(fn fo_next () (declare (naked) (link-name "fo_next"))
  (asm
    (mov esi r8d) (mov @parser_skip r11d) (call r11)
    (mov esi ebx) (mov byte[rsi] al)
    (test al al)
    (mov @fo_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @fo_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 61 al)
    (mov @fo_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (cmp 40 al)
    (mov @fo_close r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fo_scan r11d) (call r11)
    (mov esi ebp) (mov @parser_skip r11d) (call r11)
    (cmp 47 byte[rbx])
    (mov @fo_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fo_after r11d) (call r11)
    (lea [rbx+2] eax) (cmp eax ebp)
    (mov @fo_simple r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 58 byte[rbx+1])
    (mov @fo_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fo_simple r11d) (jmp r11)))

(fn fo_scan () (declare (naked) (link-name "fo_scan"))
  (asm
    (cmp 0x4081 word[rsi])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rsi] al) (mov @assign_delimiters edi) (mov 8 ecx) (repne scasb)
    (lea [rsi+1] edx) (cmovne edx esi)
    (mov @fo_scan r11d) (mov @return r10d) (cmovne r11d r10d) (jmp r10)))

(fn fo_after () (declare (naked) (link-name "fo_after"))
  (asm
    (lea [rsi+1] eax) (mov byte[rsi] cl)
    (cmp 44 cl) (cmove eax esi) (cmp 61 cl) (cmove eax esi)
    (cmp esi ebp)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 43 cl) (cmove eax esi) (cmp 59 cl) (cmove eax esi) (ret)))

; a switch closes a pending drive. bad switch spellings are diagnosed
; before checking whether a previous switch or drive was present.
(fn fo_switch () (declare (naked) (link-name "fo_switch"))
  (asm
    (mov @file_switch edi) (mov byte[rbx+1] al) (or 32 al) (cmp 120 al)
    (mov @fo_slice r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rbx+2] eax) (cmp eax ebp)
    (mov @fo_x r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rbx+2]) (mov @assign_invalid eax) (cmove eax edi)
    (mov @fo_slice r11d) (jmp r11)))

(fn fo_x () (declare (naked) (link-name "fo_x"))
  (asm
    (test r14d r14d)
    (mov @fo_bad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r15d r15d)
    (mov @fo_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fo_default r11d) (call r11)
    (test eax eax)
    (mov @fo_duplicate r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 r15d) (mov 2 r14d)
    (mov @fo_next r11d) (jmp r11)))

(fn fo_default () (declare (naked) (link-name "fo_default"))
  (asm
    (cmp 1 r14d)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r12d r12d)
    (mov @success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x30 r12d) (add 0x30 r13d)
    (mov @fail r11d) (jmp r11)))

; only a fixed, untranslated a can back a local cache on this kernel.
(fn fo_drive () (declare (naked) (link-name "fo_drive"))
  (asm
    (movzx byte[rbx] eax) (or 32 eax) (sub 97 eax) (cmp 25 eax)
    (mov @fo_bad r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rax+65] ebx)
    (mov @fo_default r11d) (call r11)
    (test eax eax)
    (mov @fo_duplicate r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fo_invalid edi) (cmp 66 ebx)
    (mov @fo_letter r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @fo_removable edi)
    (mov @fo_letter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 eax) (mov @map_drive r11d) (call r11)
    (cmp 1 eax)
    (mov @fo_letter r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 248 byte[0x1000015])
    (mov @fo_letter r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc dword[@fo_drives]) (mov 1 r14d) (mov @fo_next r11d) (jmp r11)))

(fn fo_simple () (declare (naked) (link-name "fo_simple"))
  (asm
    (cmp 1 r14d)
    (mov @fo_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fo_number r11d) (call r11) (test eax eax)
    (mov @fo_bad r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (xor r9d r9d)
    (mov @fo_store r11d) (jmp r11)))

; parse at most two complex fields. r9 holds the first byte after the
; closing parenthesis. r8 tracks the suffix used for a syntax error.
(fn fo_close () (declare (naked) (link-name "fo_close"))
  (asm
    (mov byte[rsi] al) (test al al)
    (mov @fo_bad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (cmp 41 al)
    (mov @fo_close r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 1 r14d)
    (mov @fo_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov esi r9d) (lea [rbx+1] esi) (mov esi r8d)
    (mov @fo_field r11d) (call r11)
    (cmp -1 eax)
    (mov @fo_group_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -2 eax)
    (mov @fo_second r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fo_store r11d) (jmp r11)))

(fn fo_field () (declare (naked) (link-name "fo_field"))
  (asm
    (mov @parser_skip r11d) (call r11)
    (mov esi ebx) (cmp 41 byte[rsi]) (mov -1 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fo_digit_end r11d) (jmp r11)))

(fn fo_digit_end () (declare (naked) (link-name "fo_digit_end"))
  (asm
    (mov byte[rsi] al) (cmp 41 al)
    (mov @fo_digits r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @assign_delimiters edi) (mov 8 ecx) (repne scasb)
    (lea [rsi+1] edx) (cmovne edx esi)
    (mov @fo_digit_end r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fo_digits r11d) (jmp r11)))

(fn fo_digits () (declare (naked) (link-name "fo_digits"))
  (asm
    (mov esi ebp) (mov @parser_skip r11d) (call r11)
    (mov @fo_after r11d) (call r11)
    (mov -2 eax) (cmp ebp ebx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fo_number r11d) (jmp r11)))

; reject decimal overflow before keeping the low word read by fastinit.
(fn fo_number () (declare (naked) (link-name "fo_number"))
  (asm
    (xor eax eax) (mov @fo_digit r11d) (jmp r11)))

(fn fo_digit () (declare (naked) (link-name "fo_digit"))
  (asm
    (movzx byte[rbx] edx) (sub 48 edx) (cmp 9 edx)
    (mov @fo_not_number r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rax+rax*4] rax) (lea [rdx+rax*2] rax) (mov eax edx) (cmp rdx rax)
    (mov @fo_not_number r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc ebx) (cmp ebp ebx)
    (mov @fo_digit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx ax eax) (ret)))

(fn fo_not_number () (declare (naked) (link-name "fo_not_number"))
  (asm (mov -1 eax) (ret)))

(fn fo_store () (declare (naked) (link-name "fo_store"))
  (asm
    (mov @fo_bad_name edi) (lea [rax-10] edx) (cmp 989 edx)
    (mov @fo_report r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test r12d r12d)
    (mov @fo_duplicate r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov eax r12d) (mov 2 r14d) (test r9d r9d)
    (mov @fo_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fo_second r11d) (jmp r11)))

(fn fo_second () (declare (naked) (link-name "fo_second"))
  (asm
    (mov esi r8d) (mov 2 r14d) (cmp 41 byte[rsi])
    (mov @fo_resume r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @parser_skip r11d) (call r11) (cmp 41 byte[rsi])
    (mov @fo_resume r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fo_field r11d) (call r11)
    (cmp -1 eax)
    (mov @fo_group_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -2 eax)
    (mov @fo_resume r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fo_bad_run edi) (lea [rax-1] edx) (cmp 998 edx)
    (mov @fo_report r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 12 edx) (cmp 10 eax) (cmovb edx eax) (add eax r13d)
    (mov @fo_resume r11d) (jmp r11)))

(fn fo_resume () (declare (naked) (link-name "fo_resume"))
  (asm
    (mov r9d esi) (mov @parser_skip r11d) (call r11)
    ; a group accepts comma and equals, leaving adjacent plus and semicolon.
    (xor ebp ebp) (mov @fo_after r11d) (call r11)
    (mov @fo_next r11d) (jmp r11)))

(fn fo_group_error () (declare (naked) (link-name "fo_group_error"))
  (asm (lea [r9-1] esi) (mov @fo_bad r11d) (jmp r11)))

(fn fo_duplicate () (declare (naked) (link-name "fo_duplicate"))
  (asm (mov @fo_dup edi) (mov @fo_report r11d) (jmp r11)))

(fn fo_end () (declare (naked) (link-name "fo_end"))
  (asm
    (mov @fo_missing edi) (test r14d r14d)
    (mov @fo_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fo_default r11d) (call r11)
    (test eax eax)
    (mov @fo_duplicate r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fo_many edi) (cmp 999 r13d)
    (mov @fo_report r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @fo_again edi) (cmp 0 dword[@fast_counts])
    (mov @fo_report r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r15d r15d)
    (mov @fo_page r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (shl 16 r13d) (or r12d r13d) (mov r13d dword[@fast_counts])
    (mov 0 byte[@errorlevel]) (mov @fo_active edi)
    (mov @fo_report r11d) (jmp r11)))

; check_mem rejects requests that reach 404h paragraphs before checking
; for ems. count 13 bytes per name header, 48 per name, 16 per extent and
; extent header, and the two release code segments in paragraphs.
(fn fo_page () (declare (naked) (link-name "fo_page"))
  (asm
    (mov dword[@fo_drives] ecx)
    (lea [rcx+rcx*2] eax) (lea [rcx+rax*4+15] eax) (shr 4 eax)
    (lea [r12+r12*2] edx) (lea [rdx+rax+100] eax)
    (test r12d r12d) (cmove r12d eax)
    (lea [rcx+r13+239] edx) (test r13d r13d) (cmove r13d edx)
    (add edx eax) (mov @fo_full edi) (mov @fo_ems ecx)
    (cmp 0x404 eax) (cmovb ecx edi) (mov @fo_report r11d) (jmp r11)))

(fn fo_report () (declare (naked) (link-name "fo_report"))
  (asm (mov edi esi) (mov @write r11d) (call r11) (mov @fo_line r11d) (jmp r11)))

(fn fo_letter () (declare (naked) (link-name "fo_letter"))
  (asm
    (mov edi esi) (mov @write r11d) (call r11)
    (mov bl al) (mov @putc r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (mov @fo_line r11d) (jmp r11)))

(fn fo_bad () (declare (naked) (link-name "fo_bad"))
  (asm (mov @assign_invalid edi) (mov @fo_slice r11d) (jmp r11)))

(fn fo_slice () (declare (naked) (link-name "fo_slice"))
  (asm
    (mov esi ebp) (mov edi esi) (mov @write r11d) (call r11)
    (mov r8d esi) (mov @fo_char r11d) (jmp r11)))

(fn fo_char () (declare (naked) (link-name "fo_char"))
  (asm
    (cmp ebp esi)
    (mov @fo_line r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (mov @putc r11d) (call r11)
    (mov @fo_char r11d) (jmp r11)))

(fn fo_line () (declare (naked) (link-name "fo_line"))
  (asm (mov @newline r11d) (call r11) (mov @prompt r11d) (jmp r11)))
