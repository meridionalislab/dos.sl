; Copyright (c) 2026 David Lucius Severus

; ms-dos 4.00 chkdsk, ibm and microsoft. validate all chains before /f.
(static chk_spec (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "chk_spec")))
(static chk_name (Array u8 148) (declare (section ".data") (mutable) (used) (link-name "chk_name")))
(static chk_marks (Array u8 1024) (declare (section ".data") (mutable) (used) (link-name "chk_marks")))
; pairs of allocated bytes and count for hidden files, directories and
; regular files. final words hold free, bad, lost, chains and recovered
; counts. the last word records whether the orphan map is valid.
(static chk_stats (Array u32 12) (declare (section ".data") (mutable) (used) (link-name "chk_stats")))
(static chk_volume (Str 16) (declare (used) (link-name "chk_volume")) "\r\nVolume ")
(static chk_created (Str 16) (declare (used) (link-name "chk_created")) " created ")
(static chk_directory (Str 16) (declare (used) (link-name "chk_directory")) "Directory ")
(static chk_total (Str 32) (declare (used) (link-name "chk_total")) " bytes total disk space\r\n")
(static chk_in (Str 16) (declare (used) (link-name "chk_in")) " bytes in ")
(static chk_hidden (Str 24) (declare (used) (link-name "chk_hidden")) " hidden files\r\n")
(static chk_dirs (Str 24) (declare (used) (link-name "chk_dirs")) " directories\r\n")
(static chk_users (Str 24) (declare (used) (link-name "chk_users")) " user files\r\n")
(static chk_bad (Str 32) (declare (used) (link-name "chk_bad")) " bytes in bad sectors\r\n")
(static chk_avail (Str 40) (declare (used) (link-name "chk_avail")) " bytes available on disk\r\n\r\n")
(static chk_unit (Str 40) (declare (used) (link-name "chk_unit")) " bytes in each allocation unit\r\n")
(static chk_all (Str 40) (declare (used) (link-name "chk_all")) " total allocation units on disk\r\n")
(static chk_free (Str 48) (declare (used) (link-name "chk_free")) " available allocation units on disk\r\n\r\n")
(static chk_memory (Str 32) (declare (used) (link-name "chk_memory")) " total bytes memory\r\n")
(static chk_contiguous (Str 48) (declare (used) (link-name "chk_contiguous")) "All specified file(s) are contiguous\r\n")
(static chk_contains (Str 16) (declare (used) (link-name "chk_contains")) " Contains ")
(static chk_blocks (Str 32) (declare (used) (link-name "chk_blocks")) " non-contiguous blocks\r\n")
(static chk_path (Str 24) (declare (used) (link-name "chk_path")) "Path not found\r\n")
(static chk_alias (Str 56) (declare (used) (link-name "chk_alias")) "Cannot CHKDSK a SUBSTed or ASSIGNed drive\r\n")
(static chk_warn (Str 48) (declare (used) (link-name "chk_warn")) "Errors found, F parameter not specified\r\n")
(static chk_readonly (Str 48) (declare (used) (link-name "chk_readonly")) "Corrections will not be written to disk\r\n")
(static chk_first (Str 64) (declare (used) (link-name "chk_first")) "   First allocation unit is invalid, entry truncated\r\n")
(static chk_link (Str 56) (declare (used) (link-name "chk_link")) "   Has invalid allocation unit, file truncated\r\n")
(static chk_size (Str 48) (declare (used) (link-name "chk_size")) "   Allocation error, size adjusted\r\n")
(static chk_subdir (Str 40) (declare (used) (link-name "chk_subdir")) "   Invalid sub-directory entry")
(static chk_cross (Str 48) (declare (used) (link-name "chk_cross")) "   Is cross linked on allocation unit ")
(static chk_lost (Str 48) (declare (used) (link-name "chk_lost")) " lost allocation units found in ")
(static chk_chains (Str 16) (declare (used) (link-name "chk_chains")) " chains.\r\n")

; chkparse has a single positional drive or filespec. r12d holds
; /v, /f, error seen, and positional supplied, in that order.
(fn chkdsk_command () (declare (naked) (link-name "chkdsk_command"))
  (asm
    (mov dword[@cmd_start] esi) (add 6 esi)
    (xor r12d r12d) (mov 0 word[@chk_spec])
    (mov @chk_arg r11d) (jmp r11)))

(fn chk_arg () (declare (naked) (link-name "chk_arg"))
  (asm
    (mov @parser_skip r11d) (call r11)
    (mov esi r15d)
    (mov @chk_arg_start r11d) (jmp r11)))

(fn chk_arg_start () (declare (naked) (link-name "chk_arg_start"))
  (asm
    (mov esi ebx) (lodsb) (test al al)
    (mov @chk_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @chk_omit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al)
    (mov @chk_omit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_token r11d) (jmp r11)))

(fn chk_omit () (declare (naked) (link-name "chk_omit"))
  (asm
    (mov @file_extra edx) (test 8 r12d)
    (mov @chk_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 8 r12d) (mov @chk_arg r11d) (jmp r11)))

(fn chk_token () (declare (naked) (link-name "chk_token"))
  (asm
    (lodsb) (mov @file_delimiters edi) (mov 7 ecx) (repne scasb)
    (mov @chk_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (mov esi ecx) (sub ebx ecx)
    (cmp 47 byte[rbx])
    (mov @chk_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_keyword edx) (mov ebx edi) (mov 61 al) (repne scasb)
    (mov @chk_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_extra edx) (test 8 r12d)
    (mov @chk_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_format edx) (cmp 34 byte[rbx])
    (mov @chk_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 43 byte[rbx])
    (mov @chk_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 8 r12d) (mov @chk_spec edi)
    (mov @chk_copy r11d) (jmp r11)))

(fn chk_copy () (declare (naked) (link-name "chk_copy"))
  (asm
    (mov byte[rbx] al) (inc ebx) (mov @uppercase r11d) (call r11)
    (stosb) (cmp esi ebx)
    (mov @chk_copy r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 0 byte[rdi]) (cmp 47 byte[rsi])
    (mov @chk_arg_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 edx) (mov @file_after r11d) (call r11)
    (mov @chk_arg r11d) (jmp r11)))

(fn chk_option () (declare (naked) (link-name "chk_option"))
  (asm
    (mov @file_switch edx) (mov byte[rbx+1] al) (or 32 al)
    (mov 1 edi) (cmp 118 al)
    (mov @chk_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 2 edi) (cmp 102 al)
    (mov @chk_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chk_check r11d) (jmp r11)))

(fn chk_check () (declare (naked) (link-name "chk_check"))
  (asm
    (test edi r12d)
    (mov @chk_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_format eax) (cmp 58 byte[rbx+2]) (cmove eax edx)
    (cmp 2 ecx)
    (mov @chk_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or edi r12d) (cmp 47 byte[rsi])
    (mov @chk_arg_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_arg r11d) (jmp r11)))

; preserve the offending word for standard error even with output redirected.
(fn chk_syntax () (declare (naked) (link-name "chk_syntax"))
  (asm
    (cmp 32 byte[rsi])
    (mov @chk_bad_word r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (inc esi) (mov @chk_syntax r11d) (jmp r11)))

(fn chk_bad_word () (declare (naked) (link-name "chk_bad_word"))
  (asm
    (mov esi ecx) (sub r15d ecx) (mov edx esi)
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov 32 al) (mov @putc r11d) (call r11)
    (mov r15d esi) (mov @volume_char r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @filter_success r11d) (jmp r11)))

(fn chk_drive () (declare (naked) (link-name "chk_drive"))
  (asm
    (mov @chk_spec esi) (movzx byte[@default_drive] ebx) (inc ebx)
    (movzx byte[rsi] eax) (sub 64 eax)
    (cmp 58 byte[rsi+1]) (cmove eax ebx)
    (mov ebx eax) (mov @map_drive r11d) (call r11)
    (mov @invalid_drive esi) (cmp 1 eax) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chk_alias esi) (mov ebx eax) (mov @assigned_drive r11d) (call r11)
    (cmp ebx eax) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @drive_row r11d) (call r11) (cmp 0 byte[rax]) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ebx eax) (mov @volume_select r11d) (call r11)
    (test 2 r12d)
    (mov @chk_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fat_mirrors r11d) (call r11) (test eax eax)
    (mov @chk_start r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chk_readonly esi) (mov @write r11d) (call r11)
    (mov 255 byte[@errorlevel]) (mov @prompt r11d) (jmp r11)))

(fn chk_stderr () (declare (naked) (link-name "chk_stderr"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @filter_success r11d) (jmp r11)))

; the volume date and time use the modification fields in the root label.
(fn chk_header () (declare (naked) (link-name "chk_header"))
  (asm
    (mov @volume_entry r11d) (call r11) (test edi edi)
    (mov @chk_serial r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi r14d) (mov @chk_volume esi) (mov @write r11d) (call r11)
    (mov r14d esi) (mov @chk_name edi) (mov 11 ecx) (rep movsb) (mov 0 byte[rdi])
    (mov @chk_name esi) (mov @write r11d) (call r11)
    (mov @chk_created esi) (mov @write r11d) (call r11)
    (movzx word[r14+24] ebx) (mov 48 r9d)
    (mov ebx eax) (shr 5 eax) (and 15 eax) (mov @clock_pair r11d) (call r11)
    (mov 45 al) (mov @putc r11d) (call r11)
    (mov ebx eax) (and 31 eax) (mov @clock_pair r11d) (call r11)
    (mov 45 al) (mov @putc r11d) (call r11)
    (mov ebx eax) (shr 9 eax) (add 1980 eax) (mov @decimal r11d) (call r11))
  (asm
    (mov 32 al) (mov @putc r11d) (call r11)
    (movzx word[r14+22] ebx) (shr 11 ebx)
    (lea [rbx+11] eax) (xor edx edx) (mov 12 ecx) (div ecx)
    (lea [rdx+1] eax) (mov @decimal r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (movzx word[r14+22] eax) (shr 5 eax) (and 63 eax)
    (mov @clock_pair r11d) (call r11)
    (mov 97 eax) (mov 112 edx) (cmp 12 ebx) (cmovae edx eax)
    (mov @putc r11d) (call r11) (mov @newline r11d) (call r11)
    (mov @chk_serial r11d) (jmp r11)))

(fn chk_serial () (declare (naked) (link-name "chk_serial"))
  (asm
    (mov dword[@volume_base] eax) (cmp 41 byte[rax+38])
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @serial_text esi) (inc esi) (mov @write r11d) (call r11)
    (mov dword[@volume_base] eax) (movzx word[rax+41] edx) (mov @hex_word r11d) (call r11)
    (mov 45 al) (mov @putc r11d) (call r11)
    (mov dword[@volume_base] eax) (movzx word[rax+39] edx) (mov @hex_word r11d) (call r11)
    (mov @newline r11d) (jmp r11)))

(fn chk_start () (declare (naked) (link-name "chk_start"))
  (asm
    (xor eax eax) (mov 0x9d0000 edi) (mov 0x2200 ecx) (rep stosd)
    (mov @chk_header r11d) (call r11)
    (test 2 r12d) (mov @chk_pass r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push r12) (mov 34 r12d) (mov @chk_pass r11d) (jmp r11)))

; bit 5 requests a silent scan. restore switches, keeping the write veto.
(fn chk_prepared () (declare (naked) (link-name "chk_prepared"))
  (asm
    (pop rax) (and 16 r12d) (or eax r12d)
    (cmp 0 dword[rbp+32]) (mov @chk_pass r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 64 r12d) (mov @chk_pass r11d) (jmp r11)))

(fn chk_pass () (declare (naked) (link-name "chk_pass"))
  (asm
    (xor eax eax) (mov eax dword[@parent_dir])
    (mov @chk_marks edi) (mov 256 ecx) (rep stosd)
    (mov @chk_stats ebp) (mov ebp edi) (mov 12 ecx) (rep stosd)
    (mov @chk_name r15d) (mov dword[@volume_id] eax) (add 0x5c3a40 eax)
    (mov eax dword[r15]) (add 3 r15d)
    (test 1 r12d) (mov @chk_root r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_directory esi) (mov @chk_list r11d) (call r11)
    (mov @chk_root r11d) (jmp r11)))

(fn chk_root () (declare (naked) (link-name "chk_root"))
  (asm
    (mov @chk_walk r11d) (call r11)
    (mov 2 ebx) (mov @chk_space r11d) (jmp r11)))

(fn chk_list () (declare (naked) (link-name "chk_list"))
  (asm
    (mov @write r11d) (call r11)
    (mov @chk_name esi) (mov @write r11d) (call r11)
    (mov @newline r11d) (jmp r11)))

; use raw slots because a zero-length volume label also contributes
; to the number of hidden files. each path component fits in 13 bytes.
(fn chk_walk () (declare (naked) (link-name "chk_walk"))
  (asm
    (mov @start_scan r11d) (call r11)
    (mov @chk_entry r11d) (jmp r11)))

(fn chk_next () (declare (naked) (link-name "chk_next"))
  (asm
    (mov @advance_entry r11d) (call r11) (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_entry r11d) (jmp r11)))

(fn chk_entry () (declare (naked) (link-name "chk_entry"))
  (asm
    (mov byte[r14] al) (test al al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 229 al)
    (mov @chk_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 al)
    (mov @chk_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 15 byte[r14+11])
    (mov @chk_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r15d edi) (mov r14d esi) (mov 8 ecx) (rep movsb)
    (mov @chk_trim r11d) (call r11)
    (cmp 32 byte[r14+8])
    (mov @chk_named r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 46 al) (stosb) (mov 3 ecx) (rep movsb)
    (mov @chk_trim r11d) (call r11)
    (mov @chk_named r11d) (jmp r11)))

(fn chk_trim () (declare (naked) (link-name "chk_trim"))
  (asm
    (cmp r15d edi)
    (mov @return r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 32 byte[rdi-1])
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi) (mov @chk_trim r11d) (jmp r11)))

(static chk_indent (Str 12) (declare (used) (link-name "chk_indent")) "        ")
(fn chk_named () (declare (naked) (link-name "chk_named"))
  (asm
    (mov 0 byte[rdi]) (mov edi r13d)
    (test 1 r12d)
    (mov @chk_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_indent esi) (mov @chk_directory eax)
    (test 16 byte[r14+11]) (cmovne eax esi)
    (mov @chk_list r11d) (call r11)
    (mov @chk_file r11d) (jmp r11)))

; ebx selects the category, r9 counts units, esi carries the first
; bad link diagnostic. never examine a cluster before checking its range.
(fn chk_file () (declare (naked) (link-name "chk_file"))
  (asm
    (lea [rbp+16] ebx) (test 10 byte[r14+11]) (cmovne ebp ebx)
    (lea [rbp+8] eax) (test 16 byte[r14+11]) (cmovne eax ebx)
    (inc dword[rbx+4]) (xor r9d r9d) (xor esi esi)
    (test 8 byte[r14+11])
    (mov @chk_account r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r14+26] eax) (test eax eax)
    (mov @chk_account r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_first esi)
    (mov @chk_claim r11d) (jmp r11)))

(fn chk_claim () (declare (naked) (link-name "chk_claim"))
  (asm
    (cmp 2 eax)
    (mov @chk_account r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[@fat_limit] eax)
    (mov @chk_account r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @chk_cross esi) (mov eax r8d)
    (mov @chk_marks edi) (bts eax dword[rdi])
    (mov @chk_account r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (inc r9d) (mov @fat_read r11d) (call r11)
    (xor esi esi) (mov dword[@end_link] edx) (sub 7 edx)
    (cmp edx eax)
    (mov @chk_account r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @chk_more r11d) (jmp r11)))

(fn chk_more () (declare (naked) (link-name "chk_more"))
  (asm (mov @chk_link esi) (mov @chk_claim r11d) (jmp r11)))

(fn chk_account () (declare (naked) (link-name "chk_account"))
  (asm
    (mov r9d eax) (imul dword[@unit] eax) (add eax dword[rbx])
    (test esi esi)
    (mov @chk_problem r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[r14+11])
    (mov @chk_child r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 8 byte[r14+11])
    (mov @chk_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chk_size esi) (mov dword[r14+28] eax) (cmp dword[@disk_size] eax)
    (mov @chk_problem r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @cluster_count r11d) (call r11) (cmp r9d eax)
    (mov @chk_problem r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chk_next r11d) (jmp r11)))

(fn chk_child () (declare (naked) (link-name "chk_child"))
  (asm
    (mov @chk_subdir esi)
    (test 8 byte[r14+11])
    (mov @chk_problem r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp r15d r13d) (mov @chk_problem r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r13d eax) (sub @chk_name eax) (cmp 128 eax) (mov @chk_problem r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx word[r14+26] eax) (test eax eax) (mov @chk_problem r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cluster_address r11d) (call r11)
    (cmp 0x202e word[rax]) (mov @chk_problem r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x2e2e word[rax+32]) (mov @chk_problem r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[rax+11]) (mov @chk_problem r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 byte[rax+43]) (mov @chk_problem r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[rax+28] edx) (or dword[rax+60] edx) (mov @chk_problem r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rax+26] edx) (cmp word[r14+26] dx) (mov @chk_dot_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rax+58] edx) (cmp dword[@parent_dir] edx) (mov @chk_descend r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_dot_error r11d) (jmp r11)))

; repair the two links only when the dot records themselves are intact.
(fn chk_dot_error () (declare (naked) (link-name "chk_dot_error"))
  (asm
    (test 32 r12d) (mov @chk_descend r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r12d edx) (and 82 edx) (cmp 2 edx) (mov @chk_dot_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r14+26] edx) (mov dx word[rax+26])
    (mov dword[@parent_dir] edx) (mov dx word[rax+58])
    (mov @chk_dot_message r11d) (jmp r11)))

(fn chk_dot_message () (declare (naked) (link-name "chk_dot_message"))
  (asm
    (test 128 r12d)
    (mov @chk_descend r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chk_directory_error r11d) (call r11) (mov @chk_descend r11d) (jmp r11)))

(fn chk_descend () (declare (naked) (link-name "chk_descend"))
  (asm
    (push r14) (push r15)
    (mov dword[@parent_dir] eax) (push rax)
    (mov dword[@scan_cluster] eax) (push rax)
    (mov dword[@scan_end] eax) (push rax)
    (movzx word[r14+26] eax) (mov eax dword[@parent_dir])
    (mov 92 byte[r13]) (lea [r13+1] r15d)
    (mov @chk_walk r11d) (call r11)
    (pop rax) (mov eax dword[@scan_end])
    (pop rax) (mov eax dword[@scan_cluster])
    (pop rax) (mov eax dword[@parent_dir])
    (pop r15) (pop r14)
    (mov @chk_next r11d) (jmp r11)))

(fn chk_warning () (declare (naked) (link-name "chk_warning"))
  (asm
    (test 4 r12d) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 4 r12d)
    (test 2 r12d) (mov @chk_warn_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 r12d) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_notice r11d) (jmp r11)))

(fn chk_warn_read () (declare (naked) (link-name "chk_warn_read"))
  (asm
    (mov @chk_warn esi) (mov @write r11d) (call r11) (mov @chk_notice r11d) (jmp r11)))

(fn chk_notice () (declare (naked) (link-name "chk_notice"))
  (asm
    (mov @chk_readonly esi) (mov @write r11d) (call r11) (mov @newline r11d) (jmp r11)))

; a repeated cluster or an unsafe directory prevents all changes.
(fn chk_problem () (declare (naked) (link-name "chk_problem"))
  (asm
    (test 32 r12d) (mov @chk_apply r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 byte[r14+11]) (mov @chk_protect r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp @chk_cross esi) (mov @chk_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chk_protect r11d) (jmp r11)))

(fn chk_protect () (declare (naked) (link-name "chk_protect"))
  (asm
    (or 16 r12d) (mov @chk_next r11d) (jmp r11)))

(fn chk_apply () (declare (naked) (link-name "chk_apply"))
  (asm
    (cmp @chk_subdir esi) (mov @chk_dir_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r12d eax) (and 82 eax) (cmp 2 eax) (mov @chk_diagnostic r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp @chk_link esi) (mov @chk_truncate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp @chk_first esi) (mov @chk_resize r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 word[r14+26]) (mov @chk_resize r11d) (jmp r11)))

(fn chk_resize () (declare (naked) (link-name "chk_resize"))
  (asm
    (mov r9d eax) (imul dword[@unit] eax) (mov eax dword[r14+28])
    (mov @chk_diagnostic r11d) (jmp r11)))

(fn chk_truncate () (declare (naked) (link-name "chk_truncate"))
  (asm
    (mov r8d eax) (mov dword[@end_link] edx) (mov @fat_write r11d) (call r11)
    (mov @chk_diagnostic r11d) (jmp r11)))

(fn chk_diagnostic () (declare (naked) (link-name "chk_diagnostic"))
  (asm
    (test 128 r12d)
    (mov @chk_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (push rsi) (mov @chk_warning r11d) (call r11) (pop rsi)
    (cmp @chk_size esi) (mov @chk_explain r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r9d r9d) (mov @chk_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_explain r11d) (jmp r11)))

(fn chk_explain () (declare (naked) (link-name "chk_explain"))
  (asm
    (push rsi) (mov @filter_detach r11d) (call r11)
    (mov @chk_name esi) (mov @write r11d) (call r11) (mov @newline r11d) (call r11) (mov @filter_attach r11d) (call r11)
    (pop rsi) (mov esi ebx) (mov @write r11d) (call r11)
    (cmp @chk_cross ebx) (mov @chk_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r8d eax) (mov @decimal r11d) (call r11) (mov @newline r11d) (call r11) (mov @chk_next r11d) (jmp r11)))

(fn chk_dir_abort () (declare (naked) (link-name "chk_dir_abort"))
  (asm
    (mov @chk_directory_error r11d) (call r11) (mov @chk_next r11d) (jmp r11)))

(fn chk_directory_error () (declare (naked) (link-name "chk_directory_error"))
  (asm
    (mov @chk_warning r11d) (call r11) (mov @filter_detach r11d) (call r11)
    (mov @chk_name esi) (mov @write r11d) (call r11) (mov @newline r11d) (call r11)
    (mov @chk_subdir esi) (mov @write r11d) (call r11) (mov @filter_attach r11d) (call r11) (mov @newline r11d) (jmp r11)))

; inspect every unclaimed fat slot once after scanning the directory.
(fn chk_space () (declare (naked) (link-name "chk_space"))
  (asm
    (mov @chk_marks edi) (bt ebx dword[rdi])
    (mov @chk_advance r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov ebx eax) (mov @fat_read r11d) (call r11)
    (test eax eax)
    (mov @chk_vacant r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@end_link] edx) (sub 8 edx) (cmp edx eax)
    (mov @chk_defect r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 byte[rbx+0x9d0000]) (inc dword[rbp+32])
    (cmp 2 eax)
    (mov @chk_tail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[@fat_limit] eax)
    (mov @chk_advance r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @chk_tail r11d) (jmp r11)))

(fn chk_vacant () (declare (naked) (link-name "chk_vacant"))
  (asm (inc dword[rbp+24]) (mov @chk_advance r11d) (jmp r11)))
(fn chk_defect () (declare (naked) (link-name "chk_defect"))
  (asm (inc dword[rbp+28]) (mov @chk_advance r11d) (jmp r11)))
(fn chk_tail () (declare (naked) (link-name "chk_tail"))
  (asm (inc dword[rbp+36]) (mov @chk_advance r11d) (jmp r11)))

(fn chk_advance () (declare (naked) (link-name "chk_advance"))
  (asm
    (inc ebx) (cmp dword[@fat_limit] ebx)
    (mov @chk_space r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (test 32 r12d)
    (mov @chk_prepared r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[rbp+32])
    (mov @chk_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_plan r11d) (call r11) (mov eax dword[rbp+44])
    (mov @chk_warning r11d) (call r11)
    (mov @filter_detach r11d) (call r11)
    (mov @column esi) (mov @write r11d) (call r11)
    (mov dword[rbp+32] eax) (mov @decimal r11d) (call r11)
    (mov @chk_lost esi) (mov @write r11d) (call r11)
    (mov dword[rbp+36] eax) (mov 1 edx) (test eax eax) (cmove edx eax)
    (mov @decimal r11d) (call r11)
    (mov @chk_chains esi) (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (test 16 r12d)
    (mov @chk_report r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[rbp+44])
    (mov @chk_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_question_line r11d) (jmp r11)))

; the us message layout gives every leading number a ten-column field.
(fn chk_row () (declare (naked) (link-name "chk_row"))
  (asm
    (push rax) (mov 9 ecx) (mov 10 edi)
    (mov @chk_width r11d) (jmp r11)))
(fn chk_width () (declare (naked) (link-name "chk_width"))
  (asm
    (xor edx edx) (div edi) (test eax eax)
    (mov @chk_padding r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ecx) (mov @chk_width r11d) (jmp r11)))
(fn chk_padding () (declare (naked) (link-name "chk_padding"))
  (asm
    (mov 32 al) (mov @putc r11d) (call r11) (dec ecx)
    (mov @chk_padding r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (pop rax) (mov @decimal r11d) (call r11)
    (mov @write r11d) (jmp r11)))
(fn chk_group () (declare (naked) (link-name "chk_group"))
  (asm
    (mov dword[rbx] eax) (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rsi) (mov @chk_in esi) (mov @chk_row r11d) (call r11)
    (mov dword[rbx+4] eax) (mov @decimal r11d) (call r11)
    (pop rsi) (mov @write r11d) (jmp r11)))

(fn chk_report () (declare (naked) (link-name "chk_report"))
  (asm
    (mov @newline r11d) (call r11)
    (mov dword[@fat_limit] eax) (sub 2 eax) (imul dword[@unit] eax)
    (mov @chk_total esi) (mov @chk_row r11d) (call r11)
    (mov ebp ebx) (mov @chk_hidden esi) (mov @chk_group r11d) (call r11)
    (add 8 ebx) (mov @chk_dirs esi) (mov @chk_group r11d) (call r11)
    (add 8 ebx) (mov @chk_users esi) (mov @chk_group r11d) (call r11)
    (mov @chk_recovered r11d) (call r11)
    (mov dword[rbp+28] eax) (test eax eax)
    (mov @chk_capacity r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (imul dword[@unit] eax) (mov @chk_bad esi) (mov @chk_row r11d) (call r11)
    (mov @chk_capacity r11d) (jmp r11)))

(fn chk_capacity () (declare (naked) (link-name "chk_capacity"))
  (asm
    (mov dword[rbp+24] eax) (imul dword[@unit] eax)
    (mov @chk_avail esi) (mov @chk_row r11d) (call r11)
    (mov dword[@unit] eax) (mov @chk_unit esi) (mov @chk_row r11d) (call r11)
    (mov dword[@fat_limit] eax) (sub 2 eax)
    (mov @chk_all esi) (mov @chk_row r11d) (call r11)
    (mov dword[rbp+24] eax) (mov @chk_free esi) (mov @chk_row r11d) (call r11)
    ; 640 kib conventional memory with the top-level psp at 1000h.
    (mov 0xa0000 eax) (mov @chk_memory esi) (mov @chk_row r11d) (call r11)
    (mov 640 eax) (sub dword[@bios_kib] eax) (shl 10 eax)
    (add dword[@arena_top] eax) (sub 0x610000 eax) (mov @free_msg esi) (mov @chk_row r11d) (call r11)
    (test 4 r12d)
    (mov @chk_no_fix r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chk_spec esi) (lea [rsi+2] eax) (cmp 58 byte[rsi+1]) (cmove eax esi)
    (cmp 0 byte[rsi])
    (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_files r11d) (jmp r11)))

; return 255 only when validation refused a requested repair.
(fn chk_no_fix () (declare (naked) (link-name "chk_no_fix"))
  (asm
    (test 16 r12d)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 255 byte[@errorlevel]) (mov @prompt r11d) (jmp r11)))

; search ordinary files relative to the shell directory after the
; independent whole-volume scan. the parsed parent stays in resolved.
(fn chk_files () (declare (naked) (link-name "chk_files"))
  (asm
    (push rsi) (mov @newline r11d) (call r11) (pop rsi)
    (mov @chk_spec esi) (mov 1 r12d) (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @chk_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ebp ebp)
    (mov @lookup r11d) (call r11)
    (mov @chk_candidate r11d) (jmp r11)))

(fn chk_missing () (declare (naked) (link-name "chk_missing"))
  (asm
    (movzx byte[rsi] ebx)
    (mov @newline r11d) (call r11)
    (mov @missing esi) (mov @chk_path eax) (cmp 92 ebx) (cmove eax esi)
    (mov @chk_stderr r11d) (jmp r11)))

(fn chk_candidate () (declare (naked) (link-name "chk_candidate"))
  (asm
    (test eax eax)
    (mov @chk_finished r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 22 byte[r14+11])
    (mov @chk_again r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11) (test eax eax)
    (mov @chk_again r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 1 ebp) (mov 1 r9d) (movzx word[r14+26] eax) (test eax eax)
    (mov @chk_again r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_runs r11d) (jmp r11)))

(fn chk_runs () (declare (naked) (link-name "chk_runs"))
  (asm
    (lea [rax+1] ebx) (mov @fat_read r11d) (call r11)
    (cmp dword[@fat_limit] eax)
    (mov @chk_extent r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp ebx eax)
    (mov @chk_runs r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r9d) (mov @chk_runs r11d) (jmp r11)))

(fn chk_extent () (declare (naked) (link-name "chk_extent"))
  (asm
    (cmp 1 r9d)
    (mov @chk_again r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 2 ebp)
    (mov dword[@volume_id] eax) (add 64 eax) (mov @putc r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (mov @resolved esi) (mov @write r11d) (call r11)
    (cmp 1 dword[@path_len])
    (mov @chk_print_run r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 al) (mov @putc r11d) (call r11)
    (mov @chk_print_run r11d) (jmp r11)))

(fn chk_print_run () (declare (naked) (link-name "chk_print_run"))
  (asm
    (mov @show_name r11d) (call r11)
    (mov @chk_contains esi) (mov @write r11d) (call r11)
    (mov r9d eax) (mov @decimal r11d) (call r11)
    (mov @chk_blocks esi) (mov @write r11d) (call r11)
    (mov @chk_again r11d) (jmp r11)))

(fn chk_again () (declare (naked) (link-name "chk_again"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @chk_candidate r11d) (jmp r11)))

(fn chk_finished () (declare (naked) (link-name "chk_finished"))
  (asm
    (test 2 ebp)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @crlf esi) (test ebp ebp)
    (mov @chk_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chk_contiguous esi) (mov @write r11d) (call r11)
    (mov @filter_success r11d) (jmp r11)))

(static chk_question (Str 56) (declare (used) (link-name "chk_question")) "\r\n\r\nConvert lost chains to files (Y/N)?")
(static chk_freed (Str 40) (declare (used) (link-name "chk_freed")) " bytes disk space freed\r\n")
(static chk_potential (Str 48) (declare (used) (link-name "chk_potential")) " bytes disk space would be freed\r\n")
(static chk_saved (Str 32) (declare (used) (link-name "chk_saved")) " recovered files\r\n")
(static chk_would (Str 32) (declare (used) (link-name "chk_would")) " bytes would be in ")
(static chk_full (Str 104) (declare (used) (link-name "chk_full")) "   Insufficient room in root directory\r\n   Move files from root directory and repeat CHKDSK\r\n")

; chkdsk owns the recover buffer while scanning the volume. a byte
; per orphan records membership, a predecessor, and an edge to cut.
(fn chk_plan () (declare (naked) (link-name "chk_plan"))
  (asm
    (mov 2 ebx) (mov @chk_edges r11d) (jmp r11)))

(fn chk_edges () (declare (naked) (link-name "chk_edges"))
  (asm
    (cmp 0 byte[rbx+0x9d0000]) (mov @chk_next_edge r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx eax) (mov @fat_read r11d) (call r11)
    (cmp dword[@fat_limit] eax) (mov @chk_tail_edge r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 byte[rax+0x9d0000]) (mov @chk_tail_edge r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 2 byte[rax+0x9d0000]) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 2 byte[rax+0x9d0000]) (mov @chk_next_edge r11d) (jmp r11)))

(fn chk_tail_edge () (declare (naked) (link-name "chk_tail_edge"))
  (asm
    (mov dword[@end_link] edx) (sub 7 edx)
    (cmp edx eax) (mov @chk_next_edge r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (or 4 byte[rbx+0x9d0000]) (mov @chk_next_edge r11d) (jmp r11)))

(fn chk_next_edge () (declare (naked) (link-name "chk_next_edge"))
  (asm
    (inc ebx) (cmp dword[@fat_limit] ebx) (mov @chk_edges r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 2 ebx) (mov dword[rbp+32] r8d) (xor r9d r9d)
    (mov @chk_heads r11d) (jmp r11)))

; accumulate the length of every disjoint chain. a cycle leaves
; uncounted units in r8d and prevents any repair.
(fn chk_heads () (declare (naked) (link-name "chk_heads"))
  (asm
    (mov byte[rbx+0x9d0000] al) (and 3 al) (cmp 1 al) (mov @chk_next_head r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc r9d) (mov ebx eax) (xor edi edi)
    (mov @chk_distance r11d) (jmp r11)))

(fn chk_distance () (declare (naked) (link-name "chk_distance"))
  (asm
    (dec r8d) (mov @fail r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (inc edi) (mov @fat_read r11d) (call r11)
    (cmp dword[@fat_limit] eax) (mov @chk_length r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 byte[rax+0x9d0000]) (mov @chk_distance r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chk_length r11d) (jmp r11)))

(fn chk_length () (declare (naked) (link-name "chk_length"))
  (asm
    (mov 0x9d2000 edx) (mov di word[rdx+rbx*2]) (mov @chk_next_head r11d) (jmp r11)))

(fn chk_next_head () (declare (naked) (link-name "chk_next_head"))
  (asm
    (inc ebx) (cmp dword[@fat_limit] ebx) (mov @chk_heads r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (test r8d r8d) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r9d dword[rbp+36]) (mov @success r11d) (jmp r11)))

; promptyn reads a whole line and checks the first character.
(fn chk_question_line () (declare (naked) (link-name "chk_question_line"))
  (asm
    (mov @chk_question esi) (mov @write r11d) (call r11) (xor ebx ebx)
    (mov @chk_response r11d) (jmp r11)))

(fn chk_response () (declare (naked) (link-name "chk_response"))
  (asm
    (push rbx) (mov @ed_get r11d) (call r11) (pop rbx)
    (test eax eax) (mov @chk_cancel r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (cmp 3 al) (mov @chk_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 al) (mov @chk_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al) (mov @chk_response r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (cmp 13 al) (mov @chk_decide r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ebx ebx) (cmove eax ebx) (mov @chk_response r11d) (jmp r11)))

(fn chk_decide () (declare (naked) (link-name "chk_decide"))
  (asm
    (mov @newline r11d) (call r11) (and 223 bl)
    (cmp 78 bl) (mov @chk_discard r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 89 bl) (mov @chk_question_line r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chk_slots r11d) (call r11) (test eax eax) (mov @chk_no_room r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[rbp+36] eax) (mov eax dword[rbp+40])
    (mov @chk_commit r11d) (jmp r11)))

(fn chk_no_room () (declare (naked) (link-name "chk_no_room"))
  (asm
    (mov @filter_detach r11d) (call r11) (mov @chk_full esi) (mov @write r11d) (call r11) (mov @filter_attach r11d) (call r11) (mov @newline r11d) (call r11)
    (mov @chk_cancel r11d) (jmp r11)))

(fn chk_cancel () (declare (naked) (link-name "chk_cancel"))
  (asm
    (test 2 r12d) (mov @chk_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 16 r12d) (mov @chk_report r11d) (jmp r11)))

(fn chk_discard () (declare (naked) (link-name "chk_discard"))
  (asm
    (mov dword[rbp+32] eax) (imul dword[@unit] eax)
    (mov @chk_potential esi) (mov @chk_freed edx)
    (test 2 r12d) (cmovne edx esi) (mov @chk_row r11d) (call r11)
    (mov @chk_commit r11d) (jmp r11)))

; an orphan prompt deferred all edits. replay the checked regular
; entries with separate statistics and without duplicating diagnostics.
(fn chk_commit () (declare (naked) (link-name "chk_commit"))
  (asm
    (test 2 r12d) (mov @chk_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rbp) (push r12) (mov 130 r12d) (mov 0x9d9000 ebp)
    (xor eax eax) (mov eax dword[@parent_dir])
    (mov ebp edi) (mov 12 ecx) (rep stosd)
    (mov @chk_marks edi) (mov 256 ecx) (rep stosd)
    (mov @chk_name r15d) (add 3 r15d)
    (mov @chk_walk r11d) (call r11)
    (pop r12) (pop rbp) (mov 2 ebx) (mov 0 dword[@fast_used])
    (mov @chk_links r11d) (jmp r11)))

(fn chk_links () (declare (naked) (link-name "chk_links"))
  (asm
    (movzx byte[rbx+0x9d0000] eax) (test eax eax) (mov @chk_next_link r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor edx edx) (cmp 0 dword[rbp+40]) (mov @chk_set_link r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 4 eax) (mov @chk_next_link r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@end_link] edx) (mov @chk_set_link r11d) (jmp r11)))

(fn chk_set_link () (declare (naked) (link-name "chk_set_link"))
  (asm
    (mov ebx eax) (mov @fat_write r11d) (call r11) (mov @chk_next_link r11d) (jmp r11)))

(fn chk_next_link () (declare (naked) (link-name "chk_next_link"))
  (asm
    (inc ebx) (cmp dword[@fat_limit] ebx) (mov @chk_links r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0 dword[rbp+40]) (mov @chk_create r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rbp+32] eax) (add eax dword[rbp+24])
    (mov @chk_report r11d) (jmp r11)))

; count all vacant root slots and index occupied filennnn.chk names.
(fn chk_slots () (declare (naked) (link-name "chk_slots"))
  (asm
    (mov dword[@root_dir] esi) (xor edi edi) (mov 10000 ebx)
    (mov @chk_slot r11d) (jmp r11)))

(fn chk_slot () (declare (naked) (link-name "chk_slot"))
  (asm
    (cmp 0 byte[rsi]) (mov @chk_free_slot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 229 byte[rsi]) (mov @chk_free_slot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x454c4946 dword[rsi]) (mov @chk_slot_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rsi+8] eax) (and 0xffffff eax)
    (cmp 0x4b4843 eax) (mov @chk_slot_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor eax eax) (mov 4 ecx)
    (mov @chk_slot_digit r11d) (jmp r11)))

(fn chk_slot_digit () (declare (naked) (link-name "chk_slot_digit"))
  (asm
    (movzx byte[rsi+rcx] edx) (sub 48 edx)
    (cmp 9 edx) (mov @chk_slot_next r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (imul 10 eax eax) (add edx eax) (inc ecx)
    (cmp 8 ecx) (mov @chk_slot_digit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0 byte[rax+0x9d6000]) (mov @chk_slot_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[rax+0x9d6000]) (dec ebx) (mov @chk_slot_next r11d) (jmp r11)))

(fn chk_free_slot () (declare (naked) (link-name "chk_free_slot"))
  (asm
    (inc edi) (mov @chk_slot_next r11d) (jmp r11)))

(fn chk_slot_next () (declare (naked) (link-name "chk_slot_next"))
  (asm
    (add 32 esi) (cmp dword[@root_end] esi) (mov @chk_slot r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[rbp+36] edi) (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[rbp+36] ebx) (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn chk_create () (declare (naked) (link-name "chk_create"))
  (asm
    (mov 2 ebx) (mov dword[@root_dir] edi) (xor r9d r9d)
    (mov @chk_find_head r11d) (jmp r11)))

(fn chk_find_head () (declare (naked) (link-name "chk_find_head"))
  (asm
    (cmp dword[@fat_limit] ebx) (mov @chk_report r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 0x9d2000 edx) (movzx word[rdx+rbx*2] r8d)
    (test r8d r8d) (mov @chk_seek_slot r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc ebx) (mov @chk_find_head r11d) (jmp r11)))

(fn chk_seek_slot () (declare (naked) (link-name "chk_seek_slot"))
  (asm
    (cmp 0 byte[rdi]) (mov @chk_seek_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 229 byte[rdi]) (mov @chk_seek_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 32 edi) (mov @chk_seek_slot r11d) (jmp r11)))

(fn chk_seek_name () (declare (naked) (link-name "chk_seek_name"))
  (asm
    (cmp 0 byte[r9+0x9d6000]) (mov @chk_emit_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r9d) (mov @chk_seek_name r11d) (jmp r11)))

(fn chk_emit_file () (declare (naked) (link-name "chk_emit_file"))
  (asm
    (mov edi r10d) (mov 8 ecx) (xor eax eax) (rep stosd)
    (mov 0x454c4946 dword[r10]) (mov 0x4b4843 dword[r10+8])
    (mov bx word[r10+26]) (imul dword[@unit] r8d) (mov r8d dword[r10+28])
    (mov @fat_stamp r11d) (call r11)
    (lea [rdi-24] esi) (mov r9d eax) (mov 10 ecx) (mov 4 r8d)
    (mov @chk_put_digit r11d) (jmp r11)))

(fn chk_put_digit () (declare (naked) (link-name "chk_put_digit"))
  (asm
    (xor edx edx) (div ecx) (add 48 dl) (dec esi) (mov dl byte[rsi])
    (dec r8d) (mov @chk_put_digit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc r9d) (inc ebx) (mov @chk_find_head r11d) (jmp r11)))

(fn chk_recovered () (declare (naked) (link-name "chk_recovered"))
  (asm
    (cmp 0 dword[rbp+40]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[rbp+32] eax) (imul dword[@unit] eax)
    (mov @chk_would esi) (mov @chk_in edx)
    (test 2 r12d) (cmovne edx esi) (mov @chk_row r11d) (call r11)
    (mov dword[rbp+40] eax) (mov @decimal r11d) (call r11)
    (mov @chk_saved esi) (mov @write r11d) (jmp r11)))
