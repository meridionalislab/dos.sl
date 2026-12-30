; Copyright (c) 2026 David Lucius Severus

; collect every file before filtering because a trailing switch affects them all
(static filter_kind u8 (declare (section ".data") (mutable) (used) (link-name "filter_kind")))
(static find_flags u8 (declare (section ".data") (mutable) (used) (link-name "find_flags")))
(static find_suffix u8 (declare (section ".data") (mutable) (used) (link-name "find_suffix")))
(static find_width u32 (declare (section ".data") (mutable) (used) (link-name "find_width")))
(static find_current u32 (declare (section ".data") (mutable) (used) (link-name "find_current")))
(static find_next_name u32 (declare (section ".data") (mutable) (used) (link-name "find_next_name")))
(static find_line_number u16 (declare (section ".data") (mutable) (used) (link-name "find_line_number")))
(static find_count u16 (declare (section ".data") (mutable) (used) (link-name "find_count")))
(static find_pattern (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "find_pattern")))
(static find_names (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "find_names")))
(static find_no_arg (Str 40) (declare (used) (link-name "find_no_arg")) "FIND: Required parameter missing\r\n")
(static find_format (Str 40) (declare (used) (link-name "find_format")) "FIND: Parameter format not correct\r\n")
(static find_keyword (Str 32) (declare (used) (link-name "find_keyword")) "FIND: Invalid keyword\r\n")
(static find_switch (Str 32) (declare (used) (link-name "find_switch")) "FIND: Invalid switch\r\n")
(static find_absent (Str 24) (declare (used) (link-name "find_absent")) "File not found - ")
(static find_heading (Str 16) (declare (used) (link-name "find_heading")) "\r\n---------- ")

(fn find () (declare (naked) (link-name "find"))
  (asm
    (mov 0 byte[@find_flags]) (mov -1 dword[@find_width])
    (mov 0 word[@find_line_number]) (mov 0 word[@find_count])
    (mov @find_names edi)
    (mov @find_options r11d) (jmp r11)))

(fn find_options () (declare (naked) (link-name "find_options"))
  (asm
    (lodsb) (test al al)
    (mov @find_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @word_space r11d) (call r11)
    (mov @find_options r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 43 al)
    (mov @find_options r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @find_options r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al)
    (mov @find_options r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @find_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 61 al)
    (mov @find_bad_keyword r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 34 al)
    (mov @find_quoted r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -1 dword[@find_width])
    (mov @find_bad_format r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @find_filename r11d) (jmp r11)))

(fn find_option () (declare (naked) (link-name "find_option"))
  (asm
    (lodsb) (or 32 al)
    (mov 1 dl) (cmp 118 al)
    (mov @find_check_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 2 dl) (cmp 99 al)
    (mov @find_check_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 4 dl) (cmp 110 al)
    (mov @find_bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @find_check_switch r11d) (jmp r11)))

(fn find_check_switch () (declare (naked) (link-name "find_check_switch"))
  (asm
    (or dl byte[@find_flags]) (mov byte[rsi] al)
    (cmp 32 al)
    (mov @find_options r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @find_options r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 al)
    (mov @find_bad_format r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @find_bad_switch r11d) (jmp r11)))

; two quotes inside the pattern represent one literal quote
(fn find_quoted () (declare (naked) (link-name "find_quoted"))
  (asm
    (cmp -1 dword[@find_width])
    (mov @find_bad_format r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @find_pattern ebx) (xor ecx ecx)
    (mov @find_letter r11d) (jmp r11)))

(fn find_letter () (declare (naked) (link-name "find_letter"))
  (asm
    (lodsb) (test al al)
    (mov @find_bad_format r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 34 al)
    (mov @find_store r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 34 byte[rsi])
    (mov @find_width_ready r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi)
    (mov @find_store r11d) (jmp r11)))

(fn find_store () (declare (naked) (link-name "find_store"))
  (asm
    (mov al byte[rbx+rcx]) (inc ecx)
    (mov @find_letter r11d) (jmp r11)))

(fn find_width_ready () (declare (naked) (link-name "find_width_ready"))
  (asm
    (mov ecx dword[@find_width])
    (mov @find_options r11d) (jmp r11)))

(fn find_filename () (declare (naked) (link-name "find_filename"))
  (asm
    (mov @uppercase r11d) (call r11)
    (stosb) (lodsb)
    (cmp 32 al)
    (mov @find_filename_end r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 43 al)
    (mov @find_filename_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @find_filename_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al)
    (mov @find_filename_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @find_filename r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @find_filename_end r11d) (jmp r11)))

(fn find_filename_end () (declare (naked) (link-name "find_filename_end"))
  (asm
    (dec esi) (xor eax eax) (stosb)
    (mov @find_options r11d) (jmp r11)))

(fn find_bad_switch () (declare (naked) (link-name "find_bad_switch"))
  (asm
    (mov @find_switch esi)
    (mov @find_error r11d) (jmp r11)))

(fn find_bad_format () (declare (naked) (link-name "find_bad_format"))
  (asm
    (mov @find_format esi)
    (mov @find_error r11d) (jmp r11)))

(fn find_bad_keyword () (declare (naked) (link-name "find_bad_keyword"))
  (asm
    (mov @find_keyword esi)
    (mov @find_error r11d) (jmp r11)))

(fn find_error () (declare (naked) (link-name "find_error"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov 2 byte[@errorlevel])
    (mov @prompt r11d) (jmp r11)))

(fn find_ready () (declare (naked) (link-name "find_ready"))
  (asm
    (mov 0 byte[rdi]) (mov @find_no_arg esi)
    (cmp -1 dword[@find_width])
    (mov @find_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 dword[@find_current])
    (mov @find_names esi)
    (cmp 0 byte[rsi])
    (mov @find_file r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@stream_pos])
    (mov @find_data r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 byte[@filter_console]) (mov 2 byte[@filter_kind])
    (mov @filter_line r11d) (jmp r11)))

; BUG: dos find keeps the high byte of each counter between files.
(fn find_file () (declare (naked) (link-name "find_file"))
  (asm
    (mov 0 byte[@find_count]) (mov 0 byte[@find_line_number])
    (mov esi dword[@find_current]) (mov esi edi) (xor eax eax)
    (mov 136 ecx) (repne scasb) (mov edi dword[@find_next_name])
    (mov @source_file r11d) (call r11)
    (test eax eax)
    (mov @find_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @load_stream r11d) (call r11)
    (mov @find_heading esi)
    (mov @write r11d) (call r11)
    (mov dword[@find_current] esi)
    (mov @write r11d) (call r11)
    (test 2 byte[@find_flags])
    (mov @find_data r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11)
    (mov @find_data r11d) (jmp r11)))

(fn find_missing () (declare (naked) (link-name "find_missing"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @find_absent esi)
    (mov @write r11d) (call r11)
    (mov dword[@find_current] esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @find_advance r11d) (jmp r11)))

(fn find_advance () (declare (naked) (link-name "find_advance"))
  (asm
    (mov dword[@find_next_name] esi) (cmp 0 byte[rsi])
    (mov @find_file r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @filter_success r11d) (jmp r11)))

; stop at the text end mark and split long lines at the read buffer limit
(fn find_data () (declare (naked) (link-name "find_data"))
  (asm
    (mov dword[@stream_pos] edi) (mov dword[@stream_end] ecx)
    (sub edi ecx)
    (mov @find_input_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 26 al) (repne scasb)
    (mov @find_line r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi) (mov edi dword[@stream_end])
    (mov @find_line r11d) (jmp r11)))

(fn find_line () (declare (naked) (link-name "find_line"))
  (asm
    (mov dword[@stream_pos] r12d) (mov dword[@stream_end] ecx)
    (sub r12d ecx)
    (mov @find_input_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 4096 eax) (cmp eax ecx) (cmova eax ecx)
    (inc word[@find_line_number])
    (mov r12d edi) (mov 10 al) (repne scasb)
    (mov edi dword[@stream_pos]) (mov edi r13d)
    (mov 1 byte[@find_suffix])
    (mov @find_text r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[@find_suffix])
    (dec edi) (cmp r12d edi)
    (mov @find_miss r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 byte[rdi-1])
    (mov @find_text r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi)
    (mov @find_text r11d) (jmp r11)))

; restart one byte after a partial match so overlapping prefixes are retained
(fn find_text () (declare (naked) (link-name "find_text"))
  (asm
    (mov dword[@find_width] r14d) (test r14d r14d)
    (mov @find_miss r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub r14d edi) (mov edi r14d) (mov r12d r15d)
    (mov @find_try r11d) (jmp r11)))

(fn find_try () (declare (naked) (link-name "find_try"))
  (asm
    (cmp r14d r15d)
    (mov @find_miss r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov r15d esi) (mov @find_pattern edi) (mov dword[@find_width] ecx)
    (repe cmpsb)
    (mov @find_hit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r15d)
    (mov @find_try r11d) (jmp r11)))

(fn find_miss () (declare (naked) (link-name "find_miss"))
  (asm
    (test 1 byte[@find_flags])
    (mov @find_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @find_accept r11d) (jmp r11)))

(fn find_hit () (declare (naked) (link-name "find_hit"))
  (asm
    (test 1 byte[@find_flags])
    (mov @find_line r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @find_accept r11d) (jmp r11)))

(fn find_accept () (declare (naked) (link-name "find_accept"))
  (asm
    (inc word[@find_count])
    (test 2 byte[@find_flags])
    (mov @find_line r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 4 byte[@find_flags])
    (mov @find_print r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 91 al)
    (mov @putc r11d) (call r11)
    (movzx word[@find_line_number] eax)
    (mov @decimal r11d) (call r11)
    (mov 93 al)
    (mov @putc r11d) (call r11)
    (mov @find_print r11d) (jmp r11)))

(fn find_print () (declare (naked) (link-name "find_print"))
  (asm
    (mov r12d esi)
    (mov @find_output r11d) (jmp r11)))

(fn find_output () (declare (naked) (link-name "find_output"))
  (asm
    (lodsb)
    (mov @putc r11d) (call r11)
    (cmp r13d esi)
    (mov @find_output r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0 byte[@find_suffix])
    (mov @find_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11)
    (mov @find_line r11d) (jmp r11)))

(fn find_input_end () (declare (naked) (link-name "find_input_end"))
  (asm
    (cmp 0 byte[@filter_console])
    (mov @filter_line r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 2 byte[@find_flags])
    (mov @find_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[@find_current])
    (mov @find_total r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 58 al)
    (mov @putc r11d) (call r11)
    (mov 32 al)
    (mov @putc r11d) (call r11)
    (mov @find_total r11d) (jmp r11)))

(fn find_total () (declare (naked) (link-name "find_total"))
  (asm
    (movzx word[@find_count] eax)
    (mov @decimal r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @find_done r11d) (jmp r11)))

(fn find_done () (declare (naked) (link-name "find_done"))
  (asm
    (cmp 0 dword[@find_current])
    (mov @find_advance r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @filter_success r11d) (jmp r11)))
