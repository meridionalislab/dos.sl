; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft us dos 4.00 fdisk. messages from usa-ms.msg.
(static fd_absent (Str 32) (declare (used) (link-name "fd_absent")) "No fixed disks present.\r\n")
(static fd_invalid (Str 24) (declare (used) (link-name "fd_invalid")) "Invalid parameter\r\n")
(static fd_range (Str 40) (declare (used) (link-name "fd_range")) "Parameter value not in allowed range - ")
(static fd_required (Str 32) (declare (used) (link-name "fd_required")) "Required parameter missing - ")
(static fd_read_error (Str 32) (declare (used) (link-name "fd_read_error")) "Error reading fixed disk.\r\n")
(static fd_write_error (Str 32) (declare (used) (link-name "fd_write_error")) "Error writing fixed disk.\r\n")
(static fd_banner (Str 176) (declare (used) (link-name "fd_banner")) "\r\n                              MS-DOS Version 4.00\r\n                            Fixed Disk Setup Program\r\n                        (C)Copyright Microsoft Corp. 1983, 1988\r\n")
(static fd_menu (Str 128) (declare (used) (link-name "fd_menu")) "\r\n                                 FDISK Options\r\n\r\n    Current fixed disk drive: 1\r\n\r\n    Choose one of the following:\r\n")
(static fd_options_text (Str 176) (declare (used) (link-name "fd_options_text")) "\r\n    1. Create DOS Partition or Logical DOS Drive\r\n    2. Set active partition\r\n    3. Delete DOS Partition or Logical DOS Drive\r\n    4. Display partition information\r\n")
(static fd_exit (Str 56) (declare (used) (link-name "fd_exit")) "\r\n    Press Esc to exit FDISK\r\n    Enter choice: [1] ")
(static fd_create (Str 136) (declare (used) (link-name "fd_create")) "\r\n                    Create DOS Partition or Logical DOS Drive\r\n\r\n    Current fixed disk drive: 1\r\n    Choose one of the following:\r\n")
(static fd_choices (Str 144) (declare (used) (link-name "fd_choices")) "\r\n    1. Create Primary DOS Partition\r\n    2. Create Extended DOS Partition\r\n    3. Create Logical DOS Drive(s) in the Extended DOS Partition\r\n")
(static fd_back (Str 48) (declare (used) (link-name "fd_back")) "\r\n    Press Esc to return to FDISK Options\r\n")
(static fd_choice (Str 24) (declare (used) (link-name "fd_choice")) "    Enter choice: [1] ")
(static fd_maximum (Str 152) (declare (used) (link-name "fd_maximum")) "    Do you wish to use the maximum available size for a Primary DOS Partition\r\n    and make the partition active (Y/N).....................? [Y] ")
(static fd_size (Str 40) (declare (used) (link-name "fd_size")) "    Enter partition size in Mbytes: [")
(static fd_close (Str 8) (declare (used) (link-name "fd_close")) "] ")
(static fd_information (Str 96) (declare (used) (link-name "fd_information")) "\r\n                          Display Partition Information\r\n\r\n    Current fixed disk drive: 1\r\n")
(static fd_none (Str 32) (declare (used) (link-name "fd_none")) "    No partitions defined\r\n")
(static fd_title (Str 80) (declare (used) (link-name "fd_title")) "    Partition Status   Type    Size in Mbytes   Percentage of Disk Used\r\n")
(static fd_primary (Str 40) (declare (used) (link-name "fd_primary")) "     C: 1        A    PRI DOS       ")
(static fd_inactive (Str 40) (declare (used) (link-name "fd_inactive")) "     C: 1             PRI DOS       ")
(static fd_extended (Str 40) (declare (used) (link-name "fd_extended")) "        2             EXT DOS       ")
(static fd_logical (Str 40) (declare (used) (link-name "fd_logical")) "                      LOG DOS       ")
(static fd_percent (Str 16) (declare (used) (link-name "fd_percent")) "        ")
(static fd_total (Str 32) (declare (used) (link-name "fd_total")) "    Total disk space is ")
(static fd_bytes (Str 40) (declare (used) (link-name "fd_bytes")) " Mbytes (1 Mbyte = 1048576 bytes)\r\n")
(static fd_active (Str 80) (declare (used) (link-name "fd_active")) "    Enter the number of the partition you want to make active...........: [1] ")
(static fd_made_active (Str 32) (declare (used) (link-name "fd_made_active")) "    Partition 1 made active\r\n")
(static fd_already_active (Str 72) (declare (used) (link-name "fd_already_active")) "    The only startable partition on Drive 1 is already set active.\r\n")
(static fd_no_active (Str 40) (declare (used) (link-name "fd_no_active")) "    No partitions to make active.\r\n")
(static fd_delete (Str 200) (declare (used) (link-name "fd_delete")) "\r\n    Delete DOS Partition or Logical DOS Drive\r\n    1.  Delete Primary DOS Partition\r\n    2.  Delete Extended DOS Partition\r\n    3.  Delete Logical DOS Drive(s) in the Extended DOS Partition\r\n")
(static fd_warning_pri (Str 72) (declare (used) (link-name "fd_warning_pri")) "    WARNING! Data in the deleted Primary DOS Partition will be lost.\r\n")
(static fd_warning_ext (Str 72) (declare (used) (link-name "fd_warning_ext")) "    WARNING! Data in the deleted Extended DOS Partition will be lost.\r\n")
(static fd_warning_log (Str 72) (declare (used) (link-name "fd_warning_log")) "    WARNING! Data in a deleted Logical DOS Drive will be lost.\r\n")
(static fd_continue (Str 64) (declare (used) (link-name "fd_continue")) "    Do you wish to continue (Y/N).................? [N] ")
(static fd_no_primary (Str 48) (declare (used) (link-name "fd_no_primary")) "    No Primary DOS Partition to delete.\r\n")
(static fd_no_extended (Str 48) (declare (used) (link-name "fd_no_extended")) "    No Extended DOS Partition to delete.\r\n")
(static fd_no_logical (Str 32) (declare (used) (link-name "fd_no_logical")) "    No logical drives defined\r\n")
(static fd_has_extended (Str 96) (declare (used) (link-name "fd_has_extended")) "    Cannot delete Primary DOS Partition on drive 1 when an Extended DOS Partition exists.\r\n")
(static fd_has_logical (Str 72) (declare (used) (link-name "fd_has_logical")) "    Cannot delete Extended DOS Partition while logical drives exist.\r\n")
(static fd_deleted_pri (Str 40) (declare (used) (link-name "fd_deleted_pri")) "    Primary DOS Partition deleted\r\n")
(static fd_deleted_ext (Str 40) (declare (used) (link-name "fd_deleted_ext")) "    Extended DOS Partition deleted\r\n")
(static fd_deleted_log (Str 24) (declare (used) (link-name "fd_deleted_log")) "    Drive deleted\r\n")
(static fd_created_pri (Str 40) (declare (used) (link-name "fd_created_pri")) "    Primary DOS Partition created\r\n")
(static fd_created_ext (Str 40) (declare (used) (link-name "fd_created_ext")) "    Extended DOS Partition created\r\n")
(static fd_created_log (Str 64) (declare (used) (link-name "fd_created_log")) "    Logical DOS Drive created, drive letters changed or added\r\n")
(static fd_duplicate_pri (Str 48) (declare (used) (link-name "fd_duplicate_pri")) "    Primary DOS Partition already exists.\r\n")
(static fd_duplicate_ext (Str 48) (declare (used) (link-name "fd_duplicate_ext")) "    Extended DOS Partition already exists.\r\n")
(static fd_no_space (Str 48) (declare (used) (link-name "fd_no_space")) "    No space to create a DOS partition.\r\n")
(static fd_need_primary (Str 88) (declare (used) (link-name "fd_need_primary")) "    Cannot create Extended DOS Partition without Primary DOS Partition on disk 1.\r\n")
(static fd_which (Str 72) (declare (used) (link-name "fd_which")) "    What drive do you want to delete...............................? [")

; the foreground fdisk state at 9f2f00h starts with disk, quiet, pri,
; ext and log as five dwords. cylinder limits and discovered exclusive
; ends follow at +14 through +28. proposed ends use +2c through +38.

(fn fdisk_command () (declare (naked) (link-name "fdisk_command"))
  (asm
    (mov 0x9f2f00 edi) (xor eax eax) (mov 40 ecx) (rep stosd)
    (mov dword[@cmd_start] esi) (add 5 esi)
    (mov @fd_arg r11d) (jmp r11)))

(fn fd_arg () (declare (naked) (link-name "fd_arg"))
  (asm
    (mov esi r15d) (mov @parser_skip r11d) (call r11)
    (mov esi ebx) (lodsb) (test al al)
    (mov @fd_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_scan r11d) (jmp r11)))

(fn fd_scan () (declare (naked) (link-name "fd_scan"))
  (asm
    (lodsb) (mov @file_delimiters edi) (mov 7 ecx) (repne scasb)
    (mov @fd_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (mov esi ecx) (sub ebx ecx)
    (cmp 47 byte[rbx])
    (mov @fd_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_extra edx) (cmp 0 dword[0x9f2f00])
    (mov @fd_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x9f2f00 edi) (mov 2 ebp)
    (mov @fd_number r11d) (jmp r11)))

(fn fd_switch () (declare (naked) (link-name "fd_switch"))
  (asm
    (mov @file_switch edx) (cmp 2 ecx)
    (mov @fd_long r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rbx+1] al) (and 223 al) (cmp 81 al)
    (mov @fd_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 dword[0x9f2f04])
    (mov @fd_next r11d) (jmp r11)))

(fn fd_long () (declare (naked) (link-name "fd_long"))
  (asm
    (cmp 4 ecx)
    (mov @fd_syntax r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[rbx] eax) (and 0xdfdfdfff eax)
    (xor edi edi) (mov 0x9f2f08 ebp) (cmp 0x4952502f eax) (cmove ebp edi)
    (add 4 ebp) (cmp 0x5458452f eax) (cmove ebp edi)
    (add 4 ebp) (cmp 0x474f4c2f eax) (cmove ebp edi)
    (test edi edi)
    (mov @fd_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_required edx) (cmp 4 ecx)
    (mov @fd_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_switch edx) (cmp 58 byte[rbx+4])
    (mov @fd_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (add 5 ebx) (mov 4000 ebp)
    (mov @fd_number r11d) (jmp r11)))

(fn fd_number () (declare (naked) (link-name "fd_number"))
  (asm
    (mov @file_format edx) (cmp esi ebx)
    (mov @fd_syntax r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (xor ecx ecx)
    (mov @fd_digit r11d) (jmp r11)))

(fn fd_digit () (declare (naked) (link-name "fd_digit"))
  (asm
    (movzx byte[rbx] eax) (sub 48 eax) (cmp 9 eax)
    (mov @fd_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (imul 10 rcx rcx) (add rax rcx) (mov ecx eax) (cmp rax rcx)
    (mov @fd_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc ebx) (cmp esi ebx)
    (mov @fd_digit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @fd_range edx) (test ecx ecx)
    (mov @fd_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp ebp ecx)
    (mov @fd_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ecx dword[rdi]))
  (asm
    (mov @fd_next r11d) (jmp r11)))

(fn fd_next () (declare (naked) (link-name "fd_next"))
  (asm
    (xor edx edx) (mov @file_after r11d) (call r11)
    (mov @fd_arg r11d) (jmp r11)))

(fn fd_syntax () (declare (naked) (link-name "fd_syntax"))
  (asm
    (mov esi ecx) (sub r15d ecx) (mov edx esi)
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov r15d esi) (mov @volume_char r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @fd_quiet_status r11d) (jmp r11)))

(fn fd_ready () (declare (naked) (link-name "fd_ready"))
  (asm
    (mov dword[0x9f2f08] eax) (or dword[0x9f2f0c] eax) (or dword[0x9f2f10] eax)
    (mov @fd_invalid esi) (cmp 0 dword[0x9f2f00])
    (mov @fd_check_menu r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax)
    (mov @fd_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_capacity r11d) (jmp r11)))

(fn fd_check_menu () (declare (naked) (link-name "fd_check_menu"))
  (asm
    (test eax eax)
    (mov @fd_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_capacity r11d) (jmp r11)))

(fn fd_capacity () (declare (naked) (link-name "fd_capacity"))
  (asm
    (xor edi edi) (xor esi esi) (xor edx edx) (mov @fd_io r11d) (call r11)
    (mov @fd_absent esi) (test eax eax)
    (mov @fd_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_invalid esi) (cmp 1 dword[0x9f2f00])
    (mov @fd_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (xor edx edx) (mov 1008 ecx) (div ecx) (dec eax) (mov eax dword[0x9f2f14])
    (cmp 0 dword[0x9f2f00])
    (mov @fd_execute r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_banner esi) (mov @write r11d) (call r11)
    (mov @fd_options r11d) (jmp r11)))

(fn fd_execute () (declare (naked) (link-name "fd_execute"))
  (asm
    (mov @fd_open r11d) (call r11)
    (mov @fd_read_error esi) (test eax eax)
    (mov @fd_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 128 dword[0x9f2f3c]) (mov @fd_create_set r11d) (call r11)
    (test eax eax)
    (mov @fd_disk_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[0x38001c2])
    (mov @fd_quiet_status r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @filter_success r11d) (jmp r11)))

(fn fd_disk_error () (declare (naked) (link-name "fd_disk_error"))
  (asm
    (mov 1 dword[0x9f2f04]) (mov @fd_write_error esi)
    (mov @fd_error r11d) (jmp r11)))

(fn fd_error () (declare (naked) (link-name "fd_error"))
  (asm
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @fd_quiet_status r11d) (jmp r11)))

(fn fd_quiet_status () (declare (naked) (link-name "fd_quiet_status"))
  (asm
    (mov byte[0x9f2f04] al) (mov al byte[@errorlevel])
    (mov @prompt r11d) (jmp r11)))

; shared callback takes operation, absolute sector and a bounded slot.
; a and b have separate ata and fat interfaces and are never selected.

(fn fd_io () (declare (naked) (link-name "fd_io"))
  (asm
    (push rbp) (mov rsp rbp) (and -16 rsp)
    (mov dword[0x4fffec] r11d) (call r11) (mov rbp rsp) (pop rbp) (ret)))

(fn fd_read () (declare (naked) (link-name "fd_read"))
  (asm
    (mov 1 edi)
    (mov @fd_io r11d) (jmp r11)))

(fn fd_submit () (declare (naked) (link-name "fd_submit"))
  (asm
    (mov 2 edi) (mov @fd_io r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 3 edi) (xor esi esi) (xor edx edx)
    (mov @fd_io r11d) (jmp r11)))

(fn fd_empty () (declare (naked) (link-name "fd_empty"))
  (asm
    (push rdi) (mov 512 ecx) (xor eax eax) (repe scasb) (pop rdi)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 512 ecx) (mov 246 al) (repe scasb)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn fd_blank () (declare (naked) (link-name "fd_blank"))
  (asm
    (mov 30 edx) (mov @fd_read r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x3803c00 edi)
    (mov @fd_empty r11d) (jmp r11)))

; encode a complete chs and lba record. r12d is the starting cylinder,
; r13d the exclusive end, ecx the relative lba and dl the type.
; dos volumes skip a track. the extended container starts at head 0.

(fn fd_record () (declare (naked) (link-name "fd_record"))
  (asm
    (mov 0 dword[rdi]) (mov dl byte[rdi+4]) (mov 15 byte[rdi+5])
    (mov ecx dword[rdi+8]) (mov r12d eax) (mov al byte[rdi+3])
    (shr 8 eax) (shl 6 eax) (or 1 eax) (mov al byte[rdi+2])
    (lea [r13-1] eax) (mov al byte[rdi+7])
    (shr 8 eax) (shl 6 eax) (or 63 eax) (mov al byte[rdi+6])
    (mov r13d eax) (sub r12d eax) (imul 1008 eax eax)
    (cmp 5 dl)
    (mov @fd_length r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 63 eax) (mov 1 byte[rdi+1])
    (mov @fd_length r11d) (jmp r11)))

(fn fd_length () (declare (naked) (link-name "fd_length"))
  (asm
    (mov eax dword[rdi+12]) (ret)))

; check each packed entry against a freshly encoded sector range.
; the 15 bytes after the boot indicator have no hidden padding.

(fn fd_verify () (declare (naked) (link-name "fd_verify"))
  (asm
    (movzx byte[r14+6] eax) (and 192 eax) (shl 2 eax)
    (movzx byte[r14+7] r13d) (add eax r13d) (inc r13d)
    (cmp r12d r13d)
    (mov @fail r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp dword[0x9f2f14] r13d)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0x3803e00 edi) (mov @fd_record r11d) (call r11)
    (inc edi) (lea [r14+1] esi) (mov 15 ecx) (repe cmpsb)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn fd_verify_dos () (declare (naked) (link-name "fd_verify_dos"))
  (asm
    (movzx byte[r14+4] edx) (cmp 1 edx)
    (mov @fd_verify_data r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 edx)
    (mov @fd_verify_data r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_verify_data r11d) (jmp r11)))

(fn fd_verify_data () (declare (naked) (link-name "fd_verify_data"))
  (asm
    (mov 63 ecx)
    (mov @fd_verify r11d) (jmp r11)))

(fn fd_open () (declare (naked) (link-name "fd_open"))
  (asm
    (mov 0x9f2f18 edi) (mov 5 ecx) (xor eax eax) (rep stosd)
    (xor esi esi) (xor edx edx) (mov @fd_read r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x3800000 edi) (xor eax eax) (mov 512 ecx) (repe scasb)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xaa55 word[0x38001fe])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x38001de edi) (mov 32 ecx) (repe scasb)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov 0x38001be edi) (mov 32 ecx) (repe scasb)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x38001be r14d) (test 127 byte[r14])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor r12d r12d) (mov @fd_verify_dos r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r13d dword[0x9f2f18]) (mov r13d dword[0x9f2f24])
    (mov 0x38001ce edi) (xor eax eax) (mov 16 ecx) (repe scasb)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 16 r14d) (cmp 0 byte[r14]))
  (asm
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r13d r12d) (imul 1008 r12d ecx) (mov 5 edx) (mov @fd_verify r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r13d dword[0x9f2f1c])
    (mov @fd_chain r11d) (jmp r11)))

; the next ebr must begin at the preceding end, have matching length
; and lie within the containing partition. never follow untrusted lbas.

(fn fd_chain () (declare (naked) (link-name "fd_chain"))
  (asm
    (mov dword[0x9f2f20] edx) (inc edx) (cmp 23 edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[0x9f2f24] r12d) (cmp dword[0x9f2f1c] r12d)
    (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (imul 1008 r12d esi) (mov @fd_read r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9f2f20] r14d) (shl 9 r14d) (add 0x38003be r14d)
    (cmp 0 dword[0x9f2f20])
    (mov @fd_chain_entry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x3800200 edi) (mov @fd_empty r11d) (call r11)
    (test eax eax))
  (asm
    (mov @success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_chain_entry r11d) (jmp r11)))

(fn fd_chain_entry () (declare (naked) (link-name "fd_chain_entry"))
  (asm
    (cmp 0xaa55 word[r14+64])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[r14])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [r14+32] edi) (xor eax eax) (mov 32 ecx) (repe scasb)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_verify_dos r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[0x9f2f1c] r13d)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0 dword[0x9f2f28]))
  (asm
    (mov @fd_follow r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[0x9f2f28] r13d)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_follow r11d) (jmp r11)))

(fn fd_follow () (declare (naked) (link-name "fd_follow"))
  (asm
    (mov r13d dword[0x9f2f24]) (inc dword[0x9f2f20])
    (add 16 r14d) (mov r14d edi) (xor eax eax) (mov 16 ecx) (repe scasb)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[r14])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r13d r12d) (mov r12d ecx) (sub dword[0x9f2f18] ecx)
    (imul 1008 ecx ecx) (mov 5 edx) (mov @fd_verify r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r13d dword[0x9f2f28])
    (mov @fd_chain r11d) (jmp r11)))

; eax requests mib, ecx supplies space in cylinders. convert.c
; rounds the capacity to nearest mib and the request up to a cylinder.

(fn fd_round () (declare (naked) (link-name "fd_round"))
  (asm
    (imul 1008 eax eax) (add 1024 eax) (shr 11 eax) (ret)))

(fn fd_fit () (declare (naked) (link-name "fd_fit"))
  (asm
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov eax ebx) (mov ecx eax) (mov @fd_round r11d) (call r11)
    (cmp eax ebx)
    (mov @fd_all r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 64 eax) (cmp 32 ebx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx eax) (shl 11 eax) (add 1007 eax)
    (xor edx edx) (mov 1008 ecx) (div ecx) (ret)))

(fn fd_all () (declare (naked) (link-name "fd_all"))
  (asm
    (mov ecx eax) (ret)))

(fn fd_previous () (declare (naked) (link-name "fd_previous"))
  (asm
    (shl 9 eax) (add 0x38001be eax)
    (movzx byte[rax+6] edx) (and 192 edx) (shl 2 edx)
    (movzx byte[rax+7] eax) (add edx eax) (inc eax) (ret)))

; check each affected sector before starting writes. the new volume
; boot records receive a single f6-filled sector. never emit arbitrary
; memory following the one-sector buffer in the original sweep.

(fn fd_create_set () (declare (naked) (link-name "fd_create_set"))
  (asm
    (mov dword[0x9f2f18] eax) (test eax eax)
    (mov @fd_propose_ext r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9f2f08] eax) (mov dword[0x9f2f14] ecx) (mov @fd_fit r11d) (call r11)
    (mov @fd_propose_ext r11d) (jmp r11)))

(fn fd_propose_ext () (declare (naked) (link-name "fd_propose_ext"))
  (asm
    (mov eax dword[0x9f2f2c]) (test eax eax)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9f2f1c] eax) (test eax eax)
    (mov @fd_propose_log r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9f2f14] ecx) (sub dword[0x9f2f2c] ecx) (mov dword[0x9f2f0c] eax) (mov @fd_fit r11d) (call r11)
    (test eax eax)
    (mov @fd_propose_log r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add dword[0x9f2f2c] eax)
    (mov @fd_propose_log r11d) (jmp r11)))

(fn fd_propose_log () (declare (naked) (link-name "fd_propose_log"))
  (asm
    (mov eax dword[0x9f2f30]) (mov eax ecx)
    (mov dword[0x9f2f24] ebx) (cmp 0 dword[0x9f2f20]) (cmove dword[0x9f2f2c] ebx)
    (mov ebx dword[0x9f2f34]) (sub ebx ecx) (mov dword[0x9f2f10] eax)
    (mov @fd_fit r11d) (call r11)
    (add dword[0x9f2f34] eax) (mov eax dword[0x9f2f38])
    (mov dword[0x9f2f2c] eax) (cmp dword[0x9f2f18] eax)
    (mov @fd_check_ext r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 63 esi) (mov @fd_blank r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xaa55 word[0x38001fe])
    (mov @fd_check_ext r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x33fa word[0x9efc00]))
  (asm
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_check_ext r11d) (jmp r11)))

(fn fd_check_ext () (declare (naked) (link-name "fd_check_ext"))
  (asm
    (mov dword[0x9f2f30] eax) (cmp dword[0x9f2f1c] eax)
    (mov @fd_check_log r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9f2f2c] eax) (imul 1008 eax esi) (mov @fd_blank r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_check_log r11d) (jmp r11)))

(fn fd_check_log () (declare (naked) (link-name "fd_check_log"))
  (asm
    (mov dword[0x9f2f38] eax) (cmp dword[0x9f2f34] eax)
    (mov @fd_apply r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 23 dword[0x9f2f20])
    (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[0x9f2f34] eax) (imul 1008 eax esi) (mov @fd_blank r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9f2f34] eax) (imul 1008 eax esi) (add 63 esi) (mov @fd_blank r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_apply r11d) (jmp r11)))

(fn fd_marker () (declare (naked) (link-name "fd_marker"))
  (asm
    (mov 0x3803a00 edi) (mov 246 al) (mov 512 ecx) (rep stosb)
    (mov 29 edx)
    (mov @fd_submit r11d) (jmp r11)))

(fn fd_apply () (declare (naked) (link-name "fd_apply"))
  (asm
    (mov dword[0x9f2f2c] r13d) (cmp dword[0x9f2f18] r13d)
    (mov @fd_apply_ext r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0xaa55 word[0x38001fe])
    (mov @fd_signed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9efc00 esi) (mov 0x3800000 edi) (mov 218 ecx) (rep movsb)
    (mov 0xaa55 word[0x38001fe])
    (mov @fd_signed r11d) (jmp r11)))

(fn fd_signed () (declare (naked) (link-name "fd_signed"))
  (asm
    (xor r12d r12d) (mov 0x38001be edi) (mov 63 ecx) (mov 6 edx) (mov @fd_record r11d) (call r11)
    (mov byte[0x9f2f3c] al) (mov al byte[0x38001be])
    (mov 63 esi) (mov @fd_marker r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_apply_ext r11d) (jmp r11)))

(fn fd_apply_ext () (declare (naked) (link-name "fd_apply_ext"))
  (asm
    (mov dword[0x9f2f30] r13d) (cmp dword[0x9f2f1c] r13d)
    (mov @fd_apply_log r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9f2f2c] r12d) (mov 0x38001ce edi)
    (imul 1008 r12d ecx) (mov 5 edx) (mov @fd_record r11d) (call r11)
    (mov dword[0x9f2f34] eax) (cmp dword[0x9f2f38] eax)
    (mov @fd_apply_log r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (imul 1008 r12d esi) (mov @fd_marker r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_apply_log r11d) (jmp r11)))

(fn fd_apply_log () (declare (naked) (link-name "fd_apply_log"))
  (asm
    (mov dword[0x9f2f34] r12d) (mov dword[0x9f2f38] r13d) (cmp r12d r13d)
    (mov @fd_apply_master r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (imul 1008 r12d esi) (add 63 esi) (mov @fd_marker r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9f2f20] r14d) (mov r14d edi) (shl 9 edi) (add 0x3800200 edi)
    (xor eax eax) (mov 128 ecx) (rep stosd) (mov 0xaa55 word[rdi-2])
    (sub 66 edi) (mov 63 ecx) (mov 6 edx) (mov @fd_record r11d) (call r11)
    (imul 1008 r12d esi) (lea [r14+1] edx) (mov @fd_submit r11d) (call r11)
    (test eax eax))
  (asm
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @fd_apply_master r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r14d edi) (shl 9 edi) (add 0x38001ce edi)
    (mov r12d ecx) (sub dword[0x9f2f2c] ecx) (imul 1008 ecx ecx) (mov 5 edx)
    (mov @fd_record r11d) (call r11)
    (lea [r14-1] eax) (mov @fd_previous r11d) (call r11)
    (imul 1008 eax esi) (mov r14d edx) (mov @fd_submit r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_apply_master r11d) (jmp r11)))

(fn fd_apply_master () (declare (naked) (link-name "fd_apply_master"))
  (asm
    (mov dword[0x9f2f2c] eax) (cmp dword[0x9f2f18] eax)
    (mov @fd_submit_master r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9f2f30] eax) (cmp dword[0x9f2f1c] eax)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_submit_master r11d) (jmp r11)))

(fn fd_submit_master () (declare (naked) (link-name "fd_submit_master"))
  (asm
    (xor esi esi) (xor edx edx)
    (mov @fd_submit r11d) (jmp r11)))

; text menus all use the existing dos stream and keyboard continuation.
; preserve the editor state across a keyboard poll. esc never commits.

(fn fd_letters () (declare (naked) (link-name "fd_letters"))
  (asm
    (mov 1 dword[0x9f2f50])
    (mov @fd_input r11d) (jmp r11)))

(fn fd_numeric () (declare (naked) (link-name "fd_numeric"))
  (asm
    (mov 0 dword[0x9f2f50])
    (mov @fd_input r11d) (jmp r11)))

(fn fd_input () (declare (naked) (link-name "fd_input"))
  (asm
    (mov eax dword[0x9f2f48]) (mov -1 dword[0x9f2f4c])
    (mov @fd_key r11d) (jmp r11)))

(fn fd_key () (declare (naked) (link-name "fd_key"))
  (asm
    (mov @ed_get r11d) (call r11)
    (test eax eax)
    (mov @fd_escape r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (cmp 27 al)
    (mov @fd_escape r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al)
    (mov @fd_escape r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @fd_answer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @fd_clear r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[0x9f2f50])
    (mov @fd_numeric_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 223 eax) (cmp 65 eax))
  (asm
    (mov @fd_key r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 90 eax)
    (mov @fd_key r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax dword[0x9f2f4c]) (mov @putc r11d) (call r11)
    (mov @fd_key r11d) (jmp r11)))

(fn fd_numeric_key () (declare (naked) (link-name "fd_numeric_key"))
  (asm
    (cmp 48 eax)
    (mov @fd_key r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 57 eax)
    (mov @fd_key r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[0x9f2f4c] ecx) (cmp 1000 ecx)
    (mov @fd_key r11d) (lea [rip+7] r10) (cmovge r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (xor edx edx) (test ecx ecx) (cmovs edx ecx)
    (imul 10 ecx ecx) (sub 48 eax) (add ecx eax)
    (mov eax dword[0x9f2f4c])
    (mov @fd_key r11d) (jmp r11)))

(fn fd_clear () (declare (naked) (link-name "fd_clear"))
  (asm
    (mov -1 dword[0x9f2f4c])
    (mov @fd_key r11d) (jmp r11)))

(fn fd_escape () (declare (naked) (link-name "fd_escape"))
  (asm
    (mov @newline r11d) (call r11)
    (mov -1 eax) (ret)))

(fn fd_answer () (declare (naked) (link-name "fd_answer"))
  (asm
    (mov @newline r11d) (call r11)
    (mov dword[0x9f2f4c] eax) (test eax eax) (cmovs dword[0x9f2f48] eax) (ret)))

(fn fd_options () (declare (naked) (link-name "fd_options"))
  (asm
    (mov @fd_open r11d) (call r11)
    (mov @fd_read_error esi) (test eax eax)
    (mov @fd_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_menu esi) (mov @write r11d) (call r11)
    (mov @fd_options_text esi) (mov @write r11d) (call r11)
    (mov @fd_exit esi) (mov @write r11d) (call r11)
    (mov 1 eax) (mov @fd_numeric r11d) (call r11)
    (cmp 1 eax)
    (mov @fd_create_menu r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 eax)
    (mov @fd_enable r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 eax))
  (asm
    (mov @fd_remove_menu r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 eax)
    (mov @fd_display r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax)
    (mov @fd_options r11d) (lea [rip+7] r10) (cmovge r11d r10d) (jmp r10)
    (cmp 0 dword[0x9f2f18])
    (mov @fd_quiet_status r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shl 1 dword[0x9f2f04])
    (mov @fd_quiet_status r11d) (jmp r11)))

(fn fd_notice () (declare (naked) (link-name "fd_notice"))
  (asm
    (mov @write r11d) (call r11)
    (mov @fd_options r11d) (jmp r11)))

(fn fd_failure () (declare (naked) (link-name "fd_failure"))
  (asm
    (mov @fd_write_error esi)
    (mov @fd_notice r11d) (jmp r11)))

(fn fd_enable () (declare (naked) (link-name "fd_enable"))
  (asm
    (mov @fd_no_active esi) (cmp 0 dword[0x9f2f18])
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_already_active esi) (cmp 128 byte[0x38001be])
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_active esi) (mov @write r11d) (call r11)
    (mov 1 eax) (mov @fd_numeric r11d) (call r11)
    (cmp 1 eax)
    (mov @fd_options r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 128 byte[0x38001be]) (mov @fd_submit_master r11d) (call r11)
    (test eax eax)
    (mov @fd_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_made_active esi)
    (mov @fd_notice r11d) (jmp r11)))

; the display uses the same rounded mib and percentages as convert.c.

(fn fd_width () (declare (naked) (link-name "fd_width"))
  (asm
    (cmp 100 eax)
    (mov @decimal r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (push rax) (mov 32 al) (mov @putc r11d) (call r11)
    (pop rax) (cmp 10 eax)
    (mov @decimal r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (push rax) (mov 32 al) (mov @putc r11d) (call r11)
    (pop rax)
    (mov @decimal r11d) (jmp r11)))

(fn fd_show () (declare (naked) (link-name "fd_show"))
  (asm
    (mov @write r11d) (call r11)
    (mov r12d eax) (mov @fd_round r11d) (call r11)
    (mov @fd_width r11d) (call r11)
    (mov @fd_percent esi) (mov @write r11d) (call r11)
    ; CONVERT.C takes the quotient from the full product, but the
    ; rounding remainder from its unsigned low word.
    (imul 100 r12d eax) (mov eax ecx) (and 65535 ecx)
    (xor edx edx) (div r13d) (mov eax edi)
    (mov ecx eax) (xor edx edx) (div r13d)
    (mov r13d ecx) (shr 1 ecx) (xor eax eax)
    (cmp ecx edx) (setae al) (add edi eax)
    (mov 100 ecx) (cmp ecx eax) (cmova ecx eax)
    (mov @fd_width r11d) (call r11)
    (mov 37 al) (mov @putc r11d) (call r11)
    (mov @newline r11d) (jmp r11)))

(fn fd_display () (declare (naked) (link-name "fd_display"))
  (asm
    (mov @fd_information esi) (mov @write r11d) (call r11)
    (mov @fd_none esi) (cmp 0 dword[0x9f2f18])
    (mov @fd_display_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_title esi) (mov @write r11d) (call r11)
    (mov @fd_primary esi) (mov @fd_inactive eax) (cmp 0 byte[0x38001be]) (cmove eax esi)
    (mov dword[0x9f2f18] r12d) (mov dword[0x9f2f14] r13d)
    (mov @fd_show r11d) (call r11)
    (mov dword[0x9f2f1c] r12d) (test r12d r12d)
    (mov @fd_display_total r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub dword[0x9f2f18] r12d)
    (mov @fd_extended esi) (mov @fd_show r11d) (call r11)
    (mov r12d r13d) (xor r14d r14d)
    (mov @fd_display_log r11d) (jmp r11)))

(fn fd_display_log () (declare (naked) (link-name "fd_display_log"))
  (asm
    (cmp dword[0x9f2f20] r14d)
    (mov @fd_display_total r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lea [r14+1] eax) (mov @fd_previous r11d) (call r11)
    (mov eax r12d) (mov r14d eax) (mov @fd_previous r11d) (call r11)
    (sub eax r12d) (mov @fd_logical esi) (mov @fd_show r11d) (call r11)
    (inc r14d)
    (mov @fd_display_log r11d) (jmp r11)))

(fn fd_display_total () (declare (naked) (link-name "fd_display_total"))
  (asm
    (mov @fd_total esi) (mov @write r11d) (call r11)
    (mov 32 al) (mov @putc r11d) (call r11)
    (mov dword[0x9f2f14] eax) (mov @fd_round r11d) (call r11)
    (mov @fd_width r11d) (call r11)
    (mov @fd_bytes esi)
    (mov @fd_display_end r11d) (jmp r11)))

(fn fd_display_end () (declare (naked) (link-name "fd_display_end"))
  (asm
    (mov @write r11d) (call r11)
    (mov @fd_back esi) (mov @write r11d) (call r11)
    (mov @ed_get r11d) (call r11)
    (mov @fd_options r11d) (jmp r11)))

(fn fd_submenu () (declare (naked) (link-name "fd_submenu"))
  (asm
    (mov @fd_back esi) (mov @write r11d) (call r11)
    (mov @fd_choice esi) (mov @write r11d) (call r11)
    (mov 1 eax) (mov @fd_numeric r11d) (call r11)
    (mov eax dword[0x9f2f40]) (ret)))

(fn fd_create_menu () (declare (naked) (link-name "fd_create_menu"))
  (asm
    (mov @fd_create esi) (mov @write r11d) (call r11)
    (mov @fd_choices esi) (mov @write r11d) (call r11)
    (mov @fd_submenu r11d) (call r11)
    (mov 0 dword[0x9f2f08]) (mov 0 dword[0x9f2f0c]) (mov 0 dword[0x9f2f10]) (mov 0 dword[0x9f2f3c])
    (cmp 1 eax)
    (mov @fd_make_pri r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 eax)
    (mov @fd_make_ext r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 eax)
    (mov @fd_options r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_no_space esi) (cmp 23 dword[0x9f2f20])
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10))
  (asm
    (mov dword[0x9f2f1c] eax) (sub dword[0x9f2f24] eax)
    (mov @fd_amount r11d) (jmp r11)))

(fn fd_make_pri () (declare (naked) (link-name "fd_make_pri"))
  (asm
    (mov @fd_duplicate_pri esi) (cmp 0 dword[0x9f2f18])
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_maximum esi) (mov @write r11d) (call r11)
    (mov 89 eax) (mov @fd_letters r11d) (call r11)
    (cmp 89 eax)
    (mov @fd_max r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 78 eax)
    (mov @fd_options r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9f2f14] eax)
    (mov @fd_amount r11d) (jmp r11)))

(fn fd_max () (declare (naked) (link-name "fd_max"))
  (asm
    (mov 128 dword[0x9f2f3c]) (mov 4000 eax)
    (mov @fd_make r11d) (jmp r11)))

(fn fd_make_ext () (declare (naked) (link-name "fd_make_ext"))
  (asm
    (mov @fd_duplicate_ext esi) (cmp 0 dword[0x9f2f1c])
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_need_primary esi) (cmp 0 dword[0x9f2f18])
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9f2f14] eax) (sub dword[0x9f2f18] eax)
    (mov @fd_amount r11d) (jmp r11)))

(fn fd_amount () (declare (naked) (link-name "fd_amount"))
  (asm
    (mov @fd_no_space esi) (test eax eax)
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov @fd_round r11d) (call r11)
    (mov eax dword[0x9f2f44]) (mov @fd_size esi) (mov @write r11d) (call r11)
    (mov dword[0x9f2f44] eax) (mov @decimal r11d) (call r11)
    (mov @fd_close esi) (mov @write r11d) (call r11)
    (mov dword[0x9f2f44] eax) (mov @fd_numeric r11d) (call r11)
    (test eax eax)
    (mov @fd_options r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (cmp dword[0x9f2f44] eax)
    (mov @fd_options r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @fd_make r11d) (jmp r11)))

(fn fd_make () (declare (naked) (link-name "fd_make"))
  (asm
    (mov dword[0x9f2f40] ecx) (shl 2 ecx) (mov eax dword[rcx+0x9f2f04])
    (mov @fd_create_set r11d) (call r11)
    (test eax eax)
    (mov @fd_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_created_pri esi) (mov @fd_created_ext eax) (cmp 2 dword[0x9f2f40]) (cmove eax esi)
    (mov @fd_created_log eax) (cmp 3 dword[0x9f2f40]) (cmove eax esi)
    (mov @fd_notice r11d) (jmp r11)))

; remove only the last unformatted volume. protect a formatted vbr,
; an active chain of logical drives and any parent still in use.

(fn fd_remove_menu () (declare (naked) (link-name "fd_remove_menu"))
  (asm
    (mov @fd_delete esi) (mov @write r11d) (call r11)
    (mov @fd_submenu r11d) (call r11)
    (cmp 1 eax)
    (mov @fd_remove_pri r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 eax)
    (mov @fd_remove_ext r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 eax)
    (mov @fd_options r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_no_logical esi) (cmp 0 dword[0x9f2f20])
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_warning_log esi) (mov @write r11d) (call r11)
    (mov @fd_which esi) (mov @write r11d) (call r11))
  (asm
    (mov dword[0x9f2f20] eax) (add 67 eax) (mov @putc r11d) (call r11)
    (mov @fd_close esi) (mov @write r11d) (call r11)
    (mov dword[0x9f2f20] eax) (add 67 eax) (mov @fd_letters r11d) (call r11)
    (sub 67 eax) (cmp dword[0x9f2f20] eax)
    (mov @fd_options r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9f2f20] eax) (dec eax) (mov @fd_previous r11d) (call r11)
    (imul 1008 eax eax) (add 63 eax) (mov eax dword[0x9f2f54])
    (mov @fd_confirm r11d) (jmp r11)))

(fn fd_remove_pri () (declare (naked) (link-name "fd_remove_pri"))
  (asm
    (mov @fd_no_primary esi) (cmp 0 dword[0x9f2f18])
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_has_extended esi) (cmp 0 dword[0x9f2f1c])
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_warning_pri esi) (mov @write r11d) (call r11)
    (mov 63 dword[0x9f2f54])
    (mov @fd_confirm r11d) (jmp r11)))

(fn fd_remove_ext () (declare (naked) (link-name "fd_remove_ext"))
  (asm
    (mov @fd_no_extended esi) (cmp 0 dword[0x9f2f1c])
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_has_logical esi) (cmp 0 dword[0x9f2f20])
    (mov @fd_notice r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fd_warning_ext esi) (mov @write r11d) (call r11)
    (mov dword[0x9f2f18] eax) (imul 1008 eax eax) (mov eax dword[0x9f2f54])
    (mov @fd_confirm r11d) (jmp r11)))

(fn fd_confirm () (declare (naked) (link-name "fd_confirm"))
  (asm
    (mov @fd_continue esi) (mov @write r11d) (call r11)
    (mov 78 eax) (mov @fd_letters r11d) (call r11)
    (cmp 89 eax)
    (mov @fd_options r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9f2f54] esi) (mov @fd_blank r11d) (call r11)
    (test eax eax)
    (mov @fd_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 dword[0x9f2f40])
    (mov @fd_remove_log r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9f2f40] edi) (dec edi) (shl 4 edi) (add 0x38001be edi)
    (mov 4 ecx) (xor eax eax) (rep stosd)
    (mov @fd_submit_master r11d) (call r11)
    (test eax eax))
  (asm
    (mov @fd_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_deleted_pri esi) (mov @fd_deleted_ext eax) (cmp 2 dword[0x9f2f40]) (cmove eax esi)
    (mov @fd_notice r11d) (jmp r11)))

(fn fd_remove_log () (declare (naked) (link-name "fd_remove_log"))
  (asm
    (mov dword[0x9f2f20] eax) (dec eax)
    (mov @fd_clear_last r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edi) (shl 9 edi) (add 0x38001ce edi)
    (xor eax eax) (mov 4 ecx) (rep stosd)
    (mov dword[0x9f2f20] eax) (sub 2 eax) (mov @fd_previous r11d) (call r11)
    (imul 1008 eax esi) (mov dword[0x9f2f20] edx) (dec edx)
    (mov @fd_submit r11d) (call r11)
    (test eax eax)
    (mov @fd_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_clear_last r11d) (jmp r11)))

(fn fd_clear_last () (declare (naked) (link-name "fd_clear_last"))
  (asm
    (mov dword[0x9f2f54] esi) (sub 63 esi) (mov @fd_marker r11d) (call r11)
    (test eax eax)
    (mov @fd_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fd_deleted_log esi)
    (mov @fd_notice r11d) (jmp r11)))
