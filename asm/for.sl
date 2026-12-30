; Copyright (c) 2026 David Lucius Severus

; retain the list and body while the interpreter reuses the command buffer
(static for_text (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "for_text")))
(static for_input (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "for_input")))
(static for_name (Array u8 144) (declare (section ".data") (mutable) (used) (link-name "for_name")))
(static for_owner u32 (declare (section ".data") (mutable) (used) (link-name "for_owner")))
(static for_cursor u32 (declare (section ".data") (mutable) (used) (link-name "for_cursor")))
(static for_body u32 (declare (section ".data") (mutable) (used) (link-name "for_body")))
(static for_redirect u32 (declare (section ".data") (mutable) (used) (link-name "for_redirect")))
(static for_pattern u32 (declare (section ".data") (mutable) (used) (link-name "for_pattern")))
(static for_prefix u32 (declare (section ".data") (mutable) (used) (link-name "for_prefix")))
(static for_next_name u32 (declare (section ".data") (mutable) (used) (link-name "for_next_name")))
(static for_names_end u32 (declare (section ".data") (mutable) (used) (link-name "for_names_end")))
(static for_variable u8 (declare (section ".data") (mutable) (used) (link-name "for_variable")))
(static nested_text (Str 32) (declare (used) (link-name "nested_text")) "FOR cannot be nested\r\n")

; the interactive form takes a single percent before the variable
(fn is_for () (declare (naked) (link-name "is_for"))
  (asm
    (mov @line esi)
    (mov @skip_spaces r11d) (call r11)
    (cmp 64 byte[rsi]) (lea [rsi+1] eax) (cmove eax esi)
    (mov @skip_spaces r11d) (call r11)
    (mov dword[rsi] eax) (or 0x202020 eax)
    (mov 0x20726f66 edx) (cmp 0x09726f66 eax) (cmove edx eax) (cmp edx eax)
    (ret)))

; dos cancels the pipe before parsing the loop
(fn for_cancel_pipe () (declare (naked) (link-name "for_cancel_pipe"))
  (asm
    (cmp 0 byte[@stage_source])
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 124 byte[rsi])
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 2 ebx)
    (mov @stage_byte r11d) (jmp r11)))

; keep the literal destination across expansions and open it only for a real item
(fn for_pipe () (declare (naked) (link-name "for_pipe"))
  (asm
    (mov @stage_target esi) (cmp 0 byte[rsi])
    (mov @interpret r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc edi) (cmp 0 byte[@append_mode])
    (mov @for_pipe_target r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 62 al) (stosb)
    (mov @for_pipe_target r11d) (jmp r11)))

(fn for_pipe_target () (declare (naked) (link-name "for_pipe_target"))
  (asm
    (lodsb) (stosb) (test al al)
    (mov @for_pipe_target r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @interpret r11d) (jmp r11)))

; tfor reads the command argument table. the usual separators can
; occur around in and do. in may also touch the opening parenthesis.
(fn for_start () (declare (naked) (link-name "for_start"))
  (asm
    (cmp 0 byte[@for_variable]) (mov @for_nested r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @for_skip r11d) (call r11) (cmp 37 byte[rsi]) (mov @for_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[rsi+1] ebp) (cmp 32 ebp) (mov @for_syntax r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov ebp eax) (mov @for_separator r11d) (call r11) (mov @for_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al) (mov @for_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rsi+2] al) (mov @for_separator r11d) (call r11) (mov @for_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 3 esi) (mov @for_skip r11d) (call r11)
    (mov word[rsi] ax) (or 0x2020 ax) (cmp 0x6e69 ax) (mov @for_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 2 esi) (mov @for_skip r11d) (call r11)
    (lodsb) (cmp 40 al) (mov @for_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 41 byte[rsi]) (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @for_skip r11d) (call r11) (mov @for_text edi) (mov edi dword[@for_cursor]) (mov @for_list r11d) (jmp r11)))

(fn for_syntax () (declare (naked) (link-name "for_syntax"))
  (asm
    (mov @syntax edx) (mov @dir_simple r11d) (jmp r11)))

(fn for_nested () (declare (naked) (link-name "for_nested"))
  (asm
    (mov @nested_text esi) (mov @label_diagnostic r11d) (call r11) (mov @for_end r11d) (jmp r11)))

(fn for_separator () (declare (naked) (link-name "for_separator"))
  (asm
    (cmp 44 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 61 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @word_space r11d) (jmp r11)))

(fn for_skip () (declare (naked) (link-name "for_skip"))
  (asm
    (mov byte[rsi] al) (mov @for_separator r11d) (call r11) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @for_skip r11d) (jmp r11)))

; check the end of the token. earlier parentheses are part of its name.
(fn for_list () (declare (naked) (link-name "for_list"))
  (asm
    (lodsb) (test al al) (mov @for_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 41 al) (mov @for_right r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @for_separator r11d) (call r11) (mov 32 edx) (cmove edx eax)
    (stosb) (mov @for_list r11d) (jmp r11)))

(fn for_right () (declare (naked) (link-name "for_right"))
  (asm
    (mov byte[rsi] al) (test al al) (mov @for_do r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al) (mov @for_do r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @for_separator r11d) (call r11) (mov @for_do r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 41 al) (stosb) (mov @for_list r11d) (jmp r11)))

(fn for_do () (declare (naked) (link-name "for_do"))
  (asm
    (cmp @for_text edi) (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 al) (stosb) (mov edi dword[@for_body])
    (mov @for_skip r11d) (call r11) (mov word[rsi] ax) (or 0x2020 ax) (cmp 0x6f64 ax) (mov @for_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi+2] al) (mov @for_separator r11d) (call r11) (mov @for_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 3 esi) (mov @for_skip r11d) (call r11) (cmp 0 byte[rsi]) (mov @for_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @line ecx) (add 136 ecx) (sub esi ecx) (rep movsb)
    (mov @stage_source esi) (mov @for_input edi) (mov 136 ecx) (rep movsb)
    (mov bpl byte[@for_variable]) (mov 0 dword[@for_pattern])
    (mov @active_batch r11d) (call r11) (mov eax dword[@for_owner]) (mov 0 dword[@for_redirect])
    (mov dword[@for_body] edi) (mov 128 ecx) (xor eax eax) (repne scasb)
    (movzx byte[rdi] eax) (or dword[@output] eax) (mov @for_item r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi dword[@for_redirect]) (mov @prompt r11d) (jmp r11)))

(fn active_batch () (declare (naked) (link-name "active_batch"))
  (asm
    (xor eax eax) (cmp 0 dword[@batch_pos]) (cmovne dword[@frame] eax) (ret)))

(fn for_resume () (declare (naked) (link-name "for_resume"))
  (asm
    (mov @active_batch r11d) (call r11)
    (cmp dword[@for_owner] eax)
    (mov @prompt_batch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@for_pattern])
    (mov @for_pick r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @for_item r11d) (jmp r11)))

(fn for_end () (declare (naked) (link-name "for_end"))
  (asm
    (mov 0 byte[@for_variable])
    (mov @prompt r11d) (jmp r11)))

(fn for_item () (declare (naked) (link-name "for_item"))
  (asm
    (mov dword[@for_cursor] esi) (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi]) (mov @for_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 dword[@for_pattern])
    (cmp 47 byte[rsi]) (mov @for_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi ebp) (mov esi dword[@for_prefix]) (mov @for_word r11d) (jmp r11)))

; a switch contributes one literal byte, including ? or *.
(fn for_switch () (declare (naked) (link-name "for_switch"))
  (asm
    (inc esi) (mov @skip_spaces r11d) (call r11) (lodsb) (test al al) (mov @for_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi dword[@for_cursor]) (mov @for_name ebp) (movzx al eax) (mov ax word[rbp])
    (mov @for_expand r11d) (jmp r11)))

(fn for_word () (declare (naked) (link-name "for_word"))
  (asm
    (lodsb) (cmp 32 al) (mov @for_value r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 al) (mov @for_slash r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 42 al) (mov @for_wild r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 63 al) (mov @for_wild r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al) (mov @for_part r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 al) (mov @for_word r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @for_part r11d) (jmp r11)))

(fn for_part () (declare (naked) (link-name "for_part"))
  (asm
    (mov esi dword[@for_prefix]) (mov @for_word r11d) (jmp r11)))

(fn for_wild () (declare (naked) (link-name "for_wild"))
  (asm
    (mov ebp dword[@for_pattern]) (mov @for_word r11d) (jmp r11)))

(fn for_slash () (declare (naked) (link-name "for_slash"))
  (asm
    (dec esi) (mov esi dword[@for_cursor])
    (mov esi ecx) (sub ebp ecx) (mov ebp esi)
    (mov @for_name edi) (mov edi ebp) (rep movsb) (mov 0 byte[rdi])
    (cmp 0 dword[@for_pattern]) (mov @for_expand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@for_prefix] eax)
    (sub dword[@for_pattern] eax) (add ebp eax)
    (mov eax dword[@for_prefix]) (mov ebp dword[@for_pattern]) (mov @for_match r11d) (jmp r11)))

(fn for_value () (declare (naked) (link-name "for_value"))
  (asm
    (lea [rsi-1] edx) (test al al) (cmove edx esi)
    (mov 0 byte[rdx]) (mov esi dword[@for_cursor])
    (cmp 0 dword[@for_pattern]) (mov @for_expand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @for_match r11d) (jmp r11)))

; snapshot each short name before the body can delete or rename entries
; the volume contains at most one directory entry per 32 bytes
; two banks hold one 16 byte name slot per possible directory entry
; keep command input and the committed sector mirror out of both banks
(fn for_match () (declare (naked) (link-name "for_match"))
  (asm
    (mov dword[@for_pattern] esi) (mov 1 r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @for_item r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ebp ebp) (mov ebp dword[@for_next_name])
    (mov @lookup r11d) (call r11)
    (mov @for_entry r11d) (jmp r11)))

(fn for_entry () (declare (naked) (link-name "for_entry"))
  (asm
    (test eax eax)
    (mov @for_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 22 byte[r14+11])
    (mov @for_next_entry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x1ffff0 ebp)
    (mov @for_ready r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ebp eax)
    (mov @snapshot_slot r11d) (call r11)
    (mov r14d esi) (mov eax edi) (mov 11 ecx) (rep movsb) (add 16 ebp)
    (mov @for_next_entry r11d) (jmp r11)))

(fn for_ready () (declare (naked) (link-name "for_ready"))
  (asm
    (mov ebp dword[@for_names_end])
    (mov @for_pick r11d) (jmp r11)))

(fn for_pick () (declare (naked) (link-name "for_pick"))
  (asm
    (mov dword[@for_next_name] esi) (cmp dword[@for_names_end] esi)
    (mov @for_item r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov esi eax)
    (mov @snapshot_slot r11d) (call r11)
    (mov eax esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (add 16 dword[@for_next_name])
    (mov dword[@for_pattern] esi) (mov dword[@for_prefix] ecx) (sub esi ecx)
    (mov @for_name edi) (mov edi ebp) (rep movsb)
    (mov @inherit_name r11d) (call r11)
    (mov @for_expand r11d) (jmp r11)))

(fn for_next_entry () (declare (naked) (link-name "for_next_entry"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @for_entry r11d) (jmp r11)))

(fn for_expand () (declare (naked) (link-name "for_expand"))
  (asm
    (mov @line edi) (mov 136 ecx) (xor eax eax) (rep stosb)
    (mov @line edi) (lea [rdi+127] edx) (mov dword[@for_body] esi)
    (mov @for_char r11d) (jmp r11)))

(fn for_char () (declare (naked) (link-name "for_char"))
  (asm
    (cmp edx edi)
    (mov @for_output r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (test al al)
    (mov @for_output r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 37 al)
    (mov @for_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[@for_variable] cl) (cmp byte[rsi] cl)
    (mov @for_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov ebp ecx)
    (mov @for_copy r11d) (jmp r11)))

(fn for_byte () (declare (naked) (link-name "for_byte"))
  (asm
    (stosb)
    (mov @for_char r11d) (jmp r11)))

(fn for_copy () (declare (naked) (link-name "for_copy"))
  (asm
    (cmp edx edi)
    (mov @for_output r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov byte[rcx] al) (test al al)
    (mov @for_char r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (inc ecx)
    (mov @for_copy r11d) (jmp r11)))

; the target was parsed before expansion. an unmatched quote in one
; value must not swallow a redirect when resuming the loop.
(fn for_output () (declare (naked) (link-name "for_output"))
  (asm
    (cmp 64 byte[@line]) (mov @bad_command r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[@line]) (mov @bad_command r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 dword[@output_file]) (mov 0 dword[@mft_source])
    (mov @for_input esi) (mov @stage_source edi) (mov 136 ecx) (rep movsb)
    (mov 0 byte[@stage_target]) (mov 0 dword[@stream_pos]) (mov 0 dword[@stream_end])
    (mov dword[@for_redirect] esi) (test esi esi) (mov @stage_open r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor eax eax) (cmp 62 byte[rsi]) (sete al) (add eax esi)
    (mov al byte[@append_mode]) (mov @stage_target edi) (mov @for_output_byte r11d) (jmp r11)))

(fn for_output_byte () (declare (naked) (link-name "for_output_byte"))
  (asm
    (lodsb) (stosb) (test al al) (mov @for_output_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @stage_open r11d) (jmp r11)))

(fn snapshot_slot () (declare (naked) (link-name "snapshot_slot"))
  (asm
    (lea [rax+0x1b00000] edx) (cmp 0x100000 eax)
    (lea [rax+0x700000] eax) (cmovae edx eax) (ret)))
