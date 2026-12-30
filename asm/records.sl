; Copyright (c) 2026 David Lucius Severus

; dos fcbio and fcbio2 use 128 records per extent. a sequential
; operation must not touch the optional field after the next record.
(fn record_position () (declare (naked) (link-name "record_position"))
  (asm
    (movzx word[r14+12] eax) (shl 7 eax)
    (movzx byte[r14+32] edx) (and 127 edx) (add edx eax) (ret)))

(fn record_place () (declare (naked) (link-name "record_place"))
  (asm
    (mov eax edx) (and 127 edx) (mov dl byte[r14+32])
    (mov eax edx) (shr 7 edx) (mov dx word[r14+12]) (ret)))

(fn fcb_set_random () (declare (naked) (link-name "fcb_set_random"))
  (asm
    (mov @record_position r11d) (call r11)
    (movzx word[r14+14] ecx)
    (mov @record_random_set r11d) (jmp r11)))

; the random field has four bytes only for records smaller than 64.
(fn record_random_set () (declare (naked) (link-name "record_random_set"))
  (asm
    (mov ax word[r14+33]) (shr 16 eax) (mov al byte[r14+35])
    (cmp 64 ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (shr 8 eax) (mov al byte[r14+36])
    (xor eax eax) (ret)))

(fn record_width () (declare (naked) (link-name "record_width"))
  (asm
    (movzx word[r14+14] ecx) (mov 128 edx)
    (test ecx ecx) (cmove edx ecx) (ret)))

; ah 23h rounds up to whole records and leaves byte 36 alone.
(fn fcb_size () (declare (naked) (link-name "fcb_size"))
  (asm
    (mov dword[r14+28] eax) (mov dword[@fcb_ptr] r14d)
    (mov @record_width r11d) (call r11)
    (lea [rax+rcx-1] eax) (xor edx edx) (div ecx)
    (mov 128 ecx)
    (mov @record_random_set r11d) (jmp r11)))

; the dta can alias the fcb. take a private snapshot of transfer inputs
; before copying data, including the width used for the final count.
(static record_index u32 (declare (section ".data") (mutable) (used) (link-name "record_index")))
(static record_size u32 (declare (section ".data") (mutable) (used) (link-name "record_size")))
(static record_offset u32 (declare (section ".data") (mutable) (used) (link-name "record_offset")))
(static record_buffer u32 (declare (section ".data") (mutable) (used) (link-name "record_buffer")))
(static record_bytes u32 (declare (section ".data") (mutable) (used) (link-name "record_bytes")))
(static record_moved u32 (declare (section ".data") (mutable) (used) (link-name "record_moved")))
(static record_status u32 (declare (section ".data") (mutable) (used) (link-name "record_status")))
(static record_writing u32 (declare (section ".data") (mutable) (used) (link-name "record_writing")))

(fn fcb_io () (declare (naked) (link-name "fcb_io"))
  (asm
    (mov @record_width r11d) (call r11)
    (mov cx word[r14+14]) (mov ecx dword[@record_size])
    (cmp 0x21 byte[r15+1])
    (mov @record_sequential r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx byte[r14+35] eax) (shl 16 eax) (mov word[r14+33] ax)
    (cmp 64 ecx)
    (mov @record_request r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[r14+33] eax)
    (mov @record_request r11d) (jmp r11)))

(fn record_sequential () (declare (naked) (link-name "record_sequential"))
  (asm
    (mov @record_position r11d) (call r11)
    (mov @record_request r11d) (jmp r11)))

(fn record_request () (declare (naked) (link-name "record_request"))
  (asm
    (mov @record_place r11d) (call r11)
    (mov eax dword[@record_index]) (imul ecx eax)
    (mov eax dword[@record_offset])
    (mov 1 ebx) (cmp 0x27 byte[r15+1])
    (mov @record_limit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx word[r15+2] ebx) (mov 0 word[r15+2])
    (mov @record_limit r11d) (jmp r11)))

; a transfer ending exactly at 64 kib fits but reports status two.
; neither the byte count nor the guest bus address may wrap.
(fn record_limit () (declare (naked) (link-name "record_limit"))
  (asm
    (movzx word[@dta] esi) (mov ebx eax) (imul ecx eax) (add esi eax)
    (xor edx edx) (mov 2 edi) (cmp 65536 eax) (cmovae edi edx)
    (mov edx dword[@record_status])
    (mov 65536 eax) (sub esi eax) (mov 65535 edx) (cmp edx eax) (cmova edx eax)
    (xor edx edx) (div ecx) (cmp ebx eax) (cmova ebx eax)
    (imul ecx eax) (mov eax dword[@record_bytes])
    (mov dword[@dta] edi) (shr 16 edi) (shl 4 edi)
    (add esi edi) (and 0xfffff edi) (add 0x600000 edi)
    (mov edi dword[@record_buffer])
    (add eax edi) (cmp 0x700000 edi)
    (mov @record_boundary r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test eax eax)
    (mov @record_validate r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test ebx ebx)
    (mov @record_boundary r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @record_validate r11d) (jmp r11)))

(fn record_boundary () (declare (naked) (link-name "record_boundary"))
  (asm
    (mov 2 eax) (ret)))

(fn record_validate () (declare (naked) (link-name "record_validate"))
  (asm
    (mov @fcb_restore r11d) (call r11)
    (mov @regs r15d) (test eax eax)
    (mov @record_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 24 byte[r14+11])
    (mov @record_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @record_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r15+1] al) (cmp 0x14 al)
    (mov @record_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x21 al)
    (mov @record_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x27 al)
    (mov @record_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @record_write r11d) (jmp r11)))

(fn record_invalid () (declare (naked) (link-name "record_invalid"))
  (asm
    (push rdx) (mov 6 eax) (mov @record_disk_error r11d) (call r11) (pop rdx) (mov 1 eax) (ret)))

(fn record_denied () (declare (naked) (link-name "record_denied"))
  (asm
    (push rdx) (mov 5 eax) (mov @record_disk_error r11d) (call r11) (pop rdx) (mov 1 eax) (ret)))

; read at most the bytes left in the file. a partial input record
; occupies one full record in the dta, with a zero-filled tail.
(fn record_read () (declare (naked) (link-name "record_read"))
  (asm
    (mov 0 dword[@record_writing])
    (mov dword[@record_offset] ebx) (mov dword[r14+28] eax)
    (xor edx edx) (sub ebx eax) (cmovb edx eax)
    (cmp dword[@record_bytes] eax) (cmova dword[@record_bytes] eax)
    (mov eax dword[@record_moved]) (mov eax r9d)
    (mov dword[@record_buffer] ebp)
    (mov @record_transfer r11d) (call r11)
    (mov dword[@record_moved] eax) (xor edx edx) (div dword[@record_size])
    (test edx edx)
    (mov @record_complete r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@record_buffer] edi) (add dword[@record_moved] edi)
    (mov dword[@record_size] ecx) (sub edx ecx)
    (xor eax eax) (rep stosb) (mov 3 dword[@record_status])
    (mov @record_count r11d) (jmp r11)))

; a zero count sets eof at the requested offset. a nonzero write may
; use the last free bytes, with cx reporting only complete records.
(fn record_write () (declare (naked) (link-name "record_write"))
  (asm
    (test 1 byte[r14+11])
    (mov @record_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 dword[@record_writing])
    (mov r8d ebx)
    (mov @free_clusters r11d) (call r11)
    (add ebx eax) (imul dword[@unit] eax)
    (sub dword[@record_offset] eax)
    (mov @record_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[@record_bytes] ecx) (test ecx ecx)
    (mov @record_truncate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax)
    (mov @record_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp ecx eax) (cmova ecx eax) (mov eax dword[@record_moved])
    (add dword[@record_offset] eax)
    (cmp dword[r14+28] eax) (cmovb dword[r14+28] eax)
    (mov @record_update r11d) (jmp r11)))

(fn record_truncate () (declare (naked) (link-name "record_truncate"))
  (asm
    (mov 0 dword[@record_moved]) (mov dword[@record_offset] eax)
    (mov @record_update r11d) (jmp r11)))

(fn record_update () (declare (naked) (link-name "record_update"))
  (asm
    (mov dword[r14+28] ebx) (mov eax dword[r14+28])
    (push rbx)
    (mov @record_resize r11d) (call r11)
    (pop rbx)
    (mov dword[@record_offset] r9d) (sub ebx r9d)
    (mov @record_copy r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (xor ebp ebp)
    (mov @record_transfer r11d) (call r11)
    (mov @record_copy r11d) (jmp r11)))

(fn record_copy () (declare (naked) (link-name "record_copy"))
  (asm
    (mov dword[@record_offset] ebx) (mov dword[@record_buffer] ebp)
    (mov dword[@record_moved] r9d)
    (mov @record_transfer r11d) (call r11)
    (or 32 byte[r14+11]) (mov r14d r10d)
    (mov @fat_stamp r11d) (call r11)
    (mov @fcb_save r11d) (call r11)
    (mov @regs r15d)
    (mov @record_complete r11d) (jmp r11)))

; keep existing clusters and their head so copied fcbs remain usable.
; capacity and the entire old chain have already been checked.
(fn record_resize () (declare (naked) (link-name "record_resize"))
  (asm
    (mov @cluster_count r11d) (call r11)
    (mov eax ebx) (movzx word[r14+26] r8d)
    (test ebx ebx)
    (mov @record_drop r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 r9d) (test r8d r8d)
    (mov @record_walk r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @alloc_scan r11d) (call r11)
    (mov r9d r8d) (mov r8w word[r14+26])
    (mov @record_walk r11d) (jmp r11)))

(fn record_walk () (declare (naked) (link-name "record_walk"))
  (asm
    (mov r8d eax)
    (mov @fat_read r11d) (call r11)
    (dec ebx)
    (mov @record_tail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@fat_limit] eax)
    (mov @record_append r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov eax r8d)
    (mov @record_walk r11d) (jmp r11)))

(fn record_append () (declare (naked) (link-name "record_append"))
  (asm
    (mov @alloc_scan r11d) (call r11)
    (mov r8d eax) (mov r9d edx)
    (mov @fat_write r11d) (call r11)
    (mov r9d r8d)
    (mov @record_walk r11d) (jmp r11)))

(fn record_tail () (declare (naked) (link-name "record_tail"))
  (asm
    (cmp dword[@fat_limit] eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (push rax) (mov r8d eax) (mov dword[@end_link] edx)
    (mov @fat_write r11d) (call r11)
    (pop r8)
    (mov @record_release r11d) (jmp r11)))

(fn record_drop () (declare (naked) (link-name "record_drop"))
  (asm
    (mov 0 word[r14+26])
    (mov @record_release r11d) (jmp r11)))

(fn record_release () (declare (naked) (link-name "record_release"))
  (asm
    (push r12) (push r13) (mov r8d r12d)
    (mov @release r11d) (call r11)
    (pop r13) (pop r12) (ret)))

; ebx is the file offset, r9 the length and ebp the guest pointer.
; a null pointer fills the gap from the old eof to a new write.
(fn record_transfer () (declare (naked) (link-name "record_transfer"))
  (asm
    (test r9d r9d)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] r8d)
    (mov @record_seek r11d) (jmp r11)))

(fn record_seek () (declare (naked) (link-name "record_seek"))
  (asm
    (cmp dword[@unit] ebx)
    (mov @record_chunk r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (sub dword[@unit] ebx)
    (mov @record_link r11d) (jmp r11)))

(fn record_link () (declare (naked) (link-name "record_link"))
  (asm
    (mov r8d eax)
    (mov @fat_read r11d) (call r11)
    (mov eax r8d)
    (mov @record_seek r11d) (jmp r11)))

(fn record_chunk () (declare (naked) (link-name "record_chunk"))
  (asm
    (mov r8d eax)
    (mov @cluster_address r11d) (call r11)
    (add ebx eax) (mov dword[@unit] ecx) (sub ebx ecx)
    (cmp r9d ecx) (cmova r9d ecx) (sub ecx r9d)
    (xor ebx ebx) (mov eax edi) (mov ebp esi)
    (test ebp ebp)
    (mov @record_fill r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add ecx ebp) (cmp 0 dword[@record_writing])
    (cmove esi edi) (cmove eax esi)
    (rep movsb)
    (mov @record_more r11d) (jmp r11)))

(fn record_fill () (declare (naked) (link-name "record_fill"))
  (asm
    (xor eax eax) (rep stosb)
    (mov @record_more r11d) (jmp r11)))

(fn record_more () (declare (naked) (link-name "record_more"))
  (asm
    (test r9d r9d)
    (mov @record_link r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

(fn record_complete () (declare (naked) (link-name "record_complete"))
  (asm
    (mov dword[@record_moved] eax) (cmp dword[@record_bytes] eax)
    (mov @record_count r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 dword[@record_status])
    (mov @record_count r11d) (jmp r11)))

; random single operations leave the sequential position at the requested
; record. block operations advance both fields, including a partial record.
(fn record_count () (declare (naked) (link-name "record_count"))
  (asm
    (mov dword[@record_moved] eax) (mov dword[@record_size] ecx)
    (xor edx edx) (div ecx) (mov eax ebx)
    (neg edx) (adc 0 eax)
    (cmp 0 dword[@record_writing]) (cmove eax ebx)
    (add dword[@record_index] eax) (mov dword[@fcb_ptr] r14d)
    (cmp 0x27 byte[r15+1])
    (mov @record_block r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0x21 byte[r15+1])
    (mov @record_result r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @record_place r11d) (call r11)
    (mov @record_result r11d) (jmp r11)))

(fn record_block () (declare (naked) (link-name "record_block"))
  (asm
    (mov bx word[r15+2])
    (mov @record_place r11d) (call r11)
    (mov @record_random_set r11d) (call r11)
    (mov @record_result r11d) (jmp r11)))

(fn record_result () (declare (naked) (link-name "record_result"))
  (asm
    (mov dword[@record_status] eax) (ret)))
