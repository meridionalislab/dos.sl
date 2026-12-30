; Copyright (c) 2026 David Lucius Severus

; use the root entry even when the current directory is elsewhere
; r14 keeps the existing label and r13 keeps the first free slot
(static label_prompt (Str 48) (declare (used) (link-name "label_prompt")) "Volume label (11 characters, ENTER for none)? ")
(static label_erase (Str 40) (declare (used) (link-name "label_erase")) "\r\nDelete current volume label (Y/N)? ")
(static label_invalid (Str 40) (declare (used) (link-name "label_invalid")) "Invalid characters in volume label\r\n")
(static label_drive_error (Str 32) (declare (used) (link-name "label_drive_error")) "Invalid drive specification\r\n")
(static label_full (Str 32) (declare (used) (link-name "label_full")) "Cannot make directory entry\r\n")
(static label_none (Str 12) (declare (used) (link-name "label_none")) "NO NAME    ")
(static label_line (Array u8 128) (declare (section ".data") (mutable) (used) (link-name "label_line")))

(fn label_command () (declare (naked) (link-name "label_command"))
  (asm
    (xor eax eax) (mov @volume_drive r11d) (call r11)
    (cmp 0 byte[rsi])
    (mov @label_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rsi+1])
    (mov @label_start r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi] al) (add 2 esi) (mov @drive_letter r11d) (call r11)
    (mov @label_drive_error edx) (cmovne edx esi)
    (mov @label_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[rsi-2] eax) (or 32 eax) (sub 96 eax)
    (mov @volume_drive r11d) (call r11)
    (mov @label_start r11d) (jmp r11)))

; a space after the drive requests a new label from standard input
(fn label_start () (declare (naked) (link-name "label_start"))
  (asm
    (mov @volume_entry r11d) (call r11)
    (mov edi r14d) (xor eax eax)
    (cmp 32 byte[rsi])
    (mov @label_show r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @label_parse r11d) (call r11)
    (test eax eax)
    (mov @label_save r11d) (lea [rip+7] r10) (cmovg r11d r10d) (jmp r10)
    (mov @label_show r11d) (jmp r11)))

; validate every byte including any suffix beyond the eleven stored columns
(fn label_parse () (declare (naked) (link-name "label_parse"))
  (asm
    (cmp 0 byte[rsi])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @name edi) (mov 0x20202020 eax) (stosd) (stosd) (stosd)
    (mov @name ebx) (xor ebp ebp)
    (mov @label_validate r11d) (jmp r11)))

(fn label_validate () (declare (naked) (link-name "label_validate"))
  (asm
    (movzx byte[rsi] eax) (inc esi) (test eax eax)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @label_bad_char r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 46 al)
    (mov @label_bad_char r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    ; the last exclusion is the deleted marker which labels can escape
    (mov @illegal edi) (mov 15 ecx) (repne scasb)
    (mov @label_bad_char r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 11 ebp)
    (mov @label_validate r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @nls_upper r11d) (call r11)
    (mov al byte[rbx+rbp]) (inc ebp)
    (mov @label_validate r11d) (jmp r11)))

(fn label_bad_char () (declare (naked) (link-name "label_bad_char"))
  (asm (mov -1 eax) (ret)))

; show the current volume once even if the user retries
(fn label_show () (declare (naked) (link-name "label_show"))
  (asm
    (push rax) (mov r14d edi) (mov 1 ebp)
    (mov @volume_heading r11d) (call r11)
    (pop rax) (test eax eax)
    (mov @label_request r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @label_retry r11d) (jmp r11)))

(fn label_retry () (declare (naked) (link-name "label_retry"))
  (asm
    (mov @label_invalid esi)
    (mov @label_diagnostic r11d) (call r11)
    (mov @label_request r11d) (jmp r11)))

(fn label_request () (declare (naked) (link-name "label_request"))
  (asm
    (mov @label_prompt esi)
    (mov @write r11d) (call r11)
    (mov dword[@stream_pos] esi) (test esi esi)
    (mov @label_stream r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 5 byte[@filter_console]) (mov 5 byte[@filter_kind])
    (mov @filter_line r11d) (jmp r11)))

; keep any following input for a retry or the deletion prompt
(fn label_stream () (declare (naked) (link-name "label_stream"))
  (asm
    (mov dword[@stream_end] ecx) (sub esi ecx)
    (mov @label_abort r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov 127 edx) (cmp edx ecx) (cmova edx ecx) (mov @label_line edi)
    (mov @label_byte r11d) (jmp r11)))

(fn label_byte () (declare (naked) (link-name "label_byte"))
  (asm
    (lodsb) (dec ecx) (cmp 13 al)
    (mov @label_cr r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @label_stream_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (test ecx ecx)
    (mov @label_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @label_stream_end r11d) (jmp r11)))

(fn label_cr () (declare (naked) (link-name "label_cr"))
  (asm
    (test ecx ecx)
    (mov @label_stream_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rsi+1] eax) (cmp 10 byte[rsi]) (cmove eax esi)
    (mov @label_stream_end r11d) (jmp r11)))

(fn label_stream_end () (declare (naked) (link-name "label_stream_end"))
  (asm
    (mov esi dword[@stream_pos]) (mov 0 byte[rdi]) (mov @label_line esi)
    (mov @label_reply r11d) (jmp r11)))

(fn label_key () (declare (naked) (link-name "label_key"))
  (asm
    (cmp 127 al)
    (mov @filter_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 27 al)
    (mov @label_reset r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @poll r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x140007e edi)
    (mov @filter_append r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 7 al)
    (mov @putc r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn label_reset () (declare (naked) (link-name "label_reset"))
  (asm
    (mov 0x1400000 edi)
    (mov @newline r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn label_cancel () (declare (naked) (link-name "label_cancel"))
  (asm
    (mov 0 byte[@filter_wait])
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @label_abort r11d) (jmp r11)))

(fn label_console_input () (declare (naked) (link-name "label_console_input"))
  (asm
    (mov 0 byte[rdi]) (mov dword[@stream_pos] esi) (mov 0 dword[@stream_pos])
    (mov @label_reply r11d) (jmp r11)))

(fn label_reply () (declare (naked) (link-name "label_reply"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (mov @label_parse r11d) (call r11)
    (test eax eax)
    (mov @label_retry r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @label_save r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @label_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @label_confirm r11d) (jmp r11)))

(fn label_confirm () (declare (naked) (link-name "label_confirm"))
  (asm
    (mov @label_erase esi)
    (mov @write r11d) (call r11)
    (mov dword[@stream_pos] esi) (test esi esi)
    (mov @label_wait r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@stream_end] esi)
    (mov @label_abort r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (mov esi dword[@stream_pos])
    (mov @label_answer r11d) (jmp r11)))

(fn label_wait () (declare (naked) (link-name "label_wait"))
  (asm
    (mov 6 byte[@filter_wait])
    (mov @poll r11d) (jmp r11)))

(fn label_answer () (declare (naked) (link-name "label_answer"))
  (asm
    (mov 0 byte[@filter_wait]) (cmp 3 al)
    (mov @label_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 32 al) (cmp 110 al)
    (mov @label_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 121 al)
    (mov @label_confirm r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 229 byte[r14]) (mov @label_none esi)
    (mov @label_boot r11d) (jmp r11)))

; reuse an existing entry even when the root directory is full
(fn label_save () (declare (naked) (link-name "label_save"))
  (asm
    (test r14d r14d) (cmovne r14d r13d)
    (test r13d r13d)
    (mov @label_no_slot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[r13])
    (mov @label_commit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [r13+32] eax) (cmp dword[@root_end] eax)
    (mov @label_commit r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 0 byte[rax])
    (mov @label_commit r11d) (jmp r11)))

(fn label_commit () (declare (naked) (link-name "label_commit"))
  (asm
    (mov r13d edi) (mov 8 ecx) (xor eax eax) (rep stosd)
    (mov r13d edi)
    (mov @save_name r11d) (call r11)
    (movzx byte[r13] eax) (mov 5 edx) (cmp 229 al) (cmove edx eax)
    (mov al byte[r13]) (mov 40 byte[r13+11]) (mov r13d r10d) (mov @fat_stamp r11d) (call r11)
    (mov r13d esi)
    (mov @label_boot r11d) (jmp r11)))

; the extended boot label mirrors the raw directory bytes
(fn label_boot () (declare (naked) (link-name "label_boot"))
  (asm
    (mov dword[@volume_base] edi) (cmp 41 byte[rdi+38])
    (mov @label_done r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 43 edi) (mov 11 ecx) (rep movsb)
    (mov @label_done r11d) (jmp r11)))

(fn label_done () (declare (naked) (link-name "label_done"))
  (asm
    (mov 0 byte[@errorlevel])
    (mov @blank r11d) (jmp r11)))

(fn label_abort () (declare (naked) (link-name "label_abort"))
  (asm
    (mov 1 byte[@errorlevel])
    (mov @blank r11d) (jmp r11)))

(fn label_no_slot () (declare (naked) (link-name "label_no_slot"))
  (asm
    (mov @newline r11d) (call r11)
    (mov @label_full esi)
    (mov @label_error r11d) (jmp r11)))

(fn label_error () (declare (naked) (link-name "label_error"))
  (asm
    (mov @label_diagnostic r11d) (call r11)
    (mov 1 byte[@errorlevel])
    (mov @prompt r11d) (jmp r11)))

(fn label_diagnostic () (declare (naked) (link-name "label_diagnostic"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (jmp r11)))
