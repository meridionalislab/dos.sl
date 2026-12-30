; Copyright (c) 2026 David Lucius Severus

; ms-dos 4.00 mem, ibm and microsoft. report only guest-visible memory.
(static mem_title (Str 104) (declare (used) (link-name "mem_title"))
  "\r\n  Address     Name          Size       Type \r\n  \xc4\xc4\xc4\xc4\xc4\xc4\xc4     \xc4\xc4\xc4\xc4\xc4\xc4\xc4\xc4     \xc4\xc4\xc4\xc4\xc4\xc4     \xc4\xc4\xc4\xc4\xc4\xc4\r\n")
(static mem_tsr (Str 12) (declare (used) (link-name "mem_tsr")) "Resident")
(static mem_extended (Str 40) (declare (used) (link-name "mem_extended")) " bytes total extended memory\r\n")
(static mem_ext_free (Str 40) (declare (used) (link-name "mem_ext_free")) " bytes available extended memory\r\n")
(static mem_total (Str 32) (declare (used) (link-name "mem_total")) " bytes total memory\r\n")
(static mem_available (Str 32) (declare (used) (link-name "mem_available")) " bytes available\r\n")
(static mem_largest (Str 40) (declare (used) (link-name "mem_largest")) " largest executable program size\r\n")
(static mem_ems_title (Str 96) (declare (used) (link-name "mem_ems_title")) "\r\n  Handle      EMS Name      Size   \r\n  \xc4\xc4\xc4\xc4\xc4\xc4\xc4     \xc4\xc4\xc4\xc4\xc4\xc4\xc4\xc4     \xc4\xc4\xc4\xc4\xc4\xc4  \r\n")
(static mem_ems_total (Str 32) (declare (used) (link-name "mem_ems_total")) " bytes total EMS memory\r\n")
(static mem_ems_free (Str 32) (declare (used) (link-name "mem_ems_free")) " bytes free EMS memory\r\n")
(static mem_none (Str 12) (declare (used) (link-name "mem_none")) "        ")
(static mem_io (Str 12) (declare (used) (link-name "mem_io")) "IO      ")
(static mem_dos (Str 12) (declare (used) (link-name "mem_dos")) "MSDOS   ")
(static mem_shell (Str 12) (declare (used) (link-name "mem_shell")) "COMMAND ")
(static mem_graphics (Str 12) (declare (used) (link-name "mem_graphics")) "GRAFTABL")
(static mem_drives (Str 12) (declare (used) (link-name "mem_drives")) "ASSIGN  ")
(static mem_keyboard (Str 12) (declare (used) (link-name "mem_keyboard")) "KEYB    ")
(static mem_paths (Str 12) (declare (used) (link-name "mem_paths")) "APPEND  ")
(static mem_vectors (Str 24) (declare (used) (link-name "mem_vectors")) "Interrupt Vector\r\n")
(static mem_rom (Str 32) (declare (used) (link-name "mem_rom")) "ROM Communication Area\r\n")
(static mem_comm (Str 32) (declare (used) (link-name "mem_comm")) "DOS Communication Area\r\n")
(static mem_system (Str 24) (declare (used) (link-name "mem_system")) "System Program\r\n")
(static mem_reserved (Str 16) (declare (used) (link-name "mem_reserved")) "System Data\r\n")
(static mem_data (Str 16) (declare (used) (link-name "mem_data")) "Data      \r\n")
(static mem_code (Str 16) (declare (used) (link-name "mem_code")) "Program   \r\n")
(static mem_env (Str 16) (declare (used) (link-name "mem_env")) "Environment\r\n")
(static mem_free (Str 16) (declare (used) (link-name "mem_free")) "-- Free --\r\n")
(static mem_devices (Str 48) (declare (used) (link-name "mem_devices"))
  "CON     \0AUX     \0PRN     \0CLOCK$  \0A:      \0")
(static mem_driver (Str 40) (declare (used) (link-name "mem_driver")) "              System Device Driver \r\n")

; copy at most one 127-byte shell tail and close spaces around '='.
(static mem_tail (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "mem_tail")))

; the first argument retains the leading blanks from the command tail.
; on success the next call to the release parser starts after whitespace.
(fn mem_command () (declare (naked) (link-name "mem_command"))
  (asm
    (mov dword[@cmd_start] esi) (add 3 esi) (xor r12d r12d)
    (mov @mem_tail edi) (mov @mem_copy r11d) (jmp r11)))

(fn mem_copy () (declare (naked) (link-name "mem_copy"))
  (asm
    (mov esi ebx) (mov @skip_spaces r11d) (call r11)
    (cmp 61 byte[rsi])
    (mov @mem_equal r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi ecx) (sub ebx ecx) (mov ebx esi) (rep movsb)
    (lodsb) (stosb) (test al al)
    (mov @mem_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mem_tail esi) (mov @mem_token r11d) (jmp r11)))

(fn mem_equal () (declare (naked) (link-name "mem_equal"))
  (asm
    (movsb) (mov @skip_spaces r11d) (call r11)
    (mov @mem_copy r11d) (jmp r11)))

(fn mem_token () (declare (naked) (link-name "mem_token"))
  (asm
    (mov esi r8d) (mov @parser_skip r11d) (call r11)
    (mov esi ebx) (lodsb) (test al al)
    (mov @mem_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_extra r9d) (mov esi ebp) (cmp 44 al)
    (mov @mem_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mem_scan r11d) (jmp r11)))

(fn mem_scan () (declare (naked) (link-name "mem_scan"))
  (asm
    (cmp 0x4081 word[rsi])
    (mov @mem_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (mov @graft_delimiters edi) (mov 5 ecx) (repne scasb)
    (mov @mem_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (mov @mem_end r11d) (jmp r11)))

(fn mem_end () (declare (naked) (link-name "mem_end"))
  (asm
    (mov esi ebp) (mov esi ecx) (sub ebx ecx) (mov ebx edi)
    (cmp 47 byte[rbx])
    (mov @mem_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 61 al) (repne scasb)
    (mov @file_keyword eax) (cmove eax r9d)
    (mov @mem_position r11d) (jmp r11)))

; a positional error includes one terminating comma, a keyword all of them.
(fn mem_position () (declare (naked) (link-name "mem_position"))
  (asm
    (mov @parser_skip r11d) (call r11)
    (cmp 44 byte[rsi])
    (mov @mem_blanks r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov esi ebp) (cmp @file_extra r9d)
    (mov @mem_position r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mem_error r11d) (jmp r11)))

; only /debug and /program are synonyms in mem.c. a colon on a valid
; spelling gives a format error before the check for duplicate options.
(fn mem_switch () (declare (naked) (link-name "mem_switch"))
  (asm
    (mov @file_switch r9d) (mov 58 al) (repne scasb)
    (lea [rdi-1] eax) (cmove eax edi) (mov edi edx) (sub ebx edx)
    (cmp 6 edx)
    (mov @mem_debug r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 edx)
    (mov @mem_bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rbx] eax) (or 0x20202000 eax) (cmp 0x6f72702f eax)
    (mov @mem_bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rbx+4] eax) (or 0x20202020 eax) (cmp 0x6d617267 eax) (mov 1 edx)
    (mov @mem_check r11d) (jmp r11)))

(fn mem_debug () (declare (naked) (link-name "mem_debug"))
  (asm
    (mov dword[rbx] eax) (or 0x20202000 eax) (cmp 0x6265642f eax)
    (mov @mem_bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rbx+4] eax) (or 0x2020 eax) (cmp 0x6775 eax) (mov 2 edx)
    (mov @mem_check r11d) (jmp r11)))

(fn mem_check () (declare (naked) (link-name "mem_check"))
  (asm
    (mov @mem_bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_format r9d) (cmp ebp edi)
    (mov @mem_bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_extra r9d) (test r12d r12d)
    (mov @mem_bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx r12d) (mov @parser_skip r11d) (call r11)
    (mov @mem_token r11d) (jmp r11)))

; an equals sign makes sys_parse include trailing commas in the
; substitution, even if the spelling or colon produced a switch error.
(fn mem_bad_switch () (declare (naked) (link-name "mem_bad_switch"))
  (asm
    (mov ebx edi) (mov ebp ecx) (sub ebx ecx) (mov 61 al) (repne scasb)
    (mov @mem_position r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mem_blanks r11d) (jmp r11)))

(fn mem_blanks () (declare (naked) (link-name "mem_blanks"))
  (asm
    (mov ebp esi) (mov @skip_spaces r11d) (call r11)
    (cmp 0x4081 word[rsi]) (lea [rsi+2] eax) (cmove eax ebp)
    (mov @mem_blanks r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mem_error r11d) (jmp r11)))

; parse_message limits the substitution on standard error to 40 bytes.
(fn mem_error () (declare (naked) (link-name "mem_error"))
  (asm
    (lea [r8+40] eax) (cmp eax ebp) (cmova eax ebp) (mov 1 edx)
    (mov @assign_error r11d) (jmp r11)))

; the last word of the layout is the ceiling in paragraphs. the size of
; the next application excludes its mcb header and includes the psp.
(fn mem_report () (declare (naked) (link-name "mem_report"))
  (asm
    (mov @guest_layout r13d)
    (mov dword[@arena_top] r15d) (sub 0x600000 r15d)
    (movzx word[r13+4] eax) (shl 4 eax) (sub eax r15d)
    (mov dword[@transient_end] edx) (sub dword[@transient_base] edx)
    (cmp 0 byte[@resident_active]) (cmovne edx r15d) (test r12d r12d)
    (mov @mem_summary r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mem_title esi) (mov @write r11d) (call r11)
    (xor eax eax) (mov 0x400 ebx) (mov @mem_none edi) (mov @mem_vectors esi)
    (mov @mem_row r11d) (call r11)
    (mov 0x400 eax) (mov 0x100 ebx) (mov @mem_none edi) (mov @mem_rom esi)
    (mov @mem_row r11d) (call r11)
    (mov 0x500 eax) (mov 0x200 ebx) (mov @mem_none edi) (mov @mem_comm esi)
    (mov @mem_row r11d) (call r11)
    (mov @newline r11d) (call r11))
  (asm
    (mov 0x700 eax) (mov 0x200 ebx) (mov @mem_io edi) (mov @mem_system esi)
    (mov @mem_row r11d) (call r11)
    (cmp 2 r12d)
    (mov @mem_kernel r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mem_devices edi) (mov @mem_device r11d) (jmp r11)))

(fn mem_device () (declare (naked) (link-name "mem_device"))
  (asm
    (mov 18 ecx) (mov @mem_spaces r11d) (call r11)
    (mov edi esi) (mov @write r11d) (call r11)
    (mov esi edi) (mov @mem_driver esi) (mov @write r11d) (call r11)
    (cmp 0 byte[rdi])
    (mov @mem_device r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mem_kernel r11d) (jmp r11)))

(fn mem_kernel () (declare (naked) (link-name "mem_kernel"))
  (asm
    (mov @newline r11d) (call r11)
    (mov 0x900 eax) (mov 0x1700 ebx) (mov @mem_dos edi) (mov @mem_system esi)
    (mov @mem_row r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov 0x2000 r14d)
    (movzx byte[@graft_installed] edx) (mov 0x2000 eax) (mov 1040 ebx) (mov @mem_graphics edi)
    (mov @mem_resident r11d) (call r11)
    (movzx byte[@assign_installed] edx) (mov 0x3103 eax) (mov 26 ebx) (mov @mem_drives edi)
    (mov @mem_resident r11d) (call r11)
    (movzx byte[@append_installed] edx) (mov 0x3200 eax) (mov 128 ebx) (mov @mem_paths edi)
    (mov @mem_resident r11d) (call r11)
    (movzx word[@kb_size] edx) (mov 0x44dc eax) (mov edx ebx) (mov @mem_keyboard edi)
    (mov @mem_resident r11d) (call r11)
    (movzx word[r13] eax) (shl 4 eax) (mov @mem_gap r11d) (call r11)
    (mov @mem_parent r11d) (jmp r11)))

; r14 tracks the first unreported byte in the system data reservation.
(fn mem_resident () (declare (naked) (link-name "mem_resident"))
  (asm
    (test edx edx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rax) (push rbx) (push rdi)
    (mov @mem_gap r11d) (call r11)
    (pop rdi) (pop rbx) (pop rax)
    (lea [rax+rbx] r14d) (mov @mem_data esi) (mov @mem_row r11d) (jmp r11)))

(fn mem_gap () (declare (naked) (link-name "mem_gap"))
  (asm
    (mov eax ebx) (sub r14d ebx)
    (mov @return r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov r14d eax) (mov @mem_dos edi) (mov @mem_reserved esi)
    (mov @mem_row r11d) (jmp r11)))

(fn mem_parent () (declare (naked) (link-name "mem_parent"))
  (asm
    (movzx word[r13] eax) (shl 4 eax)
    (movzx word[r13+2] ebx) (shl 4 ebx) (sub eax ebx)
    (mov @mem_shell edi) (mov @mem_code esi) (mov @mem_row r11d) (call r11)
    (movzx word[r13+2] eax) (shl 4 eax)
    (movzx word[r13+4] r14d) (dec r14d) (shl 4 r14d)
    (mov r14d ebx) (sub eax ebx)
    (mov @mem_shell edi) (mov @mem_env esi) (mov @mem_row r11d) (call r11)
    (cmp 0 byte[@resident_active]) (mov @mem_blocks r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r14d eax) (mov r15d ebx)
    (mov @mem_dos edi) (mov @mem_free esi) (mov @mem_row r11d) (call r11)
    (mov @mem_ram r11d) (jmp r11)))

; only a validated snapshot reaches this walk. r14 is a bus offset.
(fn mem_blocks () (declare (naked) (link-name "mem_blocks"))
  (asm
    (lea [r14+0x1d00000] edx) (movzx word[rdx+3] ebx) (shl 4 ebx)
    (mov @mem_dos edi) (mov @mem_free esi) (cmp 0 word[rdx+1])
    (mov @mem_tsr eax) (cmovne eax edi) (mov @mem_code eax) (cmovne eax esi)
    (mov r14d eax) (lea [r14+rbx+16] r14d) (mov @mem_row r11d) (call r11)
    (lea [r14+0x600000] eax) (cmp dword[@arena_top] eax) (mov @mem_blocks r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @mem_ram r11d) (jmp r11)))

(fn mem_ram () (declare (naked) (link-name "mem_ram"))
  (asm
    (mov dword[@bios_kib] ebx) (shl 10 ebx) (add 0x600000 ebx) (mov dword[@arena_top] eax) (sub eax ebx)
    (mov @mem_summary r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 0x600000 eax) (mov @ram_name edi) (mov @mem_data esi) (mov @mem_row r11d) (call r11)
    (mov @mem_summary r11d) (jmp r11)))

; the rebuilt void main leaves d4h only after a handle report.
(fn mem_summary () (declare (naked) (link-name "mem_summary"))
  (asm
    (mov @newline r11d) (call r11) (mov @newline r11d) (call r11)
    (movzx word[r13+6] ebx) (shl 4 ebx)
    (mov ebx eax) (mov @mem_total esi) (mov @chk_row r11d) (call r11)
    (mov dword[@bios_kib] eax) (shl 10 eax) (mov @mem_available esi) (mov @chk_row r11d) (call r11)
    (mov r15d eax) (mov @mem_largest esi) (mov @chk_row r11d) (call r11)
    (cmp 0 dword[0x9e53b0]) (mov @mem_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 r12d) (mov @mem_ems_summary r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mem_ems_title esi) (mov @write r11d) (call r11)
    (xor ebx ebx) (mov 0x3820000 r14d) (mov @mem_ems_handle r11d) (jmp r11)))

; the eight-byte name is asciiz with a hard stop after its eighth byte.
(fn mem_ems_handle () (declare (naked) (link-name "mem_ems_handle"))
  (asm
    (cmp 0 byte[r14]) (mov @mem_ems_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mem_ems_number r11d) (call r11)
    (lea [r14+4] rsi) (mov 13 ecx) (mov @mem_ems_name r11d) (jmp r11)))

(fn mem_ems_number () (declare (naked) (link-name "mem_ems_number"))
  (asm
    (mov ebx eax) (push rax) (mov 7 ecx) (mov 10 edi)
    (mov @mem_none esi) (add 2 esi) (mov @chk_width r11d) (jmp r11)))

(fn mem_ems_name () (declare (naked) (link-name "mem_ems_name"))
  (asm
    (lodsb) (test al al) (mov @mem_ems_size r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11) (dec ecx) (cmp 5 ecx) (mov @mem_ems_name r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @mem_ems_size r11d) (jmp r11)))

(fn mem_ems_size () (declare (naked) (link-name "mem_ems_size"))
  (asm
    (mov @mem_spaces r11d) (call r11) (movzx word[r14+2] edx) (shl 14 edx) (mov @mem_hex r11d) (call r11)
    (mov @newline r11d) (call r11) (mov @mem_ems_next r11d) (jmp r11)))

(fn mem_ems_next () (declare (naked) (link-name "mem_ems_next"))
  (asm
    (add 4224 r14d) (inc ebx) (cmp 255 ebx) (mov @mem_ems_handle r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @mem_ems_summary r11d) (jmp r11)))

(fn mem_ems_summary () (declare (naked) (link-name "mem_ems_summary"))
  (asm
    (mov @newline r11d) (call r11)
    (movzx word[0x3810006] eax) (shl 14 eax) (mov @mem_ems_total esi) (mov @chk_row r11d) (call r11)
    (movzx word[0x3810004] eax) (shl 14 eax) (mov @mem_ems_free esi) (mov @chk_row r11d) (call r11)
    (mov @mem_success r11d) (jmp r11)))

(fn mem_success () (declare (naked) (link-name "mem_success"))
  (asm
    (mov @newline r11d) (call r11)
    (mov 0x3f00000 eax) (mov @mem_extended esi) (mov @chk_row r11d) (call r11)
    (mov 0x3f00000 eax) (mov @mem_ext_free esi) (mov @chk_row r11d) (call r11)
    (mov 0x66 eax) (mov 0xd4 edx) (cmp 2 r12d) (cmovne eax edx)
    (cmp 0 dword[0x9e53b0]) (cmovne edx eax)
    (mov al byte[@errorlevel]) (mov @prompt r11d) (jmp r11)))

; print address in eax, byte count in ebx, name in edi and type in esi.
(fn mem_row () (declare (naked) (link-name "mem_row"))
  (asm
    (push rsi) (push rax) (mov 2 ecx) (mov @mem_spaces r11d) (call r11)
    (pop rdx) (mov @mem_hex r11d) (call r11)
    (mov 6 ecx) (mov @mem_spaces r11d) (call r11)
    (mov edi esi) (mov @write r11d) (call r11)
    (mov 5 ecx) (mov @mem_spaces r11d) (call r11)
    (mov ebx edx) (mov @mem_hex r11d) (call r11)
    (mov 5 ecx) (mov @mem_spaces r11d) (call r11)
    (pop rsi) (mov @write r11d) (jmp r11)))

(fn mem_spaces () (declare (naked) (link-name "mem_spaces"))
  (asm
    (mov 32 al) (mov @putc r11d) (call r11) (dec ecx)
    (mov @mem_spaces r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

(fn mem_hex () (declare (naked) (link-name "mem_hex"))
  (asm
    (push rdx) (shr 8 edx) (mov 2 ecx) (mov @hex_digits esi)
    (mov @hex_more r11d) (call r11) (pop rdx)
    (mov @hex_word r11d) (jmp r11)))
