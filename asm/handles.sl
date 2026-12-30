; Copyright (c) 2026 David Lucius Severus

; the psp holds file numbers. each number selects a private descriptor
; with the directory entry address, position, mode and reference count.
(static handle_shadow u32 (declare (section ".data") (mutable) (used) (link-name "handle_shadow")))
; 255 marks a closed slot. the first five slots hold inherited streams.
(static handle_limit u32 (declare (section ".data") (mutable) (used) (link-name "handle_limit")))
(static handle_map u32 (declare (section ".data") (mutable) (used) (link-name "handle_map")))
(static descriptor u32 (declare (section ".data") (mutable) (used) (link-name "descriptor")))
(static descriptors (Array u8 4080) (declare (section ".data") (mutable) (used) (link-name "descriptors")))
(static chosen u32 (declare (section ".data") (mutable) (used) (link-name "chosen")))
(static access_mode u8 (declare (section ".data") (mutable) (used) (link-name "access_mode")))
(static file_meta (Array u8 32) (declare (section ".data") (mutable) (used) (link-name "file_meta")))

; a private copy holds only slot numbers indexed by the full job number
; the public table may be inspected or overwritten without changing host pointers
(fn reset_handles () (declare (naked) (link-name "reset_handles"))
  (asm
    (cmp 0 byte[@resident_active]) (mov @retain_jobs r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @share_reset r11d) (call r11)
    (mov 0x5b0000 edi) (mov 0x40000 ecx) (xor eax eax) (rep stosb)
    (mov @descriptors edi) (mov 4080 ecx) (xor eax eax) (rep stosb)
    (mov @standard_jobs r11d) (jmp r11)))

(fn standard_jobs () (declare (naked) (link-name "standard_jobs"))
  (asm
    ; slots zero, one and two hold aux, con and prn. the standard
    ; input, output and error handles initially share the con slot.
    (mov @descriptors ebx)
    (mov 0xc004 word[rbx+10]) (add 1 dword[rbx+12])
    (mov 0xd303 word[rbx+26]) (add 3 dword[rbx+28])
    (mov 0xc005 word[rbx+42]) (add 1 dword[rbx+44])
    (mov dword[@task_base] edi) (add 24 edi) (mov 0x00010101 eax) (stosd)
    (mov 2 al) (stosb) (mov 255 al) (mov 15 ecx) (rep stosb)
    (mov @bind_streams r11d) (call r11)
    (mov @mft_streams r11d) (call r11)
    (mov 20 dword[@handle_limit]) (mov dword[@task_base] esi) (add 24 esi)
    (mov esi dword[@handle_map])
    (lea [rsi-0xf0000] edi) (mov edi dword[@handle_shadow])
    (mov 20 ecx) (rep movsb)
    (mov @record_jobs r11d) (jmp r11)))

; negative results are dos error codes
(fn file_service () (declare (naked) (link-name "file_service"))
  (asm
    (cmp 0x1a al)
    (mov @set_dta r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x2f al)
    (mov @get_dta r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x36 al)
    (mov @space_status r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x39 al)
    (mov @service_mkdir r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x3a al)
    (mov @service_rmdir r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x3b al)
    (mov @service_chdir r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x3c al)
    (mov @open_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x3d al)
    (mov @open_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x3e al)
    (mov @close_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x3f al))
  (asm
    (mov @handle_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x40 al)
    (mov @handle_write r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x41 al)
    (mov @service_delete r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x42 al)
    (mov @handle_seek r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x43 al)
    (mov @service_attributes r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x44 al)
    (mov @device_info r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x45 al)
    (mov @dup_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x46 al)
    (mov @force_dup r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x47 al)
    (mov @service_getcwd r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x48 al))
  (asm
    (mov @arena r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x49 al)
    (mov @arena r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4a al)
    (mov @arena r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4e al)
    (mov @find_first r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4f al)
    (mov @find_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x56 al)
    (mov @service_rename r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x57 al)
    (mov @file_times r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x58 al)
    (mov @strategy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x59 al))
  (asm
    (mov @get_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5a al)
    (mov @temporary_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5b al)
    (mov @open_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5c al)
    (mov @share_range r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5d al)
    (mov @server_call r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5e al) (mov @user_service r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5f al)
    (mov @ifs_assign r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x60 al)
    (mov @full_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x67 al)
    (mov @more_handles r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x6a al) (mov @commit_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x68 al)
    (mov @commit_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x69 al)
    (mov @media_id r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    ; TODO: forward ah=6bh drive and pseudo-device requests to the ifs
    ; handler through int 2fh, ax=112fh, as in dos/ifs.asm.
    (cmp 0x6c al)
    (mov @extended_open r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @write_denied r11d) (jmp r11)))

; shrink only across closed slots and reserve a new block before releasing the old one
; the first twenty handles return to the program prefix on a full shrink
(static job_count u32 (declare (section ".data") (mutable) (used) (link-name "job_count")))
(static job_destination u32 (declare (section ".data") (mutable) (used) (link-name "job_destination")))
(fn more_handles () (declare (naked) (link-name "more_handles"))
  (asm
    (movzx word[r15+6] ebx) (cmp 65535 ebx)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[@psp] eax) (cmp 0 word[rax*4+0x5b0000])
    (mov @child_full r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 20 eax) (cmp eax ebx) (cmovb eax ebx)
    (mov ebx dword[@job_count])
    (mov dword[@handle_limit] ecx) (cmp ecx ebx)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @allocate_jobs r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[@handle_shadow] edi) (add ebx edi) (sub ebx ecx)
    (mov 255 al) (repe scasb)
    (mov @no_numbers r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 20 ebx)
    (mov @allocate_jobs r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[@psp] eax) (shl 4 eax) (add 0x600018 eax)
    (mov @move_jobs r11d) (jmp r11)))

(fn allocate_jobs () (declare (naked) (link-name "allocate_jobs"))
  (asm
    (mov @arena_regs r15d) (mov 0x48 byte[r15+1])
    (add 15 ebx) (shr 4 ebx) (mov bx word[r15+6])
    (mov @arena r11d) (call r11)
    (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (shl 4 eax) (add 0x600000 eax)
    (mov @move_jobs r11d) (jmp r11)))

(fn move_jobs () (declare (naked) (link-name "move_jobs"))
  (asm
    (mov eax dword[@job_destination])
    (cmp 20 dword[@handle_limit])
    (mov @publish_jobs r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @arena_regs r15d) (mov 0x49 byte[r15+1])
    (mov dword[@handle_map] eax) (shr 4 eax) (mov ax word[r15+20])
    (mov @arena r11d) (call r11)
    (test eax eax)
    (mov @undo_jobs r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @publish_jobs r11d) (jmp r11)))

(fn undo_jobs () (declare (naked) (link-name "undo_jobs"))
  (asm
    (cmp 20 dword[@job_count])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rax) (mov dword[@job_destination] eax) (shr 4 eax)
    (mov ax word[r15+20])
    (mov @arena r11d) (call r11)
    (pop rax)
    (ret)))

(fn publish_jobs () (declare (naked) (link-name "publish_jobs"))
  (asm
    (mov dword[@job_count] ebx) (mov dword[@handle_limit] ecx)
    (mov dword[@handle_shadow] esi) (mov dword[@job_destination] edi)
    (sub 0xf0000 edi) (mov edi dword[@handle_shadow])
    (cmp ebx ecx) (cmova ebx ecx) (mov ebx edx) (sub ecx edx)
    (rep movsb) (mov edx ecx) (mov 255 al) (rep stosb)
    (mov dword[@handle_shadow] esi)
    (mov dword[@job_destination] edi) (mov edi dword[@handle_map])
    (movzx word[@psp] edx) (shl 4 edx) (add 0x600000 edx) (mov bx word[rdx+50])
    (mov edi eax) (sub 0x600000 eax) (shl 12 eax)
    (movzx word[@psp] ecx) (shl 16 ecx) (or 24 ecx)
    (cmp 20 ebx) (cmove ecx eax) (mov eax dword[rdx+52])
    (mov ebx dword[@handle_limit]) (mov ebx ecx) (rep movsb)
    (mov @record_jobs r11d) (call r11)
    (mov @fail r11d) (jmp r11)))

(fn service_denied () (declare (naked) (link-name "service_denied"))
  (asm
    (mov -5 eax) (ret)))

(fn bad_path () (declare (naked) (link-name "bad_path"))
  (asm
    (mov -3 eax) (ret)))

(fn unknown_file () (declare (naked) (link-name "unknown_file"))
  (asm
    (mov -2 eax) (ret)))

(fn bad_handle () (declare (naked) (link-name "bad_handle"))
  (asm
    (mov -6 eax) (ret)))

(fn bad_drive () (declare (naked) (link-name "bad_drive"))
  (asm
    (mov -15 eax) (ret)))

(fn space_status () (declare (naked) (link-name "space_status"))
  (asm
    (mov byte[r15+4] dl)
    (mov @drive_present r11d) (call r11)
    (mov @no_space_drive r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[r15+4] eax) (mov @volume_drive r11d) (call r11)
    (mov @free_clusters r11d) (call r11)
    (mov ax word[r15+6]) (mov @disk_clusters r11d) (call r11)
    (mov ax word[r15+4])
    (mov dword[@sector_width] ecx) (mov cx word[r15+2])
    (mov dword[@unit] eax) (xor edx edx) (div ecx)
    (ret)))

(fn no_space_drive () (declare (naked) (link-name "no_space_drive"))
  (asm
    (mov 26 word[@last_error]) (mov 0x010803 dword[@last_detail])
    (mov 65535 eax) (ret)))

; never scan a guest string past the segment or the command path limit
(fn guest_path () (declare (naked) (link-name "guest_path"))
  (asm
    (mov @data_pointer r11d) (call r11)
    (mov @checked_path r11d) (jmp r11)))

(fn checked_path () (declare (naked) (link-name "checked_path"))
  (asm
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 128 ecx) (cmp ecx eax) (cmovb eax ecx)
    (mov esi edi) (xor eax eax) (repne scasb)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[rsi])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn service_mkdir () (declare (naked) (link-name "service_mkdir"))
  (asm
    (mov @guest_path r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @make_dir r11d) (call r11)
    (mov @service_result r11d) (jmp r11)))

(fn service_rmdir () (declare (naked) (link-name "service_rmdir"))
  (asm
    (mov @guest_path r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @remove_dir r11d) (call r11)
    (mov @service_result r11d) (jmp r11)))

(fn service_chdir () (declare (naked) (link-name "service_chdir"))
  (asm
    (mov @guest_path r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @change_dir r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fail r11d) (jmp r11)))

(fn service_getcwd () (declare (naked) (link-name "service_getcwd"))
  (asm
    (mov byte[r15+4] dl)
    (mov @drive_present r11d) (call r11)
    (mov @bad_drive r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[r15+16] edi) (shl 4 edi)
    (movzx word[r15+12] eax) (add eax edi) (and 0xfffff edi)
    (add 0x600000 edi)
    (movzx byte[r15+4] eax) (mov @drive_text r11d) (call r11)
    (push rdi) (inc esi) (mov esi edi)
    (xor eax eax) (mov 127 ecx) (repne scasb)
    (mov edi ecx) (sub esi ecx) (pop rdi)
    (lea [rdi+rcx] eax) (cmp 0x700000 eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (rep movsb)
    (mov @fail r11d) (jmp r11)))

(fn service_result () (declare (naked) (link-name "service_result"))
  (asm
    (test eax eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fail r11d) (jmp r11)))

(fn service_attributes () (declare (naked) (link-name "service_attributes"))
  (asm
    (mov @guest_path r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @single_name r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @unknown_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[r15])
    (mov @get_attributes r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 byte[r15])
    (mov @write_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[r15+2] al) (and 39 al)
    (and 16 byte[r14+11]) (or al byte[r14+11])
    (mov @fail r11d) (jmp r11)))

(fn get_attributes () (declare (naked) (link-name "get_attributes"))
  (asm
    (movzx byte[r14+11] eax) (mov ax word[r15+2])
    (mov @fail r11d) (jmp r11)))

; exclude open entries before changing their identity
(fn busy_file () (declare (naked) (link-name "busy_file"))
  (asm
    (mov @descriptors edi) (mov 255 ecx)
    (mov @busy_scan r11d) (jmp r11)))

(fn busy_scan () (declare (naked) (link-name "busy_scan"))
  (asm
    (cmp r14d dword[rdi])
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 16 edi) (dec ecx)
    (mov @busy_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fail r11d) (jmp r11)))

(fn service_delete () (declare (naked) (link-name "service_delete"))
  (asm
    (mov @guest_path r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @source_file r11d) (call r11)
    (test eax eax)
    (mov @unknown_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi])
    (mov @bad_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 1 byte[r14+11])
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @busy_file r11d) (call r11)
    (test eax eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r14+26] r12d) (mov 229 byte[r14])
    (mov @release r11d) (call r11)
    (mov @fail r11d) (jmp r11)))

; allocate the lowest available number before creating or truncating
(fn find_number () (declare (naked) (link-name "find_number"))
  (asm
    (mov dword[@handle_shadow] edi) (mov dword[@handle_limit] ecx)
    (mov 255 al) (repne scasb)
    (mov @no_slot r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rdi-1] eax) (sub dword[@handle_shadow] eax)
    (ret)))

(fn no_slot () (declare (naked) (link-name "no_slot"))
  (asm
    (mov -1 eax) (ret)))

(fn no_numbers () (declare (naked) (link-name "no_numbers"))
  (asm
    (mov -4 eax) (ret)))

(fn invalid_mode () (declare (naked) (link-name "invalid_mode"))
  (asm
    (mov -12 eax) (ret)))

(fn already_exists () (declare (naked) (link-name "already_exists"))
  (asm
    (mov -80 eax) (ret)))

(fn bind_handle () (declare (naked) (link-name "bind_handle"))
  (asm
    (inc dword[rbx+12])
    (mov dword[@chosen] eax) (mov ebx ecx) (sub @descriptors ecx) (shr 4 ecx)
    (mov dword[@handle_shadow] edi) (mov cl byte[rdi+rax])
    (mov dword[@handle_map] edi) (mov cl byte[rdi+rax])
    (ret)))

(fn get_handle () (declare (naked) (link-name "get_handle"))
  (asm
    (movzx word[r15+6] eax)
    (mov @get_number r11d) (jmp r11)))

(fn get_number () (declare (naked) (link-name "get_number"))
  (asm
    (cmp dword[@handle_limit] eax)
    (mov @no_slot r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[@handle_shadow] edi) (movzx byte[rdi+rax] ebx)
    (cmp 255 ebx)
    (mov @no_slot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shl 4 ebx) (add @descriptors ebx)
    (cmp 0 dword[rbx+12]) (mov @no_slot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[rbx] r14d)
    (ret)))

(fn close_file () (declare (naked) (link-name "close_file"))
  (asm
    (mov @get_handle r11d) (call r11)
    (cmp -1 eax)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    ; handle.asm leaves the old reference count in al and sets ah to 3eh.
    (movzx byte[rbx+12] edx) (add 0x3e00 edx) (push rdx)
    (mov @drop_handle r11d) (call r11) (pop rax) (ret)))

(fn drop_handle () (declare (naked) (link-name "drop_handle"))
  (asm
    (mov dword[@handle_shadow] edi) (mov 255 byte[rdi+rax])
    (mov dword[@handle_map] edi) (mov 255 byte[rdi+rax])
    (dec dword[rbx+12])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @share_drop r11d) (call r11)
    (mov 0 dword[rbx])
    (mov @fail r11d) (jmp r11)))

(fn dup_handle () (declare (naked) (link-name "dup_handle"))
  (asm
    (mov @get_handle r11d) (call r11)
    (cmp -1 eax)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @find_number r11d) (call r11)
    (cmp -1 eax)
    (mov @no_numbers r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax dword[@chosen])
    (mov @bind_handle r11d) (jmp r11)))

(fn force_dup () (declare (naked) (link-name "force_dup"))
  (asm
    (mov @get_handle r11d) (call r11)
    (cmp -1 eax)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r15+2] eax)
    (cmp dword[@handle_limit] eax)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp ax word[r15+6])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax dword[@chosen]) (push rbx)
    (mov @get_number r11d) (call r11)
    (cmp -1 eax)
    (mov @force_bind r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @drop_handle r11d) (call r11)
    (mov @force_bind r11d) (jmp r11)))

(fn force_bind () (declare (naked) (link-name "force_bind"))
  (asm
    (pop rbx)
    (mov @bind_handle r11d) (call r11)
    (mov @fail r11d) (jmp r11)))

(fn commit_handle () (declare (naked) (link-name "commit_handle"))
  (asm
    (mov @get_handle r11d) (call r11)
    (cmp -1 eax)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    ; clean files and devices retain al. the local close path leaves 05h.
    (movzx byte[r15] ecx) (mov 5 edx) (test 0xc0 byte[rbx+11]) (cmove edx ecx)
    (push rcx) (mov dword[0x4ffff0] r11d)
    (call r11) (pop rcx)
    (test eax eax) (lea [rcx+0x6800] edx)
    (cmovge edx eax) (ret)))

(fn file_times () (declare (naked) (link-name "file_times"))
  (asm
    (mov @get_handle r11d) (call r11)
    (cmp -1 eax)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[r15])
    (mov @get_times r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 byte[r15])
    (mov @write_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[r15+2] ecx) (mov ecx dword[r14+22])
    (mov @fail r11d) (jmp r11)))

(fn get_times () (declare (naked) (link-name "get_times"))
  (asm
    (mov dword[r14+22] ecx) (mov ecx dword[r15+2])
    (mov @fail r11d) (jmp r11)))

; combine the two guest words and add the selected base modulo a double word
(fn handle_seek () (declare (naked) (link-name "handle_seek"))
  (asm
    (mov @get_handle r11d) (call r11)
    (cmp -1 eax)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@stream_end] esi) (sub 0x1400000 esi)
    (cmp 8 byte[rbx+10])
    (mov @seek_offset r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] esi)
    (mov @seek_offset r11d) (jmp r11)))

(fn seek_offset () (declare (naked) (link-name "seek_offset"))
  (asm
    (movzx byte[r15] eax) (cmp 2 eax)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[r15+2] ecx) (shl 16 ecx)
    (mov word[r15+4] cx) (xor edx edx)
    (cmp 1 eax) (cmove dword[rbx+4] edx)
    (cmp 2 eax) (cmove esi edx)
    (add edx ecx) (mov ecx dword[rbx+4])
    (movzx cx eax) (shr 16 ecx) (mov cx word[r15+4])
    (ret)))

(fn handle_read () (declare (naked) (link-name "handle_read"))
  (asm
    (mov @get_handle r11d) (call r11)
    (cmp -1 eax)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @read_target r11d) (jmp r11)))

(fn read_target () (declare (naked) (link-name "read_target"))
  (asm
    (cmp 10 byte[rbx+10]) (mov @write_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 byte[rbx+10])
    (mov @smart_stream r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 byte[rbx+10])
    (mov @read_null r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 byte[rbx+10])
    (mov @read_stdin r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @read_console r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @read_disk r11d) (jmp r11)))

(fn read_null () (declare (naked) (link-name "read_null"))
  (asm
    (cmp 0 word[r15+2])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 0xbf byte[rbx+11])
    (mov @fail r11d) (jmp r11)))

(fn read_disk () (declare (naked) (link-name "read_disk"))
  (asm
    (cmp 1 byte[rbx+8])
    (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @share_busy r11d) (call r11) (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[rbx+4] eax) (cmp dword[r14+28] eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 0xc00000 edi)
    (mov @fast_read r11d) (call r11)
    (mov @data_pointer r11d) (call r11)
    (mov esi edi) (mov dword[rbx+4] esi)
    (mov dword[r14+28] edx) (sub esi edx)
    (movzx word[r15+2] ecx) (cmp ecx edx) (cmovb edx ecx)
    (cmp ecx eax))
  (asm
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (add 0xc00000 esi) (mov ecx eax) (rep movsb)
    (add eax dword[rbx+4])
    (ret)))

(fn handle_write () (declare (naked) (link-name "handle_write"))
  (asm
    (mov @get_handle r11d) (call r11)
    (cmp -1 eax)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 byte[rbx+10]) (mov @write_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 byte[rbx+10])
    (mov @smart_stream r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 byte[rbx+10])
    (mov @write_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 byte[rbx+10])
    (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 byte[rbx+10])
    (mov @console_write r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test r14d r14d)
    (mov @stderr_write r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rbx+8])
    (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @share_busy r11d) (call r11) (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[rbx+4] ebp) (cmp dword[@disk_size] ebp)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[r15+2] eax) (add ebp eax) (cmp dword[@disk_size] eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0xc00000 edi)
    (mov @read_file r11d) (call r11))
  (asm
    (mov ebp ecx) (sub dword[r14+28] ecx)
    (mov @write_bytes r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (xor eax eax) (rep stosb)
    (mov @write_bytes r11d) (jmp r11)))

; a zero byte write truncates at the cursor and a seek past eof leaves a zero gap
(fn write_bytes () (declare (naked) (link-name "write_bytes"))
  (asm
    (mov @data_pointer r11d) (call r11)
    (movzx word[r15+2] ecx) (cmp ecx eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (lea [rbp+0xc00000] edi) (add ecx ebp)
    (rep movsb)
    (mov r14d esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (mov r14d esi) (mov @file_meta edi) (mov 32 ecx) (rep movsb)
    (mov ebp eax) (cmp 0 word[r15+2])
    (mov @write_length r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[r14+28] eax) (cmovb dword[r14+28] eax)
    (mov @write_length r11d) (jmp r11)))

(fn write_length () (declare (naked) (link-name "write_length"))
  (asm
    (push rbx) (push rbp)
    (mov @file_meta r15d) (mov eax dword[r15+28])
    (mov @cluster_count r11d) (call r11)
    (mov eax r12d) (mov 0xc00000 ebp)
    (mov @replace_file r11d) (call r11)
    (pop rbp) (pop rbx)
    (cmp 1 eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ebp dword[rbx+4]) (mov 0 byte[rbx+11])
    (mov byte[r15+11] al) (or al byte[r13+11])
    (mov r13d r10d) (mov @fat_stamp r11d) (call r11)
    (mov @regs r15d) (movzx word[r15+2] eax)
    (ret)))

(fn console_write () (declare (naked) (link-name "console_write"))
  (asm
    (mov @data_pointer r11d) (call r11)
    (movzx word[r15+2] ecx)
    (cmp ecx eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @write_counted r11d) (jmp r11)))

(fn write_counted () (declare (naked) (link-name "write_counted"))
  (asm
    (test ecx ecx)
    (mov @write_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb)
    (mov @putc r11d) (call r11)
    (dec ecx)
    (mov @write_counted r11d) (jmp r11)))

(fn write_done () (declare (naked) (link-name "write_done"))
  (asm
    (movzx word[r15+2] eax)
    (ret)))
