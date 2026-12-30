; Copyright (c) 2026 David Lucius Severus

; segment and offset wrap independently. edx holds the segment base,
; esi the offset and edi a private staging pointer. ecx is nonzero.
(fn copy_guest_in () (declare (naked) (link-name "copy_guest_in"))
  (asm
    (lea [rdx+rsi] eax) (and 0xfffff eax) (mov byte[rax+0x600000] al)
    (stosb) (inc si) (dec ecx) (mov @copy_guest_in r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

(fn copy_guest_out () (declare (naked) (link-name "copy_guest_out"))
  (asm
    (lea [rdx+rsi] eax) (and 0xfffff eax) (mov byte[rdi] bl)
    (mov bl byte[rax+0x600000]) (inc edi) (inc si) (dec ecx) (mov @copy_guest_out r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

; dos/macro stores fifteen bytes and always returns a trailing zero.
(static user_record (Array u8 16) (declare (section ".data") (mutable) (used) (link-name "user_record"))
  (arr (32 32 32 32 32 32 32 32 32 32 32 32 32 32 32 0)))
(static user_number u16 (declare (section ".data") (mutable) (used) (link-name "user_number")))
(fn user_service () (declare (naked) (link-name "user_service"))
  (asm
    (movzx word[r15+16] edx) (shl 4 edx) (movzx word[r15+4] esi)
    (mov @user_record edi) (cmp 0 byte[r15]) (mov @user_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 byte[r15]) (mov @write_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov word[r15+2] ax) (mov ax word[@user_number])
    (mov 15 ecx) (mov @copy_guest_in r11d) (call r11)
    (xor eax eax) (ret)))

(fn user_read () (declare (naked) (link-name "user_read"))
  (asm
    (mov word[@user_number] ax) (mov ax word[r15+2])
    (mov 16 ecx) (mov @copy_guest_out r11d) (call r11)
    (xor eax eax) (ret)))

; setdpb modifies selected fields only. preserve the links and unit.
(fn build_dpb () (declare (naked) (link-name "build_dpb"))
  (asm
    (movzx word[r15+16] edx) (shl 4 edx) (movzx word[r15+12] esi)
    (mov 0x5f0200 edi) (mov 25 ecx) (mov @copy_guest_in r11d) (call r11)
    (movzx word[r15+20] edx) (shl 4 edx) (movzx word[r15+10] esi)
    (mov 0x5f0240 edi) (mov 33 ecx) (mov @copy_guest_in r11d) (call r11)
    (mov 0x5f0200 esi) (mov 0x5f0240 edi)
    (movzx word[rsi] eax) (mov ax word[rdi+2])
    (movzx byte[rsi+5] ebx) (mov bl byte[rdi+8]) (test ebx ebx)
    (mov @publish_dpb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shr 5 eax) (mov 1 ecx) (test eax eax) (cmovne eax ecx)
    (movzx word[rsi+6] eax) (mov ax word[rdi+9])
    (lea [rax+rcx-1] eax) (and 65535 eax) (xor edx edx) (div ecx)
    (movzx word[rsi+11] edx) (mov dx word[rdi+15]) (imul ebx edx)
    (mov word[rsi+3] bx) (mov bx word[rdi+6]) (add bx dx)
    (mov dx word[rdi+17]) (add ax dx) (mov dx word[rdi+11])
    (mov byte[rsi+10] al) (mov al byte[rdi+23])
    (movzx byte[rsi+2] eax) (dec al) (mov al byte[rdi+4]) (inc al)
    (xor ecx ecx) (bsf eax ebx) (cmovne ebx ecx) (mov cl byte[rdi+5])
    (movzx word[rsi+8] eax) (movzx dx edx) (test eax eax) (mov @big_dpb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub dx ax) (mov @count_dpb r11d) (jmp r11)))

(fn big_dpb () (declare (naked) (link-name "big_dpb"))
  (asm
    (mov dword[rsi+21] eax) (sub edx eax) (mov @count_dpb r11d) (jmp r11)))

(fn count_dpb () (declare (naked) (link-name "count_dpb"))
  (asm
    (shr cl eax) (mov @publish_dpb r11d) (jmp r11)))

(fn publish_dpb () (declare (naked) (link-name "publish_dpb"))
  (asm
    (inc ax) (mov ax word[rdi+13]) (mov 0xffff0000 dword[rdi+29])
    (mov al byte[r15]) (movzx word[r15+20] edx) (shl 4 edx)
    (movzx word[r15+10] esi) (mov 33 ecx) (mov @copy_guest_out r11d) (call r11)
    (mov @fetch r11d) (jmp r11)))

(fn cpm_zero () (declare (naked) (link-name "cpm_zero"))
  (asm
    (mov 0 byte[r15]) (mov @fetch r11d) (jmp r11)))
