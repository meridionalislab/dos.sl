; Copyright (c) 2026 David Lucius Severus

; us edlin after ibm and microsoft's edlin, edlcmd1 and edlcmd2.
; text starts at c00000. c10000 holds a copy of the range or transfer file.
(static ed_begin u32 (declare (section ".data") (mutable) (used) (link-name "ed_begin")))
(static ed_end u32 (declare (section ".data") (mutable) (used) (link-name "ed_end")))
(static ed_current u32 (declare (section ".data") (mutable) (used) (link-name "ed_current")))
(static ed_entry u32 (declare (section ".data") (mutable) (used) (link-name "ed_entry")))
(static ed_parent u32 (declare (section ".data") (mutable) (used) (link-name "ed_parent")))
(static ed_pending u32 (declare (section ".data") (mutable) (used) (link-name "ed_pending")))
(static ed_op u32 (declare (section ".data") (mutable) (used) (link-name "ed_op")))
(static ed_line u32 (declare (section ".data") (mutable) (used) (link-name "ed_line")))
(static ed_query u32 (declare (section ".data") (mutable) (used) (link-name "ed_query")))
(static ed_block u32 (declare (section ".data") (mutable) (used) (link-name "ed_block")))
(static ed_total u32 (declare (section ".data") (mutable) (used) (link-name "ed_total")))
(static ed_stop u32 (declare (section ".data") (mutable) (used) (link-name "ed_stop")))
(static ed_start u32 (declare (section ".data") (mutable) (used) (link-name "ed_start")))
(static ed_width u32 (declare (section ".data") (mutable) (used) (link-name "ed_width")))
(static ed_size u32 (declare (section ".data") (mutable) (used) (link-name "ed_size")))
(static ed_offset u32 (declare (section ".data") (mutable) (used) (link-name "ed_offset")))
(static ed_source u32 (declare (section ".data") (mutable) (used) (link-name "ed_source")))
(static ed_after u32 (declare (section ".data") (mutable) (used) (link-name "ed_after")))
(static ed_dest u32 (declare (section ".data") (mutable) (used) (link-name "ed_dest")))
(static ed_answer u32 (declare (section ".data") (mutable) (used) (link-name "ed_answer")))
(static ed_record (Array u8 32) (declare (section ".data") (mutable) (used) (link-name "ed_record")))
(static ed_fields (Array u8 16) (declare (section ".data") (mutable) (used) (link-name "ed_fields")))
(static ed_command (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "ed_command")))
(static ed_input (Array u8 260) (declare (section ".data") (mutable) (used) (link-name "ed_input")))
(static ed_path (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "ed_path")))
(static ed_match (Array u8 128) (declare (section ".data") (mutable) (used) (link-name "ed_match")))
(static ed_replacement (Array u8 128) (declare (section ".data") (mutable) (used) (link-name "ed_replacement")))
(static ed_msg_ask (Str 8) (declare (used) (link-name "ed_msg_ask")) "O.K.? ")
(static ed_msg_denied (Str 24) (declare (used) (link-name "ed_msg_denied")) "Access denied  - ")
(static ed_msg_create (Str 32) (declare (used) (link-name "ed_msg_create")) "File Creation Error\r\n")
(static ed_msg_new (Str 16) (declare (used) (link-name "ed_msg_new")) "New file\r\n")
(static ed_msg_eof (Str 24) (declare (used) (link-name "ed_msg_eof")) "End of input file\r\n")
(static ed_msg_bad (Str 16) (declare (used) (link-name "ed_msg_bad")) "Entry error\r\n")
(static ed_msg_name (Str 32) (declare (used) (link-name "ed_msg_name")) "File name must be specified\r\n")
(static ed_msg_path (Str 32) (declare (used) (link-name "ed_msg_path")) "Invalid drive or file name\r\n")
(static ed_msg_bak (Str 48) (declare (used) (link-name "ed_msg_bak")) "Cannot edit .BAK file--rename file\r\n")
(static ed_msg_readonly (Str 24) (declare (used) (link-name "ed_msg_readonly")) "File is READ-ONLY\r\n")
(static ed_msg_full (Str 32) (declare (used) (link-name "ed_msg_full")) "Disk full. Edits lost.\r\n")
(static ed_msg_memory (Str 32) (declare (used) (link-name "ed_msg_memory")) "Insufficient memory\r\n")
(static ed_msg_no_dest (Str 48) (declare (used) (link-name "ed_msg_no_dest")) "Must specify destination line number\r\n")
(static ed_msg_long (Str 24) (declare (used) (link-name "ed_msg_long")) "Line too long\r\n")
(static ed_msg_miss (Str 16) (declare (used) (link-name "ed_msg_miss")) "Not found\r\n")
(static ed_msg_abort (Str 24) (declare (used) (link-name "ed_msg_abort")) "Abort edit (Y/N)? ")
(static ed_msg_option (Str 24) (declare (used) (link-name "ed_msg_option")) "Invalid parameter\r\n")

; preserve the original short name and parent across t and other file operations.

(fn edlin () (declare (naked) (link-name "edlin"))
  (asm
    (mov 255 byte[@errorlevel])
    (mov @ed_path edi) (mov 0 byte[rdi])
    (mov @ed_argument_next r11d) (jmp r11)))

(fn ed_argument_next () (declare (naked) (link-name "ed_argument_next"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (lodsb) (test al al)
    (mov @ed_parsed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @ed_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al)
    (mov @ed_argument_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @ed_argument_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 43 al)
    (mov @ed_argument_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@ed_path])
    (mov @ed_bad_option r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ed_path_copy r11d) (jmp r11)))

(fn ed_path_copy () (declare (naked) (link-name "ed_path_copy"))
  (asm
    (stosb) (lodsb)
    (mov @ed_argument_stop r11d) (call r11)
    (mov @ed_path_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[rdi]) (dec esi)
    (mov @ed_argument_next r11d) (jmp r11)))

(fn ed_argument_stop () (declare (naked) (link-name "ed_argument_stop"))
  (asm
    (test al al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 43 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al) (ret)))

(fn ed_option () (declare (naked) (link-name "ed_option"))
  (asm
    (lodsb)
    (mov @uppercase r11d) (call r11)
    (cmp 66 al)
    (mov @ed_bad_option r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi] al)
    (mov @ed_argument_stop r11d) (call r11)
    (mov @ed_argument_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_bad_option r11d) (jmp r11)))

(fn ed_parsed () (declare (naked) (link-name "ed_parsed"))
  (asm
    (cmp 0 byte[@ed_path])
    (mov @ed_msg_name eax)
    (mov @ed_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 word[@ed_path])
    (mov @ed_msg_create eax)
    (mov @ed_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_open r11d) (jmp r11)))

(fn ed_bad_option () (declare (naked) (link-name "ed_bad_option"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @ed_msg_option esi)
    (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

; TODO: stream larger files through edlin's w and a commands. write
; complete lines to the temporary file and refill the free buffer space.
(fn ed_open () (declare (naked) (link-name "ed_open"))
  (asm
    (mov @ed_path esi)
    (mov @single_name r11d) (call r11)
    (test eax eax)
    (mov @ed_msg_path eax)
    (mov @ed_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_record edi)
    (mov @save_name r11d) (call r11)
    (mov @ed_record edi)
    (mov dword[rdi+8] eax) (and 0xffffff eax)
    (cmp 0x4b4142 eax)
    (mov @ed_msg_bak eax)
    (mov @ed_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@parent_dir] eax) (mov eax dword[@ed_parent])
    (mov 0 dword[@ed_entry]) (mov 0xc00000 dword[@ed_begin])
    (mov 1 dword[@ed_current]) (mov 0 dword[@ed_width]) (mov 0 dword[@ed_size])
    (mov @lookup r11d) (call r11)
    (test eax eax))
  (asm
    (mov @ed_fresh r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_msg_create eax) (test 16 byte[r14+11])
    (mov @ed_failure r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ed_msg_readonly eax)
    (test 23 byte[r14+11])
    (mov @ed_failure r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp dword[@output_file] r14d)
    (mov @ed_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @ed_msg_readonly eax)
    (mov @ed_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 65532 dword[r14+28])
    (mov @ed_msg_memory esi))
  (asm
    (mov @ed_too_big r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov r14d dword[@ed_entry])
    (mov 0xc00000 edi)
    (mov @read_file r11d) (call r11)
    (mov edi ecx) (sub 0xc00000 ecx)
    (mov 26 byte[rdi]) (inc ecx)
    (mov 0xc00000 edi) (mov 26 al) (repne scasb) (dec edi)
    (cmp 0xc00000 edi)
    (mov @ed_partial r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 byte[rdi-1])
    (mov @ed_loaded r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_partial r11d) (jmp r11)))

(fn ed_partial () (declare (naked) (link-name "ed_partial"))
  (asm
    (mov 0x0a0d ax) (stosw)
    (mov @ed_loaded r11d) (jmp r11)))

(fn ed_loaded () (declare (naked) (link-name "ed_loaded"))
  (asm
    (mov edi dword[@ed_end]) (mov @ed_msg_eof esi)
    (mov @ed_status r11d) (jmp r11)))

(fn ed_fresh () (declare (naked) (link-name "ed_fresh"))
  (asm
    (mov 0xc00000 dword[@ed_end]) (mov @ed_msg_new esi)
    (mov @ed_status r11d) (jmp r11)))

(fn ed_too_big () (declare (naked) (link-name "ed_too_big"))
  (asm
    (mov @label_diagnostic r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

(fn ed_failure () (declare (naked) (link-name "ed_failure"))
  (asm
    (mov eax esi)
    (mov @message r11d) (jmp r11)))

; store under the backup name. only a successful store can exchange names.

(fn ed_save () (declare (naked) (link-name "ed_save"))
  (asm
    (mov @ed_record esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (mov dword[@ed_parent] eax) (mov eax dword[@parent_dir])
    (mov @name edi)
    (mov 0x4142 word[rdi+8]) (mov 75 byte[rdi+10])
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @ed_publish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@output_file] r14d)
    (mov @ed_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 23 byte[r14+11])
    (mov @ed_publish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_denied r11d) (jmp r11)))

(fn ed_denied () (declare (naked) (link-name "ed_denied"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @ed_msg_denied esi)
    (mov @write r11d) (call r11)
    (mov @show_name r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

(fn ed_publish () (declare (naked) (link-name "ed_publish"))
  (asm
    (mov dword[@ed_end] edi) (mov 26 al) (stosb) (sub 0xc00000 edi)
    (mov @ed_record r15d) (mov edi dword[r15+28])
    (mov r15d r10d)
    (mov @fat_stamp r11d) (call r11)
    (mov 0xc00000 ebp)
    (mov @store_file r11d) (call r11)
    (test eax eax)
    (mov @ed_full r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov @ed_record esi) (mov r13d edi) (mov 11 ecx) (rep movsb)
    (mov dword[@ed_entry] edi) (test edi edi)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x4142 word[rdi+8]) (mov 75 byte[rdi+10])
    (mov @filter_success r11d) (jmp r11)))

(fn ed_full () (declare (naked) (link-name "ed_full"))
  (asm
    (mov @ed_msg_full esi)
    (mov @message r11d) (jmp r11)))

; read from the shell stream or resume here through the keyboard dispatcher.

(fn ed_get () (declare (naked) (link-name "ed_get"))
  (asm
    (mov dword[@stream_pos] esi) (test esi esi)
    (mov @ed_wait r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov -1 eax) (cmp dword[@stream_end] esi)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx byte[rsi] eax) (inc dword[@stream_pos]) (ret)))

(fn ed_wait () (declare (naked) (link-name "ed_wait"))
  (asm
    (mov 10 byte[@filter_wait])
    (mov @poll r11d) (jmp r11)))

(fn ed_key () (declare (naked) (link-name "ed_key"))
  (asm
    (mov 0 byte[@filter_wait]) (movzx al eax)
    (cmp 10 al)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 13 al) (ret)))

(fn ed_character () (declare (naked) (link-name "ed_character"))
  (asm
    (cmp 32 al)
    (mov @putc r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 9 al)
    (mov @putc r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @putc r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @putc r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rax) (mov 94 al)
    (mov @putc r11d) (call r11)
    (pop rax) (add 64 al)
    (mov @putc r11d) (jmp r11)))

(fn ed_read () (declare (naked) (link-name "ed_read"))
  (asm
    (mov edi r12d) (lea [rdi+rcx] r13d)
    (mov @ed_read_byte r11d) (jmp r11)))

(fn ed_read_byte () (declare (naked) (link-name "ed_read_byte"))
  (asm
    (mov @ed_get r11d) (call r11)
    (test eax eax)
    (mov @ed_exhausted r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (cmp 3 al)
    (mov @ed_exhausted r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @ed_read_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @ed_enter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @ed_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 127 al)
    (mov @ed_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r13d edi)
    (mov @ed_bell r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (stosb)
    (mov @ed_character r11d) (call r11))
  (asm
    (mov @ed_read_byte r11d) (jmp r11)))

(fn ed_bell () (declare (naked) (link-name "ed_bell"))
  (asm
    (mov 7 al)
    (mov @putc r11d) (call r11)
    (mov @ed_read_byte r11d) (jmp r11)))

(fn ed_erase () (declare (naked) (link-name "ed_erase"))
  (asm
    (cmp r12d edi)
    (mov @ed_read_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec edi) (mov @erase_key esi)
    (mov @write r11d) (call r11)
    (mov @ed_read_byte r11d) (jmp r11)))

(fn ed_enter () (declare (naked) (link-name "ed_enter"))
  (asm
    (mov 0 byte[rdi])
    (mov @newline r11d) (call r11)
    (mov edi eax) (sub r12d eax) (ret)))

(fn ed_exhausted () (declare (naked) (link-name "ed_exhausted"))
  (asm
    (mov -1 eax) (ret)))

(fn ed_quit () (declare (naked) (link-name "ed_quit"))
  (asm
    (mov @ed_msg_abort esi)
    (mov @write r11d) (call r11)
    (mov @ed_get r11d) (call r11)
    (test eax eax)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (mov @uppercase r11d) (call r11)
    (cmp 89 al)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rax)
    (mov @newline r11d) (call r11)
    (pop rax) (cmp 78 al)
    (mov @ed_ask r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_quit r11d) (jmp r11)))

; locate the requested record in eax. return its address in edi and the
; actual line in ebx. a request past the last line returns the insertion point.

(fn ed_locate () (declare (naked) (link-name "ed_locate"))
  (asm
    (mov dword[@ed_begin] edi) (mov 1 ebx)
    (mov @ed_walk r11d) (jmp r11)))

(fn ed_walk () (declare (naked) (link-name "ed_walk"))
  (asm
    (cmp eax ebx)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp dword[@ed_end] edi)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (push rax)
    (mov @ed_next r11d) (call r11)
    (pop rax) (inc ebx)
    (mov @ed_walk r11d) (jmp r11)))

(fn ed_next () (declare (naked) (link-name "ed_next"))
  (asm
    (mov dword[@ed_end] ecx) (sub edi ecx)
    (mov 10 al) (repne scasb) (ret)))

; the command parser accepts four comma-separated addresses including
; dot, hash and offsets relative to the current line.

(fn ed_error () (declare (naked) (link-name "ed_error"))
  (asm
    (mov @ed_msg_bad esi)
    (mov @ed_status r11d) (jmp r11)))

(fn ed_status () (declare (naked) (link-name "ed_status"))
  (asm
    (mov @write r11d) (call r11)
    (mov @ed_ask r11d) (jmp r11)))

(fn ed_ask () (declare (naked) (link-name "ed_ask"))
  (asm
    (mov 42 al)
    (mov @putc r11d) (call r11)
    (mov @ed_command edi) (mov 127 ecx)
    (mov @ed_read r11d) (call r11)
    (test eax eax)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @ed_command esi)
    (mov @ed_parse r11d) (jmp r11)))

(fn ed_parse () (declare (naked) (link-name "ed_parse"))
  (asm
    (mov @ed_fields edi) (mov 4 ecx) (xor eax eax) (rep stosd)
    (mov @ed_fields r14d) (xor r15d r15d)
    (mov @ed_argument r11d) (jmp r11)))

(fn ed_argument () (declare (naked) (link-name "ed_argument"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (movzx byte[rsi] eax) (xor edx edx) (xor ebp ebp)
    (cmp 35 al)
    (mov @ed_hash r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 al)
    (mov @ed_dot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 43 al)
    (mov @ed_relative r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 45 al)
    (mov @ed_relative r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_digits r11d) (jmp r11)))

(fn ed_hash () (declare (naked) (link-name "ed_hash"))
  (asm
    (mov 65536 eax)
    (mov @ed_locate r11d) (call r11)
    (mov ebx edx)
    (mov @ed_symbolic r11d) (jmp r11)))

(fn ed_dot () (declare (naked) (link-name "ed_dot"))
  (asm
    (mov dword[@ed_current] edx)
    (mov @ed_symbolic r11d) (jmp r11)))

(fn ed_symbolic () (declare (naked) (link-name "ed_symbolic"))
  (asm
    (cmp 3 r15d)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi)
    (mov @ed_field r11d) (jmp r11)))

(fn ed_relative () (declare (naked) (link-name "ed_relative"))
  (asm
    (cmp 3 r15d)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax ebp) (inc esi)
    (mov @skip_spaces r11d) (call r11)
    (mov @ed_digits r11d) (jmp r11)))

(fn ed_digits () (declare (naked) (link-name "ed_digits"))
  (asm
    (mov esi edi)
    (mov @ed_digit r11d) (jmp r11)))

(fn ed_digit () (declare (naked) (link-name "ed_digit"))
  (asm
    (movzx byte[rsi] eax) (sub 48 eax) (cmp 9 eax)
    (mov @ed_number r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 6553 edx)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (imul 10 edx edx) (add eax edx) (inc esi)
    (mov @ed_digit r11d) (jmp r11)))

(fn ed_number () (declare (naked) (link-name "ed_number"))
  (asm
    (cmp edi esi)
    (mov @ed_adjust r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test edx edx)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_adjust r11d) (jmp r11)))

(fn ed_adjust () (declare (naked) (link-name "ed_adjust"))
  (asm
    (test ebp ebp)
    (mov @ed_field r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@ed_current] eax) (cmp 45 ebp)
    (mov @ed_backward r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add eax edx) (and 65535 edx)
    (mov @ed_field r11d) (jmp r11)))

(fn ed_backward () (declare (naked) (link-name "ed_backward"))
  (asm
    (mov 1 ecx) (sub edx eax) (cmovbe ecx eax) (mov eax edx)
    (mov @ed_field r11d) (jmp r11)))

(fn ed_field () (declare (naked) (link-name "ed_field"))
  (asm
    (mov edx dword[r14+r15*4]) (inc r15d)
    (mov @skip_spaces r11d) (call r11)
    (lodsb) (cmp 44 al)
    (mov @ed_dispatch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 4 r15d)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @ed_argument r11d) (jmp r11)))

(fn ed_dispatch () (declare (naked) (link-name "ed_dispatch"))
  (asm
    (mov 0 dword[@ed_query]) (cmp 63 al)
    (mov @ed_action r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 dword[@ed_query])
    (mov @skip_spaces r11d) (call r11)
    (lodsb)
    (mov @ed_action r11d) (jmp r11)))

(fn ed_action () (declare (naked) (link-name "ed_action"))
  (asm
    (mov @uppercase r11d) (call r11)
    (movzx al eax) (mov eax dword[@ed_op])
    (mov esi dword[@ed_pending])
    (mov dword[r14] ebp) (mov dword[r14+4] edx)
    (test edx edx)
    (mov @ed_operation r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp ebp edx)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @ed_operation r11d) (jmp r11)))

(fn ed_operation () (declare (naked) (link-name "ed_operation"))
  (asm
    (cmp 67 al)
    (mov @ed_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 77 al)
    (mov @ed_move r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 r15d)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 76 al)
    (mov @ed_list r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 80 al)
    (mov @ed_list r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 68 al)
    (mov @ed_delete r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 82 al)
    (mov @ed_search r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 83 al)
    (mov @ed_search r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 r15d))
  (asm
    (mov @ed_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 73 al)
    (mov @ed_insert r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 al)
    (mov @ed_edit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al)
    (mov @ed_edit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 87 al)
    (mov @ed_write r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 65 al)
    (mov @ed_append r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 84 al)
    (mov @ed_transfer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ebp ebp)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 69 al))
  (asm
    (mov @ed_save r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 81 al)
    (mov @ed_quit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_error r11d) (jmp r11)))

(fn ed_again () (declare (naked) (link-name "ed_again"))
  (asm
    (mov dword[@ed_pending] esi)
    (mov @skip_spaces r11d) (call r11)
    (cmp 59 byte[rsi])
    (mov @ed_delimiter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 byte[rsi])
    (mov @ed_follow r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ed_delimiter r11d) (jmp r11)))

(fn ed_delimiter () (declare (naked) (link-name "ed_delimiter"))
  (asm
    (inc esi)
    (mov @ed_follow r11d) (jmp r11)))

(fn ed_follow () (declare (naked) (link-name "ed_follow"))
  (asm
    (cmp 0 byte[rsi])
    (mov @ed_parse r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ed_ask r11d) (jmp r11)))

(fn ed_append () (declare (naked) (link-name "ed_append"))
  (asm
    (mov @ed_msg_eof esi)
    (mov @write r11d) (call r11)
    (mov @ed_again r11d) (jmp r11)))

(fn ed_write () (declare (naked) (link-name "ed_write"))
  (asm
    (test ebp ebp)
    (mov @ed_again r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rbp+1] eax)
    (mov @ed_locate r11d) (call r11)
    (mov edi dword[@ed_begin]) (mov 1 dword[@ed_current])
    (mov @ed_again r11d) (jmp r11)))

; format each record with an eight-column number and current-line indicator.

(fn ed_label () (declare (naked) (link-name "ed_label"))
  (asm
    (mov dword[@ed_line] eax) (mov 8 ecx) (mov 10 edi) (push rcx)
    (mov @ed_divide r11d) (jmp r11)))

(fn ed_divide () (declare (naked) (link-name "ed_divide"))
  (asm
    (xor edx edx) (div edi) (add 48 edx) (push rdx) (dec ecx)
    (test eax eax)
    (mov @ed_divide r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ed_pad r11d) (jmp r11)))

(fn ed_pad () (declare (naked) (link-name "ed_pad"))
  (asm
    (mov 32 al)
    (mov @putc r11d) (call r11)
    (dec ecx)
    (mov @ed_pad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ed_print r11d) (jmp r11)))

(fn ed_print () (declare (naked) (link-name "ed_print"))
  (asm
    (pop rax) (cmp 8 al)
    (mov @ed_marker r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (mov @ed_print r11d) (jmp r11)))

(fn ed_marker () (declare (naked) (link-name "ed_marker"))
  (asm
    (mov 58 al)
    (mov @putc r11d) (call r11)
    (mov dword[@ed_line] ecx) (mov 32 eax) (mov 42 edx) (cmp dword[@ed_current] ecx) (cmove edx eax)
    (mov @putc r11d) (jmp r11)))

(fn ed_display () (declare (naked) (link-name "ed_display"))
  (asm
    (mov @ed_label r11d) (call r11)
    (mov dword[@ed_start] esi)
    (mov @ed_show r11d) (jmp r11)))

(fn ed_show () (declare (naked) (link-name "ed_show"))
  (asm
    (cmp dword[@ed_stop] esi)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb)
    (mov @ed_character r11d) (call r11)
    (mov @ed_show r11d) (jmp r11)))

(fn ed_list () (declare (naked) (link-name "ed_list"))
  (asm
    (test ebp ebp)
    (mov @ed_list_begin r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@ed_current] ebp) (cmp 80 dword[@ed_op])
    (mov @ed_page r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 eax) (sub 11 ebp) (cmovbe eax ebp)
    (mov @ed_list_begin r11d) (jmp r11)))

(fn ed_page () (declare (naked) (link-name "ed_page"))
  (asm
    (cmp 1 ebp)
    (mov @ed_list_begin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc ebp)
    (mov @ed_list_begin r11d) (jmp r11)))

(fn ed_list_begin () (declare (naked) (link-name "ed_list_begin"))
  (asm
    (mov ebp dword[@ed_line])
    (lea [rbp+22] eax) (test edx edx) (cmove eax edx)
    (mov edx dword[@ed_after])
    (mov ebp eax)
    (mov @ed_locate r11d) (call r11)
    (mov edi dword[@ed_start])
    (cmp dword[@ed_end] edi)
    (mov @ed_again r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 80 dword[@ed_op])
    (mov @ed_listing r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@ed_after] eax) (inc eax)
    (mov @ed_locate r11d) (call r11)
    (dec ebx) (mov ebx dword[@ed_current])
    (mov @ed_listing r11d) (jmp r11)))

(fn ed_listing () (declare (naked) (link-name "ed_listing"))
  (asm
    (mov dword[@ed_line] eax) (cmp dword[@ed_after] eax)
    (mov @ed_again r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[@ed_start] edi) (cmp dword[@ed_end] edi)
    (mov @ed_again r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @ed_next r11d) (call r11)
    (mov edi dword[@ed_stop])
    (mov @ed_display r11d) (call r11)
    (mov dword[@ed_stop] eax) (mov eax dword[@ed_start])
    (inc dword[@ed_line])
    (mov @ed_listing r11d) (jmp r11)))

; a splice replaces [edi, edx) with ecx bytes from esi. stage the suffix
; at c20000 to avoid overlap when an insertion shifts it to the right.

(fn ed_splice () (declare (naked) (link-name "ed_splice"))
  (asm
    (cmp dword[@ed_begin] edi)
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp edi edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[@ed_end] edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[@ed_end] eax) (sub edx eax)
    (lea [rdi+rcx] ebx) (add eax ebx)
    (cmp 0xc0fffe ebx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ebx dword[@ed_end])
    (push rdi) (push rsi) (push rcx)
    (mov edx esi) (mov 0xc20000 edi) (mov eax ecx) (rep movsb)
    (pop rcx) (pop rsi) (pop rdi) (rep movsb)
    (mov 0xc20000 esi) (mov eax ecx) (rep movsb)
    (mov @success r11d) (jmp r11)))

(fn ed_overflow () (declare (naked) (link-name "ed_overflow"))
  (asm
    (mov @ed_msg_memory esi)
    (mov @label_diagnostic r11d) (call r11)
    (mov @ed_ask r11d) (jmp r11)))

(fn ed_delete () (declare (naked) (link-name "ed_delete"))
  (asm
    (mov dword[@ed_current] eax) (test ebp ebp) (cmove eax ebp)
    (test edx edx) (cmove ebp edx)
    (cmp ebp edx)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov ebp eax)
    (mov @ed_locate r11d) (call r11)
    (cmp dword[@ed_end] edi)
    (mov @ed_again r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov ebx dword[@ed_current]) (mov edi dword[@ed_start])
    (lea [rdx+1] eax)
    (mov @ed_locate r11d) (call r11)
    (mov edi edx) (mov dword[@ed_start] edi) (xor ecx ecx)
    (mov @ed_splice r11d) (call r11)
    (mov @ed_again r11d) (jmp r11)))

; edit an existing record, or insert records until an initial ctrl-z.

(fn ed_edit () (declare (naked) (link-name "ed_edit"))
  (asm
    (mov dword[@ed_current] eax) (inc eax) (test ebp ebp) (cmovne ebp eax)
    (mov @ed_locate r11d) (call r11)
    (mov ebx dword[@ed_current]) (mov ebx dword[@ed_line]) (mov edi dword[@ed_start])
    (cmp dword[@ed_end] edi)
    (mov @ed_edit_done r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @ed_next r11d) (call r11)
    (mov edi dword[@ed_stop])
    (mov @ed_display r11d) (call r11)
    (mov @ed_line_input r11d) (jmp r11)))

(fn ed_insert () (declare (naked) (link-name "ed_insert"))
  (asm
    (mov dword[@ed_current] eax) (test ebp ebp) (cmovne ebp eax)
    (mov @ed_locate r11d) (call r11)
    (mov ebx dword[@ed_current]) (mov ebx dword[@ed_line]) (mov edi dword[@ed_start])
    (mov @ed_line_input r11d) (jmp r11)))

(fn ed_line_input () (declare (naked) (link-name "ed_line_input"))
  (asm
    (mov @ed_label r11d) (call r11)
    (mov @ed_input edi) (mov 254 ecx)
    (mov @ed_read r11d) (call r11)
    (test eax eax)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov dword[@ed_start] edi) (mov dword[@ed_stop] edx) (mov @ed_input esi)
    (cmp 73 dword[@ed_op])
    (mov @ed_insert_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax)
    (mov @ed_edit_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_change r11d) (jmp r11)))

(fn ed_insert_line () (declare (naked) (link-name "ed_insert_line"))
  (asm
    (cmp 26 byte[rsi])
    (mov @ed_again r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi edx)
    (mov @ed_change r11d) (jmp r11)))

(fn ed_change () (declare (naked) (link-name "ed_change"))
  (asm
    (push rdi) (push rdx)
    (mov eax ecx)
    (mov @ed_unquote r11d) (call r11)
    (mov 0x0a0d word[rdi]) (add 2 ecx)
    (pop rdx) (pop rdi)
    (mov @ed_input esi)
    (add ecx dword[@ed_start])
    (mov @ed_splice r11d) (call r11)
    (test eax eax)
    (mov @ed_overflow r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 73 dword[@ed_op])
    (mov @ed_edit_done r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc dword[@ed_line]) (inc dword[@ed_current])
    (mov @ed_line_input r11d) (jmp r11)))

(fn ed_edit_done () (declare (naked) (link-name "ed_edit_done"))
  (asm
    (cmp 59 dword[@ed_op])
    (mov @ed_again r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_ask r11d) (jmp r11)))

; c and m use the original line numbers for all three positions. capture
; the entire range before changing the text or relocating the destination.

(fn ed_move () (declare (naked) (link-name "ed_move"))
  (asm
    (cmp 3 r15d)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ed_copy r11d) (jmp r11)))

(fn ed_copy () (declare (naked) (link-name "ed_copy"))
  (asm
    (cmp 3 r15d)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[r14+8] eax) (test eax eax)
    (mov @ed_missing_dest r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax dword[@ed_dest])
    (mov dword[@ed_current] ecx) (test ebp ebp) (cmove ecx ebp)
    (test edx edx) (cmove ecx edx)
    (cmp ebp edx)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp ebp eax)
    (mov @ed_range r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp edx eax)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 77 dword[@ed_op])
    (mov @ed_range r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (sub edx eax) (add ebp eax) (dec eax) (mov eax dword[@ed_dest])
    (mov @ed_range r11d) (jmp r11)))

(fn ed_missing_dest () (declare (naked) (link-name "ed_missing_dest"))
  (asm
    (mov @ed_msg_no_dest esi)
    (mov @ed_status r11d) (jmp r11)))

(fn ed_range () (declare (naked) (link-name "ed_range"))
  (asm
    (mov ebp eax)
    (mov @ed_locate r11d) (call r11)
    (mov edi dword[@ed_source])
    (mov edx eax)
    (mov @ed_locate r11d) (call r11)
    (cmp dword[@ed_end] edi)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @ed_next r11d) (call r11)
    (mov edi dword[@ed_after]) (sub dword[@ed_source] edi)
    (mov edi dword[@ed_block])
    (mov dword[r14+12] ebx) (mov 1 ecx) (test ebx ebx) (cmove ecx ebx)
    (mov edi eax) (imul ebx eax) (mov eax dword[@ed_total])
    (mov 0xc0fffe edx) (sub dword[@ed_end] edx) (cmp edx eax)
    (mov @ed_overflow r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0xc10000 edi)
    (mov @ed_repeat r11d) (jmp r11)))

(fn ed_repeat () (declare (naked) (link-name "ed_repeat"))
  (asm
    (mov dword[@ed_source] esi) (mov dword[@ed_block] ecx) (rep movsb)
    (dec ebx)
    (mov @ed_repeat r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 77 dword[@ed_op])
    (mov @ed_paste r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@ed_source] edi) (mov dword[@ed_after] edx) (xor ecx ecx)
    (mov @ed_splice r11d) (call r11)
    (mov @ed_paste r11d) (jmp r11)))

(fn ed_paste () (declare (naked) (link-name "ed_paste"))
  (asm
    (mov dword[@ed_dest] eax) (mov eax dword[@ed_current])
    (mov @ed_locate r11d) (call r11)
    (mov edi edx) (mov 0xc10000 esi) (mov dword[@ed_total] ecx)
    (mov @ed_splice r11d) (call r11)
    (test eax eax)
    (mov @ed_overflow r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_again r11d) (jmp r11)))

(fn ed_transfer () (declare (naked) (link-name "ed_transfer"))
  (asm
    (mov dword[@ed_current] eax) (test ebp ebp) (cmovne ebp eax)
    (mov @ed_locate r11d) (call r11)
    (mov edi dword[@ed_start]) (mov ebx dword[@ed_line])
    (mov @skip_spaces r11d) (call r11)
    (mov @ed_input edi)
    (mov @ed_transfer_name r11d) (jmp r11)))

(fn ed_transfer_name () (declare (naked) (link-name "ed_transfer_name"))
  (asm
    (lodsb) (cmp 32 al)
    (mov @ed_transfer_end r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 59 al)
    (mov @ed_transfer_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb)
    (mov @ed_transfer_name r11d) (jmp r11)))

(fn ed_transfer_end () (declare (naked) (link-name "ed_transfer_end"))
  (asm
    (mov 0 byte[rdi]) (dec esi) (mov esi dword[@ed_pending])
    (mov @ed_input esi)
    (mov @source_file r11d) (call r11)
    (test eax eax)
    (mov @ed_no_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 65534 dword[r14+28])
    (mov @ed_overflow r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0xc10000 edi)
    (mov @read_file r11d) (call r11)
    (mov edi ecx) (sub 0xc10000 ecx)
    (mov @ed_again r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 byte[rdi-1])
    (mov @ed_merge r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec ecx)
    (mov @ed_merge r11d) (jmp r11)))

(fn ed_merge () (declare (naked) (link-name "ed_merge"))
  (asm
    (mov 0xc10000 esi) (mov dword[@ed_start] edi) (mov edi edx)
    (mov @ed_splice r11d) (call r11)
    (test eax eax)
    (mov @ed_overflow r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@ed_line] eax) (mov eax dword[@ed_current])
    (mov @ed_again r11d) (jmp r11)))

(fn ed_no_file () (declare (naked) (link-name "ed_no_file"))
  (asm
    (mov @missing esi)
    (mov @label_diagnostic r11d) (call r11)
    (mov @ed_ask r11d) (jmp r11)))

; unquote in place. the byte count remains explicit even when ctrl-v
; followed by @ produces a nul in the line.

(fn ed_unquote () (declare (naked) (link-name "ed_unquote"))
  (asm
    (mov esi edi) (mov esi ebp)
    (mov @ed_plain r11d) (jmp r11)))

(fn ed_plain () (declare (naked) (link-name "ed_plain"))
  (asm
    (test ecx ecx)
    (mov @ed_compacted r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (dec ecx) (cmp 22 al)
    (mov @ed_literal r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @ed_compacted r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (dec ecx) (cmp 64 al)
    (mov @ed_literal r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 95 al)
    (mov @ed_literal r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (and 31 al)
    (mov @ed_literal r11d) (jmp r11)))

(fn ed_literal () (declare (naked) (link-name "ed_literal"))
  (asm
    (stosb)
    (mov @ed_plain r11d) (jmp r11)))

(fn ed_compacted () (declare (naked) (link-name "ed_compacted"))
  (asm
    (mov edi ecx) (sub ebp ecx) (ret)))

; s and r take literal, case-sensitive text. use ctrl-z to separate
; the two operands. advance past the replacement before searching again.

(fn ed_search () (declare (naked) (link-name "ed_search"))
  (asm
    (mov dword[@ed_current] eax) (inc eax) (test ebp ebp) (cmovne ebp eax)
    (mov eax dword[@ed_line])
    (mov 65535 ecx) (test edx edx) (cmove ecx edx)
    (mov edx dword[@ed_after])
    (mov @ed_locate r11d) (call r11)
    (mov edi dword[@ed_start]) (mov edi dword[@ed_offset])
    (mov 0 dword[@ed_answer])
    (mov @ed_match edi) (mov esi ebp)
    (mov @ed_pattern r11d) (jmp r11)))

(fn ed_pattern () (declare (naked) (link-name "ed_pattern"))
  (asm
    (lodsb) (test al al)
    (mov @ed_split r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 al)
    (mov @ed_split r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb)
    (mov @ed_pattern r11d) (jmp r11)))

(fn ed_split () (declare (naked) (link-name "ed_split"))
  (asm
    (mov esi ecx) (sub ebp ecx) (dec ecx)
    (mov @ed_previous r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rax) (push rsi) (mov @ed_match esi)
    (mov @ed_unquote r11d) (call r11)
    (pop rsi) (pop rax)
    (mov ecx dword[@ed_width])
    (mov @ed_previous r11d) (jmp r11)))

(fn ed_previous () (declare (naked) (link-name "ed_previous"))
  (asm
    (cmp 26 al)
    (mov @ed_operands r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 82 dword[@ed_op])
    (mov @ed_operands r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ed_replacement edi) (mov esi ebp)
    (mov @ed_replacement_byte r11d) (jmp r11)))

(fn ed_replacement_byte () (declare (naked) (link-name "ed_replacement_byte"))
  (asm
    (lodsb) (test al al)
    (mov @ed_replacement_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 al)
    (mov @ed_replacement_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb)
    (mov @ed_replacement_byte r11d) (jmp r11)))

(fn ed_replacement_end () (declare (naked) (link-name "ed_replacement_end"))
  (asm
    (mov esi ecx) (sub ebp ecx) (dec ecx)
    (push rsi) (mov @ed_replacement esi)
    (mov @ed_unquote r11d) (call r11)
    (pop rsi) (mov ecx dword[@ed_size])
    (mov @ed_operands r11d) (jmp r11)))

(fn ed_operands () (declare (naked) (link-name "ed_operands"))
  (asm
    (dec esi) (mov esi dword[@ed_pending])
    (cmp 0 dword[@ed_width])
    (mov @ed_exhausted_search r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@ed_line] eax) (cmp dword[@ed_after] eax)
    (mov @ed_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @ed_search_line r11d) (jmp r11)))

(fn ed_search_line () (declare (naked) (link-name "ed_search_line"))
  (asm
    (mov dword[@ed_start] edi) (cmp dword[@ed_end] edi)
    (mov @ed_exhausted_search r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[@ed_line] eax) (cmp dword[@ed_after] eax)
    (mov @ed_exhausted_search r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @ed_next r11d) (call r11)
    (mov edi dword[@ed_stop])
    (mov @ed_compare r11d) (jmp r11)))

(fn ed_compare () (declare (naked) (link-name "ed_compare"))
  (asm
    (mov dword[@ed_offset] edi) (mov dword[@ed_width] ecx)
    (lea [rdi+rcx] eax) (cmp dword[@ed_stop] eax)
    (mov @ed_next_line r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @ed_match esi) (repe cmpsb)
    (mov @ed_matched r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc dword[@ed_offset])
    (mov @ed_compare r11d) (jmp r11)))

(fn ed_next_line () (declare (naked) (link-name "ed_next_line"))
  (asm
    (mov dword[@ed_stop] eax) (mov eax dword[@ed_start]) (mov eax dword[@ed_offset]) (inc dword[@ed_line])
    (mov @ed_search_line r11d) (jmp r11)))

(fn ed_exhausted_search () (declare (naked) (link-name "ed_exhausted_search"))
  (asm
    (cmp 0 dword[@ed_answer])
    (mov @ed_again r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ed_msg_miss esi)
    (mov @write r11d) (call r11)
    (mov @ed_again r11d) (jmp r11)))

(fn ed_matched () (declare (naked) (link-name "ed_matched"))
  (asm
    (cmp 83 dword[@ed_op])
    (mov @ed_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@ed_size] ecx) (mov dword[@ed_stop] edx) (add ecx edx) (sub dword[@ed_width] edx)
    (sub dword[@ed_start] edx) (cmp 256 edx)
    (mov @ed_too_long r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 1 dword[@ed_answer])
    (mov @ed_label r11d) (call r11)
    (mov dword[@ed_start] esi) (mov dword[@ed_offset] ecx) (sub esi ecx)
    (mov @ed_emit r11d) (call r11)
    (mov @ed_replacement esi) (mov dword[@ed_size] ecx)
    (mov @ed_emit r11d) (call r11)
    (mov dword[@ed_offset] esi) (add dword[@ed_width] esi) (mov dword[@ed_stop] ecx) (sub esi ecx)
    (mov @ed_emit r11d) (call r11))
  (asm
    (mov @ed_confirm r11d) (call r11)
    (test eax eax)
    (mov @ed_reject r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@ed_size] ecx) (mov dword[@ed_offset] edi) (mov @ed_replacement esi)
    (mov dword[@ed_width] edx) (add edi edx)
    (add ecx dword[@ed_offset]) (add ecx dword[@ed_stop])
    (mov dword[@ed_width] eax) (sub eax dword[@ed_stop])
    (mov @ed_splice r11d) (call r11)
    (test eax eax)
    (mov @ed_overflow r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@ed_line] eax) (mov eax dword[@ed_current])
    (mov @ed_compare r11d) (jmp r11)))

(fn ed_reject () (declare (naked) (link-name "ed_reject"))
  (asm
    (inc dword[@ed_offset])
    (mov @ed_compare r11d) (jmp r11)))

(fn ed_emit () (declare (naked) (link-name "ed_emit"))
  (asm
    (test ecx ecx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb)
    (mov @putc r11d) (call r11)
    (dec ecx)
    (mov @ed_emit r11d) (jmp r11)))

(fn ed_too_long () (declare (naked) (link-name "ed_too_long"))
  (asm
    (mov @ed_msg_long esi)
    (mov @ed_status r11d) (jmp r11)))

(fn ed_found () (declare (naked) (link-name "ed_found"))
  (asm
    (mov @ed_display r11d) (call r11)
    (mov @ed_confirm r11d) (call r11)
    (test eax eax)
    (mov @ed_next_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@ed_line] eax) (mov eax dword[@ed_current])
    (mov @ed_again r11d) (jmp r11)))

; confirm every displayed candidate separately when ? precedes s or r.

(fn ed_confirm () (declare (naked) (link-name "ed_confirm"))
  (asm
    (cmp 0 dword[@ed_query])
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_msg_ask esi)
    (mov @write r11d) (call r11)
    (mov @ed_get r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (mov @uppercase r11d) (call r11)
    (push rax)
    (mov @newline r11d) (call r11)
    (pop rax) (cmp 13 al)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 89 al)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 78 al)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ed_confirm r11d) (jmp r11)))
