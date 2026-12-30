; Copyright (c) 2026 David Lucius Severus

(static input_path_error (Str 24) (declare (used) (link-name "input_path_error")) "Path not found\r\n")
; each command owns its input snapshot while it fills the output buffer
; only the unprocessed suffix of the original line survives a pipe
(static resolving u8 (declare (section ".data") (mutable) (used) (link-name "resolving")))
(static stage_text (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "stage_text")))
(static stage_source (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "stage_source")))
(static stage_target (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "stage_target")))
(static pipe_rest u32 (declare (section ".data") (mutable) (used) (link-name "pipe_rest")))
(static stream_pos u32 (declare (section ".data") (mutable) (used) (link-name "stream_pos")))
(static stream_end u32 (declare (section ".data") (mutable) (used) (link-name "stream_end")))
(static append_mode u8 (declare (section ".data") (mutable) (used) (link-name "append_mode")))
(static discard_output u8 (declare (section ".data") (mutable) (used) (link-name "discard_output")))

(fn split_line () (declare (naked) (link-name "split_line"))
  (asm
    (mov @line esi) (mov @stage_text edi) (mov 136 ecx) (rep movsb)
    (mov @stage_text esi) (mov 0 dword[@stream_pos])
    (mov @stage_begin r11d) (jmp r11)))

(fn stage_begin () (declare (naked) (link-name "stage_begin"))
  (asm
    (mov 0 dword[@pipe_rest]) (mov 0 byte[@append_mode]) (mov 0 dword[@output_file])
    (mov 0 dword[@mft_source])
    (mov 0 byte[@stage_source]) (mov 0 byte[@stage_target])
    (mov @line edi) (mov 136 ecx) (xor eax eax) (rep stosb)
    (mov @line edi) (xor ebx ebx)
    (mov @stage_byte r11d) (jmp r11)))

; an operator inside a quoted search pattern is a literal byte
(fn stage_byte () (declare (naked) (link-name "stage_byte"))
  (asm
    (lodsb) (test al al)
    (mov @stage_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 34 al)
    (mov @stage_quote r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 1 ebx)
    (mov @stage_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 124 al)
    (mov @stage_pipe r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 60 al)
    (mov @stage_input r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 62 al)
    (mov @stage_output r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @stage_copy r11d) (jmp r11)))

(fn stage_quote () (declare (naked) (link-name "stage_quote"))
  (asm
    (xor 1 ebx)
    (mov @stage_copy r11d) (jmp r11)))

; after a for command cancels the pipe keep only the redirections
(fn stage_copy () (declare (naked) (link-name "stage_copy"))
  (asm
    (test 2 ebx)
    (mov @stage_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (stosb)
    (mov @stage_byte r11d) (jmp r11)))

(fn stage_input () (declare (naked) (link-name "stage_input"))
  (asm
    (cmp 0 dword[@stream_pos])
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @stage_source edx)
    (mov @stage_filename r11d) (jmp r11)))

(fn stage_output () (declare (naked) (link-name "stage_output"))
  (asm
    (xor eax eax) (cmp 62 byte[rsi]) (sete al)
    (mov al byte[@append_mode]) (add eax esi)
    (mov @stage_target edx)
    (mov @stage_filename r11d) (jmp r11)))

(fn stage_filename () (declare (naked) (link-name "stage_filename"))
  (asm
    (cmp 0 byte[rdx])
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11)
    (mov edx ecx)
    (mov @stage_path r11d) (jmp r11)))

(fn stage_path () (declare (naked) (link-name "stage_path"))
  (asm
    (mov byte[rsi] al)
    (cmp 32 al)
    (mov @stage_path_end r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 60 al)
    (mov @stage_path_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 62 al)
    (mov @stage_path_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 124 al)
    (mov @stage_path_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov al byte[rdx]) (inc edx) (inc esi)
    (mov @stage_path r11d) (jmp r11)))

(fn stage_path_end () (declare (naked) (link-name "stage_path_end"))
  (asm
    (cmp ecx edx)
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[rdx])
    (cmp 60 al) (mov @stage_space r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 62 al) (mov @stage_space r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @stage_byte r11d) (jmp r11)))

(fn stage_pipe () (declare (naked) (link-name "stage_pipe"))
  (asm
    (test 2 ebx)
    (mov @stage_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    ; the pipe replaces a producer's explicit output before files are opened
    (mov 0 byte[@stage_target]) (mov 0 byte[@append_mode])
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi])
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rsi)
    (mov @is_for r11d) (call r11)
    (pop rsi)
    (mov @for_cancel_pipe r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi dword[@pipe_rest])
    (mov @stage_ready r11d) (jmp r11)))

(fn stage_ready () (declare (naked) (link-name "stage_ready"))
  (asm
    (test 2 ebx)
    (mov @for_pipe r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @line esi)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi])
    (mov @stage_lookup r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@pipe_rest] eax) (or dword[@stream_pos] eax)
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @prompt r11d) (jmp r11)))

(fn stage_open () (declare (naked) (link-name "stage_open"))
  (asm
    (mov 0 byte[@resolving])
    (cmp 0 byte[@stage_source])
    (mov @stage_sink r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @stage_source esi)
    (mov dword[rsi] eax) (or 0x202020 eax) (cmp 0x6c756e eax)
    (mov @empty_stream r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x6e6f63 eax)
    (mov @stage_sink r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @single_name r11d) (call r11)
    (test eax eax) (mov @stage_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fast_lookup r11d) (call r11)
    (test eax eax) (mov @missing_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 byte[r14+11]) (mov @access_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11)
    (test eax eax) (mov @access_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r14d dword[@mft_source])
    (mov @mft_source_path edi) (mov @mft_measure r11d) (call r11) (mov ecx dword[@mft_input])
    (mov @load_stream r11d) (call r11)
    (mov @stage_sink r11d) (jmp r11)))

(fn empty_stream () (declare (naked) (link-name "empty_stream"))
  (asm
    (mov 0x1400000 dword[@stream_pos]) (mov 0x1400000 dword[@stream_end])
    (mov @stage_sink r11d) (jmp r11)))

(fn load_stream () (declare (naked) (link-name "load_stream"))
  (asm
    (mov 0x1400000 edi) (mov edi dword[@stream_pos])
    (mov @read_file r11d) (call r11)
    (mov edi dword[@stream_end])
    (ret)))

(fn stage_sink () (declare (naked) (link-name "stage_sink"))
  (asm
    (cmp 0 dword[@pipe_rest])
    (mov @redirect_new r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@stage_target])
    (mov @interpret r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    ; for already holds the suffix outside the expansion buffer.
    (cmp 0 byte[@for_variable]) (mov @stage_device r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @append_suffix r11d) (jmp r11)))

; a for command reopens the original destination on each iteration
(fn append_suffix () (declare (naked) (link-name "append_suffix"))
  (asm
    (mov @line edi) (xor eax eax) (mov 128 ecx) (repne scasb)
    (cmp 0 byte[@append_mode])
    (mov @stage_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 62 al) (stosb)
    (mov @stage_suffix r11d) (jmp r11)))

(fn stage_suffix () (declare (naked) (link-name "stage_suffix"))
  (asm
    ; a loop must retain device names as well as file names
    (mov @stage_target esi)
    (mov @stage_suffix_byte r11d) (jmp r11)))

(fn stage_suffix_byte () (declare (naked) (link-name "stage_suffix_byte"))
  (asm
    (lodsb) (stosb) (test al al)
    (mov @stage_suffix_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @stage_device r11d) (jmp r11)))

(fn stage_device () (declare (naked) (link-name "stage_device"))
  (asm
    (mov dword[@stage_target] eax) (or 0x202020 eax) (cmp 0x6c756e eax)
    (mov @null_output r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x6e6f63 eax)
    (mov @interpret r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @open_target r11d) (jmp r11)))

(fn null_output () (declare (naked) (link-name "null_output"))
  (asm
    (mov 1 byte[@discard_output])
    (mov @redirect_new r11d) (jmp r11)))

(fn drop_output () (declare (naked) (link-name "drop_output"))
  (asm
    (mov 0 dword[@output]) (mov 0 byte[@discard_output])
    (mov @prompt r11d) (jmp r11)))

; copy only after the producer completes so reads cannot overlap writes
(fn next_stage () (declare (naked) (link-name "next_stage"))
  (asm
    (mov dword[@output] ecx) (mov 0 dword[@output])
    (sub 0x800000 ecx) (cmp 0x400000 ecx)
    (mov @disk_full r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0x800000 esi) (mov 0x1400000 edi)
    (mov edi dword[@stream_pos]) (rep movsb) (mov edi dword[@stream_end])
    (mov dword[@pipe_rest] esi)
    (mov @stage_begin r11d) (jmp r11)))

; skip slots held by resident programs when binding new streams.
(fn stream_slot () (declare (naked) (link-name "stream_slot"))
  (asm
    (cmp dword[@system_limit] r8d) (mov @no_slot r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 dword[rbx+12]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r8d) (add 16 ebx) (mov @stream_slot r11d) (jmp r11)))

; a redirected file becomes a regular writable descriptor for the guest
; the shell keeps its output buffer for builtins and pipes
(fn bind_streams () (declare (naked) (link-name "bind_streams"))
  (asm
    (mov 0 dword[@console_pos]) (mov 0 dword[@console_end])
    (mov @descriptors ebx) (add 48 ebx) (mov 3 r8d)
    (cmp 0 dword[@stream_pos])
    (mov @bind_output r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @stream_slot r11d) (call r11) (test eax eax) (mov @stream_full r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @descriptors edi) (dec dword[rdi+28])
    (mov dword[@task_base] eax) (mov r8b byte[rax+24]) (mov 1 dword[rbx+12])
    (mov dword[@stage_source] eax) (or 0x202020 eax)
    (mov 8 ecx) (mov 6 edx) (cmp 0x6c756e eax) (cmove edx ecx)
    (mov cl byte[rbx+10])
    (mov 0x40 eax) (mov 0xc4 edx) (cmp 6 cl) (cmove edx eax)
    (mov al byte[rbx+11]) (inc r8d) (add 16 ebx)
    (mov @bind_output r11d) (jmp r11)))

(fn bind_output () (declare (naked) (link-name "bind_output"))
  (asm
    (mov dword[@output] eax) (or dword[@output_file] eax)
    (or byte[@discard_output] al) (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @stream_slot r11d) (call r11) (test eax eax) (mov @stream_full r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @descriptors edi) (dec dword[rdi+28])
    (mov dword[@task_base] eax) (mov r8b byte[rax+25]) (mov 1 dword[rbx+12])
    (mov 0x4002 word[rbx+10])
    (cmp 0 byte[@discard_output])
    (mov @bind_discard r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@output_file] eax) (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax dword[rbx]) (mov @output_entry ecx) (mov dword[rcx+28] ecx) (mov ecx dword[rbx+4])
    (mov 2 byte[rbx+8]) (mov 0 byte[rbx+10])
    (mov 0 dword[@output])
    (ret)))

(fn stream_full () (declare (naked) (link-name "stream_full"))
  (asm
    (mov -4 eax) (ret)))

(fn bind_discard () (declare (naked) (link-name "bind_discard"))
  (asm
    (mov 6 byte[rbx+10]) (mov 0xc4 byte[rbx+11])
    (ret)))

; the input snapshot survives a truncate of the same file at output open
; compare the unsigned cursor to its extent before forming an address
(fn read_stdin () (declare (naked) (link-name "read_stdin"))
  (asm
    (mov dword[@stream_end] ecx) (sub 0x1400000 ecx)
    (sub dword[rbx+4] ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @data_pointer r11d) (call r11)
    (mov esi edi) (mov dword[rbx+4] esi) (add 0x1400000 esi)
    (movzx word[r15+2] edx) (cmp edx ecx) (cmova edx ecx)
    (cmp ecx eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov ecx eax) (rep movsb) (add eax dword[rbx+4])
    (ret)))

(fn stderr_write () (declare (naked) (link-name "stderr_write"))
  (asm
    (mov dword[@output] eax) (push rax) (mov 0 dword[@output])
    (mov @console_write r11d) (call r11)
    (pop rcx) (mov ecx dword[@output])
    (ret)))

; a slash can introduce a switch on a utility command
(fn filter_switch () (declare (naked) (link-name "filter_switch"))
  (asm
    (mov qword[@token] rax)
    (mov @utility_names edi) (mov 30 ecx)
    (mov @utility_table r11d) (jmp r11)))

; tmisc1 runs path_search before ioset. pipes already have streams
; when lookup starts. if and call qualify as internal names themselves.
(fn stage_lookup () (declare (naked) (link-name "stage_lookup"))
  (asm
    (mov dword[@pipe_rest] eax) (or dword[@stream_pos] eax) (mov @stage_open r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[@stage_source] al) (or byte[@stage_target] al) (mov @stage_open r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 byte[@resolving]) (mov @interpret r11d) (jmp r11)))

; an adjacent second redirect leaves a blank in the command tail.
(fn stage_space () (declare (naked) (link-name "stage_space"))
  (asm
    (mov 32 al) (stosb) (mov @stage_byte r11d) (jmp r11)))

(fn stage_bad_path () (declare (naked) (link-name "stage_bad_path"))
  (asm
    (mov @input_path_error esi) (mov @message r11d) (jmp r11)))
