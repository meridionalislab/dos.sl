; Copyright (c) 2026 David Lucius Severus

; each frame stores the file position and arguments before the batch text
; a call retains its caller and a plain batch command replaces its caller
(static startup (Str 16) (declare (used) (link-name "startup")) "AUTOEXEC.BAT")
(static calling u8 (declare (section ".data") (mutable) (used) (link-name "calling")))
(static frame u32 (declare (section ".data") (mutable) (used) (link-name "frame")) 0x420000)
(static no_label_found (Str 24) (declare (used) (link-name "no_label_found")) "Label not found\r\n")

(fn autoexec () (declare (naked) (link-name "autoexec"))
  (asm
    (mov @env_reset r11d) (call r11)
    (mov @subst_config r11d) (call r11)
    (mov @startup esi) (mov esi dword[@cmd_start])
    (xor r12d r12d)
    (mov @parse_name r11d) (call r11)
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @exec_found r11d) (jmp r11)))

(fn call_batch () (declare (naked) (link-name "call_batch"))
  (asm
    (mov 1 byte[@calling]) (mov esi dword[@cmd_start])
    (mov @external r11d) (jmp r11)))

(fn start_batch () (declare (naked) (link-name "start_batch"))
  (asm
    (mov dword[@frame] ebx)
    (cmp 0 byte[@calling])
    (mov @load_batch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@batch_pos] eax) (test eax eax)
    (mov @load_batch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x490700 ebx)
    (mov @env_full r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov eax dword[rbx]) (mov dword[@batch_end] eax) (mov eax dword[rbx+4])
    (add 0x10100 ebx) (mov ebx dword[@frame])
    (mov @load_batch r11d) (jmp r11)))

(fn load_batch () (declare (naked) (link-name "load_batch"))
  (asm
    (cmp dword[@for_owner] ebx)
    (mov @batch_frame r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[@for_variable])
    (mov @batch_frame r11d) (jmp r11)))

(fn batch_frame () (declare (naked) (link-name "batch_frame"))
  (asm
    (mov 0 byte[@calling]) (mov 0 dword[rbx+8])
    (lea [rbx+256] edi) (mov 0x410000 esi) (mov r15d ecx)
    (mov edi dword[@batch_pos]) (rep movsb)
    (mov edi dword[@batch_end]) (mov 0 byte[rdi])
    (mov dword[@cmd_start] esi) (lea [rbx+12] edi)
    (mov @batch_args r11d) (jmp r11)))

(fn batch_args () (declare (naked) (link-name "batch_args"))
  (asm
    (lodsb) (mov 32 edx)
    (cmp 9 al) (cmove edx eax)
    (cmp 44 al) (cmove edx eax)
    (cmp 59 al) (cmove edx eax)
    (cmp 61 al) (cmove edx eax)
    (stosb) (test al al)
    (mov @batch_args r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @prompt r11d) (jmp r11)))

(fn shift_args () (declare (naked) (link-name "shift_args"))
  (asm
    (mov dword[@frame] ebx) (inc dword[rbx+8])
    (mov @prompt r11d) (jmp r11)))

(fn batch_done () (declare (naked) (link-name "batch_done"))
  (asm
    (mov 0 dword[@batch_pos])
    (mov dword[@frame] ebx) (cmp 0x420000 ebx)
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 0x10100 ebx) (mov ebx dword[@frame])
    (mov dword[rbx] eax) (mov eax dword[@batch_pos])
    (mov dword[rbx+4] eax) (mov eax dword[@batch_end])
    (mov @prompt r11d) (jmp r11)))

; read a complete line even when only the first 127 bytes fit
(fn batch_read () (declare (naked) (link-name "batch_read"))
  (asm
    (mov dword[@batch_pos] esi) (mov @line edi)
    (xor eax eax) (mov 136 ecx) (rep stosb)
    (mov @line edi) (mov 127 ecx)
    (mov @batch_char r11d) (jmp r11)))

(fn batch_char () (declare (naked) (link-name "batch_char"))
  (asm
    (cmp dword[@batch_end] esi)
    (mov @batch_eof r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (cmp 26 al)
    (mov @batch_eof r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @batch_break r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @batch_break r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @batch_char r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (dec ecx)
    (mov @batch_char r11d) (jmp r11)))

(fn batch_break () (declare (naked) (link-name "batch_break"))
  (asm
    (mov esi dword[@batch_pos])
    (ret)))

(fn batch_eof () (declare (naked) (link-name "batch_eof"))
  (asm
    (mov dword[@batch_end] esi)
    (mov @batch_break r11d) (jmp r11)))

(fn batch_line () (declare (naked) (link-name "batch_line"))
  (asm
    (mov dword[@batch_pos] esi) (cmp dword[@batch_end] esi)
    (mov @batch_done r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @batch_read r11d) (call r11)
    (mov @expand_line r11d) (call r11)
    (mov @line esi)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi])
    (mov @batch_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rsi])
    (mov @batch_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 64 byte[rsi])
    (mov @split_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@enabled])
    (mov @split_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rsi)
    (mov @print_prompt r11d) (call r11)
    (pop rsi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @split_line r11d) (jmp r11)))

; the first eight characters identify a label
(fn goto_label () (declare (naked) (link-name "goto_label"))
  (asm
    (cmp 0 dword[@batch_pos])
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@frame] eax) (cmp dword[@for_owner] eax)
    (mov @goto_start r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[@for_variable])
    (mov @goto_start r11d) (jmp r11)))

(fn goto_start () (declare (naked) (link-name "goto_start"))
  (asm
    (add 256 eax) (mov eax dword[@batch_pos])
    (mov @label_id r11d) (call r11)
    (mov rax r12)
    (mov @goto_scan r11d) (jmp r11)))

(fn label_id () (declare (naked) (link-name "label_id"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (xor eax eax) (mov rax qword[@token]) (mov @token edi) (mov 8 ecx)
    (mov @label_char r11d) (jmp r11)))

(fn label_char () (declare (naked) (link-name "label_char"))
  (asm
    (lodsb) (cmp 32 al)
    (mov @label_end r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11)
    (stosb) (dec ecx)
    (mov @label_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @label_end r11d) (jmp r11)))

(fn label_end () (declare (naked) (link-name "label_end"))
  (asm (mov qword[@token] rax) (ret)))

(fn goto_scan () (declare (naked) (link-name "goto_scan"))
  (asm
    (mov dword[@batch_pos] esi) (cmp dword[@batch_end] esi)
    (mov @goto_miss r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @batch_read r11d) (call r11)
    (mov @line esi)
    (mov @skip_spaces r11d) (call r11)
    (lodsb) (cmp 58 al)
    (mov @goto_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @label_id r11d) (call r11)
    (cmp r12 rax)
    (mov @goto_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @prompt r11d) (jmp r11)))

(fn goto_miss () (declare (naked) (link-name "goto_miss"))
  (asm
    (mov @no_label_found esi)
    (mov @message r11d) (jmp r11)))
