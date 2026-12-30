; Copyright (c) 2026 David Lucius Severus

; character services expand tabs before redirection and handle writes keep raw bytes
(static guest_wait u8 (declare (section ".data") (mutable) (used) (link-name "guest_wait")))
(static guest_line u32 (declare (section ".data") (mutable) (used) (link-name "guest_line")))
(static guest_limit u32 (declare (section ".data") (mutable) (used) (link-name "guest_limit")))
(static guest_count u32 (declare (section ".data") (mutable) (used) (link-name "guest_count")))

(fn cooked_print () (declare (naked) (link-name "cooked_print"))
  (asm
    (cmp 9 al)
    (mov @cooked_tab r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @cooked_cr r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @cooked_bs r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @guest_output r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 127 al)
    (mov @guest_output r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc byte[@cooked_column])
    (mov @guest_output r11d) (jmp r11)))

(fn cooked_cr () (declare (naked) (link-name "cooked_cr"))
  (asm
    (mov 0 byte[@cooked_column])
    (mov @guest_output r11d) (jmp r11)))

(fn cooked_bs () (declare (naked) (link-name "cooked_bs"))
  (asm
    (dec byte[@cooked_column])
    (mov @guest_output r11d) (jmp r11)))

(fn cooked_tab () (declare (naked) (link-name "cooked_tab"))
  (asm
    (mov 32 al)
    (mov @guest_output r11d) (call r11)
    (inc byte[@cooked_column]) (test 7 byte[@cooked_column])
    (mov @cooked_tab r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

; status checks consult the current job table without consuming a byte
(fn input_status () (declare (naked) (link-name "input_status"))
  (asm
    (xor eax eax)
    (mov @input_ready r11d) (call r11)
    (cmp 255 eax) (sete al) (neg al)
    (mov @character_result r11d) (jmp r11)))

(fn handle_status () (declare (naked) (link-name "handle_status"))
  (asm
    (movzx word[r15+6] eax)
    (mov @input_ready r11d) (jmp r11)))

(fn input_ready () (declare (naked) (link-name "input_ready"))
  (asm
    (mov @get_number r11d) (call r11)
    (cmp -1 eax)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 byte[rbx+10])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@stream_end] ecx) (sub 0x1400000 ecx)
    (cmp 8 byte[rbx+10])
    (mov @bytes_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @console_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 byte[rbx+8])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] ecx)
    (mov @bytes_ready r11d) (jmp r11)))

(fn bytes_ready () (declare (naked) (link-name "bytes_ready"))
  (asm
    (xor eax eax) (cmp ecx dword[rbx+4]) (setb al) (neg al)
    (ret)))

(fn console_ready () (declare (naked) (link-name "console_ready"))
  (asm
    (mov dword[@console_pos] esi) (cmp dword[@console_end] esi)
    (mov 255 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 0x3fd edx) (in dx al) (xor ecx ecx)
    (cmp 255 al) (cmovne eax ecx)
    (in 0x64 al) (or ecx eax) (and 1 eax) (neg al)
    (ret)))

; character reads use the same cursor as handle reads and their duplicates
; return a negative value for end of input or a pending console read
(fn stdin_byte () (declare (naked) (link-name "stdin_byte"))
  (asm
    (xor eax eax) (mov @get_number r11d) (call r11)
    (mov @input_byte r11d) (jmp r11)))

(fn input_byte () (declare (naked) (link-name "input_byte"))
  (asm
    (cmp -1 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @file_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 6 byte[rbx+10])
    (mov @end_input r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 byte[rbx+10])
    (mov @file_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov -2 eax) (mov dword[@console_pos] esi) (cmp dword[@console_end] esi)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx byte[rsi] eax) (inc dword[@console_pos])
    (ret)))

(fn file_byte () (declare (naked) (link-name "file_byte"))
  (asm
    (movzx word[r15+2] eax) (push rax)
    (mov 1 word[r15+2]) (mov 1 byte[@character_active])
    (mov @read_target r11d) (call r11)
    (pop rcx) (mov cx word[r15+2]) (mov 0 byte[@character_active])
    (cmp 1 eax)
    (mov @end_input r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[@character_byte] eax)
    (ret)))

(fn end_input () (declare (naked) (link-name "end_input"))
  (asm
    (mov -1 eax) (ret)))

(fn direct_character () (declare (naked) (link-name "direct_character"))
  (asm
    (mov byte[r15+4] al) (cmp 255 al)
    (mov @direct_input r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @guest_output r11d) (call r11)
    (mov @character_result r11d) (jmp r11)))

(fn direct_input () (declare (naked) (link-name "direct_input"))
  (asm
    (mov @stdin_byte r11d) (call r11)
    (cmp -1 eax)
    (mov @direct_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -2 eax)
    (mov @direct_result r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 3 byte[@guest_wait])
    (mov @poll r11d) (jmp r11)))

(fn direct_empty () (declare (naked) (link-name "direct_empty"))
  (asm
    (mov 0 byte[@guest_wait]) (or 64 word[r15+18]) (xor eax eax)
    (mov @character_result r11d) (jmp r11)))

(fn direct_result () (declare (naked) (link-name "direct_result"))
  (asm
    (and 0xffbf word[r15+18])
    (mov @character_result r11d) (jmp r11)))

(fn read_character () (declare (naked) (link-name "read_character"))
  (asm
    (mov @stdin_byte r11d) (call r11)
    (cmp -2 eax)
    (mov @wait_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -1 eax)
    (mov @character_result r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @maybe_echo r11d) (jmp r11)))

(fn wait_character () (declare (naked) (link-name "wait_character"))
  (asm
    (mov 1 byte[@guest_wait])
    (mov @poll r11d) (jmp r11)))

(fn guest_key () (declare (naked) (link-name "guest_key"))
  (asm
    (movzx byte[@guest_wait] ecx) (mov 0 byte[@guest_wait])
    (cmp 2 ecx)
    (mov @buffer_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @direct_result r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @maybe_echo r11d) (jmp r11)))

(fn maybe_echo () (declare (naked) (link-name "maybe_echo"))
  (asm
    (cmp 0x0c01 word[r15])
    (mov @echo_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 byte[r15+1])
    (mov @character_result r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @echo_character r11d) (jmp r11)))

(fn echo_character () (declare (naked) (link-name "echo_character"))
  (asm
    (push rax)
    (mov @cooked_print r11d) (call r11)
    (pop rax)
    (mov @character_result r11d) (jmp r11)))

(fn character_result () (declare (naked) (link-name "character_result"))
  (asm
    (mov al byte[r15])
    (mov @fetch r11d) (jmp r11)))

; reserve the final byte for carriage return before accepting any characters
(fn read_buffer () (declare (naked) (link-name "read_buffer"))
  (asm
    (mov @data_pointer r11d) (call r11)
    (movzx byte[rsi] ecx) (test ecx ecx)
    (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rcx+2] edx) (cmp edx eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov esi dword[@guest_line]) (dec ecx) (mov ecx dword[@guest_limit])
    (mov 0 dword[@guest_count])
    (mov @stdin_byte r11d) (call r11)
    (cmp 10 eax)
    (mov @buffer_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @buffer_result r11d) (jmp r11)))

(fn buffer_read () (declare (naked) (link-name "buffer_read"))
  (asm
    (mov @stdin_byte r11d) (call r11)
    (mov @buffer_result r11d) (jmp r11)))

(fn buffer_result () (declare (naked) (link-name "buffer_result"))
  (asm
    (cmp -2 eax)
    (mov @wait_buffer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp -1 eax)
    (mov @buffer_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @buffer_key r11d) (jmp r11)))

(fn wait_buffer () (declare (naked) (link-name "wait_buffer"))
  (asm
    (mov 2 byte[@guest_wait])
    (mov @poll r11d) (jmp r11)))

(fn buffer_key () (declare (naked) (link-name "buffer_key"))
  (asm
    (cmp 13 al)
    (mov @buffer_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al)
    (mov @buffer_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @buffer_lf r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 27 al)
    (mov @buffer_reset r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @buffer_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 127 al)
    (mov @buffer_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@guest_count] ecx) (cmp dword[@guest_limit] ecx)
    (mov @buffer_bell r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[@guest_line] edi) (mov al byte[rdi+rcx+2])
    (inc dword[@guest_count])
    (cmp 32 al)
    (mov @buffer_echo r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 9 al))
  (asm
    (mov @buffer_echo r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rax) (mov 94 al)
    (mov @cooked_print r11d) (call r11)
    (pop rax) (add 64 al)
    (mov @buffer_echo r11d) (jmp r11)))

(fn buffer_echo () (declare (naked) (link-name "buffer_echo"))
  (asm
    (mov @cooked_print r11d) (call r11)
    (mov @buffer_read r11d) (jmp r11)))

(fn buffer_erase () (declare (naked) (link-name "buffer_erase"))
  (asm
    (cmp 0 dword[@guest_count])
    (mov @buffer_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec dword[@guest_count]) (mov 8 al)
    (mov @cooked_print r11d) (call r11)
    (mov 32 al)
    (mov @cooked_print r11d) (call r11)
    (mov 8 al)
    (mov @buffer_echo r11d) (jmp r11)))

(fn buffer_bell () (declare (naked) (link-name "buffer_bell"))
  (asm
    (mov 7 al)
    (mov @buffer_echo r11d) (jmp r11)))

(fn buffer_reset () (declare (naked) (link-name "buffer_reset"))
  (asm
    (mov 0 dword[@guest_count]) (mov 92 al)
    (mov @cooked_print r11d) (call r11)
    (mov @buffer_lf r11d) (jmp r11)))

(fn buffer_lf () (declare (naked) (link-name "buffer_lf"))
  (asm
    (mov 13 al)
    (mov @cooked_print r11d) (call r11)
    (mov 10 al)
    (mov @buffer_echo r11d) (jmp r11)))

(fn buffer_cancel () (declare (naked) (link-name "buffer_cancel"))
  (asm
    (mov 0 dword[@guest_count])
    (mov @buffer_end r11d) (jmp r11)))

(fn buffer_end () (declare (naked) (link-name "buffer_end"))
  (asm
    (mov dword[@guest_line] edi) (mov dword[@guest_count] ecx)
    (mov cl byte[rdi+1]) (mov 13 byte[rdi+rcx+2]) (mov 13 byte[r15])
    (mov 13 al)
    (mov @cooked_print r11d) (call r11)
    (mov @fetch r11d) (jmp r11)))

; resolve aux through job 3 before falling back to the private com1.
(fn aux_read () (declare (naked) (link-name "aux_read"))
  (asm
    (mov 3 eax) (mov @get_number r11d) (call r11)
    (cmp -1 eax) (mov @character_result r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 byte[rbx+10]) (mov @aux_redirect r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @uart edi) (mov byte[rdi] al) (and 254 byte[rdi+5]) (mov @character_result r11d) (jmp r11)))

(fn aux_redirect () (declare (naked) (link-name "aux_redirect"))
  (asm
    (mov @input_byte r11d) (call r11)
    (cmp -2 eax) (mov @wait_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @character_result r11d) (jmp r11)))

(fn aux_write () (declare (naked) (link-name "aux_write"))
  (asm
    (mov 3 eax) (mov @get_number r11d) (call r11)
    (cmp -1 eax) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r15+4] al) (cmp 4 byte[rbx+10]) (mov @aux_write_file r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @uart edi) (mov @uart_transmit r11d) (call r11)
    (mov @character_result r11d) (jmp r11)))

(fn aux_write_file () (declare (naked) (link-name "aux_write_file"))
  (asm
    (mov 3 ecx) (mov @number_output r11d) (call r11)
    (mov @character_result r11d) (jmp r11)))

; only a character console has a hardware queue to discard.
(fn flush_input () (declare (naked) (link-name "flush_input"))
  (asm
    (xor eax eax) (mov @get_number r11d) (call r11)
    (cmp -1 eax) (mov @flush_call r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 byte[rbx+10]) (mov @flush_call r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 dword[@console_pos]) (mov 0 dword[@console_end])
    (mov 0 word[@bios_pending]) (mov 0 word[@kb_extra])
    (mov @drain_input r11d) (jmp r11)))

(fn drain_input () (declare (naked) (link-name "drain_input"))
  (asm
    (mov 0x3fd edx) (in dx al) (cmp 255 al) (mov @drain_keyboard r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 1 al) (mov @drain_keyboard r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x3f8 edx) (in dx al) (mov @drain_input r11d) (jmp r11)))

(fn drain_keyboard () (declare (naked) (link-name "drain_keyboard"))
  (asm
    (in 0x64 al) (test 1 al) (mov @flush_call r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (in 0x60 al) (mov @drain_keyboard r11d) (jmp r11)))

(fn flush_call () (declare (naked) (link-name "flush_call"))
  (asm
    (mov byte[r15] al)
    (cmp 1 al) (mov @read_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 al) (mov @direct_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 al) (mov @read_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al) (mov @read_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al) (mov @read_buffer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cpm_zero r11d) (jmp r11)))
