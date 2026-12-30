; Copyright (c) 2026 David Lucius Severus

; use the original al and input flags to decide both decimal corrections
(fn decimal_adjust () (declare (naked) (link-name "decimal_adjust"))
  (asm
    (movzx byte[r15] edx) (movzx byte[r15+18] ecx)
    (mov edx esi) (and 15 esi) (cmp 9 esi) (seta sil)
    (mov ecx edi) (shr 4 edi) (and 1 edi) (or edi esi)
    (test 16 al)
    (mov @unpacked_adjust r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x99 edx) (seta dil) (and 1 ecx) (or ecx edi)
    (imul 6 esi ebp) (imul 0x60 edi ecx) (add ebp ecx)
    (test 8 al)
    (mov @decimal_subtract r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add cl dl)
    (mov @decimal_result r11d) (jmp r11)))

; das retains a borrow from the low correction even when the high digit fits
(fn decimal_subtract () (declare (naked) (link-name "decimal_subtract"))
  (asm
    (cmp ebp edx) (setb al) (or al dil)
    (sub cl dl)
    (mov @decimal_result r11d) (jmp r11)))

(fn decimal_result () (declare (naked) (link-name "decimal_result"))
  (asm
    (mov dl byte[r15]) (shl 4 esi) (or esi edi)
    (test dl dl) (pushfq) (pop rax)
    (and 0xc4 eax) (or eax edi)
    (and 0x2a byte[r15+18]) (or dil byte[r15+18])
    (mov @fetch r11d) (jmp r11)))

(fn unpacked_adjust () (declare (naked) (link-name "unpacked_adjust"))
  (asm
    (imul 0x106 esi ecx) (mov ecx edx) (neg edx)
    (test 8 al) (cmovne edx ecx)
    (add cx word[r15]) (and 15 byte[r15])
    (imul 17 esi esi) (and 0xee byte[r15+18]) (or sil byte[r15+18])
    (mov @fetch r11d) (jmp r11)))

; aam and aad use their encoded radix, including nondecimal operands
(fn ascii_base () (declare (naked) (link-name "ascii_base"))
  (asm
    (movzx byte[r12] ecx) (inc r12d)
    (test 1 al)
    (mov @combine_digits r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @divide_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r15] eax) (xor edx edx) (div ecx)
    (mov al byte[r15+1])
    (mov @ascii_result r11d) (jmp r11)))

(fn combine_digits () (declare (naked) (link-name "combine_digits"))
  (asm
    (movzx byte[r15+1] edx) (imul ecx edx) (add byte[r15] dl)
    (mov 0 byte[r15+1])
    (mov @ascii_result r11d) (jmp r11)))

(fn ascii_result () (declare (naked) (link-name "ascii_result"))
  (asm
    (mov dl byte[r15]) (test dl dl) (pushfq) (pop rax)
    (and 0xc4 eax) (and 0x3b byte[r15+18]) (or al byte[r15+18])
    (mov @fetch r11d) (jmp r11)))
