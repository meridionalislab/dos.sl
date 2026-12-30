; Copyright (c) 2026 David Lucius Severus

; r12 selects a short name a wildcard search or a directory
; hold the resolved parent and its spelling until the caller commits a change
(static parent_dir u32 (declare (section ".data") (mutable) (used) (link-name "parent_dir")))
(static path_drive u32 (declare (section ".data") (mutable) (used) (link-name "path_drive")))
(static resolved (Array u8 128) (declare (section ".data") (mutable) (used) (link-name "resolved")))
(static path_len u32 (declare (section ".data") (mutable) (used) (link-name "path_len")))
(static name (Array u8 12) (declare (section ".data") (mutable) (used) (link-name "name")))
(static illegal (Array u8 16) (declare (used) (link-name "illegal"))
  (arr (34 42 43 44 47 58 59 60 61 62 63 91 92 93 124 229)))

(fn parse_name () (declare (naked) (link-name "parse_name"))
  (asm
    (xor eax eax) (cmp 58 byte[rsi+1])
    (mov @parse_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi] al)
    (mov @drive_letter r11d) (call r11)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[rsi] eax) (or 32 eax) (sub 96 eax) (add 2 esi)
    (mov @parse_path r11d) (jmp r11)))

(fn parse_path () (declare (naked) (link-name "parse_path"))
  (asm
    (mov @drive_row r11d) (call r11) (mov eax dword[@path_drive])
    (cmp 92 byte[rsi])
    (mov @path_root r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 byte[rsi])
    (mov @path_root r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 8 eax)
    (mov @path_begin r11d) (jmp r11)))

(fn path_root () (declare (naked) (link-name "path_root"))
  (asm
    (mov dword[@path_drive] eax) (add 4 eax)
    (mov @path_begin r11d) (jmp r11)))

; the two cluster fields are followed by 128-byte absolute spellings
; kept in the same row. the resolver always renders physical paths.
(fn path_begin () (declare (naked) (link-name "path_begin"))
  (asm
    (mov @volume_path r11d) (call r11)
    (mov dword[rax] ecx)
    (mov dword[@volume_id] edx) (cmp dword[@joined] edx)
    (mov @path_saved r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @path_volume r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @path_saved r11d) (jmp r11)))

(fn path_saved () (declare (naked) (link-name "path_saved"))
  (asm
    (mov ecx dword[@parent_dir])
    (push rsi) (mov dword[@path_drive] esi)
    (lea [rsi+4] edx) (cmp edx eax)
    (lea [rsi+16] edx) (lea [rsi+144] esi) (cmove edx esi)
    (mov @resolved edi)
    (mov 128 ecx) (rep movsb) (pop rsi)
    (mov @resolved edi) (xor eax eax) (mov 128 ecx) (repne scasb)
    (mov 127 eax) (sub ecx eax) (mov eax dword[@path_len])
    (mov @path_part r11d) (jmp r11)))

(fn path_volume () (declare (naked) (link-name "path_volume"))
  (asm
    (mov 0 dword[@parent_dir]) (mov 92 word[@resolved]) (mov 1 dword[@path_len])
    (mov @path_part r11d) (jmp r11)))

(fn path_part () (declare (naked) (link-name "path_part"))
  (asm
    (cmp 32 byte[rsi])
    (mov @path_end r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 92 byte[rsi])
    (mov @path_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 byte[rsi])
    (mov @path_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 46 byte[rsi])
    (mov @path_dot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @name edi) (mov 11 ecx) (mov 32 al) (rep stosb)
    (mov @name edi) (mov 8 ecx) (xor r8d r8d)
    (mov @next_name r11d) (jmp r11)))

(fn path_separator () (declare (naked) (link-name "path_separator"))
  (asm
    (inc esi)
    (mov @path_part r11d) (jmp r11)))

(fn path_dot () (declare (naked) (link-name "path_dot"))
  (asm
    (inc esi) (cmp 46 byte[rsi])
    (mov @path_delimiter r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov dword[@parent_dir] eax) (mov dword[@path_drive] edi)
    (mov byte[rdi+1] dl) (cmp byte[@volume_id] dl)
    (mov @path_parent r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[rdi])
    (mov @path_parent r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[rdi+4] eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @path_parent r11d) (jmp r11)))

(fn path_parent () (declare (naked) (link-name "path_parent"))
  (asm
    (test eax eax)
    (mov @join_up r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cluster_address r11d) (call r11)
    (movzx word[rax+58] eax) (mov eax dword[@parent_dir])
    (mov dword[@path_len] ecx) (mov @resolved edi)
    (mov @path_strip r11d) (jmp r11)))

(fn path_strip () (declare (naked) (link-name "path_strip"))
  (asm
    (dec ecx) (cmp 92 byte[rdi+rcx])
    (mov @path_strip r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @path_store r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc ecx)
    (mov @path_store r11d) (jmp r11)))

(fn path_store () (declare (naked) (link-name "path_store"))
  (asm
    (mov 0 byte[rdi+rcx]) (mov ecx dword[@path_len])
    (mov @path_delimiter r11d) (jmp r11)))

(fn path_delimiter () (declare (naked) (link-name "path_delimiter"))
  (asm
    (cmp 92 byte[rsi])
    (mov @path_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 byte[rsi])
    (mov @path_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rsi])
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @path_end r11d) (jmp r11)))

(fn path_end () (declare (naked) (link-name "path_end"))
  (asm
    (cmp 2 r12d)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11)
    (mov @success r11d) (jmp r11)))

(fn next_name () (declare (naked) (link-name "next_name"))
  (asm
    (movzx byte[rsi] eax)
    (cmp 32 al)
    (mov @end_name r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 92 al)
    (mov @descend r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @descend r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi)
    (cmp 46 al)
    (mov @extension r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 r12d)
    (mov @normal_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 63 al)
    (mov @store_char r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 42 al)
    (mov @normal_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 63 al) (rep stosb)
    (mov @next_name r11d) (jmp r11)))

(fn normal_char () (declare (naked) (link-name "normal_char"))
  (asm
    (push rcx) (push rdi)
    (mov 16 ecx) (mov @illegal edi) (repne scasb)
    (pop rdi) (pop rcx)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rax-97] edx) (lea [rax-32] ebx) (cmp 25 edx) (cmovbe ebx eax)
    (mov @store_char r11d) (jmp r11)))

(fn store_char () (declare (naked) (link-name "store_char"))
  (asm
    (stosb) (dec ecx)
    (mov @next_name r11d) (jmp r11)))

(fn extension () (declare (naked) (link-name "extension"))
  (asm
    (test r8d r8d)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 r8d)
    (mov @name edi) (add 8 edi) (mov 3 ecx)
    (mov @next_name r11d) (jmp r11)))

(fn end_name () (declare (naked) (link-name "end_name"))
  (asm
    (cmp 2 r12d)
    (mov @descend r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[@name])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11)
    (mov @success r11d) (jmp r11)))

; wildcards apply only to the final component of a search
(fn descend () (declare (naked) (link-name "descend"))
  (asm
    (mov @name edi) (mov 11 ecx) (mov 63 al) (repne scasb)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fast_lookup r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @check_child r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] edx)
    (mov @join_down r11d) (call r11) (mov edx dword[@parent_dir])
    (mov @resolved edi) (add dword[@path_len] edi)
    (cmp 1 dword[@path_len])
    (mov @path_append r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 al) (stosb)
    (mov @path_append r11d) (jmp r11)))

(fn path_append () (declare (naked) (link-name "path_append"))
  (asm
    (push rsi) (mov r14d esi) (mov 0 ecx)
    (mov @path_copy r11d) (jmp r11)))

(fn path_copy () (declare (naked) (link-name "path_copy"))
  (asm
    (lodsb) (cmp 32 al)
    (mov @path_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 ecx)
    (mov @path_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 46 byte[rdi]) (inc edi)
    (mov @path_char r11d) (jmp r11)))

(fn path_char () (declare (naked) (link-name "path_char"))
  (asm
    (mov edi edx) (sub @resolved edx) (cmp 127 edx)
    (mov @path_long r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (stosb)
    (mov @path_next r11d) (jmp r11)))

(fn path_next () (declare (naked) (link-name "path_next"))
  (asm
    (inc ecx) (cmp 11 ecx)
    (mov @path_copy r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (pop rsi) (mov 0 byte[rdi]) (sub @resolved edi)
    (mov edi dword[@path_len])
    (mov @path_part r11d) (jmp r11)))

(fn path_long () (declare (naked) (link-name "path_long"))
  (asm
    (pop rsi)
    (mov @fail r11d) (jmp r11)))

; require matching dot entries and a finite chain before following a directory
(fn check_child () (declare (naked) (link-name "check_child"))
  (asm
    (test 16 byte[r14+11])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] eax)
    (mov @chain_length r11d) (call r11)
    (cmp 1 eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (movzx word[r14+26] eax)
    (mov @cluster_address r11d) (call r11)
    (cmp 0x202e word[rax])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x2e2e word[rax+32])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[rax+11])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 byte[rax+43])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rax+26] edx) (cmp word[r14+26] dx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rax+58] edx) (cmp dword[@parent_dir] edx))
  (asm
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

; the root has a fixed extent and subdirectories follow their cluster chain
; remember the first available slot and the last block of a full directory
(static scan_cluster u32 (declare (section ".data") (mutable) (used) (link-name "scan_cluster")))
(static scan_end u32 (declare (section ".data") (mutable) (used) (link-name "scan_end")))

(fn lookup () (declare (naked) (link-name "lookup"))
  (asm
    (mov @start_scan r11d) (call r11)
    (mov @scan r11d) (jmp r11)))

(fn start_scan () (declare (naked) (link-name "start_scan"))
  (asm
    (xor r13d r13d)
    (mov dword[@parent_dir] eax) (test eax eax)
    (mov @scan_block r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 dword[@scan_cluster])
    (mov dword[@root_dir] r14d) (mov dword[@root_end] eax)
    (mov eax dword[@scan_end])
    (mov @success r11d) (jmp r11)))

(fn scan_block () (declare (naked) (link-name "scan_block"))
  (asm
    (mov eax dword[@scan_cluster])
    (mov @cluster_address r11d) (call r11)
    (mov eax r14d) (add dword[@unit] eax) (mov eax dword[@scan_end])
    (mov @success r11d) (jmp r11)))

(fn advance_entry () (declare (naked) (link-name "advance_entry"))
  (asm
    (add 32 r14d) (cmp dword[@scan_end] r14d)
    (mov @success r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[@scan_cluster] eax) (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fat_read r11d) (call r11)
    (cmp 2 eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[@fat_limit] eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @scan_block r11d) (jmp r11)))

(fn next_entry () (declare (naked) (link-name "next_entry"))
  (asm
    (mov @advance_entry r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @scan r11d) (jmp r11)))

(fn scan () (declare (naked) (link-name "scan"))
  (asm
    (mov byte[r14] al)
    (test al al)
    (mov @empty_slot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 229 al)
    (mov @empty_slot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 8 byte[r14+11])
    (mov @next_entry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @name edi) (xor ecx ecx)
    (mov @match_name r11d) (jmp r11)))

(fn match_name () (declare (naked) (link-name "match_name"))
  (asm
    (mov byte[rdi+rcx] al)
    (cmp 63 al)
    (mov @match_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp byte[r14+rcx] al)
    (mov @next_entry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @match_next r11d) (jmp r11)))

(fn match_next () (declare (naked) (link-name "match_next"))
  (asm
    (inc ecx) (cmp 11 ecx)
    (mov @match_name r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn empty_slot () (declare (naked) (link-name "empty_slot"))
  (asm
    (test r13d r13d) (cmove r14d r13d)
    (test al al)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @next_entry r11d) (jmp r11)))

; print the name or extension without its trailing spaces
; rsi addresses ecx characters
(fn field () (declare (naked) (link-name "field"))
  (asm
    (lodsb) (cmp 32 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (dec ecx)
    (mov @field r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

(fn show_name () (declare (naked) (link-name "show_name"))
  (asm
    (mov r14d esi) (mov 8 ecx)
    (mov @field r11d) (call r11)
    (cmp 32 byte[r14+8])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 46 al)
    (mov @putc r11d) (call r11)
    (lea [r14+8] esi) (mov 3 ecx)
    (mov @field r11d) (jmp r11)))

(static listing_drive u8 (declare (section ".data") (mutable) (used) (link-name "listing_drive")))
(static volume_intro (Str 24) (declare (used) (link-name "volume_intro")) " Volume in drive ")
(static volume_label (Str 8) (declare (used) (link-name "volume_label")) " is ")
(static no_label (Str 40) (declare (used) (link-name "no_label")) " has no label\r\n")
(static listing (Str 32) (declare (used) (link-name "listing")) " Directory of  ")
(static directory (Str 16) (declare (used) (link-name "directory")) " <DIR>    ")
(static column (Str 8) (declare (used) (link-name "column")) "   ")
(static count_msg (Str 16) (declare (used) (link-name "count_msg")) " File(s)")
(static free_msg (Str 16) (declare (used) (link-name "free_msg")) " bytes free\r\n")

(fn listing_letter () (declare (naked) (link-name "listing_letter"))
  (asm
    (movzx byte[@default_drive] eax) (add 65 eax)
    (movzx byte[rsi] edx) (and 223 edx) (cmp 58 byte[rsi+1]) (cmove edx eax)
    (mov al byte[@listing_drive]) (ret)))

; the serial number is present only with the extended boot signature
(static serial_text (Str 32) (declare (used) (link-name "serial_text")) " Volume Serial Number is ")
(static hex_digits (Str 20) (declare (used) (link-name "hex_digits")) "0123456789ABCDEF")

(fn volume () (declare (naked) (link-name "volume"))
  (asm
    (mov @newline r11d) (call r11)
    (mov @volume_entry r11d) (call r11)
    (xor ebp ebp)
    (mov @volume_heading r11d) (jmp r11)))

; label skips the initial space in both messages and keeps all eleven columns
(fn volume_heading () (declare (naked) (link-name "volume_heading"))
  (asm
    (mov @volume_intro esi) (add ebp esi)
    (mov @write r11d) (call r11)
    (movzx byte[@listing_drive] eax) (mov dword[@volume_id] edx) (add 64 edx) (test ebp ebp) (cmovne edx eax)
    (mov @putc r11d) (call r11)
    (mov @read_label r11d) (call r11)
    (mov dword[@volume_base] eax) (cmp 0x29 byte[rax+38])
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @serial_text esi) (add ebp esi)
    (mov @write r11d) (call r11)
    (mov dword[@volume_base] eax) (movzx word[rax+41] edx)
    (mov @hex_word r11d) (call r11)
    (mov 45 al)
    (mov @putc r11d) (call r11)
    (mov dword[@volume_base] eax) (movzx word[rax+39] edx)
    (mov @hex_word r11d) (call r11)
    (mov @newline r11d) (jmp r11)))

(fn hex_word () (declare (naked) (link-name "hex_word"))
  (asm
    (mov 4 ecx) (mov @hex_digits esi)
    (mov @hex_more r11d) (jmp r11)))

(fn hex_more () (declare (naked) (link-name "hex_more"))
  (asm
    (mov edx eax) (shr 12 eax) (and 15 eax)
    (mov byte[rsi+rax] al)
    (mov @putc r11d) (call r11)
    (shl 4 edx) (dec ecx)
    (mov @hex_more r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

; return the root label in edi and the first reusable slot in r13
; the archive bit is set by label but absent on a freshly formatted volume
(fn volume_entry () (declare (naked) (link-name "volume_entry"))
  (asm
    (mov dword[@root_dir] edi) (xor r13d r13d)
    (mov @volume_scan r11d) (jmp r11)))

(fn volume_scan () (declare (naked) (link-name "volume_scan"))
  (asm
    (cmp dword[@root_end] edi)
    (mov @volume_absent r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov byte[rdi] al) (test al al)
    (mov @volume_free r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 229 al)
    (mov @volume_free r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rdi+11] al) (and 223 al) (cmp 8 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @volume_step r11d) (jmp r11)))

(fn volume_free () (declare (naked) (link-name "volume_free"))
  (asm
    (test r13d r13d) (cmove edi r13d)
    (test al al)
    (mov @volume_absent r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @volume_step r11d) (jmp r11)))

(fn volume_absent () (declare (naked) (link-name "volume_absent"))
  (asm (xor edi edi) (ret)))

(fn volume_step () (declare (naked) (link-name "volume_step"))
  (asm
    (add 32 edi)
    (mov @volume_scan r11d) (jmp r11)))

(fn read_label () (declare (naked) (link-name "read_label"))
  (asm
    (test edi edi)
    (mov @volume_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @volume_label esi)
    (mov @write r11d) (call r11)
    (mov edi esi) (mov 11 ecx)
    (test ebp ebp)
    (mov @volume_first r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 32 byte[rdi+11])
    (mov @volume_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@output])
    (mov @volume_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @volume_trim r11d) (jmp r11)))

; the first byte of a live entry can encode the deleted marker
(fn volume_first () (declare (naked) (link-name "volume_first"))
  (asm
    (lodsb) (mov 229 edx) (cmp 5 al) (cmove edx eax)
    (mov @putc r11d) (call r11)
    (dec ecx)
    (mov @volume_char r11d) (jmp r11)))

; trim only a formatted label on the console
(fn volume_trim () (declare (naked) (link-name "volume_trim"))
  (asm
    (cmp 32 byte[rsi+rcx-1])
    (mov @volume_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec ecx)
    (mov @volume_trim r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @newline r11d) (jmp r11)))

(fn volume_char () (declare (naked) (link-name "volume_char"))
  (asm
    (lodsb)
    (mov @putc r11d) (call r11)
    (dec ecx)
    (mov @volume_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @newline r11d) (jmp r11)))

(fn volume_empty () (declare (naked) (link-name "volume_empty"))
  (asm
    (mov @no_label esi)
    (mov @write r11d) (jmp r11)))
