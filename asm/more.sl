; Copyright (c) 2026 David Lucius Severus

; retain row and column state when the console supplies one line at a time
(static filter_console u8 (declare (section ".data") (mutable) (used) (link-name "filter_console")))
(static filter_wait u8 (declare (section ".data") (mutable) (used) (link-name "filter_wait")))
(static filter_eof u8 (declare (section ".data") (mutable) (used) (link-name "filter_eof")))
(static filter_sink u32 (declare (section ".data") (mutable) (used) (link-name "filter_sink")))
(static end_key (Str 8) (declare (used) (link-name "end_key")) "^Z")
(static more_text (Str 16) (declare (used) (link-name "more_text")) "-- More --")
(static more_row u8 (declare (section ".data") (mutable) (used) (link-name "more_row")))
(static more_column u8 (declare (section ".data") (mutable) (used) (link-name "more_column")))
(static cooked_column u8 (declare (section ".data") (mutable) (used) (link-name "cooked_column")))

(fn more () (declare (naked) (link-name "more"))
  (asm
    (mov 0 byte[@cooked_column])
    (mov @newline r11d) (call r11)
    (mov 1 byte[@more_row]) (mov 1 byte[@more_column])
    (cmp 0 dword[@stream_pos])
    (mov @more_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[@filter_console]) (mov 1 byte[@filter_kind])
    (mov @filter_line r11d) (jmp r11)))

(fn more_byte () (declare (naked) (link-name "more_byte"))
  (asm
    (mov dword[@stream_pos] esi) (cmp dword[@stream_end] esi)
    (mov @filter_end r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (mov esi dword[@stream_pos])
    (cmp 26 al)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @more_cr r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @more_lf r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @more_backspace r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 al)
    (mov @more_tab r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @more_write r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 127 al)
    (mov @more_print r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc byte[@cooked_column])
    (mov @more_print r11d) (jmp r11)))

(fn more_print () (declare (naked) (link-name "more_print"))
  (asm
    (inc byte[@more_column]) (cmp 80 byte[@more_column])
    (mov @more_write r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov 1 byte[@more_column])
    (mov @more_lf r11d) (jmp r11)))

(fn more_cr () (declare (naked) (link-name "more_cr"))
  (asm
    (mov 0 byte[@cooked_column]) (mov 1 byte[@more_column])
    (mov @more_write r11d) (jmp r11)))

(fn more_lf () (declare (naked) (link-name "more_lf"))
  (asm
    (inc byte[@more_row])
    (mov @more_write r11d) (jmp r11)))

(fn more_backspace () (declare (naked) (link-name "more_backspace"))
  (asm
    (dec byte[@cooked_column]) (cmp 1 byte[@more_column])
    (mov @more_write r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec byte[@more_column])
    (mov @more_write r11d) (jmp r11)))

; tab expansion uses the character service column independently of pagination
(fn more_tab () (declare (naked) (link-name "more_tab"))
  (asm
    (mov byte[@more_column] dl) (add 7 dl) (and 248 dl) (inc dl)
    (mov dl byte[@more_column])
    (mov @more_spaces r11d) (jmp r11)))

(fn more_spaces () (declare (naked) (link-name "more_spaces"))
  (asm
    (mov 32 al)
    (mov @putc r11d) (call r11)
    (inc byte[@cooked_column]) (test 7 byte[@cooked_column])
    (mov @more_spaces r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @more_byte r11d) (jmp r11)))

(fn more_write () (declare (naked) (link-name "more_write"))
  (asm
    (mov @putc r11d) (call r11)
    (cmp 25 byte[@more_row])
    (mov @more_byte r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 3 byte[@filter_wait]) (mov @more_text esi)
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn more_resume () (declare (naked) (link-name "more_resume"))
  (asm
    (mov 0 byte[@filter_wait]) (mov 1 byte[@more_row]) (mov 1 byte[@more_column])
    (mov @newline r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @more_byte r11d) (jmp r11)))

; diagnostics and prompts go to the console even during a pipeline
(fn filter_detach () (declare (naked) (link-name "filter_detach"))
  (asm
    (mov dword[@output] eax) (mov eax dword[@filter_sink]) (mov 0 dword[@output])
    (ret)))

(fn filter_attach () (declare (naked) (link-name "filter_attach"))
  (asm
    (mov dword[@filter_sink] eax) (mov eax dword[@output])
    (ret)))

(fn filter_line () (declare (naked) (link-name "filter_line"))
  (asm
    (mov byte[@filter_console] al) (mov al byte[@filter_wait])
    (mov 0 byte[@filter_eof]) (mov 0x1400000 edi) (mov edi dword[@stream_pos])
    (mov @filter_detach r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn filter_key () (declare (naked) (link-name "filter_key"))
  (asm
    (cmp 10 byte[@filter_wait])
    (mov @ed_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 11 byte[@filter_wait])
    (mov @xc_resume r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 9 byte[@filter_wait])
    (mov @clock_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 8 byte[@filter_wait])
    (mov @e2b_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 byte[@filter_wait])
    (mov @comp_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 byte[@filter_wait])
    (mov @label_answer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 byte[@filter_wait])
    (mov @more_resume r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al)
    (mov @filter_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @filter_enter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @filter_enter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@filter_eof])
    (mov @poll r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 26 al)
    (mov @filter_ctrl_z r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @filter_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 byte[@filter_wait])
    (mov @label_key r11d) (mov @filter_append r10d) (cmove r11d r10d) (jmp r10)))

(fn filter_append () (declare (naked) (link-name "filter_append"))
  (asm
    (cmp 0x140007e edi)
    (mov @poll r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (stosb)
    (mov @putc r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn filter_erase () (declare (naked) (link-name "filter_erase"))
  (asm
    (cmp 0x1400000 edi)
    (mov @poll r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec edi) (mov @erase_key esi)
    (mov @write r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn filter_ctrl_z () (declare (naked) (link-name "filter_ctrl_z"))
  (asm
    (mov 1 byte[@filter_eof]) (stosb)
    (mov @end_key esi)
    (mov @write r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn filter_cancel () (declare (naked) (link-name "filter_cancel"))
  (asm
    (cmp 12 byte[@filter_wait]) (mov @cp_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 byte[@filter_wait])
    (mov @label_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[@filter_wait]) (mov @break_key esi)
    (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @filter_success r11d) (jmp r11)))

(fn filter_enter () (declare (naked) (link-name "filter_enter"))
  (asm
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov 0 byte[@filter_wait])
    (cmp 5 byte[@filter_kind])
    (mov @label_console_input r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@filter_eof])
    (mov @filter_last r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x0a0d ax) (stosw)
    (mov @filter_dispatch r11d) (jmp r11)))

(fn filter_last () (declare (naked) (link-name "filter_last"))
  (asm
    (mov 0 byte[@filter_console])
    (mov @filter_dispatch r11d) (jmp r11)))

(fn filter_dispatch () (declare (naked) (link-name "filter_dispatch"))
  (asm
    (cmp 12 byte[@filter_kind]) (mov @cp_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi dword[@stream_end])
    (cmp 1 byte[@filter_kind])
    (mov @more_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 byte[@filter_kind])
    (mov @sort_data r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @find_data r11d) (jmp r11)))

(fn filter_end () (declare (naked) (link-name "filter_end"))
  (asm
    (cmp 0 byte[@filter_console])
    (mov @filter_line r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @filter_success r11d) (jmp r11)))

(fn filter_success () (declare (naked) (link-name "filter_success"))
  (asm
    (mov 0 byte[@errorlevel])
    (mov @prompt r11d) (jmp r11)))
