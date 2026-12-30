; Copyright (c) 2026 David Lucius Severus

; join in ibm and microsoft dos 4.00 shares the subst parser and rootpath
; qualification. store a validated mount point on the host volume.
(static joining u8 (declare (section ".data") (mutable) (used) (link-name "joining")))
(static join_nonempty (Str 32) (declare (used) (link-name "join_nonempty")) "Directory not empty - ")

(fn join_command () (declare (naked) (link-name "join_command"))
  (asm
    (mov 1 byte[@joining])
    (mov dword[@cmd_start] esi) (add 4 esi) (mov 0x9e4000 edi)
    (mov @subst_copy r11d) (jmp r11)))

(fn join_finish () (declare (naked) (link-name "join_finish"))
  (asm
    (test r12d r12d)
    (mov @join_list r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r12] eax) (or 32 eax) (sub 96 eax) (mov eax dword[0x9e4210])
    (cmp byte[@last_drive] al)
    (mov @subst_bad_drive r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @join_delete r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r13d r13d)
    (mov @subst_bad_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @volume_valid r11d) (call r11)
    (mov @subst_bad_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[@default_drive] edx) (inc edx) (cmp edx eax)
    (mov @subst_bad_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (shl 9 eax) (movzx byte[rax+0x9e0000] edx) (or dword[@joined] edx)
    (mov @subst_bad_drive r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[r15]) (mov r13d esi)
    (mov @subst_qualify r11d) (jmp r11)))

(fn join_list () (declare (naked) (link-name "join_list"))
  (asm
    (mov r14d ebx) (mov @assign_invalid r9d) (test ebx ebx)
    (mov @subst_report r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@joined] eax) (test eax eax)
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 64 al) (mov @putc r11d) (call r11)
    (mov @subst_arrow esi) (mov @write r11d) (call r11)
    (mov 0x9e5000 esi) (mov @write r11d) (call r11)
    (mov @blank r11d) (jmp r11)))

(fn join_delete () (declare (naked) (link-name "join_delete"))
  (asm
    (mov r14d ebx) (mov @file_extra r9d) (test r13d r13d)
    (mov @subst_report r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @assign_invalid r9d) (cmp dword[@joined] eax)
    (mov @subst_report r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x9e0200 ebp) (mov @join_detach r11d) (jmp r11)))

; a detached host directory retains its own cluster. a directory farther
; into the source disk no longer exists there, so dos returns to the root.
(fn join_detach () (declare (naked) (link-name "join_detach"))
  (asm
    (mov byte[@joined] al) (cmp byte[rbp+2] al)
    (mov @join_next_row r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[@join_host] al)
    (cmp 0 byte[rbp])
    (mov @join_host_row r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rbp+272] dl) (sub 64 dl) (cmp al dl)
    (mov @join_next_row r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[@joined] dl) (cmp byte[rbp+1] dl)
    (mov @join_host_row r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov al byte[rbp+1]) (mov dword[@join_point] edx) (mov edx dword[rbp+4])
    (mov @join_host_row r11d) (jmp r11)))

(fn join_host_row () (declare (naked) (link-name "join_host_row"))
  (asm
    (mov al byte[rbp+2])
    (mov dword[rbp+4] edx) (cmp 0 dword[rbp+8]) (cmove dword[@join_point] edx)
    (mov edx dword[rbp+8]) (test edx edx)
    (mov @join_next_row r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 92 word[rbp+144])
    (mov @join_next_row r11d) (jmp r11)))

(fn join_next_row () (declare (naked) (link-name "join_next_row"))
  (asm
    (add 512 ebp) (cmp 0x9e3400 ebp)
    (mov @join_detach r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov 0 dword[@joined]) (mov 0 dword[@join_point]) (mov 0 dword[@join_host])
    (mov @prompt r11d) (jmp r11)))

(fn join_target () (declare (naked) (link-name "join_target"))
  (asm
    (sub 4 edi) (cmp 62 edi)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[0x9e4300] eax) (sub 64 eax)
    (mov @volume_valid r11d) (call r11)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[0x9e4210] eax)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax ecx) (shl 9 ecx) (cmp 0 byte[rcx+0x9e0000])
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @assigned_drive r11d) (call r11) (add 64 al) (cmp byte[0x9e4300] al)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x9e4300 esi) (mov @single_name r11d) (call r11)
    (test eax eax)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11) (test eax eax)
    (mov @join_directory r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @join_create r11d) (jmp r11)))

(fn join_create () (declare (naked) (link-name "join_create"))
  (asm
    (mov 0x9e4300 esi) (mov @make_dir r11d) (call r11) (test eax eax)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9e4300 esi) (mov @single_name r11d) (call r11)
    (mov @lookup r11d) (call r11) (test eax eax)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @join_directory r11d) (jmp r11)))

(fn join_directory () (declare (naked) (link-name "join_directory"))
  (asm
    (mov @check_child r11d) (call r11) (test eax eax)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@parent_dir] eax) (mov eax dword[@join_parent])
    (movzx word[r14+26] eax) (mov eax dword[@parent_dir])
    (mov @name edi) (mov 11 ecx) (mov 63 al) (rep stosb)
    (mov @lookup r11d) (call r11)
    (mov @join_contents r11d) (jmp r11)))

(fn join_contents () (declare (naked) (link-name "join_contents"))
  (asm
    (test eax eax)
    (mov @join_publish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9e4204] ebx) (mov @join_nonempty r9d)
    (test 22 byte[r14+11])
    (mov @subst_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @next_entry r11d) (call r11)
    (mov @join_contents r11d) (jmp r11)))

(fn join_publish () (declare (naked) (link-name "join_publish"))
  (asm
    (mov 0x9e4300 esi) (mov 0x9e5000 edi)
    (mov dword[0x9e4208] ecx) (lea [rcx-2] eax) (mov eax dword[@join_length])
    (inc ecx) (rep movsb)
    (mov dword[@parent_dir] eax) (mov eax dword[@join_point])
    (mov dword[@volume_id] eax) (mov eax dword[@join_host])
    (mov dword[0x9e4210] edx) (mov edx dword[@joined])
    (shl 9 edx) (lea [rdx+0x9e0000] edi)
    (xor eax eax) (mov 128 ecx) (rep stosd)
    (mov 0x9e0200 ebp) (mov @join_attach r11d) (jmp r11)))

; existing subst roots at the host directory follow the new crossing.
(fn join_attach () (declare (naked) (link-name "join_attach"))
  (asm
    (mov dword[@join_host] eax) (shl 9 eax) (add 0x9e0000 eax) (cmp ebp eax)
    (mov @join_current r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[@join_host] al) (cmp byte[rbp+1] al)
    (mov @join_attached r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@join_point] edx) (cmp dword[rbp+4] edx)
    (mov @join_current r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[@joined] dl) (mov dl byte[rbp+1]) (mov 0 dword[rbp+4])
    (mov @join_redirect r11d) (jmp r11)))

(fn join_current () (declare (naked) (link-name "join_current"))
  (asm
    (mov dword[@join_point] edx) (cmp dword[rbp+8] edx)
    (mov @join_attached r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @join_redirect r11d) (jmp r11)))

(fn join_redirect () (declare (naked) (link-name "join_redirect"))
  (asm
    (mov byte[@joined] dl) (mov dl byte[rbp+2]) (mov 0 dword[rbp+8])
    (mov @join_attached r11d) (jmp r11)))

(fn join_attached () (declare (naked) (link-name "join_attached"))
  (asm
    (add 512 ebp) (cmp 0x9e3400 ebp)
    (mov @join_attach r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @prompt r11d) (jmp r11)))

; at the crossing, switch to the root of the source disk. keep the
; logical spelling in resolved so cd can return across the same boundary.
(fn join_down () (declare (naked) (link-name "join_down"))
  (asm
    (cmp dword[@join_point] edx)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@join_host] eax) (cmp dword[@volume_id] eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor edx edx) (mov dword[@joined] eax)
    (mov @volume_select r11d) (jmp r11)))

(fn join_up () (declare (naked) (link-name "join_up"))
  (asm
    (mov dword[@joined] eax) (cmp dword[@volume_id] eax)
    (mov @path_delimiter r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@join_host] eax) (mov @volume_select r11d) (call r11)
    (mov dword[@join_parent] eax) (mov eax dword[@parent_dir])
    (mov dword[@path_len] ecx) (mov @resolved edi)
    (mov @path_strip r11d) (jmp r11)))
