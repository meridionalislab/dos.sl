; Copyright (c) 2026 David Lucius Severus

; sys, after ibm and microsoft's cmd/sys/sys1.asm and sys2.asm.
; keep input bytes separate from the destination and volume snapshot.
(static sys_required (Str 32) (declare (used) (link-name "sys_required")) "Required parameter missing\r\n")
(static sys_default (Str 32) (declare (used) (link-name "sys_default")) "Cannot specify default drive\r\n")
(static sys_alias (Str 48) (declare (used) (link-name "sys_alias")) "Cannot SYS a SUBSTed or ASSIGNed drive\r\n")
(static sys_missing (Str 32) (declare (used) (link-name "sys_missing")) "No system on default drive\r\n")
(static sys_bad_path (Str 24) (declare (used) (link-name "sys_bad_path")) "Extended Error 238\r\n")
(static sys_full (Str 48) (declare (used) (link-name "sys_full")) "No room for system on destination disk\r\n")
(static sys_ok (Str 24) (declare (used) (link-name "sys_ok")) "System transferred\r\n")
(static sys_bios (Str 16) (declare (used) (link-name "sys_bios")) "A:\\IO.SYS")
(static sys_dos (Str 16) (declare (used) (link-name "sys_dos")) "A:\\MSDOS.SYS")
(fn sys_command () (declare (naked) (link-name "sys_command"))
  (asm
    (mov dword[@cmd_start] esi) (add 3 esi) (mov 0 byte[@errorlevel])
    (xor ebp ebp) (xor r13d r13d)
    (mov @sys_arg r11d) (jmp r11)))

(fn sys_arg () (declare (naked) (link-name "sys_arg"))
  (asm
    (mov @parser_skip r11d) (call r11)
    (mov esi r12d) (lodsb) (test al al) (mov @sys_target r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r13d edi) (shl 8 edi) (add 0x9e6000 edi)
    (mov @file_argument r11d) (call r11)
    (cmp @file_extra edx) (mov @e2b_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test edx edx) (mov @sys_bad_arg r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2 ebp) (mov @sys_after r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 58 word[r9+1]) (mov @sys_bad_arg r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[r9] eax) (sub 65 eax) (cmp 25 eax) (mov @sys_bad_arg r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @sys_after r11d) (jmp r11)))

(fn sys_after () (declare (naked) (link-name "sys_after"))
  (asm
    (xor edx edx) (mov @file_after r11d) (call r11)
    (mov @sys_arg r11d) (jmp r11)))

(fn sys_bad_arg () (declare (naked) (link-name "sys_bad_arg"))
  (asm
    (mov dword[@cmd_start] eax) (add 3 eax)
    (test ebp ebp) (cmove eax r12d) (mov @file_format edx)
    (mov @e2b_syntax r11d) (jmp r11)))

(fn sys_target () (declare (naked) (link-name "sys_target"))
  (asm
    (mov @sys_required esi) (test ebp ebp) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 word[r9+1]) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[r9] ebx) (sub 65 ebx) (cmp 25 ebx) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (inc ebx) (cmp 2 ebp) (mov @sys_source r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[@default_drive] eax) (inc eax)
    (mov @sys_default esi) (cmp ebx eax) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 0x3a40 eax) (mov eax dword[0x9e6000])
    (mov @sys_source r11d) (jmp r11)))

(fn sys_source () (declare (naked) (link-name "sys_source"))
  (asm
    (mov @sys_bad_path esi)
    (cmp 58 byte[0x9e6001]) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[0x9e6000] ebp) (sub 65 ebp) (cmp 25 ebp) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (inc ebp)
    (mov ebx eax) (mov @map_drive r11d) (call r11)
    (mov @invalid_drive esi) (cmp 1 eax) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sys_alias esi) (cmp 2 ebx)
    (mov @chk_stderr r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ebx eax) (mov @assigned_drive r11d) (call r11) (cmp ebx eax)
    (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @drive_row r11d) (call r11) (cmp 0 byte[rax])
    (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ebx dword[0x9e6240])
    (mov ebp eax) (mov @map_drive r11d) (call r11)
    (mov @invalid_drive esi) (cmp 1 eax) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sys_missing esi) (cmp 0xaa55 word[0x9efffe]) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov 0x9e6000 edi) (mov 54 ecx) (xor eax eax) (repne scasb) (mov @chk_stderr r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi) (mov edi dword[0x9e6200])
    (mov @sys_bios esi) (add 2 esi) (mov 8 ecx) (rep movsb)
    (mov 0x9e6000 esi) (mov @source_file r11d) (call r11)
    (test eax eax) (mov @sys_no_files r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] eax) (cmp 1536 eax) (mov @sys_no_files r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 65536 eax) (mov @sys_no_files r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax dword[0x9e621c]) (mov 0xc00000 edi) (mov @read_file r11d) (call r11)
    (cmp 4 word[0xc00003]) (mov @sys_no_files r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sys_kernel r11d) (jmp r11)))

(fn sys_no_files () (declare (naked) (link-name "sys_no_files"))
  (asm
    (mov @sys_missing esi) (mov @chk_stderr r11d) (jmp r11)))

(fn sys_kernel () (declare (naked) (link-name "sys_kernel"))
  (asm
    (mov dword[0x9e6200] edi)
    (mov @sys_dos esi) (add 2 esi) (mov 11 ecx) (rep movsb)
    (mov 0x9e6000 esi) (mov @source_file r11d) (call r11)
    (test eax eax) (mov @sys_no_files r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] eax) (test eax eax) (mov @sys_no_files r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 65536 eax) (mov @sys_no_files r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax dword[0x9e623c]) (mov 0xc10000 edi) (mov @read_file r11d) (call r11))
  (asm
    (mov dword[0x9e6240] eax) (mov @volume_select r11d) (call r11)
    (mov dword[0x9e6240] eax) (cmp dword[@volume_id] eax)
    (mov @sys_no_room r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 512 dword[@sector_width]) (mov @sys_no_room r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@volume_base] eax) (cmp 41 byte[rax+38]) (mov @sys_no_room r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 65536 dword[@unit]) (mov @sys_no_room r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[@root_end] eax) (sub dword[@root_dir] eax) (cmp 96 eax) (mov @sys_no_room r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @fat_mirrors r11d) (call r11)
    (test eax eax) (mov @sys_no_room r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @rc_owners r11d) (call r11)
    (test eax eax) (mov @sys_no_room r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sys_begin r11d) (jmp r11)))

; the volume is private until the shell commits it. roll back all edits
; on a failed ownership check, a directory shortage or a bad boot unit.
(fn sys_begin () (declare (naked) (link-name "sys_begin"))
  (asm
    (mov dword[@volume_base] esi) (mov 0x1400000 edi) (mov dword[@disk_size] ecx) (rep movsb)
    (mov 0 dword[@fast_used])
    (mov @sys_bios esi) (mov @sys_remove r11d) (call r11)
    (test eax eax) (mov @sys_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sys_dos esi) (mov @sys_remove r11d) (call r11)
    (test eax eax) (mov @sys_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9e621c] eax) (mov @cluster_count r11d) (call r11)
    (mov eax ebx) (mov dword[0x9e623c] eax) (mov @cluster_count r11d) (call r11)
    (add eax ebx) (mov @free_clusters r11d) (call r11)
    (cmp ebx eax) (mov @sys_abort r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10))
  (asm
    (mov dword[@root_dir] esi) (mov @sys_vacate r11d) (call r11)
    (test eax eax) (mov @sys_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@root_dir] esi) (add 32 esi) (mov @sys_vacate r11d) (call r11)
    (test eax eax) (mov @sys_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1536 eax) (mov @cluster_count r11d) (call r11)
    (lea [rax+2] r12d) (mov 2 ebx)
    (mov @sys_unit r11d) (jmp r11)))

(fn sys_abort () (declare (naked) (link-name "sys_abort"))
  (asm
    (mov 0x1400000 esi) (mov dword[@volume_base] edi) (mov dword[@disk_size] ecx) (rep movsb)
    (mov 0 dword[@fast_used])
    (mov @sys_no_room r11d) (jmp r11)))

(fn sys_no_room () (declare (naked) (link-name "sys_no_room"))
  (asm
    (mov @sys_full esi) (mov @chk_stderr r11d) (jmp r11)))

(fn sys_remove () (declare (naked) (link-name "sys_remove"))
  (asm
    (mov @sys_disk_name r11d) (call r11)
    (test eax eax) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11)
    (test eax eax) (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 24 byte[r14+11]) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11)
    (test eax eax) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] r12d) (mov 229 byte[r14])
    (mov @release r11d) (call r11)
    (mov @success r11d) (jmp r11)))

(fn sys_vacate () (declare (naked) (link-name "sys_vacate"))
  (asm
    (cmp 0 byte[rsi]) (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 229 byte[rsi]) (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@root_dir] edi) (add 64 edi)
    (mov @sys_slot r11d) (jmp r11)))

(fn sys_slot () (declare (naked) (link-name "sys_slot"))
  (asm
    (cmp dword[@root_end] edi) (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 229 byte[rdi]) (mov @sys_move r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rdi]) (mov @sys_last r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 32 edi) (mov @sys_slot r11d) (jmp r11)))

(fn sys_last () (declare (naked) (link-name "sys_last"))
  (asm
    (lea [rdi+32] eax) (cmp dword[@root_end] eax) (mov @sys_move r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 0 byte[rax]) (mov @sys_move r11d) (jmp r11)))

(fn sys_move () (declare (naked) (link-name "sys_move"))
  (asm
    (mov esi eax) (mov 32 ecx) (rep movsb) (mov 229 byte[rax])
    (mov @success r11d) (jmp r11)))

; ebx runs over the three boot sectors. r12 is the first cluster past them.
(fn sys_unit () (declare (naked) (link-name "sys_unit"))
  (asm
    (cmp r12d ebx) (mov @sys_write r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov ebx eax) (mov @fat_read r11d) (call r11)
    (test eax eax) (mov @sys_next_unit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@end_link] edx) (sub 8 edx) (cmp edx eax) (mov @sys_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax ebp) (mov 2 r13d) (xor r14d r14d)
    (mov @sys_prev r11d) (jmp r11)))

(fn sys_prev () (declare (naked) (link-name "sys_prev"))
  (asm
    (cmp dword[@fat_limit] r13d) (mov @sys_first r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov r13d eax) (mov @fat_read r11d) (call r11)
    (cmp ebx eax) (mov @sys_free r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r13d) (mov @sys_prev r11d) (jmp r11)))

(fn sys_first () (declare (naked) (link-name "sys_first"))
  (asm
    (mov dword[@root_dir] r14d)
    (mov @sys_owner r11d) (jmp r11)))

(fn sys_owner () (declare (naked) (link-name "sys_owner"))
  (asm
    (cmp dword[@root_end] r14d) (mov @sys_abort r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 byte[r14]) (mov @sys_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 229 byte[r14]) (mov @sys_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp bx word[r14+26]) (mov @sys_regular r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sys_skip r11d) (jmp r11)))

(fn sys_skip () (declare (naked) (link-name "sys_skip"))
  (asm
    (add 32 r14d) (mov @sys_owner r11d) (jmp r11)))

(fn sys_regular () (declare (naked) (link-name "sys_regular"))
  (asm
    (test 24 byte[r14+11]) (mov @sys_abort r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11)
    (test eax eax) (mov @sys_abort r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sys_free r11d) (jmp r11)))

(fn sys_free () (declare (naked) (link-name "sys_free"))
  (asm
    (mov r12d r9d)
    (mov @sys_find_free r11d) (jmp r11)))

(fn sys_find_free () (declare (naked) (link-name "sys_find_free"))
  (asm
    (cmp dword[@fat_limit] r9d) (mov @sys_abort r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov r9d eax) (mov @fat_read r11d) (call r11)
    (test eax eax) (mov @sys_relocate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r9d) (mov @sys_find_free r11d) (jmp r11)))

(fn sys_relocate () (declare (naked) (link-name "sys_relocate"))
  (asm
    (mov r9d eax) (mov @cluster_address r11d) (call r11)
    (mov eax edi) (mov ebx eax) (mov @cluster_address r11d) (call r11)
    (mov eax esi) (mov dword[@unit] ecx) (rep movsb)
    (mov ebp edx) (mov r9d eax) (mov @fat_write r11d) (call r11)
    (test r14d r14d) (mov @sys_head r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r13d eax) (mov r9d edx) (mov @fat_write r11d) (call r11)
    (mov @sys_release r11d) (jmp r11)))

(fn sys_head () (declare (naked) (link-name "sys_head"))
  (asm
    (mov r9w word[r14+26]) (mov @sys_release r11d) (jmp r11)))

(fn sys_release () (declare (naked) (link-name "sys_release"))
  (asm
    (mov ebx eax) (xor edx edx) (mov @fat_write r11d) (call r11)
    (mov @sys_next_unit r11d) (jmp r11)))

(fn sys_next_unit () (declare (naked) (link-name "sys_next_unit"))
  (asm
    (inc ebx) (mov @sys_unit r11d) (jmp r11)))

; the validated free count covers both files. the first allocation begins
; at cluster two. copy the original boot program and retain the volume bpb.
(fn sys_write () (declare (naked) (link-name "sys_write"))
  (asm
    (mov @sys_bios esi) (mov @sys_disk_name r11d) (call r11)
    (mov 0x9e6200 r15d) (mov 0xc00000 ebp) (mov dword[@root_dir] r13d)
    (mov @sys_publish r11d) (call r11)
    (mov @sys_dos esi) (mov @sys_disk_name r11d) (call r11)
    (mov 0x9e6220 r15d) (mov 0xc10000 ebp) (mov dword[@root_dir] r13d) (add 32 r13d)
    (mov @sys_publish r11d) (call r11))
  (asm
    (mov 0x9efe00 esi) (mov dword[@volume_base] edi) (mov 11 ecx) (rep movsb)
    (add 51 esi) (add 51 edi) (mov 450 ecx) (rep movsb)
    (mov dword[@volume_base] edi) (xor eax eax) (mov 128 edx) (cmp 248 byte[rdi+21]) (cmove edx eax)
    (mov al byte[rdi+36]) (mov 0 dword[@fast_used])
    (mov @sys_ok esi) (mov @chk_stderr r11d) (jmp r11)))

(fn sys_publish () (declare (naked) (link-name "sys_publish"))
  (asm
    (mov r15d edi) (xor eax eax) (mov 28 ecx) (rep stosb)
    (mov r15d r10d) (mov @fat_stamp r11d) (call r11)
    (mov dword[r15+28] eax) (mov @cluster_count r11d) (call r11)
    (mov eax r12d) (mov @copy_start r11d) (call r11)
    (mov 7 byte[r13+11]) (ret)))

; the source lookups may have selected the other mounted disk. the
; two system files always belong to the same explicit destination.
(fn sys_disk_name () (declare (naked) (link-name "sys_disk_name"))
  (asm
    (mov 0x9e6300 edi) (mov dword[0x9e6240] eax) (add 64 al)
    (stosb) (inc esi)
    (mov @sys_disk_path r11d) (jmp r11)))

(fn sys_disk_path () (declare (naked) (link-name "sys_disk_path"))
  (asm
    (lodsb) (stosb) (test al al) (mov @sys_disk_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x9e6300 esi) (mov @single_name r11d) (jmp r11)))
