; Copyright (c) 2026 David Lucius Severus

(static fcb_ptr u32 (declare (section ".data") (mutable) (used) (link-name "fcb_ptr")))
(static fcb_dir u32 (declare (section ".data") (mutable) (used) (link-name "fcb_dir")))
(static fcb_prefix u32 (declare (section ".data") (mutable) (used) (link-name "fcb_prefix")))
(static fcb_attr u8 (declare (section ".data") (mutable) (used) (link-name "fcb_attr")))
(static fcb_count u32 (declare (section ".data") (mutable) (used) (link-name "fcb_count")))
(static fcb_skip u32 (declare (section ".data") (mutable) (used) (link-name "fcb_skip")))
(static fcb_changed u8 (declare (section ".data") (mutable) (used) (link-name "fcb_changed")))
(static fcb_lengths (Array u8 41) (declare (used) (link-name "fcb_lengths"))
  (arr (0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 32 32 22 22 12 33 33 32 28 0 0 0 0 0 0 0 0 0 36 36 36 36 0 0 36 36)))

; int 21h functions 0fh through 17h, 21h through 24h and 27h through 28h.
; these return a status in al without changing carry or ah.
(fn fcb_service () (declare (naked) (link-name "fcb_service"))
  (asm
    (push r12) (push r13) (push r15)
    (mov @fcb_request r11d) (call r11)
    (pop r15) (pop r13) (pop r12)
    (mov al byte[r15])
    (mov @fetch r11d) (jmp r11)))

; check both the offset and the linear guest span before reading a prefix.
(fn fcb_request () (declare (naked) (link-name "fcb_request"))
  (asm
    (mov @data_pointer r11d) (call r11)
    (mov esi r14d) (movzx word[r15+4] edx)
    (mov 65536 ecx) (sub edx ecx) (cmp ecx eax) (cmova ecx eax)
    (mov 0 dword[@fcb_prefix]) (mov 0 byte[@fcb_attr])
    (cmp 12 eax)
    (mov @fcb_memory r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 255 byte[r14])
    (mov @fcb_span r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 19 eax)
    (mov @fcb_memory r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 7 dword[@fcb_prefix]) (mov byte[r14+6] dl) (mov dl byte[@fcb_attr])
    (add 7 r14d) (sub 7 eax)
    (mov @fcb_span r11d) (jmp r11)))

(fn fcb_span () (declare (naked) (link-name "fcb_span"))
  (asm
    (mov r14d dword[@fcb_ptr]) (movzx byte[r15+1] edx)
    (mov @fcb_lengths esi) (movzx byte[rsi+rdx] ecx)
    (cmp ecx eax)
    (mov @fcb_memory r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 36 ecx)
    (mov @fcb_dispatch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x23 edx)
    (mov @fcb_dispatch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 64 word[r14+14])
    (mov @fcb_dispatch r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 37 eax)
    (mov @fcb_memory r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @fcb_dispatch r11d) (jmp r11)))

(fn fcb_dispatch () (declare (naked) (link-name "fcb_dispatch"))
  (asm
    (cmp 0x24 byte[r15+1])
    (mov @fcb_set_random r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r14] dl)
    (mov @drive_present r11d) (call r11)
    (mov @fcb_drive_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0 dword[@fat_limit])
    (mov @fcb_drive_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r14] eax) (mov @drive_row r11d) (call r11)
    (add 8 eax) (mov @volume_path r11d) (call r11)
    (mov dword[rax] eax) (mov eax dword[@fcb_dir])
    (mov byte[r15+1] al)
    (cmp 0x10 al)
    (mov @fcb_close r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x23 al)
    (mov @fcb_lookup r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x21 al)
    (mov @fcb_io r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0x14 al)
    (mov @fcb_lookup r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x15 al)
    (mov @fcb_io r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @fcb_lookup r11d) (jmp r11)))

(fn fcb_memory () (declare (naked) (link-name "fcb_memory"))
  (asm
    (mov 9 eax)
    (mov @fcb_error r11d) (jmp r11)))

(fn fcb_drive_error () (declare (naked) (link-name "fcb_drive_error"))
  (asm
    (mov 15 eax)
    (mov @fcb_error r11d) (jmp r11)))

(fn fcb_file_error () (declare (naked) (link-name "fcb_file_error"))
  (asm
    (mov 2 eax)
    (mov @fcb_error r11d) (jmp r11)))

(fn fcb_denied () (declare (naked) (link-name "fcb_denied"))
  (asm
    (mov 5 eax)
    (mov @fcb_error r11d) (jmp r11)))

(fn fcb_missing () (declare (naked) (link-name "fcb_missing"))
  (asm
    (mov 18 eax)
    (mov @fcb_error r11d) (jmp r11)))

(fn fcb_error () (declare (naked) (link-name "fcb_error"))
  (asm
    (push rdx) (mov @record_disk_error r11d) (call r11) (pop rdx) (mov 255 eax) (ret)))

; fold both fields, expand a star only to the end of its field and
; reject separators. a concrete name is required when creating a file.
(fn fcb_pattern () (declare (naked) (link-name "fcb_pattern"))
  (asm
    (mov dword[@fcb_ptr] esi) (inc esi)
    (mov @name edi) (xor edx edx) (xor r9d r9d)
    (lea [rsi+11] ebp)
    (cmp 32 byte[rsi])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fcb_letter r11d) (jmp r11)))

(fn fcb_letter () (declare (naked) (link-name "fcb_letter"))
  (asm
    (mov byte[rsi] al) (cmp 32 al)
    (mov @fcb_store r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 14 ecx)
    (mov @fcb_stop r11d) (call r11)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11)
    (cmp 42 al)
    (mov @fcb_expand r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 63 al)
    (mov @fcb_ambiguous r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fcb_store r11d) (jmp r11)))

(fn fcb_expand () (declare (naked) (link-name "fcb_expand"))
  (asm
    (mov 1 r9d)
    (mov @fcb_ambiguous r11d) (jmp r11)))

(fn fcb_ambiguous () (declare (naked) (link-name "fcb_ambiguous"))
  (asm
    (cmp 0x16 byte[r15+1])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 63 al)
    (mov @fcb_store r11d) (jmp r11)))

(fn fcb_store () (declare (naked) (link-name "fcb_store"))
  (asm
    (mov 63 ecx) (test r9d r9d) (cmovne ecx eax)
    (stosb) (inc esi) (inc edx)
    (xor eax eax) (cmp 8 edx) (cmove eax r9d)
    (cmp 11 edx)
    (mov @fcb_letter r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 5 al) (mov @name edi) (cmp 229 byte[rdi])
    (mov @success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov al byte[rdi])
    (mov @success r11d) (jmp r11)))

; the stored directory number is a cluster, never a kernel address.
; check the chain and the directory's self-reference on every resume.
(fn fcb_directory () (declare (naked) (link-name "fcb_directory"))
  (asm
    (mov dword[@fcb_dir] eax) (mov eax dword[@parent_dir])
    (test eax eax)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chain_length r11d) (call r11)
    (cmp 1 eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov dword[@fcb_dir] eax)
    (mov @cluster_address r11d) (call r11)
    (cmp 0x2020202e dword[rax])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[rax+11])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[@fcb_dir] dx) (cmp dx word[rax+26])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn fcb_lookup () (declare (naked) (link-name "fcb_lookup"))
  (asm
    (mov @fcb_pattern r11d) (call r11)
    (test eax eax)
    (mov @fcb_file_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 dword[@fcb_skip])
    (cmp 0x12 byte[r15+1])
    (mov @fcb_first r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@fcb_ptr] esi)
    (cmp 1 byte[rsi+21])
    (mov @fcb_missing r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+15] eax) (mov eax dword[@fcb_dir])
    (movzx word[rsi+13] eax) (mov eax dword[@fcb_skip])
    (mov byte[rsi+12] al) (mov al byte[@fcb_attr])
    (mov @fcb_first r11d) (jmp r11)))

(fn fcb_first () (declare (naked) (link-name "fcb_first"))
  (asm
    (mov 0 dword[@fcb_count]) (mov 0 byte[@fcb_changed])
    (mov byte[@fcb_attr] al) (and 30 al) (cmp 8 al)
    (mov @fcb_label r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fcb_directory r11d) (call r11)
    (test eax eax)
    (mov @fcb_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x16 byte[r15+1])
    (mov @fcb_create r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x17 byte[r15+1]) (mov @fcb_check_fat r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x13 byte[r15+1]) (mov @fcb_ready r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fcb_check_fat r11d) (jmp r11)))

(fn fcb_check_fat () (declare (naked) (link-name "fcb_check_fat"))
  (asm
    (mov @fat_mirrors r11d) (call r11) (test eax eax) (mov @fcb_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fcb_ready r11d) (jmp r11)))

(fn fcb_ready () (declare (naked) (link-name "fcb_ready"))
  (asm
    (mov @append_fcb r11d) (call r11) (mov @fcb_candidate r11d) (jmp r11)))

(fn fcb_next () (declare (naked) (link-name "fcb_next"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @fcb_candidate r11d) (jmp r11)))

(fn fcb_candidate () (declare (naked) (link-name "fcb_candidate"))
  (asm
    (test eax eax)
    (mov @fcb_finished r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[@fcb_attr] al) (not al) (and 22 al)
    (test al byte[r14+11])
    (mov @fcb_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc dword[@fcb_count])
    (mov dword[@fcb_skip] eax) (cmp eax dword[@fcb_count])
    (mov @fcb_next r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov byte[r15+1] al)
    (cmp 0x11 al)
    (mov @fcb_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x12 al)
    (mov @fcb_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 24 byte[r14+11])
    (mov @fcb_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @fcb_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x23 byte[r15+1])
    (mov @fcb_size r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x0f byte[r15+1])
    (mov @fcb_open r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x17 byte[r15+1]) (mov @fcb_rename r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 1 byte[r14+11]) (mov @fcb_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r14+26] r12d)
    (mov @release r11d) (call r11)
    (mov 229 byte[r14]) (mov 1 byte[@fcb_changed])
    (mov @fcb_next r11d) (jmp r11)))

(fn fcb_finished () (declare (naked) (link-name "fcb_finished"))
  (asm
    (cmp 0 byte[@fcb_changed])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[r15+1] al) (sub 0x11 al) (cmp 1 al)
    (mov @fcb_missing r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @fcb_file_error r11d) (jmp r11)))

(fn fcb_label () (declare (naked) (link-name "fcb_label"))
  (asm
    (cmp 0x11 byte[r15+1])
    (mov @fcb_missing r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 dword[@fcb_dir])
    (mov @volume_entry r11d) (call r11)
    (test edi edi)
    (mov @fcb_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi r14d) (mov @name esi) (mov 11 ecx)
    (mov @fcb_label_char r11d) (jmp r11)))

(fn fcb_label_char () (declare (naked) (link-name "fcb_label_char"))
  (asm
    (lodsb) (cmp 63 al)
    (mov @fcb_label_step r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp byte[rdi] al)
    (mov @fcb_missing r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fcb_label_step r11d) (jmp r11)))

(fn fcb_label_step () (declare (naked) (link-name "fcb_label_step"))
  (asm
    (inc edi) (dec ecx)
    (mov @fcb_label_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 dword[@fcb_count])
    (mov @fcb_report r11d) (jmp r11)))

; a search returns a drive byte and the unmodified directory record.
(fn fcb_report () (declare (naked) (link-name "fcb_report"))
  (asm
    (movzx word[@dta] edx) (mov dword[@fcb_prefix] ecx) (add 33 ecx)
    (add ecx edx) (cmp 65536 edx)
    (mov @fcb_memory r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[@dta] edi) (shr 16 edi) (shl 4 edi)
    (movzx word[@dta] eax) (add eax edi) (and 0xfffff edi) (add 0x600000 edi)
    (add edi ecx) (cmp 0x700000 ecx)
    (mov @fcb_memory r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[@fcb_ptr] esi) (mov byte[@fcb_attr] al) (mov al byte[rsi+12])
    (mov word[@fcb_count] ax) (mov ax word[rsi+13])
    (mov word[@fcb_dir] ax) (mov ax word[rsi+15])
    (mov 0 dword[rsi+17]) (mov 1 byte[rsi+21])
    (cmp 0 dword[@fcb_prefix])
    (mov @fcb_result r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 255 dword[rdi]) (mov 0 word[rdi+4])
    (mov byte[@fcb_attr] al) (mov al byte[rdi+6]) (add 7 edi)
    (mov @fcb_result r11d) (jmp r11)))

(fn fcb_result () (declare (naked) (link-name "fcb_result"))
  (asm
    (movzx byte[@default_drive] eax) (inc eax)
    (movzx byte[rsi] edx) (test edx edx) (cmovne edx eax)
    (stosb) (mov r14d esi)
    (mov 32 ecx) (rep movsb)
    (cmp 5 byte[rdi-32])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 229 byte[rdi-32])
    (mov @fail r11d) (jmp r11)))

(static fcb_stem (Array u8 9) (declare (section ".data") (mutable) (used) (link-name "fcb_stem")))
(fn fcb_rename () (declare (naked) (link-name "fcb_rename"))
  (asm
    (mov dword[@fcb_ptr] esi) (add 17 esi) (mov @fcb_rename_one r11d) (call r11)
    (test eax eax) (mov @fcb_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 byte[@fcb_changed]) (mov @fcb_pattern r11d) (call r11) (mov @fcb_next r11d) (jmp r11)))

(fn fcb_trim () (declare (naked) (link-name "fcb_trim"))
  (asm
    (cmp 32 byte[rdi-1]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi) (mov 0 byte[rdi]) (mov @fcb_trim r11d) (jmp r11)))

; shared by ren and int 21h/17h. esi names the destination mask,
; r14 the source. preserve the outer scan over the duplicate lookup.
(fn fcb_rename_one () (declare (naked) (link-name "fcb_rename_one"))
  (asm
    (mov @name edi) (lea [rsi+11] ebp) (xor edx edx) (mov @fcb_target r11d) (jmp r11)))

(fn fcb_target () (declare (naked) (link-name "fcb_target"))
  (asm
    (mov byte[rsi] al) (cmp 63 al)
    (mov @fcb_keep r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @fcb_replace r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 14 ecx)
    (mov @fcb_stop r11d) (call r11)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 42 al)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11)
    (mov @fcb_replace r11d) (jmp r11)))

(fn fcb_keep () (declare (naked) (link-name "fcb_keep"))
  (asm
    (mov byte[r14+rdx] al)
    (mov @fcb_replace r11d) (jmp r11)))

(fn fcb_replace () (declare (naked) (link-name "fcb_replace"))
  (asm
    (stosb) (inc esi) (inc edx) (cmp 11 edx)
    (mov @fcb_target r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 32 byte[@name])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @name esi) (mov @fcb_stem edi) (mov 8 ecx) (rep movsb)
    (mov 0 byte[rdi]) (mov @fcb_trim r11d) (call r11)
    (mov @fcb_stem esi) (mov @shell_device r11d) (call r11) (test eax eax) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@scan_cluster] ecx) (push rcx)
    (mov dword[@scan_end] ecx) (push rcx) (push r14)
    (mov @lookup r11d) (call r11)
    (pop r14) (pop rcx) (mov ecx dword[@scan_end])
    (pop rcx) (mov ecx dword[@scan_cluster])
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r14d edi) (mov @save_name r11d) (call r11) (mov @success r11d) (jmp r11)))

(fn fcb_create () (declare (naked) (link-name "fcb_create"))
  (asm
    (test 24 byte[@fcb_attr])
    (mov @fcb_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_meta edi) (mov edi r15d)
    (mov 8 ecx) (xor eax eax) (rep stosd)
    (mov r15d r10d)
    (mov @fat_stamp r11d) (call r11)
    (mov 0xc00000 ebp)
    (mov @store_file r11d) (call r11)
    (cmp 1 eax)
    (mov @fcb_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r13d r14d) (mov byte[@fcb_attr] al) (and 39 al)
    (or al byte[r14+11])
    (mov @fcb_open r11d) (jmp r11)))

(fn fcb_open () (declare (naked) (link-name "fcb_open"))
  (asm
    (mov dword[@fcb_ptr] edi)
    (movzx byte[@default_drive] eax) (inc eax)
    (movzx byte[rdi] edx) (test edx edx) (cmovne edx eax)
    (mov al byte[rdi]) (mov 0 word[rdi+12]) (mov 128 word[rdi+14])
    (mov @fcb_save r11d) (jmp r11)))

; save the relative sector and slot. the record's directory, head and
; pattern must still agree when the client presents a copy of the fcb.
(fn fcb_save () (declare (naked) (link-name "fcb_save"))
  (asm
    (mov dword[@fcb_ptr] edi)
    (mov dword[r14+28] eax) (mov eax dword[rdi+16])
    (mov word[r14+24] ax) (mov ax word[rdi+20])
    (mov word[r14+22] ax) (mov ax word[rdi+22])
    (mov word[@fcb_dir] ax) (mov ax word[rdi+24])
    (mov 66 eax) (mov 64 ecx) (test 1 byte[r14+11]) (cmovne ecx eax)
    (mov al byte[rdi+26]) (mov word[r14+26] ax) (mov ax word[rdi+27])
    (mov r14d eax) (sub dword[@volume_base] eax) (xor edx edx) (div dword[@sector_width])
    (mov ax word[rdi+29]) (shr 5 edx) (mov dl byte[rdi+31])
    (xor eax eax) (ret)))

(fn fcb_restore () (declare (naked) (link-name "fcb_restore"))
  (asm
    (mov dword[@fcb_ptr] edi) (mov byte[rdi+26] al) (and 253 al)
    (cmp 64 al)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rdi+24] eax) (mov eax dword[@fcb_dir])
    (mov @fcb_directory r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fcb_pattern r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@fcb_ptr] edi)
    (movzx byte[rdi+31] eax) (shl 5 eax) (cmp dword[@sector_width] eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx word[rdi+29] ebp) (imul dword[@sector_width] ebp)
    (add eax ebp) (add dword[@volume_base] ebp)
    (mov @lookup r11d) (call r11)
    (mov @fcb_slot r11d) (jmp r11)))

(fn fcb_slot () (declare (naked) (link-name "fcb_slot"))
  (asm
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp ebp r14d)
    (mov @fcb_follow r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 24 byte[r14+11])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@fcb_ptr] edi) (mov word[rdi+27] ax)
    (cmp ax word[r14+26])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (jmp r11)))

(fn fcb_follow () (declare (naked) (link-name "fcb_follow"))
  (asm
    (mov @next_entry r11d) (call r11)
    (mov @fcb_slot r11d) (jmp r11)))

(fn fcb_close () (declare (naked) (link-name "fcb_close"))
  (asm
    (mov @fcb_restore r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@fcb_ptr] edi)
    (test 1 byte[r14+11])
    (mov @fcb_closed r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdi+16] eax) (cmp dword[r14+28] eax)
    (mov @fcb_close_time r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
; a caller can edit the byte length before closing. check free space
; before trimming or extending the chain and zero any new bytes.
    (mov r8d ebx)
    (mov @free_clusters r11d) (call r11)
    (add ebx eax) (imul dword[@unit] eax)
    (mov dword[@fcb_ptr] edi) (cmp dword[rdi+16] eax)
    (mov @fcb_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[r14+28] ebx) (push rbx)
    (mov dword[rdi+16] eax) (mov eax dword[r14+28])
    (mov @record_resize r11d) (call r11)
    (pop rbx) (mov dword[@fcb_ptr] edi) (mov word[r14+26] ax) (mov ax word[rdi+27])
    (or 32 byte[r14+11])
    (mov dword[r14+28] r9d) (sub ebx r9d)
    (mov @fcb_close_time r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (xor ebp ebp)
    (mov @record_transfer r11d) (call r11)
    (mov dword[@fcb_ptr] edi)
    (mov @fcb_close_time r11d) (jmp r11)))

(fn fcb_close_time () (declare (naked) (link-name "fcb_close_time"))
  (asm
    (mov word[rdi+20] ax) (mov ax word[r14+24])
    (mov word[rdi+22] ax) (mov ax word[r14+22])
    (mov @fcb_closed r11d) (jmp r11)))

(fn fcb_closed () (declare (naked) (link-name "fcb_closed"))
  (asm
    (mov 0 byte[rdi+26])
    (xor eax eax) (ret)))
