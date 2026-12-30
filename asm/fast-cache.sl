; Copyright (c) 2026 David Lucius Severus

; word pairs give the name and extent limits and the number of records
; in use. each half of the cache holds at most 999 sixteen-byte records.
; the storage belongs to dos, outside the guest bus and pipe buffers.
(static fast_counts u32 (declare (section ".data") (mutable) (used) (link-name "fast_counts")))
(static fast_used u32 (declare (section ".data") (mutable) (used) (link-name "fast_used")))
(static fast_clock u32 (declare (section ".data") (mutable) (used) (link-name "fast_clock")))
(static fast_cache (Array u8 32768) (declare (section ".data") (mutable) (used) (link-name "fast_cache")))

; dos 4 fastinit queries both vectors independently. return the shell's
; segment for installed code. an unused name handler belongs to dos.
(fn fast_query () (declare (naked) (link-name "fast_query"))
  (asm
    (cmp -1 word[r15+12])
    (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+6] edx) (dec edx) (cmp 1 edx)
    (mov @fetch r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dx word[r15+4]) (mov 0x90 word[r15+2])
    (lea [rdx*4+0x1068] ecx) (mov cx word[r15+14])
    (sub 0x1068 ecx) (mov cx word[r15+6])
    (xor eax eax) (mov 0x90 ecx) (test edx edx) (cmove ecx eax)
    (mov ax word[r15]) (and 0xfffe word[r15+18])
    (mov @fast_counts esi) (cmp 0 word[rsi+rdx*2])
    (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0xe00 word[r15]) (or 1 word[r15+18])
    (mov @fetch r11d) (jmp r11)))

(fn fast_fixed () (declare (naked) (link-name "fast_fixed"))
  (asm
    (xor eax eax) (mov 1 edx) (cmp 248 byte[0x1000015]) (cmove edx eax) (ret)))

; choose an unused record, or the one with the oldest tick. eax selects
; the name word at offset zero or the extent word at offset two.
(fn fast_allocate () (declare (naked) (link-name "fast_allocate"))
  (asm
    (mov @fast_used esi) (add eax esi)
    (mov @fast_counts edi) (movzx word[rdi+rax] edx)
    (movzx word[rsi] ecx) (shl 13 eax)
    (mov @fast_cache edi) (add eax edi) (cmp edx ecx)
    (mov @fast_old r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (inc word[rsi]) (shl 4 ecx) (add ecx edi)
    (mov @fast_touch r11d) (jmp r11)))

(fn fast_old () (declare (naked) (link-name "fast_old"))
  (asm
    (mov edi esi)
    (mov @fast_compare r11d) (jmp r11)))

(fn fast_compare () (declare (naked) (link-name "fast_compare"))
  (asm
    (mov dword[rsi+8] eax) (cmp dword[rdi+8] eax) (cmovb esi edi)
    (add 16 esi) (dec ecx)
    (mov @fast_compare r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fast_touch r11d) (jmp r11)))

(fn fast_touch () (declare (naked) (link-name "fast_touch"))
  (asm
    (inc dword[@fast_clock]) (mov dword[@fast_clock] eax) (mov eax dword[rdi+8]) (ret)))

; exact opens and directory descent can use live name records. keep
; wildcard enumeration on the ordinary scanner with its own cursor.
(fn fast_lookup () (declare (naked) (link-name "fast_lookup"))
  (asm
    (cmp 0 word[@fast_counts])
    (mov @lookup r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rsi) (push r8) (push r9)
    (mov @fast_cache r8d) (movzx word[@fast_used] r9d)
    (mov @fast_probe r11d) (jmp r11)))

(fn fast_probe () (declare (naked) (link-name "fast_probe"))
  (asm
    (test r9d r9d)
    (mov @fast_miss r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@parent_dir] eax) (cmp eax dword[r8])
    (mov @fast_step r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[r8+4] r14d)
    (cmp 229 byte[r14])
    (mov @fast_step r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 8 byte[r14+11])
    (mov @fast_step r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @name esi) (mov r14d edi) (mov 11 ecx) (repe cmpsb)
    (mov @fast_step r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r8d edi) (mov @fast_touch r11d) (call r11)
    (xor r13d r13d) (mov 1 eax)
    (mov @fast_return r11d) (jmp r11)))

(fn fast_step () (declare (naked) (link-name "fast_step"))
  (asm (add 16 r8d) (dec r9d) (mov @fast_probe r11d) (jmp r11)))

(fn fast_miss () (declare (naked) (link-name "fast_miss"))
  (asm
    (mov @lookup r11d) (call r11) (test eax eax)
    (mov @fast_return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor eax eax) (mov @fast_allocate r11d) (call r11)
    (mov dword[@parent_dir] eax) (mov eax dword[rdi]) (mov r14d dword[rdi+4])
    (mov 1 eax) (mov @fast_return r11d) (jmp r11)))

(fn fast_return () (declare (naked) (link-name "fast_return"))
  (asm (pop r9) (pop r8) (pop rsi) (ret)))

; a successful check_chain precedes this call. on a seek, start the read
; at the containing cluster and stop after the requested bytes. the cached
; run is identified by file head and a half-open range of logical clusters.
(fn fast_read () (declare (naked) (link-name "fast_read"))
  (asm
    (mov @fast_counts esi) (cmp 0 word[rsi+2])
    (mov @read_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rbp) (push r13)
    (mov dword[rbx+4] eax) (xor edx edx) (div dword[@unit])
    (mov eax r9d) (mov eax ebp) (imul dword[@unit] ebp)
    (movzx word[r14+26] r8d)
    (mov @fast_cache r13d) (add 0x4000 r13d)
    (mov @fast_used edi) (movzx word[rdi+2] ecx)
    (mov @fast_extent r11d) (jmp r11)))

(fn fast_extent () (declare (naked) (link-name "fast_extent"))
  (asm
    (test ecx ecx)
    (mov @fast_build r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r8w word[r13])
    (mov @fast_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp word[r13+2] r9w)
    (mov @fast_next r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp word[r13+6] r9w)
    (mov @fast_next r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov r13d edi) (mov @fast_touch r11d) (call r11)
    (sub word[r13+2] r9w) (movzx word[r13+4] r8d) (add r9d r8d)
    (mov @fast_copy r11d) (jmp r11)))

(fn fast_next () (declare (naked) (link-name "fast_next"))
  (asm (add 16 r13d) (dec ecx) (mov @fast_extent r11d) (jmp r11)))

(fn fast_build () (declare (naked) (link-name "fast_build"))
  (asm
    (mov 2 eax) (mov @fast_allocate r11d) (call r11)
    (mov r8w word[rdi]) (mov r9w word[rdi+2])
    (mov r9d esi) (mov r8d eax)
    (mov @fast_follow r11d) (jmp r11)))

(fn fast_follow () (declare (naked) (link-name "fast_follow"))
  (asm
    (test esi esi)
    (mov @fast_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fat_read r11d) (call r11)
    (dec esi) (mov @fast_follow r11d) (jmp r11)))

(fn fast_start () (declare (naked) (link-name "fast_start"))
  (asm
    (mov eax r8d) (mov ax word[rdi+4])
    (mov @fast_run r11d) (jmp r11)))

(fn fast_run () (declare (naked) (link-name "fast_run"))
  (asm
    (lea [rax+1] esi) (inc r9d) (mov r9w word[rdi+6])
    (cmp dword[@fat_limit] esi)
    (mov @fast_copy r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @fat_read r11d) (call r11) (cmp esi eax)
    (mov @fast_run r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fast_copy r11d) (jmp r11)))

(fn fast_copy () (declare (naked) (link-name "fast_copy"))
  (asm
    (movzx word[r15+2] r9d) (add dword[rbx+4] r9d)
    (cmp dword[r14+28] r9d) (cmova dword[r14+28] r9d)
    (sub ebp r9d) (lea [rbp+0xc00000] edi)
    (pop r13) (pop rbp) (mov @read_block r11d) (jmp r11)))
