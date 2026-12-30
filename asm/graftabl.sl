; Copyright (c) 2026 David Lucius Severus

; the graphics vector is independent of the country code page
(static graft_installed u8 (declare (section ".data") (mutable) (used) (link-name "graft_installed")))
(static graft_pages (Str 24) (declare (used) (link-name "graft_pages")) "437 850 860 863 865 ")
(static graft_active (Str 24) (declare (used) (link-name "graft_active")) "Active Code Page: ")
(static graft_previous (Str 24) (declare (used) (link-name "graft_previous")) "Previous Code Page: ")
(static graft_none (Str 8) (declare (used) (link-name "graft_none")) "None")
(static graft_custom (Str 16) (declare (used) (link-name "graft_custom")) "Non-standard")
(static graft_usage (Str 144) (declare (used) (link-name "graft_usage"))
  "\r\nDOS command line parameters supported:\r\n\n    /STA - Request Status only\r\n    ?    - Display this summary of parameters\r\n")
(static graft_available (Str 256) (declare (used) (link-name "graft_available"))
  "\r\n    Code Pages available:\r\n    437  - USA Graphic Character Set\r\n    850  - Multi-lingual Graphic Character Set\r\n    860  - Portuguese Graphic Character Set\r\n    863  - Canadian French Graphic Character Set\r\n    865  - Nordic Graphic Character Set\r\n")

; replace the graphics vector without moving the installed table
(fn graft_replace () (declare (naked) (link-name "graft_replace"))
  (asm
    (mov word[r15+4] ax) (mov ax word[0x60007c])
    (mov word[r15+16] ax) (mov ax word[0x60007e])
    (mov @fetch r11d) (jmp r11)))

; the vector query returns the current guest entry even after replacement
(fn graft_vector () (declare (naked) (link-name "graft_vector"))
  (asm
    (mov word[0x60007c] ax) (mov ax word[r15+6])
    (mov word[0x60007e] ax) (mov ax word[r15+20])
    (mov @fetch r11d) (jmp r11)))

; unclaimed and reserved multiplex requests leave all guest registers intact
(fn graft_query () (declare (naked) (link-name "graft_query"))
  (asm
    (cmp 6 byte[r15+1])
    (mov @assign_query r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xb0 byte[r15+1])
    (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@graft_installed])
    (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r15] al) (cmp 0xf8 al)
    (mov @fetch r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 255 byte[r15]) (cmp 1 al)
    (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+16] edx) (shl 4 edx)
    (movzx word[r15+6] edi) (xor eax eax)
    (mov @graft_word r11d) (call r11)
    (add 2 di) (mov 0x200 eax)
    (mov @graft_word r11d) (call r11)
    (mov @fetch r11d) (jmp r11)))

; each word starts at a sixteen bit offset and wraps on the guest bus
(fn graft_word () (declare (naked) (link-name "graft_word"))
  (asm
    (lea [rdx+rdi] ecx) (and 0xfffff ecx) (mov al byte[rcx+0x600000])
    (inc ecx) (and 0xfffff ecx) (mov ah byte[rcx+0x600000]) (ret)))

; compare the entire resident record including the language name
; ebx is the matching table or zero for an absent or modified table
(fn graft_lookup () (declare (naked) (link-name "graft_lookup"))
  (asm
    (xor ebx ebx)
    (cmp 0 byte[@graft_installed])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x02000000 dword[0x60007c])
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @graft_tables edx) (mov 5 eax)
    (mov @graft_compare r11d) (jmp r11)))

(fn graft_compare () (declare (naked) (link-name "graft_compare"))
  (asm
    (mov dword[rdx] esi) (mov 0x602000 edi) (mov 1040 ecx)
    (repe cmpsb)
    (mov dword[rdx] ecx) (cmove ecx ebx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 4 edx) (dec eax)
    (mov @graft_compare r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

; omit the active line when the requested table is unchanged
(fn graft_install () (declare (naked) (link-name "graft_install"))
  (asm
    (mov byte[@graft_installed] al) (mov al byte[@errorlevel])
    (mov @graft_previous esi)
    (mov @graft_print r11d) (call r11)
    (cmp ebp ebx)
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebp ebx) (mov ebp esi) (mov 0x602000 edi) (mov 1040 ecx) (rep movsb)
    (mov 0x02000000 dword[0x60007c]) (mov 1 byte[@graft_installed])
    (mov @graft_status r11d) (jmp r11)))

(fn graft_status () (declare (naked) (link-name "graft_status"))
  (asm
    (mov @graft_active esi)
    (mov @graft_print r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

(fn graft_help () (declare (naked) (link-name "graft_help"))
  (asm
    (mov @graft_active esi)
    (mov @graft_print r11d) (call r11)
    (mov @graft_usage esi)
    (mov @write r11d) (call r11)
    (mov @graft_available esi)
    (mov @message r11d) (jmp r11)))

(fn graft_print () (declare (naked) (link-name "graft_print"))
  (asm
    (mov @write r11d) (call r11)
    (test ebx ebx)
    (mov @graft_unknown r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rbx+1024] eax)
    (mov @decimal r11d) (call r11)
    (mov @newline r11d) (jmp r11)))

(fn graft_unknown () (declare (naked) (link-name "graft_unknown"))
  (asm
    (mov @graft_none esi) (mov @graft_custom eax)
    (cmp 0 byte[@graft_installed]) (cmovne eax esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (jmp r11)))

; keep the untrimmed start of the argument in r8 for diagnostics
; ebp selects the requested table or a status or help action
(fn graft_command () (declare (naked) (link-name "graft_command"))
  (asm
    (mov @graft_lookup r11d) (call r11)
    (test ebx ebx) (sete al) (inc al) (mov al byte[@errorlevel])
    (mov dword[@cmd_start] esi) (add 8 esi)
    (mov @graft_tables edi) (mov dword[rdi] ebp)
    (xor r9d r9d)
    (mov @graft_arg r11d) (jmp r11)))

(fn graft_arg () (declare (naked) (link-name "graft_arg"))
  (asm
    (mov esi r8d)
    (mov @parser_skip r11d) (call r11)
    (mov esi edx) (lodsb) (test al al)
    (mov @graft_parsed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @graft_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @graft_scan r11d) (jmp r11)))

; a leading comma consumes an empty position
(fn graft_empty () (declare (naked) (link-name "graft_empty"))
  (asm
    (test r9d r9d)
    (mov @graft_report r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov esi edi)
    (mov @parser_skip r11d) (call r11)
    (cmp 0 byte[rsi]) (mov edi esi)
    (mov @graft_more r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_value r9d)
    (mov @graft_report r11d) (jmp r11)))

(static graft_delimiters (Array u8 5) (declare (used) (link-name "graft_delimiters")) (arr (9 32 44 47 0)))
(fn graft_scan () (declare (naked) (link-name "graft_scan"))
  (asm
    (cmp 0x4081 word[rsi])
    (mov @graft_scanned r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (mov @graft_delimiters edi) (mov 5 ecx) (repne scasb)
    (mov @graft_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (mov @graft_scanned r11d) (jmp r11)))

(fn graft_scanned () (declare (naked) (link-name "graft_scanned"))
  (asm
    (mov esi ecx) (sub edx ecx)
    (mov edx edi) (mov 61 al) (repne scasb)
    (mov @graft_keyword r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi ecx) (sub edx ecx)
    (cmp 47 byte[rdx])
    (mov @graft_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r9d r9d)
    (mov @graft_position r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 1 ecx)
    (mov @graft_question r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 ecx)
    (mov @graft_bad_page r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdx] eax) (and 0xffffff eax) (or 0x20000000 eax)
    (mov @graft_pages edi) (mov 5 ecx) (repne scasd)
    (mov @graft_bad_page r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 4 eax) (sub ecx eax)
    (mov @graft_tables edi) (mov dword[rdi+rax*4] ebp)
    (mov @graft_position r11d) (jmp r11)))

(fn graft_question () (declare (naked) (link-name "graft_question"))
  (asm
    (mov -1 ebp) (cmp 63 byte[rdx])
    (mov @graft_position r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @graft_bad_page r11d) (jmp r11)))

(fn graft_bad_page () (declare (naked) (link-name "graft_bad_page"))
  (asm
    (mov @file_value r9d)
    (mov @graft_position r11d) (jmp r11)))

; only positional arguments consume a following comma
(fn graft_position () (declare (naked) (link-name "graft_position"))
  (asm
    (mov esi edi)
    (mov @parser_skip r11d) (call r11)
    (lea [rsi+1] eax) (cmp 44 byte[rsi]) (cmove eax edi) (cmove eax esi)
    (test r9d r9d)
    (mov @graft_more r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi esi) (cmp 44 byte[rsi-1])
    (mov @graft_report r11d) (mov @graft_error r10d) (cmove r11d r10d) (jmp r10)))

; a keyword diagnostic includes every following comma
(fn graft_keyword () (declare (naked) (link-name "graft_keyword"))
  (asm
    (mov @file_keyword eax) (mov @file_switch edi)
    (cmp 47 byte[rdx]) (cmove edi eax)
    (test r9d r9d) (cmove eax r9d)
    (mov @graft_comma r11d) (jmp r11)))

(fn graft_comma () (declare (naked) (link-name "graft_comma"))
  (asm
    (mov esi edi)
    (mov @parser_skip r11d) (call r11)
    (cmp 44 byte[rsi]) (lea [rsi+1] esi)
    (mov @graft_comma r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi esi)
    (mov @graft_error r11d) (jmp r11)))

(fn graft_switch () (declare (naked) (link-name "graft_switch"))
  (asm
    (test r9d r9d)
    (mov @graft_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_switch r9d)
    ; an empty switch value has a distinct format diagnostic
    (lea [rcx-1] eax) (cmp 58 byte[rsi-1]) (cmove eax ecx)
    (cmp 4 ecx)
    (mov @graft_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[rdx] eax) (or 0x20202000 eax) (cmp 0x6174732f eax)
    (mov @graft_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 4 ecx)
    (mov @graft_recognized r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 ecx)
    (mov @graft_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdx+4] eax) (and 0xffffff eax) (or 0x202020 eax)
    (cmp 0x737574 eax)
    (mov @graft_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @graft_recognized r11d) (jmp r11)))

(fn graft_recognized () (declare (naked) (link-name "graft_recognized"))
  (asm
    (mov @file_format r9d) (cmp 58 byte[rsi-1])
    (mov @graft_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ebp ebp)
    (mov @parser_skip r11d) (call r11)
    (mov @graft_more r11d) (jmp r11)))

(fn graft_more () (declare (naked) (link-name "graft_more"))
  (asm
    (mov @file_extra r9d)
    (mov @graft_arg r11d) (jmp r11)))

(fn graft_parsed () (declare (naked) (link-name "graft_parsed"))
  (asm
    (test ebp ebp)
    (mov @graft_help r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @graft_status r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @graft_install r11d) (jmp r11)))

; retain blanks through the last double byte space but stop at a positional comma
(fn graft_error () (declare (naked) (link-name "graft_error"))
  (asm
    (mov esi edi)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0x4081 word[rsi]) (lea [rsi+2] esi)
    (mov @graft_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi esi) (mov @graft_report r11d) (jmp r11)))

; parser diagnostics bypass redirection but the status and help text follow it
(fn graft_report () (declare (naked) (link-name "graft_report"))
  (asm
    (mov 3 byte[@errorlevel]) (mov 0 byte[rsi])
    (mov @filter_detach r11d) (call r11)
    (mov r9d esi)
    (mov @write r11d) (call r11)
    (mov r8d esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @graft_help r11d) (jmp r11)))
