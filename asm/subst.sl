; Copyright (c) 2026 David Lucius Severus

; subst, ibm and microsoft ms-dos 4.00. each 512-byte row records a subst
; flag, root and current cluster, hidden prefix length, two physical paths
; and the spelling used by subst. row one is the physical a drive.
(static last_drive u8 (declare (section ".data") (mutable) (used) (link-name "last_drive")) 5)
(static subst_cfg (Str 16) (declare (used) (link-name "subst_cfg")) "CONFIG.SYS")
(static subst_arrow (Str 8) (declare (used) (link-name "subst_arrow")) ": => ")
(static subst_extra (Str 40) (declare (used) (link-name "subst_extra")) "Incorrect number of parameters - ")
(static subst_missing (Str 24) (declare (used) (link-name "subst_missing")) "Path not found - ")

; resolve assign once. subst keeps a separate current directory for
; each drive letter even when two letters share a volume.
(fn map_drive () (declare (naked) (link-name "map_drive"))
  (asm
    (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@joined] eax)
    (mov @drive_hidden r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @assigned_drive r11d) (call r11)
    (cmp dword[@joined] eax)
    (mov @drive_hidden r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @ifs_hidden r10d) (cmp 0 byte[r10+rax])
    (mov @drive_hidden r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov eax r10d) (shl 9 r10d) (mov 1 r11d)
    (cmp 0 byte[r10+0x9e0000]) (cmovne r11d eax)
    (mov @volume_valid r11d) (call r11) (mov 1 r11d) (cmovne r11d eax) (ret)))

(fn drive_hidden () (declare (naked) (link-name "drive_hidden"))
  (asm (mov 255 eax) (ret)))

(fn drive_row () (declare (naked) (link-name "drive_row"))
  (asm
    (movzx byte[@default_drive] r10d) (inc r10d) (test eax eax) (cmove r10d eax)
    (mov @assigned_drive r11d) (call r11)
    (xor r10d r10d) (cmp 26 eax) (cmova r10d eax)
    (shl 9 eax) (add 0x9e0000 eax) (ret)))

; input is a one based drive or zero for the default. esi names the
; visible directory starting with a slash, including at a logical root.
(fn drive_text () (declare (naked) (link-name "drive_text"))
  (asm
    (mov @drive_row r11d) (call r11)
    (lea [rax+144] esi) (add dword[rax+12] esi)
    (mov @root_text r10d) (cmp 0 byte[rsi]) (cmove r10d esi) (ret)))

; refuse to release a cluster still referenced by any current directory.
(fn drive_busy () (declare (naked) (link-name "drive_busy"))
  (asm
    (mov dword[@volume_id] edx) (movzx byte[rdx+0x9e53c0] edx)
    (mov dword[@join_host] eax) (cmp byte[rax+0x9e53c0] dl)
    (mov @drive_busy_row r11d) (mov 0x9e0200 eax)
    (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp dword[@join_point] r12d)
    (mov @return r10d) (cmove r10d r11d) (jmp r11)))

(fn drive_busy_row () (declare (naked) (link-name "drive_busy_row"))
  (asm
    (xor ecx ecx) (xor edi edi)
    (movzx byte[rax+1] r10d) (cmp byte[r10+0x9e53c0] dl) (cmove dword[rax+4] ecx)
    (movzx byte[rax+2] r10d) (cmp byte[r10+0x9e53c0] dl) (cmove dword[rax+8] edi)
    (cmp ecx r12d)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp edi r12d)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 512 eax) (cmp 0x9e3400 eax)
    (mov @drive_busy_row r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (ret)))

; TODO: run the ifs and install passes after device setup. sysinit1
; checks for a stay-resident exit from each install program.

; read lastdrive before starting the first batch. the default is e.
; changing the last drive leaves a as the boot drive.
(fn subst_config () (declare (naked) (link-name "subst_config"))
  (asm
    (mov 0x9e0000 edi) (xor eax eax) (mov 13824 ecx) (rep stosb)
    (mov 0x9e53c0 edi) (mov 232 ecx) (rep stosd) (mov 0x020100 dword[0x9e53c0])
    (mov 0 byte[0x990900]) (mov 0 dword[0x9ec000]) (mov 0 word[0x9ec01a])
    (mov 0 dword[0x9e5304]) (mov 0 dword[0x9e5308]) (mov 0 dword[0x9e530c])
    (mov @subst_cfg esi) (mov @source_file r11d) (call r11)
    (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 65535 dword[r14+28])
    (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0x410000 edi) (mov @read_file r11d) (call r11)
    (mov 0 byte[rdi]) (mov 0x410000 esi)
    (mov @subst_line r11d) (jmp r11)))

(fn subst_line () (declare (naked) (link-name "subst_line"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (inc dword[0x9e530c])
    (push rsi) (mov @cfg_option r11d) (call r11) (pop rsi)
    (push rsi) (mov @country_config r11d) (call r11) (pop rsi)
    (push rsi) (mov @config_device r11d) (call r11) (pop rsi)
    (mov @subst_skip r11d) (jmp r11)))

(fn subst_skip () (declare (naked) (link-name "subst_skip"))
  (asm
    (lodsb) (test al al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @subst_cr r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @subst_line r11d) (mov @subst_skip r10d) (cmove r11d r10d) (jmp r10)))

(fn subst_cr () (declare (naked) (link-name "subst_cr"))
  (asm
    (lea [rsi+1] eax) (cmp 10 byte[rsi]) (cmove eax esi)
    (mov @subst_line r11d) (jmp r11)))

; the c argument reader removes quotes first. retain the original case
; until all drive checks succeed. r12, r13 and r14 point at the two
; positional tokens and the optional /d respectively.
(fn subst_command () (declare (naked) (link-name "subst_command"))
  (asm
    (mov 0 byte[@joining])
    (mov dword[@cmd_start] esi) (add 5 esi) (mov 0x9e4000 edi)
    (mov @subst_copy r11d) (jmp r11)))

(fn subst_copy () (declare (naked) (link-name "subst_copy"))
  (asm
    (lodsb) (cmp 34 al)
    (mov @subst_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (test al al)
    (mov @subst_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor r12d r12d) (xor r13d r13d) (xor r14d r14d)
    (mov 0x9e4000 esi) (mov @subst_next r11d) (jmp r11)))

(fn subst_next () (declare (naked) (link-name "subst_next"))
  (asm
    (mov @parser_skip r11d) (call r11) (cmp 0 byte[rsi])
    (mov @subst_finish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi ebx) (inc esi) (mov @subst_scan r11d) (call r11)
    (mov esi ebp) (xor edx edx) (mov @file_after r11d) (call r11)
    (mov ebp ecx) (sub ebx ecx)
    (cmp 47 byte[rbx])
    (mov @subst_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_extra eax) (mov @subst_extra r9d)
    (cmp 0 byte[@joining]) (cmovne eax r9d) (test r13d r13d)
    (mov @subst_fault r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @assign_invalid r9d) (test r12d r12d))
  (asm
    (mov @subst_name r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2 ecx)
    (mov @subst_fault r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 58 byte[rbx+1])
    (mov @subst_fault r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rbx] al) (or 32 al) (sub 97 al) (cmp 25 al)
    (mov @subst_fault r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ebx r12d) (mov @subst_next r11d) (jmp r11)))

(fn subst_scan () (declare (naked) (link-name "subst_scan"))
  (asm
    (cmp 0x4081 word[rsi])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (mov @file_delimiters edi) (mov 7 ecx) (repne scasb)
    (mov @subst_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (ret)))

(fn subst_switch () (declare (naked) (link-name "subst_switch"))
  (asm
    (mov @file_switch r9d) (test r14d r14d)
    (mov @subst_fault r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rbx+1] al) (or 32 al) (cmp 100 al)
    (mov @subst_fault r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @assign_invalid eax) (cmp 58 byte[rbx+2]) (cmove eax r9d)
    (cmp 2 ecx)
    (mov @subst_fault r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ebx r14d) (mov @subst_next r11d) (jmp r11)))

(fn subst_name () (declare (naked) (link-name "subst_name"))
  (asm
    (cmp 43 byte[rbx])
    (mov @subst_fault r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 byte[rbx])
    (mov @subst_fault r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx edi) (mov 61 al) (repne scasb)
    (mov @subst_fault r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx r13d) (mov ebp r15d) (mov @subst_next r11d) (jmp r11)))

(fn subst_finish () (declare (naked) (link-name "subst_finish"))
  (asm
    (mov 0 byte[@errorlevel])
    (mov r12d dword[0x9e4200]) (mov r13d dword[0x9e4204])
    (cmp 0 byte[@joining])
    (mov @join_finish r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @subst_delete r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 ebx) (test r12d r12d)
    (mov @subst_list r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r13d r13d)
    (mov @subst_bad_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[r15]) (mov r13d esi)
    (mov @subst_qualify r11d) (jmp r11)))

(fn subst_list () (declare (naked) (link-name "subst_list"))
  (asm
    (inc ebx) (cmp byte[@last_drive] bl)
    (mov @prompt r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ebx ebp) (shl 9 ebp) (add 0x9e0000 ebp)
    (cmp 0 byte[rbp])
    (mov @subst_list r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rbx+64] eax) (mov @putc r11d) (call r11)
    (mov @subst_arrow esi) (mov @write r11d) (call r11)
    (lea [rbp+272] esi) (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @subst_list r11d) (jmp r11)))

(fn subst_delete () (declare (naked) (link-name "subst_delete"))
  (asm
    (mov r14d ebx) (mov @subst_extra r9d) (test r13d r13d)
    (mov @subst_report r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @assign_invalid r9d) (test r12d r12d)
    (mov @subst_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 edx) (mov @subst_check r11d) (call r11)
    (test eax eax)
    (mov @subst_bad_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edi) (xor eax eax) (mov 512 ecx) (rep stosb)
    (mov @prompt r11d) (jmp r11)))

; edx selects insert (zero) or delete (one). return the validated row.
(fn subst_check () (declare (naked) (link-name "subst_check"))
  (asm
    (mov dword[0x9e4200] eax) (movzx byte[rax] eax) (or 32 eax) (sub 96 eax)
    (cmp dword[@joined] eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp byte[@last_drive] al)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[@default_drive] ecx) (inc ecx) (cmp ecx eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shl 9 eax) (add 0x9e0000 eax) (cmp byte[rax] dl)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

; build a qualified logical pathname at 9e4300h. resolve dots before
; testing existence so a discarded directory need not be present.
(fn subst_qualify () (declare (naked) (link-name "subst_qualify"))
  (asm
    (mov 0x9e4300 edi)
    (movzx byte[@default_drive] eax) (add 65 eax)
    (cmp 58 byte[rsi+1])
    (mov @subst_letter r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lodsb) (inc esi) (and 0xdf al)
    (cmp 0 byte[rsi])
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @subst_letter r11d) (jmp r11)))

(fn subst_letter () (declare (naked) (link-name "subst_letter"))
  (asm
    (mov 58 ah) (stosw) (mov @drive_letter r11d) (call r11)
    (mov @subst_not_found r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 92 byte[rsi])
    (mov @subst_part r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rsi) (movzx byte[0x9e4300] eax) (sub 64 eax)
    (mov @drive_text r11d) (call r11)
    (mov esi ebx) (push rdi) (mov esi edi) (xor eax eax) (mov 128 ecx) (repne scasb)
    (mov edi ecx) (sub ebx ecx) (dec ecx) (pop rdi)
    (cmp 1 ecx) (cmove eax ecx) (rep movsb) (pop rsi)
    (mov @subst_part r11d) (jmp r11)))

(fn subst_part () (declare (naked) (link-name "subst_part"))
  (asm
    (lodsb) (cmp 92 al)
    (mov @subst_part r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test al al)
    (mov @subst_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec esi) (cmp 46 al)
    (mov @subst_component r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi+1] al) (inc esi) (test al al)
    (mov @subst_part r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al)
    (mov @subst_part r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec esi) (cmp 46 al)
    (mov @subst_component r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi+2] al) (test al al)
    (mov @subst_parent r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al)
    (mov @subst_parent r11d) (mov @subst_component r10d) (cmove r11d r10d) (jmp r10)))

(fn subst_parent () (declare (naked) (link-name "subst_parent"))
  (asm
    (add 2 esi) (cmp 0x9e4302 edi)
    (mov @subst_not_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @subst_pop r11d) (jmp r11)))

(fn subst_pop () (declare (naked) (link-name "subst_pop"))
  (asm
    (dec edi) (cmp 92 byte[rdi])
    (mov @subst_pop r11d) (mov @subst_part r10d) (cmovne r11d r10d) (jmp r10)))

(fn subst_component () (declare (naked) (link-name "subst_component"))
  (asm
    (mov 92 al) (stosb)
    (mov @subst_char r11d) (jmp r11)))

(fn subst_char () (declare (naked) (link-name "subst_char"))
  (asm
    (mov byte[rsi] al) (test al al)
    (mov @subst_part r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al)
    (mov @subst_part r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @uppercase r11d) (call r11) (stosb)
    (mov @subst_char r11d) (jmp r11)))

(fn subst_ready () (declare (naked) (link-name "subst_ready"))
  (asm
    (cmp 0x9e4302 edi)
    (mov @subst_root r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 byte[rsi-2])
    (mov @subst_not_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @subst_resolve r11d) (jmp r11)))

(fn subst_root () (declare (naked) (link-name "subst_root"))
  (asm
    (mov 92 al) (stosb)
    (mov @subst_resolve r11d) (jmp r11)))

(fn subst_resolve () (declare (naked) (link-name "subst_resolve"))
  (asm
    (mov 0 byte[rdi]) (sub 0x9e4300 edi) (mov edi dword[0x9e4208])
    (cmp 0 byte[@joining])
    (mov @join_target r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x9e4300 esi) (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @subst_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor edx edx) (mov @subst_check r11d) (call r11)
    (test eax eax)
    (mov @subst_bad_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[0x9e4300] ecx) (sub 64 ecx)
    (cmp dword[@physical_count] ecx)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (shl 9 ecx) (cmp 0 byte[rcx+0x9e0000])
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 65 dword[0x9e4208])
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @subst_publish r11d) (jmp r11)))

(fn subst_publish () (declare (naked) (link-name "subst_publish"))
  (asm
    (mov byte[@volume_id] dl) (mov dl byte[rax+1]) (mov dl byte[rax+2])
    (mov dword[@parent_dir] edx) (mov edx dword[rax+4]) (mov edx dword[rax+8])
    (mov dword[@path_len] ecx) (test edx edx) (cmove edx ecx)
    (mov dword[@volume_id] edx) (cmp dword[@joined] edx)
    (cmove dword[@path_len] ecx) (mov ecx dword[rax+12])
    (lea [rax+16] edi) (mov @resolved esi) (mov 128 ecx) (rep movsb)
    (mov @resolved esi) (mov 128 ecx) (rep movsb)
    (mov 0x9e4300 esi) (mov dword[0x9e4208] ecx) (inc ecx) (rep movsb)
    (mov 1 byte[rax])
    (mov @prompt r11d) (jmp r11)))

; an existing file or dos device is a bad parameter. a missing path
; takes precedence over an invalid destination drive.
(fn subst_file () (declare (naked) (link-name "subst_file"))
  (asm
    (mov 0x9e4300 esi) (mov @single_name r11d) (call r11) (test eax eax)
    (mov @subst_not_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11) (test eax eax)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@name] eax)
    (cmp 0x204c554e eax)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x204e4f43 eax)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x20585541 eax)
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x204e5250 eax)
    (mov @subst_bad_path r11d) (mov @subst_not_found r10d) (cmove r11d r10d) (jmp r10)))

(fn subst_bad_drive () (declare (naked) (link-name "subst_bad_drive"))
  (asm
    (mov dword[0x9e4200] ebx) (mov @assign_invalid r9d)
    (mov @subst_report r11d) (jmp r11)))

(fn subst_bad_path () (declare (naked) (link-name "subst_bad_path"))
  (asm
    (mov dword[0x9e4204] ebx) (mov @assign_invalid r9d)
    (mov @subst_report r11d) (jmp r11)))

(fn subst_not_found () (declare (naked) (link-name "subst_not_found"))
  (asm
    (cmp 0 byte[@joining])
    (mov @subst_bad_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9e4204] ebx) (mov @subst_missing r9d)
    (mov @subst_report r11d) (jmp r11)))

(fn subst_report () (declare (naked) (link-name "subst_report"))
  (asm
    (lea [rbx+1] esi) (mov @subst_scan r11d) (call r11)
    (mov esi ebp)
    (mov @subst_fault r11d) (jmp r11)))

(fn subst_fault () (declare (naked) (link-name "subst_fault"))
  (asm
    (mov ebx r8d) (mov 1 edx) (mov @assign_error r11d) (jmp r11)))

; publish the packed h/cds.h records for ah=52h using guest offsets only.
; the resolver keeps its own validated cluster numbers outside this snapshot.
(fn subst_cds () (declare (naked) (link-name "subst_cds"))
  (asm
    (mov 0x601400 edi) (mov 0x9e0200 ebx) (mov 1 edx)
    (mov @subst_cds_row r11d) (jmp r11)))

(fn subst_cds_row () (declare (naked) (link-name "subst_cds_row"))
  (asm
    (mov edi r8d) (xor eax eax) (mov 22 ecx) (rep stosd)
    (lea [rdx+64] eax) (mov al byte[r8]) (mov 0x5c3a word[r8+1])
    (mov -1 dword[r8+73]) (mov -1 word[r8+77]) (mov 2 word[r8+79])
    (cmp dword[@joined] edx)
    (mov @join_cds r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rbx])
    (mov @subst_cds_alias r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx eax) (mov @volume_valid r11d) (call r11)
    (mov @subst_cds_local r11d) (mov @subst_cds_next r10d) (cmovne r11d r10d) (jmp r10)))

(fn subst_cds_alias () (declare (naked) (link-name "subst_cds_alias"))
  (asm
    (cmp 0 byte[rbx])
    (mov @subst_cds_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x1000 word[r8+67]) (mov dword[rbx+12] eax) (add 2 eax) (mov ax word[r8+79])
    (mov byte[rbx+272] al) (mov al byte[r8]) (movzx byte[rbx+1] eax)
    (mov @subst_cds_local r11d) (jmp r11)))

(fn subst_cds_local () (declare (naked) (link-name "subst_cds_local"))
  (asm
    (mov @ifs_hidden r10d) (cmp 0 byte[r10+rdx]) (sete cl)
    (movzx cl ecx) (shl 14 ecx) (or cx word[r8+67])
    (mov @drv_dpb r11d) (call r11) (mov eax dword[r8+69])
    (cmp 0 byte[rbx+144])
    (mov @subst_cds_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rbx+144] esi) (lea [r8+2] edi) (mov 64 ecx)
    (mov @subst_cds_char r11d) (jmp r11)))

(fn subst_cds_char () (declare (naked) (link-name "subst_cds_char"))
  (asm
    (lodsb) (stosb) (test al al)
    (mov @subst_cds_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ecx)
    (mov @subst_cds_char r11d) (mov @subst_cds_next r10d) (cmovne r11d r10d) (jmp r10)))

(fn subst_cds_next () (declare (naked) (link-name "subst_cds_next"))
  (asm
    (add 512 ebx) (lea [r8+88] edi) (inc edx)
    (cmp byte[@last_drive] dl)
    (mov @subst_cds_row r11d) (mov @return r10d) (cmovbe r11d r10d) (jmp r10)))

(fn join_cds () (declare (naked) (link-name "join_cds"))
  (asm
    (mov 0x6000 word[r8+67])
    (mov edx eax) (mov @drv_dpb r11d) (call r11) (mov eax dword[r8+69])
    (mov 0x9e5000 esi) (mov r8d edi) (mov 67 ecx)
    (mov @subst_cds_char r11d) (jmp r11)))
