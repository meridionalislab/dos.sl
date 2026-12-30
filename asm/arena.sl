; Copyright (c) 2026 David Lucius Severus

; guest memory control blocks begin one paragraph before their data
; validate the next address and marker before using a guest supplied length
(static psp u16 (declare (section ".data") (mutable) (used) (link-name "psp")))

(static allocation_policy u8 (declare (section ".data") (mutable) (used) (link-name "allocation_policy")))
(static best_block u32 (declare (section ".data") (mutable) (used) (link-name "best_block")))
(static best_span u32 (declare (section ".data") (mutable) (used) (link-name "best_span")))

(fn strategy () (declare (naked) (link-name "strategy"))
  (asm
    (movzx byte[@allocation_policy] eax) (cmp 0 byte[r15])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 byte[r15])
    (mov @write_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+6] eax) (cmp 2 eax)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov al byte[@allocation_policy])
    (mov @fail r11d) (jmp r11)))

; the conventional ramdrive reservation is above the transient arena.
(static arena_top u32 (declare (section ".data") (mutable) (used) (link-name "arena_top")) 0x6a0000)
(fn arena () (declare (naked) (link-name "arena"))
  (asm
    (mov 0x60fff0 edi) (xor ebp ebp)
    (mov 0 dword[@best_block]) (mov -1 dword[@best_span])
    (movzx word[r15+6] ebx) (shl 4 ebx)
    (movzx word[r15+20] esi) (shl 4 esi) (add 0x5ffff0 esi)
    (mov @arena_next r11d) (jmp r11)))

(fn arena_next () (declare (naked) (link-name "arena_next"))
  (asm
    (cmp dword[@arena_top] edi)
    (mov @arena_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mcb_next r11d) (call r11)
    (test eax eax)
    (mov @arena_corrupt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x48 byte[r15+1])
    (mov @allocation r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp esi edi)
    (mov @arena_skip r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 word[rdi+1])
    (mov @arena_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x49 byte[r15+1])
    (mov @arena_span r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+20] edx) (mov 0 byte[rdx+0x5f1000])
    (mov 0 word[rdi+1])
    (mov @fail r11d) (jmp r11)))

(fn allocation () (declare (naked) (link-name "allocation"))
  (asm
    (cmp 0 word[rdi+1])
    (mov @arena_span r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @arena_skip r11d) (jmp r11)))

(fn arena_skip () (declare (naked) (link-name "arena_skip"))
  (asm
    (mov eax edi)
    (mov @arena_next r11d) (jmp r11)))

(fn mcb_next () (declare (naked) (link-name "mcb_next"))
  (asm
    (movzx word[rdi+3] eax) (shl 4 eax) (lea [rdi+rax+16] eax)
    (cmp dword[@arena_top] eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 77 ecx) (mov 90 edx) (cmove edx ecx)
    (cmp cl byte[rdi])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

; merge successive free blocks when computing the largest available span
(fn arena_span () (declare (naked) (link-name "arena_span"))
  (asm
    (mov edi r8d)
    (mov @arena_merge r11d) (jmp r11)))

(fn arena_merge () (declare (naked) (link-name "arena_merge"))
  (asm
    (cmp dword[@arena_top] eax)
    (mov @arena_fit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 word[rax+1])
    (mov @arena_fit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov eax edi)
    (mov @mcb_next r11d) (call r11)
    (test eax eax)
    (mov @arena_corrupt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @arena_merge r11d) (jmp r11)))

(fn arena_fit () (declare (naked) (link-name "arena_fit"))
  (asm
    (mov r8d edi) (lea [rdi+16] edx)
    (mov eax ecx) (sub edx ecx)
    (cmp 0x48 byte[r15+1])
    (mov @take_span r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@allocation_policy])
    (mov @take_span r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp ebx ecx)
    (mov @take_span r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 2 byte[@allocation_policy])
    (mov @remember_span r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@best_span] ecx)
    (mov @arena_skip r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @remember_span r11d) (jmp r11)))

; compare complete free spans and prefer the lower address on equal best fits
(fn remember_span () (declare (naked) (link-name "remember_span"))
  (asm
    (mov edi dword[@best_block]) (mov ecx dword[@best_span])
    (mov @arena_skip r11d) (jmp r11)))

(fn take_span () (declare (naked) (link-name "take_span"))
  (asm
    (cmp ebx ecx)
    (mov @arena_split r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @arena_take r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp ebp ecx) (cmova ecx ebp) (cmp 0x48 byte[r15+1])
    (mov @arena_full r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov eax edi)
    (mov @arena_next r11d) (jmp r11)))

(fn arena_split () (declare (naked) (link-name "arena_split"))
  (asm
    (add ebx edx) (sub ebx ecx) (sub 16 ecx) (shr 4 ecx)
    (mov cx word[rdx+3]) (mov 0 word[rdx+1])
    (cmp dword[@arena_top] eax) (mov 77 ecx) (mov 90 esi) (cmove esi ecx)
    (mov cl byte[rdx]) (mov edx eax)
    (mov @arena_take r11d) (jmp r11)))

(fn arena_take () (declare (naked) (link-name "arena_take"))
  (asm
    (cmp dword[@arena_top] eax) (mov 77 ecx) (mov 90 esi) (cmove esi ecx)
    (mov cl byte[rdi]) (mov word[@psp] dx) (mov dx word[rdi+1]) (shr 4 ebx)
    (mov bx word[rdi+3])
    (mov edi eax) (sub 0x5ffff0 eax) (shr 4 eax)
    (ret)))

(fn arena_end () (declare (naked) (link-name "arena_end"))
  (asm
    (cmp 0x48 byte[r15+1])
    (mov @arena_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@best_block] edi) (test edi edi)
    (mov @arena_full r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@best_span] ecx) (lea [rdi+16] edx) (lea [rdx+rcx] eax)
    (cmp 2 byte[@allocation_policy])
    (mov @take_span r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp ebx ecx)
    (mov @arena_take r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    ; last fit carves from the high end of the highest eligible span
    (sub ebx ecx) (sub 16 ecx) (mov 77 byte[rdi])
    (mov ecx edx) (shr 4 edx) (mov dx word[rdi+3])
    (lea [rdi+rcx+16] edi)
    (mov @arena_take r11d) (jmp r11)))

(fn arena_full () (declare (naked) (link-name "arena_full"))
  (asm
    (shr 4 ebp) (mov bp word[r15+6])
    (mov -8 eax) (ret)))

(fn arena_corrupt () (declare (naked) (link-name "arena_corrupt"))
  (asm
    (mov -7 eax) (ret)))

(fn arena_invalid () (declare (naked) (link-name "arena_invalid"))
  (asm
    (mov -9 eax) (ret)))
