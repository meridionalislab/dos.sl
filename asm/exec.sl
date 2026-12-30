; Copyright (c) 2026 David Lucius Severus

(static exec_denied (Str 24) (declare (used) (link-name "exec_denied")) "Access denied \r\n")
; search in dos order and require an executable suffix for explicit names
(static bad_image (Str 32) (declare (used) (link-name "bad_image")) "Invalid program format\r\n")
(static batch_pos u32 (declare (section ".data") (mutable) (used) (link-name "batch_pos")))
(static batch_end u32 (declare (section ".data") (mutable) (used) (link-name "batch_end")))

; explicit paths suppress the search through the environment
(static cmd_start u32 (declare (section ".data") (mutable) (used) (link-name "cmd_start")))
(static path_cursor u32 (declare (section ".data") (mutable) (used) (link-name "path_cursor")))
(static candidate (Array u8 144) (declare (section ".data") (mutable) (used) (link-name "candidate")))

(fn external () (declare (naked) (link-name "external"))
  (asm
    (mov dword[@cmd_start] esi)
    (xor r12d r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @bad_command r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi ebp) (mov 0 dword[@path_cursor])
    (mov dword[@cmd_start] esi)
    (mov @check_explicit r11d) (jmp r11)))

(fn check_explicit () (declare (naked) (link-name "check_explicit"))
  (asm
    (lodsb) (cmp 32 al)
    (mov @path_search r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @try_program r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al)
    (mov @try_program r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 al)
    (mov @try_program r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @check_explicit r11d) (jmp r11)))

(fn path_search () (declare (naked) (link-name "path_search"))
  (asm
    (mov @find_path r11d) (call r11)
    (mov eax dword[@path_cursor])
    (mov @try_program r11d) (jmp r11)))

(fn next_path () (declare (naked) (link-name "next_path"))
  (asm
    (mov dword[@path_cursor] esi) (test esi esi)
    (mov @bad_command r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi])
    (mov @bad_command r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @candidate edi)
    (mov @path_item r11d) (jmp r11)))

(fn path_item () (declare (naked) (link-name "path_item"))
  (asm
    (lodsb) (cmp 59 al)
    (mov @path_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test al al)
    (mov @path_last r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb)
    (mov @path_item r11d) (jmp r11)))

(fn path_last () (declare (naked) (link-name "path_last"))
  (asm
    (dec esi)
    (mov @path_suffix r11d) (jmp r11)))

(fn path_suffix () (declare (naked) (link-name "path_suffix"))
  (asm
    (mov esi dword[@path_cursor])
    (cmp @candidate edi)
    (mov @next_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 al) (stosb)
    (mov dword[@cmd_start] esi)
    (mov @program_token r11d) (jmp r11)))

(fn program_token () (declare (naked) (link-name "program_token"))
  (asm
    (mov edi edx) (sub @candidate edx) (cmp 127 edx)
    (mov @next_path r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lodsb) (cmp 32 al)
    (mov @program_path r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (stosb)
    (mov @program_token r11d) (jmp r11)))

(fn program_path () (declare (naked) (link-name "program_path"))
  (asm
    (mov 0 byte[rdi]) (mov @candidate esi)
    (mov @single_name r11d) (call r11)
    (test eax eax)
    (mov @next_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @try_program r11d) (jmp r11)))

(fn try_program () (declare (naked) (link-name "try_program"))
  (asm
    (mov @name ebx)
    (cmp 32 byte[rbx+8])
    (mov @explicit_ext r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x4d4f43 dword[rbx+8])
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @exec_found r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x455845 dword[rbx+8])
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @exec_found r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x544142 dword[rbx+8])
    (mov @explicit_ext r11d) (jmp r11)))

(fn explicit_ext () (declare (naked) (link-name "explicit_ext"))
  (asm
    (mov @name eax) (mov dword[rax+8] eax) (and 0xffffff eax)
    (cmp 0x4d4f43 eax) (mov @exec_lookup r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x455845 eax) (mov @exec_lookup r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x544142 eax) (mov @bad_command r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @exec_lookup r11d) (jmp r11)))

(fn exec_lookup () (declare (naked) (link-name "exec_lookup"))
  (asm
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @next_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @exec_found r11d) (jmp r11)))

(fn exec_found () (declare (naked) (link-name "exec_found"))
  (asm
    (cmp 0 byte[@resolving]) (mov @stage_open r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[r14+11])
    (mov @exec_directory r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] r15d)
    ; bat still uses the fixed frame input. mz headers and bodies
    ; use the four mib file staging area, outside all saved frames.
    (cmp 0x400000 r15d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[r14+8] eax) (and 0xffffff eax) (cmp 0x544142 eax)
    (mov @stage_program r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 65535 r15d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0x410000 edi)
    (mov @read_file r11d) (call r11)
    (mov @start_batch r11d) (jmp r11)))

(fn stage_program () (declare (naked) (link-name "stage_program"))
  (asm
    (mov 0 byte[@exec_mode])
    (mov 0xc00000 edi) (mov @read_file r11d) (call r11)
    (mov dword[r14+8] eax) (and 0xffffff eax)
    (test r15d r15d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x455845 eax)
    (mov @load_program r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4d4f43 eax)
    (mov @load_program r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bad_command r11d) (jmp r11)))

(fn format_error () (declare (naked) (link-name "format_error"))
  (asm
    (cmp 0 byte[@db_active])
    (mov @db_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[@errorlevel])
    (mov @bad_image esi)
    (mov @message r11d) (jmp r11)))

; copy the checked file at r14 into the destination at edi
(fn read_file () (declare (naked) (link-name "read_file"))
  (asm
    (mov dword[r14+28] r9d)
    (movzx word[r14+26] r8d)
    (mov @read_block r11d) (jmp r11)))

(fn read_block () (declare (naked) (link-name "read_block"))
  (asm
    (test r9d r9d)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r8d eax)
    (mov @cluster_address r11d) (call r11)
    (mov dword[@unit] ecx) (cmp ecx r9d) (cmovb r9d ecx) (sub ecx r9d)
    (mov @smart_window r11d) (call r11)
    (mov eax esi) (rep movsb)
    (mov r8d eax)
    (mov @fat_read r11d) (call r11)
    (mov eax r8d)
    (mov @read_block r11d) (jmp r11)))

; segment bases for the shell, inherited environment, top-level psp and
; conventional memory ceiling. mem reads the same layout as the loader.
(static guest_layout (Array u16 4) (declare (used) (link-name "guest_layout"))
  (arr (0x0e00 0x0f00 0x1000 0xa000)))

; guest addresses wrap at the end of one private megabyte
(fn load_program () (declare (naked) (link-name "load_program"))
  (asm
    (mov dword[@arena_top] eax) (cmp 0 byte[@resident_active])
    (cmovne dword[@transient_end] eax) (mov eax dword[@transient_end])
    (sub dword[@transient_base] eax) (cmp 272 eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 65536 edx) (cmp edx eax) (cmova edx eax) (sub 2 eax)
    (mov ax word[@task_stack]) (mov r15d eax)
    (mov @inspect_image r11d) (call r11)
    (mov dword[@transient_end] edx) (sub dword[@transient_base] edx) (cmp edx eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @ems_detach r11d) (call r11)
    (mov @reset_guest r11d) (call r11)
    (mov @ems_attach r11d) (call r11)
    (mov @kb_mirror r11d) (call r11)
    ; old vectors are callable by chained guest interrupt handlers.
    (mov 0x05000111 dword[0x600044])
    (mov 0x05000112 dword[0x600048])
    (mov 0x0500011a dword[0x600068])
    (mov 0x05000121 dword[0x600084])
    (mov 0x05000128 dword[0x6000a0])
    (mov 0x05000129 dword[0x6000a4])
    (mov 0x0500012f dword[0x6000bc])
    (mov @resident_restore r11d) (call r11)
    (mov @guest_layout esi) (mov dword[@transient_base] edi)
    (mov edi eax) (sub 0x600000 eax) (shr 4 eax) (mov dword[@transient_end] edx) (sub 0x600000 edx) (shr 4 edx)
    (mov dx word[rdi+2])
    (mov dword[@transient_end] ecx) (cmp dword[@arena_top] ecx)
    (mov 77 ecx) (mov 90 ebx) (cmove ebx ecx)
    (sub ax dx) (mov cl byte[rdi-16]) (mov ax word[rdi-15]) (mov dx word[rdi-13])
    (mov eax ecx) (shl 16 ecx) (or 128 ecx) (mov ecx dword[@dta]) (mov 0 word[@last_error])
    (mov 0 dword[@last_detail]) (mov 0 dword[@last_pointer])
    (mov ax word[@psp])
    (mov edi dword[@task_base]) (lea [rdi+256] edx) (mov edx dword[@task_floor])
    (mov 0 dword[@task_depth]) (mov 0 word[@task_result])
    (mov word[rsi] ax) (mov ax word[rdi+22])
    (mov word[rsi+2] ax) (mov ax word[rdi+44])
    (push rdi)
    (mov @inherit_environment r11d) (call r11)
    (pop rdi)
    (mov ebp esi) (add 129 edi)
    (cmp 0 byte[rsi])
    (mov @end_tail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 32 al) (stosb)
    (mov @command_tail r11d) (jmp r11)))

(fn command_tail () (declare (naked) (link-name "command_tail"))
  (asm
    (cmp 0 byte[rsi])
    (mov @end_tail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@task_base] eax) (add 255 eax) (cmp eax edi)
    (mov @end_tail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movsb)
    (mov @command_tail r11d) (jmp r11)))

(fn end_tail () (declare (naked) (link-name "end_tail"))
  (asm
    (mov 13 byte[rdi]) (mov edi eax) (mov dword[@task_base] edx) (sub edx eax) (sub 129 eax)
    (mov al byte[rdx+128])
    (mov @fcb_defaults r11d) (jmp r11)))

; keep the resident graphics table and its interrupt vector between programs
(fn reset_guest () (declare (naked) (link-name "reset_guest"))
  (asm
    (mov 0x600000 edi) (mov 0x100000 ecx) (xor eax eax)
    (cmp 0 byte[@graft_installed])
    (mov @clear_guest r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x60007c] edx)
    (mov 0x2000 ecx) (rep stosb)
    (mov edx dword[0x60007c])
    (add 1040 edi) (mov 0x700000 ecx) (sub edi ecx)
    (mov @clear_guest r11d) (jmp r11)))

(fn clear_guest () (declare (naked) (link-name "clear_guest"))
  (asm
    ; preserve only the 26 drive bytes if assign is installed
    (cmp 0 byte[@assign_installed])
    (mov @clear_tail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x603103 ecx) (sub edi ecx) (rep stosb)
    (add 26 edi) (mov 0x700000 ecx) (sub edi ecx)
    (mov @clear_tail r11d) (jmp r11)))

(fn clear_tail () (declare (naked) (link-name "clear_tail"))
  (asm
    (cmp 0 byte[@append_installed])
    (mov @clear_last r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x603200 ecx) (sub edi ecx) (rep stosb)
    (add 128 edi) (mov 0x700000 ecx) (sub edi ecx)
    (mov @clear_last r11d) (jmp r11)))

(fn clear_last () (declare (naked) (link-name "clear_last"))
  (asm
    (rep stosb)
    (mov @bios_init r11d) (call r11)
    ; mirror the firmware font only when all rows belong to the video rom
    (mov dword[0x7c] edx) (mov edx esi) (shr 16 esi) (shl 4 esi)
    (movzx dx eax) (add eax esi)
    (lea [rsi-0xc0000] eax) (cmp 0xfc00 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rsi+0x600000] edi) (mov 1024 ecx) (rep movsb)
    (cmp 0 byte[@graft_installed])
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx dword[0x60007c]) (ret)))

(fn exec_directory () (declare (naked) (link-name "exec_directory"))
  (asm
    (mov @exec_denied esi) (mov @message r11d) (jmp r11)))
