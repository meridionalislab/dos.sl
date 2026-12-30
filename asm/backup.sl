; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft dos 4.00 packed backup / restore. each .001 pair
; combines a complete directory chain with a contiguous file stream.
(static bk_missing_src (Str 40) (declare (used) (link-name "bk_missing_src")) "\r\nNo source drive specified\r\n")
(static bk_missing_dst (Str 40) (declare (used) (link-name "bk_missing_dst")) "\r\nNo target drive specified\r\n")
(static bk_invalid (Str 40) (declare (used) (link-name "bk_invalid")) "\r\nInvalid drive specification\r\n")
(static bk_same (Str 48) (declare (used) (link-name "bk_same")) "\r\nSource and target drives are the same\r\n")
(static bk_source (Str 96) (declare (used) (link-name "bk_source")) "\r\nInsert backup source diskette in drive A:\r\nPress any key to continue . . .\r\n")
(static bk_warning (Str 168) (declare (used) (link-name "bk_warning")) "\r\nInsert backup diskette 01 in drive B:\r\n\r\nWARNING! Files in the target drive\r\nB:\\ root directory will be erased\r\nPress any key to continue . . .\r\n")
(static bk_last (Str 96) (declare (used) (link-name "bk_last")) "\r\nInsert last backup diskette in drive B:\r\nPress any key to continue . . .\r\n")
(static bk_wrong (Str 48) (declare (used) (link-name "bk_wrong")) "\r\nLast backup diskette not inserted\r\n")
(static bk_no_files (Str 56) (declare (used) (link-name "bk_no_files")) "\r\nWARNING! No files were found to back up\r\n")
(static bk_dest (Str 48) (declare (used) (link-name "bk_dest")) "\r\nTarget cannot be used for backup\r\n")
(static bk_begin (Str 48) (declare (used) (link-name "bk_begin")) "\r\n*** Backing up files to drive B: ***\r\n")
(static bk_title (Str 32) (declare (used) (link-name "bk_title")) "Diskette Number: 01\r\n")
(static bk_signature (Str 16) (declare (used) (link-name "bk_signature")) "BACKUP  ")
(static bk_label (Str 16) (declare (used) (link-name "bk_label")) "BACKUP  001")
(static bk_control (Str 24) (declare (used) (link-name "bk_control")) "B:\\CONTROL.001")
(static bk_payload (Str 24) (declare (used) (link-name "bk_payload")) "B:\\BACKUP.001")
(static bk_system (Str 72) (declare (used) (link-name "bk_system")) "IBMBIO  COMIBMDOS  COMIO      SYSMSDOS   SYSCOMMAND COMCMD     EXE")
(static rt_source (Str 96) (declare (used) (link-name "rt_source")) "\r\nInsert backup diskette 01 in drive B:\r\nPress any key to continue . . .\r\n")
(static rt_target (Str 96) (declare (used) (link-name "rt_target")) "\r\nInsert restore target in drive A:\r\nPress any key to continue . . .\r\n")
(static rt_empty (Str 48) (declare (used) (link-name "rt_empty")) "\r\nSource does not contain backup files\r\n")
(static rt_no_files (Str 56) (declare (used) (link-name "rt_no_files")) "\r\nWARNING! No files were found to restore\r\n")
(static rt_full (Str 40) (declare (used) (link-name "rt_full")) "\r\nInsufficient disk space\r\n")
(static rt_fail (Str 32) (declare (used) (link-name "rt_fail")) "\r\nFile creation error\r\n")
(static rt_date (Str 40) (declare (used) (link-name "rt_date")) "\r\n*** Files were backed up ")
(static rt_title (Str 80) (declare (used) (link-name "rt_title")) " ***\r\n\r\n*** Restoring files from drive B: ***\r\nDiskette: 01\r\n")
(static rt_warning (Str 24) (declare (used) (link-name "rt_warning")) "\r\nWARNING! File ")
(static rt_readonly (Str 32) (declare (used) (link-name "rt_readonly")) "\r\nis a read-only file\r\n")
(static rt_newer (Str 48) (declare (used) (link-name "rt_newer")) "\r\nwas changed after it was backed up\r\n")
(static rt_replace (Str 32) (declare (used) (link-name "rt_replace")) "Replace the file (Y/N)?\r\n")

; the command state at 9f1f00h is private to this foreground request.
; +00 flags, +04 control size, +08 stream size, +0c last directory,
; +10 new file count, +14 first new directory, +18 path length,
; +1c count on entering a directory. bit 4 identifies restore.

(fn backup_command () (declare (naked) (link-name "backup_command"))
  (asm
    (xor eax eax) (mov 6 ecx)
    (mov @bk_start r11d) (jmp r11)))

(fn restore_command () (declare (naked) (link-name "restore_command"))
  (asm
    (mov 16 eax) (mov 7 ecx)
    (mov @bk_start r11d) (jmp r11)))

(fn bk_start () (declare (naked) (link-name "bk_start"))
  (asm
    (mov dword[@cmd_start] esi) (add ecx esi)
    (mov 0x9f1f00 edi) (stosd) (xor eax eax) (mov 23 ecx) (rep stosd)
    (xor ebp ebp) (xor r13d r13d)
    (mov @bk_arg r11d) (jmp r11)))

(fn bk_arg () (declare (naked) (link-name "bk_arg"))
  (asm
    (mov @parser_skip r11d) (call r11)
    (mov esi r15d) (lodsb) (test al al)
    (mov @bk_drives r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9f1000 edi) (mov 0x9f1100 eax) (test r13d r13d) (cmovne eax edi)
    (mov @file_argument r11d) (call r11)
    (test edx edx)
    (mov @bk_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp @file_switch edx)
    (mov @bk_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2 r13d))
  (asm
    (mov @bk_positional r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rbx+2] eax) (cmp esi eax)
    (mov @bk_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rbx+1] al) (and 223 al) (mov 1 ecx) (cmp 83 al)
    (mov @bk_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 2 ecx) (cmp 77 al)
    (mov @bk_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 4 ecx) (test 16 byte[0x9f1f00]))
  (asm
    (mov @rt_option r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 65 al)
    (mov @bk_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bk_flag r11d) (jmp r11)))

(fn rt_option () (declare (naked) (link-name "rt_option"))
  (asm
    (cmp 78 al)
    (mov @bk_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 8 ecx) (cmp 80 al)
    (mov @bk_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bk_flag r11d) (jmp r11)))

(fn bk_flag () (declare (naked) (link-name "bk_flag"))
  (asm
    (test ecx dword[0x9f1f00])
    (mov @bk_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or ecx dword[0x9f1f00])
    (mov @bk_next r11d) (jmp r11)))

(fn bk_positional () (declare (naked) (link-name "bk_positional"))
  (asm
    (mov r9d edi) (xor r8d r8d)
    (mov @file_fold r11d) (call r11)
    (mov @bk_next r11d) (jmp r11)))

(fn bk_next () (declare (naked) (link-name "bk_next"))
  (asm
    (mov @file_format edx) (mov esi eax) (sub r15d eax) (cmp 127 eax)
    (mov @bk_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 1 edx) (mov @file_after r11d) (call r11)
    (mov @bk_arg r11d) (jmp r11)))

(fn bk_syntax () (declare (naked) (link-name "bk_syntax"))
  (asm
    (mov esi ecx) (sub r15d ecx) (mov edx esi)
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov r15d esi) (mov @volume_char r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @bk_error r11d) (jmp r11)))

(fn bk_drives () (declare (naked) (link-name "bk_drives"))
  (asm
    (mov @bk_missing_src esi) (test r13d r13d)
    (mov @bk_message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_missing_dst esi) (cmp 2 r13d)
    (mov @bk_message r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 0x9f1000 edi) (mov 0x9f1100 r15d)
    (test 16 byte[0x9f1f00])
    (mov @bk_drive_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9f1100 edi) (mov 0x9f1000 r15d)
    (mov @bk_drive_check r11d) (jmp r11)))

(fn bk_drive_check () (declare (naked) (link-name "bk_drive_check"))
  (asm
    (mov @file_format edx) (mov r15d esi)
    (cmp 58 byte[r15+1])
    (mov @bk_bad_target r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[r15+2])
    (mov @bk_bad_target r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bk_same esi) (mov word[rdi] ax) (cmp ax word[r15])
    (mov @bk_message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_invalid esi) (cmp 0x3a41 ax)
    (mov @bk_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 66 byte[r15]))
  (asm
    (mov @bk_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[0x9e5180])
    (mov @bk_message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x2000000 dword[@output_file])
    (mov @bk_message r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 dword[@joined])
    (mov @bk_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 eax) (mov @assigned_drive r11d) (call r11)
    (cmp 1 eax))
  (asm
    (mov @bk_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 eax) (mov @assigned_drive r11d) (call r11)
    (cmp 2 eax)
    (mov @bk_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[0x9f1f00])
    (mov @rt_start r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bk_run r11d) (jmp r11)))

(fn bk_bad_target () (declare (naked) (link-name "bk_bad_target"))
  (asm
    (lodsb) (test al al)
    (mov @bk_bad_target r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi)
    (mov @bk_syntax r11d) (jmp r11)))

(fn bk_stderr () (declare (naked) (link-name "bk_stderr"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (jmp r11)))

(fn bk_key () (declare (naked) (link-name "bk_key"))
  (asm
    (mov @bk_stderr r11d) (call r11)
    (mov @ed_get r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (test 16 byte[0x9f1f00])
    (mov @bk_accept r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (mov @bk_accept r11d) (jmp r11)))

(fn bk_accept () (declare (naked) (link-name "bk_accept"))
  (asm
    (cmp 3 al)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn bk_message () (declare (naked) (link-name "bk_message"))
  (asm
    (mov @bk_stderr r11d) (call r11)
    (mov @bk_error r11d) (jmp r11)))

(fn bk_error () (declare (naked) (link-name "bk_error"))
  (asm
    (mov 4 al)
    (mov @bk_finish r11d) (jmp r11)))

(fn bk_cancel () (declare (naked) (link-name "bk_cancel"))
  (asm
    (mov 3 al)
    (mov @bk_finish r11d) (jmp r11)))

(fn bk_none () (declare (naked) (link-name "bk_none"))
  (asm
    (mov 1 al)
    (mov @bk_finish r11d) (jmp r11)))

(fn bk_done () (declare (naked) (link-name "bk_done"))
  (asm
    (xor al al)
    (mov @bk_finish r11d) (jmp r11)))

(fn bk_finish () (declare (naked) (link-name "bk_finish"))
  (asm
    (mov al byte[@errorlevel])
    (mov @volume_boot r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

; check the selected bpb, all fat replicas and the reverse ownership
; index before making a copy or opening any destination for writing.

(fn bk_check () (declare (naked) (link-name "bk_check"))
  (asm
    (mov @volume_select r11d) (call r11)
    (cmp 512 dword[@sector_width])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 8192 dword[@fat_limit])
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0x400000 dword[@disk_size])
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[@volume_base] esi) (mov dword[@fat_table] edi)
    (mov byte[rsi+21] al) (cmp al byte[rdi])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 65535 word[rdi+1]))
  (asm
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add dword[@fat_stride] edi)
    (mov @fat_mirror r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rc_owners r11d) (jmp r11)))

(fn bk_snapshot () (declare (naked) (link-name "bk_snapshot"))
  (asm
    (mov dword[@volume_base] esi) (mov 0x2c00000 edi)
    (mov dword[@disk_size] ecx) (rep movsb) (ret)))

(fn bk_undo () (declare (naked) (link-name "bk_undo"))
  (asm
    (mov dword[@volume_base] edi) (mov 0x2c00000 esi)
    (mov dword[@disk_size] ecx) (rep movsb)
    (mov 0 dword[@fast_used]) (ret)))

; TODO: split files across diskettes when the target fills. increment
; the disk and file part numbers separately as in backup.h.

; create the 139-byte header or extend the last verified directory.
; select all source files before asking to erase the root of drive b.
(fn bk_run () (declare (naked) (link-name "bk_run"))
  (asm
    (mov @bk_source esi) (mov @bk_key r11d) (call r11)
    (test eax eax)
    (mov @bk_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 4 byte[0x9f1f00])
    (mov @bk_append r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x2800000 edi) (mov 139 ecx) (xor eax eax) (rep stosb)
    (mov 139 byte[0x2800000]) (mov @bk_signature esi)
    (mov 0x2800001 edi) (mov 8 ecx) (rep movsb)
    (mov 1 byte[0x2800009]) (mov 255 byte[0x280008a])
    (mov 139 dword[0x9f1f04]))
  (asm
    (mov @bk_gather r11d) (jmp r11)))

(fn bk_append () (declare (naked) (link-name "bk_append"))
  (asm
    (mov @bk_last esi) (mov @bk_key r11d) (call r11)
    (test eax eax)
    (mov @bk_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_load r11d) (call r11)
    (mov @bk_wrong esi) (test eax eax)
    (mov @bk_message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_gather r11d) (jmp r11)))

(fn bk_gather () (declare (naked) (link-name "bk_gather"))
  (asm
    (mov dword[0x9f1f04] eax) (mov eax dword[0x9f1f14])
    (mov 1 eax) (mov @bk_check r11d) (call r11)
    (test eax eax)
    (mov @bk_reject r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9f1000 esi) (mov @comp_mask1 edi)
    (mov @comp_directory r11d) (call r11)
    (test eax eax)
    (mov @bk_no_match r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov dword[@path_len] ecx) (dec ecx) (cmp 63 ecx)
    (mov @bk_reject r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10))
  (asm
    (mov ecx dword[0x9f1f18]) (mov @resolved esi) (inc esi)
    (mov 0x9f1300 edi) (rep movsb)
    (mov @attrib_visited edi) (xor eax eax) (mov 256 ecx) (rep stosd)
    (mov @bk_walk r11d) (call r11)
    (test eax eax)
    (mov @bk_reject r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[0x9f1f10])
    (mov @bk_no_match r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 4 byte[0x9f1f00])
    (mov @bk_write r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov @bk_warning esi) (mov @bk_key r11d) (call r11)
    (test eax eax)
    (mov @bk_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_write r11d) (jmp r11)))

(fn bk_no_match () (declare (naked) (link-name "bk_no_match"))
  (asm
    (mov @bk_no_files esi) (mov @write r11d) (call r11)
    (mov @bk_none r11d) (jmp r11)))

(fn bk_reject () (declare (naked) (link-name "bk_reject"))
  (asm
    (mov @bk_dest esi)
    (mov @bk_message r11d) (jmp r11)))

; a first pass collects files in directory order. a second pass
; descends into child directories with an independent search cursor.

(fn bk_walk () (declare (naked) (link-name "bk_walk"))
  (asm
    (mov @attrib_visited edi) (mov dword[@parent_dir] eax)
    (bts eax dword[rdi])
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[0x9f1f10] eax) (mov eax dword[0x9f1f1c])
    (xor r12d r12d) (mov @xc_pattern r11d) (call r11)
    (mov @bk_first r11d) (jmp r11)))

(fn bk_first () (declare (naked) (link-name "bk_first"))
  (asm
    (mov @lookup r11d) (call r11)
    (mov @bk_entry r11d) (jmp r11)))

(fn bk_next_entry () (declare (naked) (link-name "bk_next_entry"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @bk_entry r11d) (jmp r11)))

(fn bk_entry () (declare (naked) (link-name "bk_entry"))
  (asm
    (test eax eax)
    (mov @bk_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 byte[r14])
    (mov @bk_next_entry r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r14+11] eax) (and 24 eax) (cmp r12d eax)
    (mov @bk_next_entry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r12d r12d)
    (mov @bk_child r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 2 byte[0x9f1f00]))
  (asm
    (mov @bk_exclude r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 32 byte[r14+11])
    (mov @bk_next_entry r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_exclude r11d) (jmp r11)))

(fn bk_exclude () (declare (naked) (link-name "bk_exclude"))
  (asm
    (cmp 0 dword[@parent_dir])
    (mov @bk_add r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bk_system ebx) (mov 6 edx)
    (mov @bk_reserved r11d) (jmp r11)))

(fn bk_reserved () (declare (naked) (link-name "bk_reserved"))
  (asm
    (mov ebx esi) (mov r14d edi) (mov 11 ecx) (repe cmpsb)
    (mov @bk_next_entry r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 11 ebx) (dec edx)
    (mov @bk_reserved r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bk_add r11d) (jmp r11)))

(fn bk_end () (declare (naked) (link-name "bk_end"))
  (asm
    (test r12d r12d)
    (mov @success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 1 byte[0x9f1f00])
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @attrib_children r11d) (call r11)
    (mov @bk_first r11d) (jmp r11)))

(fn bk_child () (declare (naked) (link-name "bk_child"))
  (asm
    (mov @check_child r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9f1f18] eax) (lea [rax+0x9f1300] edi)
    (test eax eax)
    (mov @bk_descend r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 byte[rdi]) (inc edi)
    (mov @bk_descend r11d) (jmp r11)))

(fn bk_descend () (declare (naked) (link-name "bk_descend"))
  (asm
    (xor ecx ecx) (mov @search_name r11d) (call r11)
    (sub 0x9f1300 edi) (cmp 63 edi)
    (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (push r14) (push r12)
    (mov dword[@parent_dir] eax) (push rax)
    (mov dword[@scan_cluster] eax) (push rax)
    (mov dword[@scan_end] eax) (push rax)
    (mov dword[0x9f1f18] eax) (push rax)
    (mov edi dword[0x9f1f18]) (movzx word[r14+26] eax) (mov eax dword[@parent_dir])
    (mov @bk_walk r11d) (call r11)
    (pop rdx) (mov edx dword[0x9f1f18]))
  (asm
    (pop rdx) (mov edx dword[@scan_end])
    (pop rdx) (mov edx dword[@scan_cluster])
    (pop rdx) (mov edx dword[@parent_dir])
    (pop r12) (pop r14) (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @xc_pattern r11d) (call r11)
    (mov @bk_next_entry r11d) (jmp r11)))

; the directory block is 70 bytes and each complete first part takes
; 34 bytes. a file can fill the entire 12-byte name field.

(fn bk_add () (declare (naked) (link-name "bk_add"))
  (asm
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x300000 eax) (sub dword[0x9f1f08] eax) (cmp eax dword[r14+28])
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[0x9f1f04] ebx) (mov dword[0x9f1f10] eax) (cmp dword[0x9f1f1c] eax)
    (mov @bk_file r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0xbff98 ebx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10))
  (asm
    (mov dword[0x9f1f0c] eax) (test eax eax)
    (mov @bk_block r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx dword[rax+0x2800042])
    (mov @bk_block r11d) (jmp r11)))

(fn bk_block () (declare (naked) (link-name "bk_block"))
  (asm
    (mov ebx dword[0x9f1f0c]) (lea [rbx+0x2800000] edi)
    (mov 70 ecx) (xor eax eax) (rep stosb) (mov -1 dword[rdi-4])
    (sub 70 edi) (mov 70 al) (stosb)
    (mov 0x9f1300 esi) (mov dword[0x9f1f18] ecx) (rep movsb)
    (add 70 ebx)
    (mov @bk_file r11d) (jmp r11)))

(fn bk_file () (declare (naked) (link-name "bk_file"))
  (asm
    (cmp 0xbffde ebx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rbx+0x2800000] edi) (add 34 ebx) (mov ebx dword[0x9f1f04])
    (mov edi ebx) (mov 34 ecx) (xor eax eax) (rep stosb)
    (lea [rbx+1] edi) (mov 34 byte[rbx])
    (mov @search_name r11d) (call r11)
    (mov 3 byte[rbx+13]) (mov 1 word[rbx+18])
    (mov dword[r14+28] eax) (mov eax dword[rbx+14]) (mov eax dword[rbx+24])
    (mov dword[0x9f1f08] edi) (mov edi dword[rbx+20]) (add eax dword[0x9f1f08])
    (mov byte[r14+11] al) (mov al byte[rbx+28]))
  (asm
    (mov dword[r14+22] eax) (mov eax dword[rbx+30])
    (mov dword[0x9f1f0c] eax) (inc word[rax+0x2800040])
    (mov dword[0x9f1f10] eax) (shl 2 eax) (mov r14d dword[rax+0x28c0000]) (inc dword[0x9f1f10])
    (add 0x2900000 edi) (mov @read_file r11d) (call r11)
    (mov @bk_next_entry r11d) (jmp r11)))

; preserve subdirectories on the target. an lfn set cannot be safely
; detached from its short entry, so leave the volume untouched.

(fn bk_write () (declare (naked) (link-name "bk_write"))
  (asm
    (mov 2 eax) (mov @bk_check r11d) (call r11)
    (test eax eax)
    (mov @bk_reject r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_snapshot r11d) (call r11)
    (mov 0 dword[@fast_used])
    (test 4 byte[0x9f1f00])
    (mov @bk_pair r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@root_dir] r14d)
    (mov @bk_erase r11d) (jmp r11)))

(fn bk_erase () (declare (naked) (link-name "bk_erase"))
  (asm
    (cmp dword[@root_end] r14d)
    (mov @bk_label_start r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 byte[r14])
    (mov @bk_label_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 229 byte[r14])
    (mov @bk_erase_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 15 byte[r14+11])
    (mov @bk_rollback r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 byte[r14+11])
    (mov @bk_erase_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 8 byte[r14+11]))
  (asm
    (mov @bk_delete r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @bk_rollback r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] r12d) (mov @release r11d) (call r11)
    (mov @bk_delete r11d) (jmp r11)))

(fn bk_delete () (declare (naked) (link-name "bk_delete"))
  (asm
    (mov 229 byte[r14])
    (mov @bk_erase_next r11d) (jmp r11)))

(fn bk_erase_next () (declare (naked) (link-name "bk_erase_next"))
  (asm
    (add 32 r14d)
    (mov @bk_erase r11d) (jmp r11)))

(fn bk_label_start () (declare (naked) (link-name "bk_label_start"))
  (asm
    (mov dword[@root_dir] edi)
    (mov @bk_find_slot r11d) (jmp r11)))

(fn bk_find_slot () (declare (naked) (link-name "bk_find_slot"))
  (asm
    (cmp dword[@root_end] edi)
    (mov @bk_rollback r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 byte[rdi])
    (mov @bk_set_label r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 229 byte[rdi])
    (mov @bk_set_label r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 32 edi)
    (mov @bk_find_slot r11d) (jmp r11)))

(fn bk_set_label () (declare (naked) (link-name "bk_set_label"))
  (asm
    (mov edi r10d) (xor eax eax) (mov 8 ecx) (rep stosd)
    (mov r10d edi) (mov @bk_label esi) (mov 11 ecx) (rep movsb)
    (mov 40 byte[rdi]) (mov @fat_stamp r11d) (call r11)
    (cmp 41 byte[0x2000026])
    (mov @bk_pair r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bk_label esi) (mov 0x200002b edi) (mov 11 ecx) (rep movsb)
    (mov @bk_pair r11d) (jmp r11)))

(fn bk_pair () (declare (naked) (link-name "bk_pair"))
  (asm
    (mov 0x9f1800 edi) (xor eax eax) (mov 8 ecx) (rep stosd)
    (mov @bk_payload esi) (mov dword[0x9f1f08] eax) (mov eax dword[0x9f181c])
    (mov 0x2900000 dword[0x9f1f34])
    (mov @bk_store r11d) (call r11)
    (test eax eax)
    (mov @bk_rollback r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_control esi) (mov dword[0x9f1f04] eax) (mov eax dword[0x9f181c])
    (mov 0x2800000 dword[0x9f1f34])
    (mov @bk_store r11d) (call r11)
    (test eax eax)
    (mov @bk_rollback r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (mov rsp rbp) (and -16 rsp)
    (mov dword[0x4ffffc] r11d) (call r11) (mov rbp rsp)
    (test eax eax)
    (mov @bk_rollback r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @volume_boot r11d) (call r11)
    (mov 0x28c0000 esi) (mov dword[0x9f1f10] ecx)
    (mov @bk_clear r11d) (jmp r11)))

(fn bk_store () (declare (naked) (link-name "bk_store"))
  (asm
    (xor r12d r12d) (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @bk_store_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 24 byte[r14+11])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 32 byte[r14+11])
    (mov @bk_store_ready r11d) (jmp r11)))

(fn bk_store_ready () (declare (naked) (link-name "bk_store_ready"))
  (asm
    (mov 0x9f1800 r15d) (mov dword[0x9f1f34] ebp)
    (mov @store_file r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov 33 byte[r13+11]) (mov r13d r10d) (mov @fat_stamp r11d) (call r11)
    (mov @success r11d) (jmp r11)))

(fn bk_rollback () (declare (naked) (link-name "bk_rollback"))
  (asm
    (mov @bk_undo r11d) (call r11)
    (mov @bk_reject r11d) (jmp r11)))

(fn bk_clear () (declare (naked) (link-name "bk_clear"))
  (asm
    (mov dword[rsi] edi) (add 4 esi) (and 223 byte[rdi+11])
    (dec ecx)
    (mov @bk_clear r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bk_begin esi) (mov @bk_stderr r11d) (call r11)
    (mov @bk_title esi) (mov @write r11d) (call r11)
    (mov dword[0x9f1f14] eax) (add 0x2800000 eax)
    (mov @bk_list r11d) (jmp r11)))

(fn bk_list () (declare (naked) (link-name "bk_list"))
  (asm
    (mov eax dword[0x9f1f24])
    (movzx word[rax+64] ecx) (mov ecx dword[0x9f1f2c])
    (add 70 eax) (mov eax dword[0x9f1f28])
    (mov @bk_list_file r11d) (jmp r11)))

(fn bk_list_file () (declare (naked) (link-name "bk_list_file"))
  (asm
    (mov @newline r11d) (call r11)
    (mov 92 al) (mov @putc r11d) (call r11)
    (mov dword[0x9f1f24] esi) (inc esi) (cmp 0 byte[rsi])
    (mov @bk_list_leaf r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @write r11d) (call r11)
    (mov 92 al) (mov @putc r11d) (call r11)
    (mov @bk_list_leaf r11d) (jmp r11)))

(fn bk_list_leaf () (declare (naked) (link-name "bk_list_leaf"))
  (asm
    (mov dword[0x9f1f28] esi) (inc esi)
    (mov 0x9f1500 edi) (mov 12 ecx) (rep movsb) (mov 0 byte[rdi])
    (mov 0x9f1500 esi) (mov @write r11d) (call r11)
    (add 34 dword[0x9f1f28]) (dec dword[0x9f1f2c])
    (mov @bk_list_file r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9f1f28] eax) (mov dword[0x9f1f04] ecx) (add 0x2800000 ecx) (cmp ecx eax)
    (mov @bk_list r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @bk_done r11d) (jmp r11)))

; TODO: prompt for the next disk and verify both sequence numbers
; before joining file parts. only a complete .001 set is accepted here.

; restore and backup /a share this reader. validate lengths, sequence
; numbers and directory links before writing to either drive.
(fn bk_load () (declare (naked) (link-name "bk_load"))
  (asm
    (mov 2 eax) (mov @bk_check r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_control esi) (mov @bk_open r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] eax) (cmp 209 eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0xc0000 eax))
  (asm
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax dword[0x9f1f04]) (mov 0x2800000 edi) (mov @read_file r11d) (call r11)
    (cmp 139 byte[0x2800000])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x2800001 esi) (mov @bk_signature edi) (mov 8 ecx) (repe cmpsb)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 1 byte[0x2800009])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (cmp 255 byte[0x280008a])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bk_payload esi) (mov @bk_open r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] eax) (cmp 0x300000 eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax dword[0x9f1f08])
    (movzx word[r14+24] eax) (mov eax dword[0x9f1f20])
    (mov 0x2900000 edi) (mov @read_file r11d) (call r11))
  (asm
    (mov 139 ebx) (xor ebp ebp)
    (mov @bk_verify r11d) (jmp r11)))

(fn bk_open () (declare (naked) (link-name "bk_open"))
  (asm
    (xor r12d r12d) (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 24 byte[r14+11])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (jmp r11)))

; ebx is a control offset, ebp the expected contiguous data offset.

(fn bk_verify () (declare (naked) (link-name "bk_verify"))
  (asm
    (mov ebx dword[0x9f1f0c]) (lea [rbx+70] ecx) (cmp dword[0x9f1f04] ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rbx+0x2800000] r14d) (cmp 70 byte[r14])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [r14+1] esi) (mov 63 edx) (xor r8d r8d)
    (cmp 0 byte[rsi])
    (mov @bk_verify_count r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_component r11d) (call r11)
    (test eax eax))
  (asm
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_verify_count r11d) (jmp r11)))

(fn bk_verify_count () (declare (naked) (link-name "bk_verify_count"))
  (asm
    (movzx word[r14+64] r12d) (imul 34 r12d eax)
    (add 70 ebx) (add eax ebx) (cmp dword[0x9f1f04] ebx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov -1 eax) (cmovb ebx eax)
    (cmp eax dword[r14+66])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 70 r14d) (test r12d r12d)
    (mov @bk_verify_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_verify_file r11d) (jmp r11)))

(fn bk_verify_file () (declare (naked) (link-name "bk_verify_file"))
  (asm
    (cmp 34 byte[r14])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 3 byte[r14+13])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 1 word[r14+18])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 0xffd8 word[r14+28])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp ebp dword[r14+20])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov dword[r14+14] eax) (cmp eax dword[r14+24])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add eax ebp)
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[0x9f1f08] ebp)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [r14+1] esi) (mov 12 edx) (mov 1 r8d)
    (mov @bk_component r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (add 34 r14d) (dec r12d)
    (mov @bk_verify_file r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bk_verify_next r11d) (jmp r11)))

(fn bk_verify_next () (declare (naked) (link-name "bk_verify_next"))
  (asm
    (cmp dword[0x9f1f04] ebx)
    (mov @bk_verify r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[0x9f1f08] ebp)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

; validate every path component as a literal short name. no separators
; are allowed in the file header. a directory must have room for nul.

(fn bk_component () (declare (naked) (link-name "bk_component"))
  (asm
    (xor r9d r9d) (mov 8 r13d)
    (mov @bk_byte r11d) (jmp r11)))

(fn bk_byte () (declare (naked) (link-name "bk_byte"))
  (asm
    (test edx edx)
    (mov @bk_field_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (dec edx) (test al al)
    (mov @bk_field_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @fail r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 92 al)
    (mov @bk_slash r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 al))
  (asm
    (mov @bk_dot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @illegal edi) (mov 15 ecx) (repne scasb)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r9d) (cmp r13d r9d)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @bk_byte r11d) (jmp r11)))

(fn bk_dot () (declare (naked) (link-name "bk_dot"))
  (asm
    (test r9d r9d)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 r13d)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor r9d r9d) (mov 3 r13d)
    (mov @bk_byte r11d) (jmp r11)))

(fn bk_slash () (declare (naked) (link-name "bk_slash"))
  (asm
    (test r8d r8d)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r9d r9d)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_component r11d) (jmp r11)))

(fn bk_field_end () (declare (naked) (link-name "bk_field_end"))
  (asm
    (test r8d r8d)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_field_done r11d) (jmp r11)))

(fn bk_field_done () (declare (naked) (link-name "bk_field_done"))
  (asm
    (test r9d r9d)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

; restore accepts only a validated disk sequence. stamp the restored
; entries with their saved dos local time and clear the archive bit.

(fn rt_start () (declare (naked) (link-name "rt_start"))
  (asm
    (mov @rt_source esi) (mov @bk_key r11d) (call r11)
    (test eax eax)
    (mov @bk_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rt_target esi) (mov @bk_key r11d) (call r11)
    (test eax eax)
    (mov @bk_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_load r11d) (call r11)
    (mov @rt_empty esi) (test eax eax)
    (mov @bk_message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (mov @rt_date esi) (mov @write r11d) (call r11)
    (mov dword[0x9f1f20] ebx) (mov 48 r9d)
    (mov ebx eax) (shr 5 eax) (and 15 eax) (mov @clock_pair r11d) (call r11)
    (mov 45 al) (mov @putc r11d) (call r11)
    (mov ebx eax) (and 31 eax) (mov @clock_pair r11d) (call r11)
    (mov 45 al) (mov @putc r11d) (call r11)
    (mov ebx eax) (shr 9 eax) (add 1980 eax) (mov @decimal r11d) (call r11))
  (asm
    (mov @rt_title esi) (mov @write r11d) (call r11)
    (mov 1 eax) (mov @bk_check r11d) (call r11)
    (mov @rt_fail esi) (test eax eax)
    (mov @bk_message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @bk_snapshot r11d) (call r11)
    (mov @rt_mask r11d) (call r11)
    (mov 0x280008b dword[0x9f1f24])
    (mov @rt_block r11d) (jmp r11)))

; keep the path prefix separate from the fcb mask for the last field.

(fn rt_mask () (declare (naked) (link-name "rt_mask"))
  (asm
    (mov 0x9f1100 esi) (mov @xc_leaf r11d) (call r11)
    (mov 0x9f1102 esi) (cmp 92 byte[rsi])
    (mov @rt_prefix r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi)
    (mov @rt_prefix r11d) (jmp r11)))

(fn rt_prefix () (declare (naked) (link-name "rt_prefix"))
  (asm
    (mov ebx ecx) (sub esi ecx)
    (mov @rt_pattern r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ecx) (mov ecx dword[0x9f1f18])
    (mov 0x9f1300 edi) (rep movsb)
    (mov @rt_pattern r11d) (jmp r11)))

(fn rt_pattern () (declare (naked) (link-name "rt_pattern"))
  (asm
    (mov @comp_mask1 edi) (mov 11 ecx) (mov 63 al) (rep stosb)
    (cmp 0 byte[rbx])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @comp_mask1 edi) (mov 11 ecx) (mov 32 al) (rep stosb)
    (mov ebx esi) (mov @comp_mask1 edi) (mov 8 ecx) (mov @comp_field r11d) (call r11)
    (cmp 46 al)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @comp_mask1 edi) (add 8 edi) (mov 3 ecx))
  (asm
    (mov @comp_field r11d) (jmp r11)))

; +24 current directory, +28 file header, +2c files remaining,
; +30 previous target entry. the destination path includes a:\.

(fn rt_block () (declare (naked) (link-name "rt_block"))
  (asm
    (mov dword[0x9f1f24] ebx)
    (movzx word[rbx+64] eax) (mov eax dword[0x9f1f2c])
    (lea [rbx+70] eax) (mov eax dword[0x9f1f28])
    (lea [rbx+1] esi) (mov dword[0x9f1f18] ecx)
    (test ecx ecx)
    (mov @rt_match_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9f1300 edi) (repe cmpsb)
    (mov @rt_next_block r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rt_match_path r11d) (jmp r11)))

(fn rt_match_path () (declare (naked) (link-name "rt_match_path"))
  (asm
    (cmp 0 byte[rsi])
    (mov @rt_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 1 byte[0x9f1f00])
    (mov @rt_next_block r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[0x9f1f18])
    (mov @rt_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 byte[rsi])
    (mov @rt_next_block r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rt_path r11d) (jmp r11)))

(fn rt_path () (declare (naked) (link-name "rt_path"))
  (asm
    (mov @xc_dst edi) (mov 0x005c3a41 dword[rdi]) (add 3 edi)
    (lea [rbx+1] esi) (cmp 0 byte[rsi])
    (mov @rt_leaf r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rt_copy_path r11d) (jmp r11)))

(fn rt_copy_path () (declare (naked) (link-name "rt_copy_path"))
  (asm
    (lodsb) (test al al)
    (mov @rt_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb)
    (mov @rt_copy_path r11d) (jmp r11)))

(fn rt_separator () (declare (naked) (link-name "rt_separator"))
  (asm
    (mov 92 al) (stosb)
    (mov @rt_leaf r11d) (jmp r11)))

(fn rt_leaf () (declare (naked) (link-name "rt_leaf"))
  (asm
    (mov edi dword[@xc_right]) (cmp 0 dword[0x9f1f2c])
    (mov @rt_next_block r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rt_file r11d) (jmp r11)))

(fn rt_next_block () (declare (naked) (link-name "rt_next_block"))
  (asm
    (mov dword[0x9f1f24] ebx) (mov dword[rbx+66] eax) (cmp -1 eax)
    (mov @rt_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 0x2800000 eax) (mov eax dword[0x9f1f24])
    (mov @rt_block r11d) (jmp r11)))

(fn rt_next_file () (declare (naked) (link-name "rt_next_file"))
  (asm
    (add 34 dword[0x9f1f28]) (dec dword[0x9f1f2c])
    (mov @rt_next_block r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rt_file r11d) (jmp r11)))

; match the saved 8.3 name before constructing a new directory.

(fn rt_name () (declare (naked) (link-name "rt_name"))
  (asm
    (mov dword[0x9f1f28] esi) (inc esi)
    (mov dword[@xc_right] edi) (mov 12 ecx) (rep movsb)
    (mov 0 byte[rdi]) (ret)))

(fn rt_file () (declare (naked) (link-name "rt_file"))
  (asm
    (mov @rt_name r11d) (call r11)
    (mov dword[@xc_right] esi) (mov 0x9f1400 edi)
    (mov 32 al) (mov 11 ecx) (rep stosb)
    (mov 0x9f1400 edi) (mov 8 ecx) (mov @comp_field r11d) (call r11)
    (cmp 46 al)
    (mov @rt_match r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x9f1408 edi) (mov 3 ecx) (mov @comp_field r11d) (call r11)
    (mov @rt_match r11d) (jmp r11)))

(fn rt_match () (declare (naked) (link-name "rt_match"))
  (asm
    (mov @comp_mask1 esi) (mov 0x9f1400 edi) (mov 11 ecx)
    (mov @rt_byte r11d) (jmp r11)))

(fn rt_byte () (declare (naked) (link-name "rt_byte"))
  (asm
    (lodsb) (cmp 63 al)
    (mov @rt_advance r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp byte[rdi] al)
    (mov @rt_next_file r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rt_advance r11d) (jmp r11)))

(fn rt_advance () (declare (naked) (link-name "rt_advance"))
  (asm
    (inc edi) (dec ecx)
    (mov @rt_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 dword[0x9f1f30])
    (mov @xc_dst esi) (xor r12d r12d) (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @rt_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @rt_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r14d dword[0x9f1f30])
    (test 6 byte[0x9f1f00]))
  (asm
    (mov @rt_selected r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 2 byte[0x9f1f00])
    (mov @rt_next_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 32 byte[r14+11])
    (mov @rt_next_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rt_selected r11d) (jmp r11)))

(fn rt_missing () (declare (naked) (link-name "rt_missing"))
  (asm
    (test 6 byte[0x9f1f00])
    (mov @rt_selected r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 4 byte[0x9f1f00])
    (mov @rt_next_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rt_selected r11d) (jmp r11)))

(fn rt_selected () (declare (naked) (link-name "rt_selected"))
  (asm
    (mov dword[@xc_right] esi) (mov @xc_device r11d) (call r11)
    (test eax eax)
    (mov @rt_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9f1f30] r14d) (test r14d r14d)
    (mov @rt_create r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@output_file] r14d)
    (mov @rt_bad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 24 byte[r14+11])
    (mov @rt_bad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 8 byte[0x9f1f00]))
  (asm
    (mov @rt_create r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 1 byte[r14+11])
    (mov @rt_ask r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9f1f28] ebx) (mov dword[rbx+30] eax) (cmp eax dword[r14+22])
    (mov @rt_create r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @rt_ask r11d) (jmp r11)))

(fn rt_ask () (declare (naked) (link-name "rt_ask"))
  (asm
    (mov @rt_warning esi) (mov @bk_stderr r11d) (call r11)
    (mov dword[@xc_right] esi) (mov @bk_stderr r11d) (call r11)
    (mov dword[0x9f1f30] ebx) (mov @rt_readonly esi) (mov @rt_newer eax)
    (test 1 byte[rbx+11]) (cmove eax esi) (mov @bk_stderr r11d) (call r11)
    (mov @rt_replace esi) (mov @bk_stderr r11d) (call r11)
    (mov @ed_get r11d) (call r11)
    (test eax eax)
    (mov @rt_cancel r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (cmp 3 al))
  (asm
    (mov @rt_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 223 al) (cmp 78 al)
    (mov @rt_next_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 89 al)
    (mov @rt_ask r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rt_create r11d) (jmp r11)))

; store_file pads the final cluster. isolate that padding from the
; following file in the contiguous backup.001 stream.

(fn rt_create () (declare (naked) (link-name "rt_create"))
  (asm
    (mov @xc_ensure r11d) (call r11)
    (test eax eax)
    (mov @rt_bad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rt_name r11d) (call r11)
    (mov @xc_dst esi) (xor r12d r12d) (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @rt_bad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9f1f30] edi) (test edi edi)
    (mov @rt_stage r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 32 byte[rdi+11]))
  (asm
    (mov @rt_stage r11d) (jmp r11)))

(fn rt_stage () (declare (naked) (link-name "rt_stage"))
  (asm
    (mov 0x9f1800 edi) (xor eax eax) (mov 8 ecx) (rep stosd)
    (mov dword[0x9f1f28] ebx) (mov 0x9f1800 r15d)
    (mov dword[rbx+30] eax) (mov eax dword[r15+22])
    (mov dword[rbx+14] ecx) (mov ecx dword[r15+28])
    (mov dword[rbx+20] esi) (add 0x2900000 esi)
    (mov 0xc00000 edi) (mov edi ebp) (rep movsb)
    (mov @store_file r11d) (call r11)
    (test eax eax)
    (mov @rt_disk_full r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov dword[0x9f1f28] ebx) (mov byte[rbx+28] al) (and 223 al) (mov al byte[r13+11]))
  (asm
    (mov @xc_dst esi) (add 2 esi) (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (inc dword[0x9f1f10])
    (mov @rt_next_file r11d) (jmp r11)))

(fn rt_bad () (declare (naked) (link-name "rt_bad"))
  (asm
    (mov @bk_undo r11d) (call r11)
    (mov @rt_fail esi)
    (mov @bk_message r11d) (jmp r11)))

(fn rt_disk_full () (declare (naked) (link-name "rt_disk_full"))
  (asm
    (mov @bk_undo r11d) (call r11)
    (mov @rt_full esi)
    (mov @bk_message r11d) (jmp r11)))

(fn rt_cancel () (declare (naked) (link-name "rt_cancel"))
  (asm
    (mov @bk_undo r11d) (call r11)
    (mov @bk_cancel r11d) (jmp r11)))

(fn rt_end () (declare (naked) (link-name "rt_end"))
  (asm
    (mov @newline r11d) (call r11)
    (cmp 0 dword[0x9f1f10])
    (mov @bk_done r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @rt_no_files esi) (mov @bk_stderr r11d) (call r11)
    (mov @bk_none r11d) (jmp r11)))
