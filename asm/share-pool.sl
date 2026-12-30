; Copyright (c) 2026 David Lucius Severus

; variable master file records start at the high end of the 64 kib
; share reservation. locks grow from the low end. a record stores a
; length word, reference count and physical directory entry address.
; the length includes the full dos header and canonical asciiz name.
(static mft_base u32 (declare (section ".data") (mutable) (used) (link-name "mft_base")))
(static mft_pending u32 (declare (section ".data") (mutable) (used) (link-name "mft_pending")))
(static mft_size u32 (declare (section ".data") (mutable) (used) (link-name "mft_size")))
(static mft_source u32 (declare (section ".data") (mutable) (used) (link-name "mft_source")))
(static mft_input u32 (declare (section ".data") (mutable) (used) (link-name "mft_input")))
(static mft_output u32 (declare (section ".data") (mutable) (used) (link-name "mft_output")))

(fn mft_reset () (declare (naked) (link-name "mft_reset"))
  (asm
    (mov dword[@mft_base] edi) (test edi edi) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9bfffd eax) (sub edi eax) (mov eax dword[rdi]) (ret)))

(static mft_work (Array u8 160) (declare (section ".data") (mutable) (used) (link-name "mft_work")))
(static mft_source_path (Array u8 160) (declare (section ".data") (mutable) (used) (link-name "mft_source_path")))
(static mft_sink_path (Array u8 160) (declare (section ".data") (mutable) (used) (link-name "mft_sink_path")))
(static mft_links (Array u32 255) (declare (section ".data") (mutable) (used) (link-name "mft_links")))

; keep the physical drive, resolved parent and unpadded leaf. input and
; output redirection resolve their names before the descriptor table exists.
(fn mft_measure () (declare (naked) (link-name "mft_measure"))
  (asm
    (mov edi r8d) (mov dword[@volume_id] eax) (add 0x3a40 eax) (stosw)
    (mov @resolved esi) (mov dword[@path_len] ecx) (rep movsb)
    (cmp 1 dword[@path_len]) (mov @mft_leaf r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 al) (stosb) (mov @mft_leaf r11d) (jmp r11)))

(fn mft_leaf () (declare (naked) (link-name "mft_leaf"))
  (asm
    (mov @name esi) (mov 11 edx) (lodsb)
    (mov 229 ecx) (cmp 5 al) (cmove ecx eax) (mov @mft_put r11d) (jmp r11)))

(fn mft_count () (declare (naked) (link-name "mft_count"))
  (asm
    (lodsb) (cmp 32 al) (mov @mft_name_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 edx) (mov @mft_put r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 46 byte[rdi]) (inc edi) (mov @mft_put r11d) (jmp r11)))

(fn mft_put () (declare (naked) (link-name "mft_put"))
  (asm
    (stosb) (mov @mft_name_next r11d) (jmp r11)))

(fn mft_name_next () (declare (naked) (link-name "mft_name_next"))
  (asm
    (dec edx) (mov @mft_count r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[rdi]) (mov edi ecx) (sub r8d ecx) (add 13 ecx) (ret)))

(fn mft_prepare () (declare (naked) (link-name "mft_prepare"))
  (asm
    (cmp 0 dword[@mft_base]) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mft_work edi) (mov @mft_measure r11d) (call r11) (mov @mft_find r11d) (jmp r11)))

; r14d is zero on create. search past the first suitable hole in
; case an existing name can supply this open without using any space.
(fn mft_find () (declare (naked) (link-name "mft_find"))
  (asm
    (mov ecx dword[@mft_size]) (mov dword[@mft_base] esi)
    (xor r8d r8d) (xor r9d r9d) (mov @mft_scan r11d) (jmp r11)))

(fn mft_scan () (declare (naked) (link-name "mft_scan"))
  (asm
    (movzx word[rsi] edx)
    (cmp 0 word[rsi+2]) (mov @mft_hole r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r14d dword[rsi+4]) (mov @mft_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mft_advance r11d) (jmp r11)))

(fn mft_hole () (declare (naked) (link-name "mft_hole"))
  (asm
    (add edx r9d) (test r8d r8d) (mov @mft_advance r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp ecx edx) (cmovae esi r8d) (mov @mft_advance r11d) (jmp r11)))

(fn mft_advance () (declare (naked) (link-name "mft_advance"))
  (asm
    (add edx esi) (cmp 0x9bfffd esi) (mov @mft_scan r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov r8d esi) (test esi esi) (mov @mft_found r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov -32 eax) (mov -83 edx)
    (test 112 byte[@open_flags]) (cmove edx eax)
    (test r14d r14d) (cmove edx eax)
    (test 2 byte[@open_request]) (cmovne edx eax)
    (cmp ecx r9d) (mov @return r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[@mft_base] esi) (mov esi edi) (mov @mft_compact r11d) (jmp r11)))

; move the complete record including its descriptor chain and name.
; edi never passes esi, so a forward copy also works for overlaps.
(fn mft_compact () (declare (naked) (link-name "mft_compact"))
  (asm
    (movzx word[rsi] edx)
    (cmp 0 word[rsi+2]) (mov @mft_skip r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edx ecx) (rep movsb) (sub edx esi)
    (mov @mft_skip r11d) (jmp r11)))

(fn mft_skip () (declare (naked) (link-name "mft_skip"))
  (asm
    (add edx esi) (cmp 0x9bfffd esi) (mov @mft_compact r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov edi esi) (mov r9d dword[rsi]) (mov @mft_found r11d) (jmp r11)))

(fn mft_found () (declare (naked) (link-name "mft_found"))
  (asm
    (mov esi dword[@mft_pending]) (xor eax eax) (ret)))

; reserve the length only after a successful disk operation. keep
; fragments smaller than the minimum eighteen-byte split in the row.
; eax identifies the descriptor and esi points at the staged name.
(fn mft_bind () (declare (naked) (link-name "mft_bind"))
  (asm
    (cmp 0 dword[@mft_base]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax r8d) (mov dword[@mft_pending] edi) (cmp 0 word[rdi+2]) (mov @mft_increment r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r14d dword[rdi+4]) (mov 0 dword[rdi+8]) (movzx word[rdi] eax)
    (mov dword[@mft_size] ecx) (sub ecx eax)
    (cmp 18 eax) (mov @mft_name r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov eax dword[rdi+rcx]) (mov cx word[rdi]) (mov @mft_name r11d) (jmp r11)))

(fn mft_name () (declare (naked) (link-name "mft_name"))
  (asm
    (add 12 edi) (sub 12 ecx) (rep movsb)
    (mov dword[@mft_pending] edi) (mov @mft_increment r11d) (jmp r11)))

; the newest independent open is first. a duplicate handle is
; another reference to that same descriptor and has no extra link.
(fn mft_increment () (declare (naked) (link-name "mft_increment"))
  (asm
    (mov r8d edx) (sub @descriptors edx) (shr 3 edx) (add @mft_pids edx)
    (mov r9w word[rdx])
    (mov r8d edx) (mov @mft_link r11d) (call r11)
    (mov dword[rdi+8] eax) (mov eax dword[rdx])
    (mov r8d dword[rdi+8]) (inc word[rdi+2]) (ret)))

(fn mft_link () (declare (naked) (link-name "mft_link"))
  (asm
    (sub @descriptors edx) (shr 2 edx) (add @mft_links edx) (ret)))

; redirection opens the input and then the output before exec.
(fn mft_streams () (declare (naked) (link-name "mft_streams"))
  (asm
    (cmp 0 dword[@mft_base]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push r14) (mov dword[@mft_source] r14d)
    (test r14d r14d) (mov @mft_sink r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@mft_input] ecx) (mov @mft_find r11d) (call r11)
    (mov dword[@task_base] eax) (movzx byte[rax+24] eax) (shl 4 eax) (add @descriptors eax)
    (mov word[@guest_layout] r9w) (mov @mft_source_path esi) (mov @mft_bind r11d) (call r11)
    (mov @mft_sink r11d) (jmp r11)))

(fn mft_sink () (declare (naked) (link-name "mft_sink"))
  (asm
    (mov dword[@output_file] r14d) (test r14d r14d) (mov @mft_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@mft_output] ecx) (mov @mft_find r11d) (call r11)
    (mov dword[@task_base] eax) (movzx byte[rax+25] eax) (shl 4 eax) (add @descriptors eax)
    (mov word[@guest_layout] r9w) (mov @mft_sink_path esi) (mov @mft_bind r11d) (call r11)
    (mov @mft_done r11d) (jmp r11)))

(fn mft_done () (declare (naked) (link-name "mft_done"))
  (asm
    (pop r14) (ret)))

; only the last handle to an independent open reaches this routine.
(fn mft_drop () (declare (naked) (link-name "mft_drop"))
  (asm
    (mov dword[rbx] edx) (cmp 8 byte[rbx+10]) (cmove dword[@mft_source] edx)
    (test edx edx) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@mft_base] esi) (mov @mft_match r11d) (jmp r11)))

(fn mft_match () (declare (naked) (link-name "mft_match"))
  (asm
    (movzx word[rsi] ecx) (cmp 0 word[rsi+2]) (mov @mft_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp edx dword[rsi+4]) (mov @mft_unlink r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mft_next r11d) (jmp r11)))

(fn mft_next () (declare (naked) (link-name "mft_next"))
  (asm
    (add ecx esi) (cmp 0x9bfffd esi) (mov @mft_match r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (ret)))

; rbx is the descriptor whose last job handle just closed.
(fn mft_unlink () (declare (naked) (link-name "mft_unlink"))
  (asm
    (lea [rsi+8] edi) (mov @mft_chain r11d) (jmp r11)))

(fn mft_chain () (declare (naked) (link-name "mft_chain"))
  (asm
    (mov dword[rdi] edx) (test edx edx) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp ebx edx) (mov @mft_remove r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mft_link r11d) (call r11) (mov edx edi) (mov @mft_chain r11d) (jmp r11)))

(fn mft_remove () (declare (naked) (link-name "mft_remove"))
  (asm
    (mov @mft_link r11d) (call r11) (mov dword[rdx] eax) (mov eax dword[rdi])
    (mov @mft_release r11d) (jmp r11)))

(fn mft_release () (declare (naked) (link-name "mft_release"))
  (asm
    (dec word[rsi+2]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@mft_base] esi) (mov @mft_merge r11d) (jmp r11)))

(fn mft_merge () (declare (naked) (link-name "mft_merge"))
  (asm
    (movzx word[rsi] ecx) (lea [rsi+rcx] edi)
    (cmp 0x9bfffd edi) (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 word[rsi+2]) (mov @mft_keep r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 word[rdi+2]) (mov @mft_keep r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov word[rdi] ax) (add ax word[rsi]) (mov @mft_merge r11d) (jmp r11)))

(fn mft_keep () (declare (naked) (link-name "mft_keep"))
  (asm
    (mov edi esi) (mov @mft_merge r11d) (jmp r11)))

; int 21h/5d05h. both indices come from the dpl, not the live registers.
(fn mft_get () (declare (naked) (link-name "mft_get"))
  (asm
    (cmp 0 dword[@mft_base]) (mov @write_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @data_pointer r11d) (call r11) (cmp 22 eax) (mov @write_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx word[rsi+2] ecx) (movzx word[rsi+4] ebx)
    (mov dword[@mft_base] esi) (mov @mft_index r11d) (jmp r11)))

(fn mft_index () (declare (naked) (link-name "mft_index"))
  (asm
    (cmp 0x9bfffd esi) (mov @no_more_files r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 word[rsi+2]) (mov @mft_progress r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ecx ecx) (mov @mft_selected r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ecx) (mov @mft_progress r11d) (jmp r11)))

(fn mft_progress () (declare (naked) (link-name "mft_progress"))
  (asm
    (movzx word[rsi] eax) (add eax esi) (mov @mft_index r11d) (jmp r11)))

(fn mft_selected () (declare (naked) (link-name "mft_selected"))
  (asm
    (mov dword[rsi+8] edx) (add 12 esi) (mov 0x601f00 edi) (mov @mft_publish r11d) (jmp r11)))

(fn mft_publish () (declare (naked) (link-name "mft_publish"))
  (asm
    (lodsb) (stosb) (test al al) (mov @mft_publish r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mft_owner r11d) (jmp r11)))

(fn mft_owner () (declare (naked) (link-name "mft_owner"))
  (asm
    (test edx edx) (mov @no_more_files r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ebx ebx) (mov @mft_blocks r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mft_link r11d) (call r11) (mov dword[rdx] edx) (dec ebx) (mov @mft_owner r11d) (jmp r11)))

(fn mft_blocks () (declare (naked) (link-name "mft_blocks"))
  (asm
    (mov dword[@share_limit] ecx) (mov 0x9b0000 edi)
    (xor eax eax) (mov @mft_tally r11d) (jmp r11)))

(fn mft_tally () (declare (naked) (link-name "mft_tally"))
  (asm
    (cmp edx dword[rdi]) (lea [rax+1] esi) (cmove esi eax)
    (add 16 edi) (dec ecx) (mov @mft_tally r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ax word[r15+2]) (mov 0 word[r15+6])
    (mov 0 word[r15+14]) (mov 0x1f0 word[r15+20])
    (movzx byte[0x601f00] eax) (dec eax) (ret)))
